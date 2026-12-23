--[[
	Vehicles: spawns cars, puts people in and out of them, and keeps an eye on how they are driven.
	The driver's own device runs the physics of the car, so everything that pays out is checked here.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Roads = require(Shared.Roads)
local Util = require(Shared.Util)
local Data = require(script.Parent.Data)
local Economy = require(script.Parent.Economy)

local V3 = Vector3.new
local MPH = Config.MPH
local Vehicles = {}

local folder = workspace:FindFirstChild("Vehicles") or Instance.new("Folder")
folder.Name = "Vehicles"
folder.Parent = workspace
Vehicles.folder = folder

local mine: { [Player]: Model } = {} -- the car a player has out right now
local driving: { [Player]: Model } = {}
local watch = {} -- [model] = last known good place, speed and so on
local roadTime = {} -- [player] = { [road cell] = time it last paid }
local driveHooks, exitHooks = {}, {}

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.IgnoreWater = true
groundParams.FilterDescendantsInstances = { workspace:WaitForChild("Map"), workspace.Terrain }
Vehicles.groundParams = groundParams

function Vehicles.ground(pos: Vector3): RaycastResult?
	return workspace:Raycast(pos + V3(0, 7, 0), V3(0, -70, 0), groundParams)
end

function Vehicles.of(player: Player): Model?
	return driving[player]
end
function Vehicles.out(player: Player): Model?
	return mine[player]
end
function Vehicles.driver(model: Model): Player?
	local id = model:GetAttribute("Driver")
	return id and Players:GetPlayerByUserId(id) or nil
end
-- mph
function Vehicles.speed(player: Player): number
	local m = driving[player]
	local w = m and watch[m]
	return w and w.speed / MPH or 0
end
function Vehicles.position(player: Player): Vector3?
	local m = driving[player]
	if m and m.PrimaryPart then
		return m.PrimaryPart.Position
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root and root.Position or nil
end
function Vehicles.onDrive(fn)
	table.insert(driveHooks, fn)
end
function Vehicles.onExit(fn)
	table.insert(exitHooks, fn)
end

-- ----------------------------------------------------------- building

local barColors = {
	police = { Color3.fromRGB(255, 36, 36), Color3.fromRGB(40, 90, 255) },
	rescue = { Color3.fromRGB(255, 36, 36), Color3.fromRGB(255, 240, 230) },
	amber = { Color3.fromRGB(255, 170, 30), Color3.fromRGB(255, 170, 30) },
}

function Vehicles.lightBar(model: Model, kind: string)
	local at = model:GetAttribute("LightBar")
	local kit = ReplicatedStorage.Assets.Kits:FindFirstChild("LightBar")
	if not at or not kit then
		return
	end
	local root = model.PrimaryPart :: BasePart
	local bar = kit:Clone()
	bar.Name = "LightBar"
	for _, p in bar:GetChildren() do
		if p:IsA("BasePart") then
			local i = p.Name == "LensA" and 1 or p.Name == "LensB" and 2
			if i then
				p.Color = barColors[kind][i]
				p.Glow.Color = barColors[kind][i]
			end
			p.CFrame = root.CFrame * CFrame.new(at) * p.CFrame
			p.Anchored = false
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = root, p
			w.Parent = p
		end
	end
	bar.Parent = model
	model:SetAttribute("Bar", kind)
end

local function prompt(parent, name, action, object, hold, offset)
	local p = Instance.new("ProximityPrompt")
	p.Name = name
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = hold
	p.MaxActivationDistance = 11
	p.RequiresLineOfSight = false
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.UIOffset = offset or Vector2.zero
	p.Exclusivity = Enum.ProximityPromptExclusivity.OnePerButton
	p.Parent = parent
	return p
end

-- Engine, grip and brake stages change the numbers the driver's device works with
function Vehicles.stats(id: string, tune: any?)
	local c = Cars.get(id)
	local t = tune or {}
	local e, g, b = t.engine or 0, t.grip or 0, t.brakes or 0
	local gain = Config.TuneGain
	return {
		Top = c.top * (1 + e * gain.engine),
		Zero = c.zero * (1 - e * gain.engine * 1.3),
		Grip = c.grip * (1 + g * gain.grip),
		Brake = 1 + b * gain.brakes,
		Slide = c.slide,
		Dirt = c.dirt or 0,
		Drive = c.drive,
		Engine = c.engine,
	}
end

-- o = { id, cf (on the ground), kind, owner, look, tune, livery, bar, boost }
function Vehicles.spawn(o: any): Model
	local info = Cars.get(o.id)
	local model = ReplicatedStorage.Assets.Cars[o.id]:Clone()
	local root = model.PrimaryPart :: BasePart
	model:SetAttribute("CarId", o.id)
	model:SetAttribute("Kind", o.kind)
	model:SetAttribute("Title", o.title or info.full)
	model:SetAttribute("OwnerId", o.owner and o.owner.UserId or 0)
	model:SetAttribute("Hp", 100)
	model:SetAttribute("Armor", info.armor or 0)
	for k, v in Vehicles.stats(o.id, o.tune) do
		model:SetAttribute(k, v)
	end
	if o.boost then
		model:SetAttribute("Top", model:GetAttribute("Top") * o.boost)
		model:SetAttribute("Zero", model:GetAttribute("Zero") / o.boost)
	end
	Cars.paint(model, o.id, o.look)
	if o.livery and model.Visual:FindFirstChild("Livery") then
		model.Visual.Livery.Transparency = 0
	end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CollisionGroup = "Cars"
		end
	end
	root.CanQuery = true
	root.Anchored = true
	model:PivotTo(o.cf * CFrame.new(0, model:GetAttribute("RootY") + 0.02, 0))
	if o.bar then
		Vehicles.lightBar(model, o.bar)
	end

	local title = model:GetAttribute("Title")
	if o.kind == "hot" then
		prompt(root, "BoostPrompt", "Boost", title, 0.4).MaxActivationDistance = 25 -- works from your own car next to it
	else
		prompt(model.DriverSeat, "DrivePrompt", "Drive", title, 0.1)
	end
	if o.kind ~= "hot" then
		prompt(model.PassengerSeat, "RidePrompt", "Ride", title, 0.1)
	end
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(model, "Car")
	watch[model] = { cf = root.CFrame, t = os.clock(), speed = 0, vel = Vector3.zero, wreckAt = 0 }
	model.Destroying:Connect(function()
		watch[model] = nil
	end)
	Vehicles.wire(model)
	model.Parent = folder
	return model
end

-- --------------------------------------------------------- in and out

function Vehicles.canDrive(player: Player, model: Model): boolean
	local kind = model:GetAttribute("Kind")
	if kind == "own" or kind == "job" then
		return model:GetAttribute("OwnerId") == player.UserId
	elseif kind == "team" then
		return model:GetAttribute("OwnerId") == player.UserId or model:GetAttribute("Team") == player:GetAttribute("Team")
	elseif kind == "hot" then
		return model:GetAttribute("BoostedBy") == player.UserId
	end
	return false
end

function Vehicles.sit(player: Player, model: Model, seatName: string): boolean
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local seat = model:FindFirstChild(seatName) :: any
	if not hum or hum.Health <= 0 or not seat or seat.Occupant then
		return false
	end
	if hum.SeatPart then
		hum.Sit = false
		task.wait(0.1)
	end
	seat:Sit(hum)
	return true
end

-- Stands a car on the ground, facing the way it was facing
function Vehicles.park(model: Model)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local cf = root.CFrame
	local hit = Vehicles.ground(cf.Position)
	local look = Util.flat(cf.LookVector)
	look = look.Magnitude > 0.05 and look.Unit or V3(0, 0, -1)
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	root.Anchored = true
	if hit then
		local up = hit.Normal.Y > 0.6 and hit.Normal or V3(0, 1, 0)
		local right = look:Cross(up).Unit
		model:PivotTo(CFrame.fromMatrix(hit.Position + up * (model:GetAttribute("RootY") + 0.02), right, up))
	end
	local w = watch[model]
	if w then
		w.cf, w.speed, w.vel, w.t = root.CFrame, 0, Vector3.zero, os.clock()
	end
end

-- Puts a car somewhere else, driver and all
function Vehicles.place(model: Model, cf: CFrame)
	local root = model.PrimaryPart :: BasePart
	local to = cf * CFrame.new(0, model:GetAttribute("RootY") + 0.3, 0)
	local w = watch[model]
	if w then
		w.cf, w.t, w.vel, w.speed, w.grace = to, os.clock(), Vector3.zero, 0, os.clock() + 1.5
	end
	model:PivotTo(to)
	if not root.Anchored then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
	local driver = Vehicles.driver(model)
	if driver then
		Net.send(driver, "Placed", to)
	end
end

local function stepOut(char: Model, model: Model)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local side = model:GetAttribute("HalfWidth") + 2.4
	local flat = CFrame.lookAt(root.Position, root.Position + Util.flat(root.CFrame.LookVector) + V3(0, 0, 0.001))
	for _, x in { -side, side } do
		local to = (flat * CFrame.new(x, 0, 0)).Position
		if not workspace:Raycast(root.Position + V3(0, 1, 0), to - root.Position, groundParams) then
			char:PivotTo(CFrame.new(to + V3(0, 2.4, 0)) * flat.Rotation)
			return
		end
	end
	char:PivotTo(CFrame.new(root.Position + V3(0, model:GetAttribute("Height") + 3, 0)))
end

function Vehicles.wire(model: Model)
	for _, name in { "DriverSeat", "PassengerSeat" } do
		local seat = model:FindFirstChild(name) :: any
		local isDriver = name == "DriverSeat"
		local last: Player? = nil
		seat:GetPropertyChangedSignal("Occupant"):Connect(function()
			local hum = seat.Occupant
			local player = hum and Players:GetPlayerFromCharacter(hum.Parent)
			local root = model.PrimaryPart
			if hum then
				if not player or (isDriver and not Vehicles.canDrive(player, model)) then
					task.defer(function()
						hum.Sit = false
					end)
					return
				end
				last = player
				if isDriver then
					driving[player] = model
					model:SetAttribute("Driver", player.UserId)
					local w = watch[model]
					w.cf, w.t, w.grace = root.CFrame, os.clock(), os.clock() + 1.5
					root.Anchored = false
					pcall(function()
						root:SetNetworkOwner(player)
					end)
					for _, fn in driveHooks do
						task.spawn(fn, player, model)
					end
				end
			elseif last then
				local who = last
				last = nil
				if isDriver then
					if driving[who] == model then
						driving[who] = nil
					end
					model:SetAttribute("Driver", nil)
					if model.Parent then
						Vehicles.park(model)
					end
					for _, fn in exitHooks do
						task.spawn(fn, who, model)
					end
				end
				local char = who.Character
				local h = char and char:FindFirstChildOfClass("Humanoid")
				if char and h and h.Health > 0 and model.Parent and not who:GetAttribute("Moving") then
					task.defer(stepOut, char, model)
				end
			end
		end)
	end
	local drive = model.DriverSeat:FindFirstChild("DrivePrompt")
	if drive then
		drive.Triggered:Connect(function(player)
			if Vehicles.canDrive(player, model) then
				Vehicles.sit(player, model, "DriverSeat")
			end
		end)
	end
	local ride = model.PassengerSeat:FindFirstChild("RidePrompt")
	if ride then
		ride.Triggered:Connect(function(player)
			Vehicles.sit(player, model, "PassengerSeat")
		end)
	end
end

function Vehicles.eject(player: Player)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.SeatPart then
		hum.Sit = false
		local weld = hum.SeatPart and hum.SeatPart:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
	end
end

function Vehicles.remove(model: Model?)
	if not model then
		return
	end
	for p, m in mine do
		if m == model then
			mine[p] = nil
		end
	end
	for p, m in driving do
		if m == model then
			Vehicles.eject(p)
			driving[p] = nil
		end
	end
	watch[model] = nil
	model:Destroy()
end

-- ----------------------------------------------------- calling a car

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include

-- A free stretch of kerb near a point, facing along the road
function Vehicles.roadside(pos: Vector3, length: number?): CFrame?
	local e, k, d = Roads.nearest(pos, 420)
	if not e then
		return nil
	end
	local edge = Roads.edges[e]
	local pts, kind = edge.pts, edge.data.kind
	overlap.FilterDescendantsInstances = { folder, workspace:FindFirstChild("Npc") or folder }
	local half = require(Shared.MapData).RoadTypes[kind].width / 2
	for try = 0, 9 do
		local i = math.clamp(k + (try % 2 == 0 and 1 or -1) * math.ceil(try / 2) * 2, 2, math.max(2, #pts - 1))
		local dir = (pts[math.min(i + 1, #pts)] - pts[math.max(i - 1, 1)]).Unit
		local right = dir:Cross(V3(0, 1, 0)).Unit
		if (pos - pts[i]):Dot(right) < 0 then
			dir, right = -dir, -right
		end
		local at = pts[i] + right * (half - 6)
		local cf = CFrame.lookAt(at, at + dir)
		if #workspace:GetPartBoundsInBox(cf * CFrame.new(0, 3, 0), V3(9, 5, (length or 20) + 3), overlap) == 0 then
			return cf
		end
	end
	local p = pts[k]
	return CFrame.new(p)
end

local lastCall = {}

-- Brings one of a player's cars to them. where is nil for the nearest kerb.
function Vehicles.summon(player: Player, uid: string, where: CFrame?): (Model?, string?)
	local data = Data.get(player)
	local car = data and data.cars[uid]
	if not car then
		return nil, "You do not own that car."
	end
	if driving[player] and driving[player]:GetAttribute("Kind") == "hot" then
		return nil, "Deliver the hot car first."
	end
	local pos = Vehicles.position(player)
	if not pos then
		return nil, "Not right now."
	end
	local wait = Config.SummonWait - (os.clock() - (lastCall[player] or -99))
	if not where and wait > 0 then
		return nil, "Your car is on its way. " .. math.ceil(wait) .. "s"
	end
	local cf = where or Vehicles.roadside(pos)
	if not cf then
		return nil, "Get closer to a road first."
	end
	lastCall[player] = os.clock()
	if mine[player] then
		Vehicles.remove(mine[player])
	end
	local model = Vehicles.spawn({ id = car.id, cf = cf, kind = "own", owner = player, look = car, tune = car })
	model:SetAttribute("Uid", uid)
	mine[player] = model
	if data.current ~= uid then
		data.current = uid
		Data.touch(player, "current")
	end
	return model
end

function Vehicles.setOut(player: Player, model: Model?)
	if mine[player] and mine[player] ~= model then
		Vehicles.remove(mine[player])
	end
	mine[player] = model :: any
end

-- ----------------------------------------------------------- damage

function Vehicles.hurt(model: Model, amount: number)
	local hp = model:GetAttribute("Hp") or 100
	if hp <= 0 then
		return
	end
	hp = math.max(0, hp - amount * (1 - (model:GetAttribute("Armor") or 0)))
	model:SetAttribute("Hp", math.floor(hp * 10) / 10)
	if hp <= 0 then
		model:SetAttribute("Wrecked", true)
		local w = watch[model]
		if w then
			w.wreckAt = os.clock()
		end
		local d = Vehicles.driver(model)
		if d then
			Net.send(d, "Toast", "Engine's done. Limp to a respray shop, or wait for it to cool down.", "warn")
		end
	end
end

function Vehicles.fix(model: Model, to: number?)
	model:SetAttribute("Hp", to or 100)
	model:SetAttribute("Wrecked", nil)
end

-- ---------------------------------------------------------- watching

local function watchCars()
	local now = os.clock()
	for player, model in driving do
		local root = model.PrimaryPart
		local w = watch[model]
		if root and w then
			local dt = math.max(now - w.t, 0.05)
			local pos = root.Position
			local moved = Util.dist2(pos, w.cf.Position)
			local vel = root.AssemblyLinearVelocity
			local top = (model:GetAttribute("Top") or 100) * MPH
			if pos.Y < -13 then
				-- drove into the sea: back to the nearest road
				local cf = Vehicles.roadside(pos)
				if cf then
					Vehicles.place(model, cf)
					Vehicles.hurt(model, 15)
					Net.send(player, "Toast", "Fished you out of the water.", "warn")
				end
			elseif moved > top * 1.6 * dt + 40 and now > (w.grace or 0) then
				-- further than any car could have gone
				model:PivotTo(w.cf)
				w.t = now
			else
				local speed = math.min(Util.flat(vel).Magnitude, moved / dt * 1.3 + 4)
				local drop = w.vel.Magnitude - vel.Magnitude
				if drop > 46 and dt < 0.4 and now > (w.grace or 0) then
					Vehicles.hurt(model, math.min((drop - 40) * 0.28, 45))
				end
				-- road money: a stretch of road pays once every 90 seconds
				local cell = math.floor(pos.X / 48) * 10000 + math.floor(pos.Z / 48)
				local seen = roadTime[player]
				if not seen then
					seen = {}
					roadTime[player] = seen
				end
				local fresh = cell == w.cell or now - (seen[cell] or -999) > 90
				if cell ~= w.cell then
					if w.cell then
						seen[w.cell] = now
					end
					w.cell = cell
					w.paying = fresh
				end
				if w.paying and speed > 14 * MPH and not model:GetAttribute("Wrecked") then
					local rate = Config.Classes[Cars.get(model:GetAttribute("CarId")).class].drive / 60
					w.pay = (w.pay or 0) + rate * dt * math.clamp(speed / (top * 0.72), 0.15, 1)
					if w.pay >= 40 then
						Economy.give(player, w.pay, "Driving", true)
						w.pay = 0
					end
				end
				w.cf, w.t, w.speed, w.vel = root.CFrame, now, speed, vel
			end
		end
	end
	for model, w in watch do
		if model:GetAttribute("Wrecked") and now - w.wreckAt > 30 then
			Vehicles.fix(model, 35)
		end
	end
end

function Vehicles.start()
	Net.on("Exit", {}, 3, function(player)
		local model = driving[player]
		if model and Vehicles.speed(player) > Config.ExitSpeed then
			Net.send(player, "Toast", "Slow down before you jump out.", "warn")
			return
		end
		Vehicles.eject(player)
	end)
	Net.on("Lights", { "boolean" }, 4, function(player, on)
		local m = driving[player]
		if m then
			m:SetAttribute("Lights", on or nil)
		end
	end)
	Net.on("Siren", { "boolean" }, 4, function(player, on)
		local m = driving[player]
		if m and m:GetAttribute("Bar") then
			m:SetAttribute("Siren", on or nil)
		end
	end)
	Net.on("Horn", { "boolean" }, 6, function(player, on)
		local m = driving[player]
		if m then
			m:SetAttribute("Horn", on or nil)
		end
	end)
	Net.on("Nitro", { "boolean" }, 6, function(player, on)
		local m = driving[player]
		if m then
			m:SetAttribute("Nitro", on or nil)
		end
	end)
	Net.on("Unstick", {}, 0.2, function(player)
		local m = driving[player]
		if m and Vehicles.speed(player) < 12 then
			local cf = Vehicles.roadside(m.PrimaryPart.Position)
			if cf then
				Vehicles.place(m, cf)
			end
		end
	end)
	Net.on("Summon", { "string" }, 1, function(player, uid)
		if (player:GetAttribute("Heat") or 0) > 0 then
			return false, "Lose the cops first."
		end
		if player:GetAttribute("Team") ~= "Street" then
			return false, "Clock off first to use your own cars."
		end
		local model, err = Vehicles.summon(player, uid)
		return model ~= nil, err
	end)
	Players.PlayerRemoving:Connect(function(player)
		if mine[player] then
			Vehicles.remove(mine[player])
		end
		mine[player], driving[player], roadTime[player], lastCall[player] = nil, nil, nil, nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			local ok, err = pcall(watchCars)
			if not ok then
				warn("[Vehicles]", err)
			end
		end
	end)
end

return Vehicles
