--[[
	Calls: the work for people on duty.
	Police chase runners, Rescue puts out fires and treats people, Works hauls wrecks to the yard.
	FieldWork adds more kinds of calls through Calls.maker and Calls.step.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Roads = require(Shared.Roads)
local Spots = require(Shared.MapSpots)
local Util = require(Shared.Util)
local Data = require(script.Parent.Data)
local Economy = require(script.Parent.Economy)
local Garages = require(script.Parent.Garages)
local Npc = require(script.Parent.Npc)
local Vehicles = require(script.Parent.Vehicles)

local V3 = Vector3.new
local Calls = {}
local calls: { any } = {}
local nextId = 1
local dirty = {}
local rng = Random.new()
local patient: Model? = nil
local carries = { Medic = true, Dune = true, Nomad = true, Warden = true } -- vehicles a patient fits into

local folder = workspace:FindFirstChild("Scenes") or Instance.new("Folder")
folder.Name = "Scenes"
folder.Parent = workspace

local function onDuty(team: string): { Player }
	local t = {}
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("Team") == team and Vehicles.position(p) then
			table.insert(t, p)
		end
	end
	return t
end

local function public(team: string, player: Player)
	local out = {}
	for _, c in calls do
		if c.team == team and c.who ~= player then -- nobody is sent to their own call for backup
			table.insert(out, { id = c.id, radius = c.radius, kind = c.kind, title = c.title, detail = c.detail, pay = c.pay, x = c.pos.X, y = c.pos.Y, z = c.pos.Z, by = c.by and c.by.UserId or nil, state = c.state })
		end
	end
	return out
end

local function finish(c)
	local i = table.find(calls, c)
	if i then
		table.remove(calls, i)
	end
	if c.unit and not c.unit.dead then
		Npc.remove(c.unit)
	end
	if c.model and c.model.Parent then
		c.model:Destroy()
	end
	if c.signal then
		c.signal:SetAttribute("Broken", nil) -- nobody came: the stoplight goes back to work by itself
	end
	dirty[c.team] = true
end

-- people is a list, everybody in it gets the full reward
local function reward(c, people: { Player }, amount: number, xp: number, why: string)
	for _, p in people do
		if p.Parent and p:GetAttribute("Team") == c.team then
			Economy.give(p, amount, why)
			Economy.xp(p, c.team, xp)
			local data = Data.get(p)
			if data then
				if c.team == "Tow" then
					data.stats.towed += 1
				else
					data.stats.calls += 1
				end
				Data.touch(p, "stats")
			end
		end
	end
end

local function used(s): boolean
	for _, c in calls do
		if math.abs(c.pos.X - s[1]) < 20 and math.abs(c.pos.Z - s[3]) < 20 then
			return true
		end
	end
	return false
end

local function pickSpot(near: Vector3)
	local pool = {}
	for _, s in Spots.call do
		local d = Util.dist2(near, V3(s[1], 0, s[3]))
		if d > 180 and d < 1500 and not used(s) then
			table.insert(pool, s)
		end
	end
	return #pool > 0 and pool[rng:NextInteger(1, #pool)] or nil
end

local function anyCar(max: number): string
	return Cars.sorted[rng:NextInteger(1, max)].id
end

local function prompt(part: BasePart, action: string, object: string, hold: number, team: string)
	local p = Instance.new("ProximityPrompt")
	p.Name = "CallPrompt"
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = 14
	p.RequiresLineOfSight = false
	p:SetAttribute("Team", team)
	CollectionService:AddTag(p, "TeamPrompt") -- each device hides the ones that are not for its player
	p.Parent = part
	return p
end

local function register(c)
	c.id = nextId
	nextId += 1
	c.born = os.clock()
	c.state = "open"
	table.insert(calls, c)
	if c.model then
		c.model:SetAttribute("CallId", c.id)
	end
	dirty[c.team] = true
	return c
end

-- ----------------------------------------------------------- police

local function runnerCall(near: Vector3, level: number)
	local tier = math.clamp(rng:NextInteger(1, 1 + math.ceil(level / 3)), 1, 5)
	local class = Config.ClassOrder[tier]
	local pool = {}
	for _, c in Cars.sorted do
		if c.class == class then
			table.insert(pool, c)
		end
	end
	local info = pool[rng:NextInteger(1, #pool)]
	local u = Npc.runner(info.id, near, 88 + tier * 15, { paint = Cars.palette[rng:NextInteger(1, #Cars.palette)], plate = "HOT 18" })
	if not u then
		return
	end
	local pos = u.root.Position
	local c = register({ team = "Police", kind = "runner", title = "Stolen " .. info.name, detail = "Heading along " .. Roads.name(pos), pay = 2600 + tier * 1300, xp = 90 + tier * 40, pos = pos, unit = u, hold = 0 })
	u.model:SetAttribute("CallId", c.id)
	u.hitBy = {}
	local lastBump = {}
	u.root.Touched:Connect(function(other)
		local model = other:FindFirstAncestorOfClass("Model")
		if model and model.Parent == Vehicles.folder then
			local p = Vehicles.driver(model)
			if p and p:GetAttribute("Team") == "Police" and os.clock() - (lastBump[p] or 0) > 0.7 then
				lastBump[p] = os.clock()
				local rel = (model.PrimaryPart.AssemblyLinearVelocity - u.root.AssemblyLinearVelocity).Magnitude
				Npc.hurt(u.model, 9 + math.min(rel, 80) * 0.22)
				u.hitBy[p] = true
				Net.send(p, "HitMark", "car")
			end
		end
	end)
end

local function runnerStep(c, dt)
	if c.unit.dead then
		finish(c)
		return
	end
	local pos = c.unit.root.Position
	c.pos = pos
	local helpers = {}
	for _, p in onDuty("Police") do
		local at = Vehicles.position(p)
		if at and Util.dist2(at, pos) < 90 then
			table.insert(helpers, p)
			if Util.dist2(at, pos) < Config.BustRange + 4 and (c.unit.hp <= 0 or c.unit.root.AssemblyLinearVelocity.Magnitude < 24) then
				c.hold += dt
			end
		end
	end
	if c.hold > 1.6 then
		for p in c.unit.hitBy do
			if not table.find(helpers, p) then
				table.insert(helpers, p)
			end
		end
		reward(c, helpers, c.pay, c.xp, "Runner busted")
		for _, p in helpers do
			Net.send(p, "CallDone", c.title .. " recovered", c.pay, c.xp)
		end
		finish(c)
	end
end

-- ----------------------------------------------------------- rescue

local function fireCall(near: Vector3, level: number)
	local s = pickSpot(near)
	if not s then
		return
	end
	local cf = CFrame.new(s[1], s[2], s[3]) * CFrame.Angles(0, rng:NextNumber(0, 6), 0)
	local model = Garages.dummy(anyCar(7), { paint = Color3.fromRGB(52, 48, 46), finish = "Matte" }, cf, folder)
	model.Name = "Fire"
	model:SetAttribute("Blaze", 100)
	CollectionService:AddTag(model, "Blaze")
	register({ team = "Rescue", kind = "fire", title = "Car fire", detail = s[6], pay = 4200 + level * 120, xp = 130, pos = cf.Position, model = model, helpers = {}, blaze = 100 })
end

local function spray(player: Player, id: number)
	if player:GetAttribute("Team") ~= "Rescue" then
		return
	end
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local pos = Vehicles.position(player)
	if not tool or tool:GetAttribute("Gear") ~= "Hose" or not pos then
		return
	end
	for _, c in calls do
		if c.id == id and c.kind == "fire" and Util.dist2(pos, c.pos) < 54 then
			local now = os.clock()
			local dt = math.min(now - (c.helpers[player] or 0), 0.3)
			c.helpers[player] = now
			local rate = 13 * (Economy.level(player, "Rescue") >= 4 and 1.25 or 1)
			for _, m in Vehicles.folder:GetChildren() do
				if m:GetAttribute("CarId") == "Engine" and m.PrimaryPart and Util.dist2(m.PrimaryPart.Position, c.pos) < 80 then
					rate *= 1.8 -- water from the engine
					break
				end
			end
			c.blaze = math.max(0, c.blaze - rate * dt)
			c.model:SetAttribute("Blaze", math.floor(c.blaze))
			if c.blaze <= 0 and c.state ~= "done" then
				c.state = "done"
				local people = {}
				for p in c.helpers do
					table.insert(people, p)
				end
				local pay = c.pay * (Economy.level(player, "Rescue") >= 13 and 1.15 or 1)
				reward(c, people, pay, c.xp, "Fire out")
				for _, p in people do
					Net.send(p, "CallDone", "Fire out", pay, c.xp)
				end
				task.delay(4, finish, c)
			end
			return
		end
	end
end

local ouch = { "Slipped on a donut", "Lost a fight with a scooter", "Tried to skate off the roof", "Stood behind a Widowmaker", "Ate gas station sushi", "Hugged a cactus" }

-- The closest place that takes patients
local function nearestHospital(pos: Vector3): (Vector3, string)
	local best, bd, name = nil, math.huge, ""
	for _, h in Spots.hospital do
		local at = V3(h[1], h[2], h[3])
		local d = Util.dist2(at, pos)
		if d < bd then
			best, bd, name = at, d, h[6]
		end
	end
	return best, name
end

-- o = { spot, title, detail, pay, xp, lost } for special cases such as lost hikers
local function medicalCall(near: Vector3, level: number, o: any?)
	local opt = o or {}
	local s = opt.spot or pickSpot(near)
	if not s or not patient then
		return
	end
	local model = patient:Clone()
	model.Name = "Patient"
	local root = model.PrimaryPart :: BasePart
	local shirt = Cars.palette[rng:NextInteger(1, 12)]
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
			p.CanCollide = false
			if p.Name:match("Torso") or p.Name:match("UpperArm") then
				p.Color = shirt
			elseif p.Name:match("Leg") then
				p.Color = Color3.fromRGB(44, 54, 78)
			end
		end
	end
	model:PivotTo(CFrame.new(s[1], s[2] + 0.6, s[3]) * CFrame.Angles(0, rng:NextNumber(0, 6), 0) * CFrame.Angles(math.rad(90), 0, 0))
	model.Parent = folder
	if not opt.lost then
		CollectionService:AddTag(model, "Patient")
	end
	local place = V3(s[1], s[2], s[3])
	local c = register({ team = "Rescue", kind = "medical", title = opt.title or "Medical call", detail = opt.detail or ouch[rng:NextInteger(1, #ouch)], pay = opt.pay or 3000 + level * 100, xp = opt.xp or 100, pos = opt.lost and place + opt.lost or place, radius = opt.radius, model = model })
	if opt.lost then
		c.hidden = place -- only shown once somebody gets close
	end
	local p = prompt(root, "Treat", "Patient", 2.6, "Rescue")
	p.PromptButtonHoldBegan:Connect(function(player)
		p.HoldDuration = Economy.level(player, "Rescue") >= 9 and 1.3 or 2.6
	end)
	p.Triggered:Connect(function(player)
		if player:GetAttribute("Team") ~= "Rescue" or c.state ~= "open" then
			return
		end
		c.state = "treated"
		p:Destroy()
		reward(c, { player }, c.pay, c.xp, "Patient treated")
		local m = Vehicles.out(player)
		if m and carries[m:GetAttribute("CarId")] and m.PrimaryPart and Util.dist2(m.PrimaryPart.Position, place) < 90 then
			local HOSPITAL, name = nearestHospital(place)
			model:Destroy()
			c.model = nil
			c.state = "transport"
			c.by = player
			c.van = m
			local d = Roads.length(Roads.route(place, HOSPITAL))
			c.pay2 = math.floor(1800 + d * 2.6)
			c.pos = HOSPITAL
			c.limit = os.clock() + 35 + d / 95
			Net.send(player, "Job", { kind = "medic", title = "Get the patient to " .. name, place = name, x = HOSPITAL.X, y = HOSPITAL.Y, z = HOSPITAL.Z, time = 35 + d / 95, pay = c.pay2 })
			dirty.Rescue = true
		else
			Net.send(player, "CallDone", "Patient treated", c.pay, c.xp)
			task.delay(3, finish, c)
		end
	end)
end

local function medicStep(c)
	if c.hidden then
		for _, p in onDuty("Rescue") do
			local at = Vehicles.position(p)
			if at and Util.dist2(at, c.hidden) < 75 then
				c.pos, c.radius, c.hidden = c.hidden, nil, nil
				CollectionService:AddTag(c.model, "Patient")
				dirty.Rescue = true
				Net.send(p, "Toast", "You can hear them. They're close!", "good")
				break
			end
		end
	end
	if c.state ~= "transport" then
		return
	end
	local player = c.by
	if not player.Parent or player:GetAttribute("Team") ~= "Rescue" or not c.van.Parent then
		if player.Parent then
			Net.send(player, "JobOver", "Another ambulance took over.")
		end
		finish(c)
		return
	end
	local root = c.van.PrimaryPart
	if root and Util.dist2(root.Position, c.pos) < 30 and Vehicles.speed(player) < 16 then
		local late = os.clock() > c.limit
		local pay = math.floor(c.pay2 * (late and 0.6 or 1) * (Economy.level(player, "Rescue") >= 13 and 1.15 or 1))
		Economy.give(player, pay, late and "Late, but safe" or "Safe and on time")
		Economy.xp(player, "Rescue", 110)
		Net.send(player, "CallDone", "Patient delivered", pay, 110)
		finish(c)
	end
end

-- -------------------------------------------------------------- tow

local function towCall(near: Vector3)
	local s = pickSpot(near)
	if not s then
		return
	end
	local id = anyCar(9)
	local model = ReplicatedStorage.Assets.Cars[id]:Clone()
	Cars.paint(model, id, { paint = Cars.palette[rng:NextInteger(1, #Cars.palette)], finish = "Satin" })
	model.DriverSeat:Destroy()
	model.PassengerSeat:Destroy()
	model.Name = "Wreck"
	local root = model.PrimaryPart :: BasePart
	root.Anchored = true
	root.RootPriority = -20
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CollisionGroup = "Npc"
			if p.Name:match("^Light") then
				p.Material = Enum.Material.SmoothPlastic
			end
		end
	end
	model:SetAttribute("CarId", id)
	model:SetAttribute("Wrecked", true)
	model:PivotTo(CFrame.new(s[1], s[2] + model:GetAttribute("RootY"), s[3]) * CFrame.Angles(0, math.rad(s[4] + rng:NextInteger(-20, 20)), 0))
	model.Parent = folder
	CollectionService:AddTag(model, "Smoking")
	local drop = CollectionService:GetTagged("TowDrop")[1] :: BasePart
	local at = V3(s[1], s[2], s[3])
	local d = Roads.length(Roads.route(at, drop.Position))
	local c = register({ team = "Tow", kind = "tow", title = "Broken down " .. Cars.get(id).name, detail = s[6], pay = math.floor(1600 + d * 3.1), xp = 80 + math.floor(d / 14), pos = at, model = model })
	local p = prompt(root, "Hook up", Cars.get(id).full, 1.6, "Tow")
	p.PromptButtonHoldBegan:Connect(function(player)
		p.HoldDuration = Economy.level(player, "Tow") >= 3 and 0.8 or 1.6
	end)
	p.Triggered:Connect(function(player)
		if player:GetAttribute("Team") ~= "Tow" or c.state ~= "open" then
			return
		end
		local truck = Vehicles.out(player)
		if not truck or truck:GetAttribute("CarId") ~= "Hauler" or not truck.PrimaryPart or Util.dist2(truck.PrimaryPart.Position, at) > 60 then
			Net.send(player, "Toast", "Bring your Hauler closer.", "warn")
			return
		end
		if truck:FindFirstChild("Towed") then
			Net.send(player, "Toast", "You already have one on the hook.", "warn")
			return
		end
		c.state = "winching" -- nothing is paid while the wreck is still being pulled in
		c.by, c.van = player, truck
		p:Destroy()
		CollectionService:RemoveTag(model, "Smoking")
		if not Vehicles.hitch(truck, model) then
			finish(c)
			return
		end
		Net.send(player, "Toast", "It's a trailer now. Take corners wide and brake early.", "good")
		c.pos = drop.Position
		c.state = "hooked"
		dirty.Tow = true
		Net.send(player, "Job", { kind = "tow", title = "Haul it to the yard", place = "Rustport Towing", x = drop.Position.X, y = drop.Position.Y, z = drop.Position.Z, pay = c.pay })
	end)
end

local function towStep(c)
	if c.state ~= "hooked" then
		return
	end
	local player = c.by
	if not player.Parent or not c.van.Parent or player:GetAttribute("Team") ~= "Tow" then
		if player.Parent then
			Net.send(player, "JobOver", "The car rolled off the hook.")
		end
		finish(c)
		return
	end
	local root = c.van.PrimaryPart
	if root and Util.dist2(root.Position, c.pos) < 32 and Vehicles.speed(player) < 14 then
		local level = Economy.level(player, "Tow")
		local pay = math.floor(c.pay * (level >= 12 and 1.3 or level >= 8 and 1.15 or 1))
		reward(c, { player }, pay, c.xp, "Towed")
		Net.send(player, "CallDone", c.title .. " towed", pay, c.xp)
		finish(c)
	end
end

-- ----------------------------------------------------------- running

local makers = {
	Police = function(near, level)
		runnerCall(near, level)
	end,
	Rescue = function(near, level)
		if rng:NextNumber() < 0.5 then
			fireCall(near, level)
		else
			medicalCall(near, level)
		end
	end,
	Tow = function(near)
		towCall(near)
	end,
}
local steps = { runner = runnerStep, medical = medicStep, tow = towStep }

-- For FieldWork: more kinds of calls. chance is how often a new call is of this kind
local extra: { [string]: { any } } = {}
function Calls.maker(team: string, chance: number, fn: (Vector3, number) -> any)
	extra[team] = extra[team] or {}
	table.insert(extra[team], { chance, fn })
end
function Calls.step(kind: string, fn: (any, number) -> ())
	steps[kind] = fn
end
Calls.register, Calls.finish, Calls.reward, Calls.prompt, Calls.onDuty, Calls.medical, Calls.used = register, finish, reward, prompt, onDuty, medicalCall, used
function Calls.list(): { any }
	return calls
end
function Calls.changed(team: string)
	dirty[team] = true
end
local function make(team: string, pos: Vector3, level: number)
	local roll = rng:NextNumber()
	for _, m in extra[team] or {} do
		if roll < m[1] then
			if m[2](pos, level) then
				return
			end
			break
		end
		roll -= m[1]
	end
	makers[team](pos, level)
end
local nextTry = {}

local function fill()
	for team in makers do
		local people = onDuty(team)
		local count = 0
		for _, c in calls do
			if c.team == team and c.state == "open" and not c.extra then
				count += 1
			end
		end
		local goal = #people > 0 and math.min(3, #people + 1) or 0
		if count < goal and os.clock() > (nextTry[team] or 0) then
			nextTry[team] = os.clock() + (count == 0 and 3 or 9)
			local p = people[rng:NextInteger(1, #people)]
			local pos = Vehicles.position(p)
			if pos then
				make(team, pos, Economy.level(p, team))
			end
		end
		if goal == 0 then
			for _, c in table.clone(calls) do
				if c.team == team then
					finish(c)
				end
			end
		end
	end
	for _, c in table.clone(calls) do
		if c.state == "open" and os.clock() - c.born > 420 then
			-- never under the hands of somebody who is on it
			local near = false
			for _, p in onDuty(c.team) do
				near = near or Util.dist2(Vehicles.position(p), c.pos) < 260
			end
			if not near then
				finish(c)
			end
		end
	end
end

local function send(team: string)
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("Team") == team then
			Net.send(p, "Calls", public(team, p))
		end
	end
end

function Calls.start()
	task.spawn(function()
		local ok, res = pcall(function()
			return Players:CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
		end)
		if ok and res then
			for _, d in res:GetDescendants() do
				if d:IsA("Script") or d:IsA("LocalScript") then
					d:Destroy()
				elseif d:IsA("BasePart") then
					d.Color = Color3.fromRGB(226, 178, 140)
				end
			end
			local hum = res:FindFirstChildOfClass("Humanoid")
			if hum then
				hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
				hum.EvaluateStateMachine = false
			end
			patient = res
		else
			warn("[Calls] no patient model", res)
		end
	end)
	Net.on("Hose", { "number" }, 8, spray)
	Net.on("AskCalls", {}, 1, function(player)
		local team = player:GetAttribute("Team")
		if makers[team] then
			Net.send(player, "Calls", public(team, player))
		end
	end)
	task.spawn(function()
		local last = os.clock()
		local tick = 0
		while true do
			task.wait(0.25)
			local now = os.clock()
			local dt = now - last
			last = now
			for _, c in table.clone(calls) do
				local fn = steps[c.kind]
				if fn then
					local ok, err = pcall(fn, c, dt)
					if not ok then
						warn("[Calls]", c.kind, err)
						finish(c)
					end
				end
			end
			tick += 1
			if tick % 4 == 0 then
				local ok, err = pcall(fill)
				if not ok then
					warn("[Calls] fill", err)
				end
				for _, c in calls do
					if c.kind == "runner" then
						dirty.Police = true -- keeps the marker moving
					end
				end
				for team in dirty do
					send(team)
				end
				dirty = {}
			end
		end
	end)
end

return Calls
