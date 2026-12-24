--[[
	Kits: what the things in the bag do on the server. Shields that stop bullets, spike strips, smoke, flares and cones.
]]
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Gear = require(Shared.Gear)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Crews = require(script.Parent.Crews)
local Heat = require(script.Parent.Heat)
local Npc = require(script.Parent.Npc)
local Smoke = require(script.Parent.Smoke)
local Vehicles = require(script.Parent.Vehicles)

local V3 = Vector3.new
local Kits = {}
Kits.canHurt = nil :: ((Player, Player) -> boolean)? -- given by Combat, which knows the rules
Kits.onFlare = nil :: ((Player, Vector3) -> ())? -- given by FieldWork

local lastUse: { [Player]: { [string]: number } } = {}
local strips = {}
local cones: { [Player]: { BasePart } } = {}
local where = {} -- [model] = position a moment ago, for the strips

local folder = workspace:FindFirstChild("Scenes") or Instance.new("Folder")
folder.Name = "Scenes"
folder.Parent = workspace

local function held(player: Player): (Tool?, any?)
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local id = tool and tool:GetAttribute("Gear")
	return tool, id and Gear.list[id] or nil
end

-- ----------------------------------------------------------- shields

-- How much of a shot gets past the shield this player is holding up
function Kits.block(victim: Player, from: Vector3, amount: number): number
	local tool, info = held(victim)
	local root = victim.Character and victim.Character.PrimaryPart
	if not tool or not info or info.kind ~= "shield" or not root then
		return amount
	end
	local to = Util.flat(from - root.Position)
	local look = Util.flat(root.CFrame.LookVector)
	if to.Magnitude < 0.1 or look.Magnitude < 0.1 or to.Unit:Dot(look.Unit) < 0.35 then
		return amount
	end
	local hp = (tool:GetAttribute("Hp") or info.hp) - amount
	tool:SetAttribute("Hp", math.max(0, math.floor(hp)))
	if hp <= 0 then
		Net.send(victim, "Toast", "Your " .. info.name:lower() .. " is broken. Back in " .. info.mend .. "s.", "warn")
		Crews.hold(victim, tool:GetAttribute("Gear"), info.mend)
	end
	return 0
end

local function bash(player: Player)
	local tool, info = held(player)
	local root = player.Character and player.Character.PrimaryPart
	if not tool or not info or info.kind ~= "shield" or not root or not Kits.canHurt then
		return
	end
	for _, p in Players:GetPlayers() do
		local other = p ~= player and p.Character and p.Character.PrimaryPart
		local hum = other and p.Character:FindFirstChildOfClass("Humanoid")
		if other and hum and not hum.SeatPart and Kits.canHurt(player, p) then
			local to = Util.flat(other.Position - root.Position)
			if to.Magnitude < 9 and to.Magnitude > 0.1 and to.Unit:Dot(Util.flat(root.CFrame.LookVector).Unit) > 0.4 then
				p:SetAttribute("Stunned", workspace:GetServerTimeNow() + 1.2)
				Net.send(p, "Shove", to.Unit * 46 + V3(0, 18, 0))
				Net.send(player, "HitMark", "stun")
			end
		end
	end
end

-- ------------------------------------------------------- putting down

-- A place on the ground in front of somebody on foot, or behind their car
local function spot(player: Player): CFrame?
	local char = player.Character
	local root = char and char.PrimaryPart
	if not root then
		return nil
	end
	local car = Vehicles.of(player)
	local cf = car and car.PrimaryPart and car.PrimaryPart.CFrame or root.CFrame
	local look = Util.flat(cf.LookVector)
	look = look.Magnitude > 0.05 and look.Unit or V3(0, 0, -1)
	local at = cf.Position + look * (car and -((car:GetAttribute("Length") or 18) / 2 + 5) or 7)
	local hit = workspace:Raycast(at + V3(0, 6, 0), V3(0, -24, 0), Vehicles.groundParams)
	if not hit then
		return nil
	end
	local up = hit.Normal.Y > 0.7 and hit.Normal or V3(0, 1, 0)
	local right = look:Cross(up).Unit
	return CFrame.fromMatrix(hit.Position, right, up)
end

local function thing(name: string, cf: CFrame): BasePart
	local p = ReplicatedStorage.Assets.Kits[name]:Clone()
	p.Anchored = true
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.CFrame = cf * CFrame.new(p:GetAttribute("Offset"))
	p.Parent = folder
	return p
end

local function marker(tag: string, pos: Vector3, life: number): BasePart
	local p = Instance.new("Part")
	p.Name = tag
	p.Anchored = true
	p.Size = V3(1, 1, 1)
	p.Transparency = 1
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.Position = pos
	p:SetAttribute("Ends", workspace:GetServerTimeNow() + life)
	CollectionService:AddTag(p, tag)
	p.Parent = folder
	Debris:AddItem(p, life + 3)
	return p
end

local use = {
	Spikes = function(player: Player, cf: CFrame)
		local part = thing("Spikes", cf)
		table.insert(strips, { part = part, cf = cf, by = player, team = player:GetAttribute("Team"), ends = os.clock() + 45 })
	end,
	Smoke = function(_: Player, cf: CFrame)
		marker("SmokeCloud", cf.Position + V3(0, 3, 0), 14)
		Smoke.add(cf.Position + V3(0, 3, 0), 14)
	end,
	Flare = function(player: Player, cf: CFrame)
		marker("FlareLit", cf.Position + V3(0, 0.6, 0), 45)
		if Kits.onFlare then
			Kits.onFlare(player, cf.Position)
		end
	end,
	Cones = function(player: Player, cf: CFrame)
		cones[player] = cones[player] or {}
		local list = cones[player]
		table.insert(list, thing("Cone", cf))
		Debris:AddItem(list[#list], 180)
		if #list > 6 then
			table.remove(list, 1):Destroy()
		end
	end,
}

local function drop(player: Player, id: string)
	local tool, info = held(player)
	if not tool or tool:GetAttribute("Gear") ~= id or not info or info.kind ~= "drop" or not Crews.has(player, id) then
		return
	end
	if Vehicles.of(player) and not info.car then
		return
	end
	lastUse[player] = lastUse[player] or {}
	local left = info.wait - (os.clock() - (lastUse[player][id] or -999))
	if left > 0 then
		return
	end
	local cf = spot(player)
	if not cf then
		return
	end
	lastUse[player][id] = os.clock()
	tool:SetAttribute("ReadyAt", workspace:GetServerTimeNow() + info.wait)
	use[id](player, cf)
end

-- ------------------------------------------------------- spike strips

-- Police strips only catch runners, street strips only catch cops
local function catches(s: any, model: Model): boolean
	local driver = Vehicles.driver(model)
	if not driver or driver == s.by then
		return false
	end
	if s.team == "Police" then
		return driver:GetAttribute("Team") ~= "Police" and Heat.get(driver) > 0 and not Heat.protected(driver)
	end
	return driver:GetAttribute("Team") == "Police"
end

local function crossed(s: any, before: Vector3, now: Vector3): boolean
	local a, b = s.cf:PointToObjectSpace(before), s.cf:PointToObjectSpace(now)
	if math.abs(b.Y) > 9 or (a.Z > 0) == (b.Z > 0) and math.abs(b.Z) > 4 then
		return false
	end
	local t = (a.Z == b.Z) and 0 or math.clamp(a.Z / (a.Z - b.Z), 0, 1)
	return math.abs(a.X + (b.X - a.X) * t) < 14
end

local function stripStep()
	local now = os.clock()
	for i = #strips, 1, -1 do
		local s = strips[i]
		if now > s.ends then
			s.part:Destroy()
			table.remove(strips, i)
		end
	end
	if #strips == 0 then
		where = {}
		return
	end
	local fresh = {}
	for _, model in Vehicles.folder:GetChildren() do
		local root = model:IsA("Model") and model.PrimaryPart
		if root and model:GetAttribute("Driver") then
			fresh[model] = root.Position
			for _, s in strips do
				if where[model] and crossed(s, where[model], root.Position) and catches(s, model) and Vehicles.flat(model, 14) then
					Net.near(root.Position, 200, "Pop", root.Position)
					if s.by.Parent then
						Net.send(s.by, "Toast", "Got their tires!", "good")
					end
				end
			end
		end
	end
	for _, u in Npc.units do
		local fits = u.kind == "cop" or u.kind == "runner"
		if fits and not u.dead and u.root.Parent then
			fresh[u.model] = u.root.Position
			for _, s in strips do
				if (s.team == "Police") == (u.kind == "runner") and where[u.model] and crossed(s, where[u.model], u.root.Position) and not u.popped then
					u.popped = true
					Npc.hurt(u.model, 70)
					if u.kind == "runner" then
						u.hitBy = u.hitBy or {}
						u.hitBy[s.by] = true
					end
					Net.near(u.root.Position, 200, "Pop", u.root.Position)
					if s.by.Parent then
						Net.send(s.by, "Toast", "Got their tires!", "good")
					end
				end
			end
		end
	end
	where = fresh
end

function Kits.start()
	Net.on("Use", { "string" }, 2, drop)
	Net.on("Bash", {}, 0.8, bash)
	-- a shield slows you down, and mends itself on your back
	local function watch(player: Player, char: Model)
		local hum = char:WaitForChild("Humanoid", 10) :: Humanoid
		if not hum then
			return
		end
		local function pace()
			local _, info = held(player)
			hum.WalkSpeed = info and info.walk or 18
		end
		char.ChildAdded:Connect(function(c)
			if c:IsA("Tool") then
				pace()
			end
		end)
		char.ChildRemoved:Connect(function(c)
			if c:IsA("Tool") then
				task.defer(pace)
			end
		end)
	end
	local function join(player: Player)
		player.CharacterAdded:Connect(function(char)
			watch(player, char)
		end)
		if player.Character then
			task.spawn(watch, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do
		join(p)
	end
	Players.PlayerRemoving:Connect(function(player)
		for _, c in cones[player] or {} do
			c:Destroy()
		end
		lastUse[player], cones[player] = nil, nil
	end)
	task.spawn(function()
		local tick = 0
		while true do
			task.wait(0.1)
			tick += 1
			local ok, err = pcall(stripStep)
			if not ok then
				warn("[Kits]", err)
			end
			if tick % 10 == 0 then
				for _, p in Players:GetPlayers() do
					local pack = p:FindFirstChildOfClass("Backpack")
					for _, t in pack and pack:GetChildren() or {} do
						local info = Gear.list[t:GetAttribute("Gear") or ""]
						local hp = t:GetAttribute("Hp")
						if info and info.kind == "shield" and hp and hp < info.hp then
							t:SetAttribute("Hp", math.min(info.hp, hp + math.ceil(info.hp * 0.06)))
						end
					end
				end
			end
		end
	end)
end

return Kits
