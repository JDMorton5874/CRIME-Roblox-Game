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
local Impact = require(Shared.Impact)
local Net = require(Shared.Net)
local Roads = require(Shared.Roads)
local Util = require(Shared.Util)
local Data = require(script.Parent.Data)
local Economy = require(script.Parent.Economy)
local Late = require(script.Parent.Late)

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
local driveHooks, exitHooks, spawnHooks, roadHooks = {}, {}, {}, {}

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.IgnoreWater = true
groundParams.FilterDescendantsInstances = { workspace:WaitForChild("Map"), workspace.Terrain }
Vehicles.groundParams = groundParams

function Vehicles.ground(pos: Vector3): RaycastResult?
	return workspace:Raycast(pos + V3(0, 7, 0), V3(0, -70, 0), groundParams)
end

-- True below the floor of the county, where nobody should ever be: under a pavement or a car park, or far down.
-- The beach is left out, because people do walk under the pier
function Vehicles.under(pos: Vector3): boolean
	if pos.Y < -40 then
		return true
	end
	if pos.Y > -0.8 or pos.X < -1225 then
		return false
	end
	local up = workspace:Raycast(pos, V3(0, 12, 0), groundParams)
	return up ~= nil and up.Instance ~= workspace.Terrain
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
-- everybody who sits in this car, the driver first
function Vehicles.inside(model: Model): { Player }
	local list = {}
	for _, name in { "DriverSeat", "PassengerSeat" } do
		local seat = model:FindFirstChild(name) :: any
		local hum = seat and seat.Occupant
		local who = hum and Players:GetPlayerFromCharacter(hum.Parent)
		if who then
			table.insert(list, who)
		end
	end
	return list
end
-- The server sees a car a moment later than the person who drives it, and so does everybody else. This is how many studs
-- that can be at its speed, on a bad connection
function Vehicles.behind(model: Model): number
	local root, w = model.PrimaryPart, watch[model]
	local v = root and root.AssemblyLinearVelocity.Magnitude or 0
	return math.min(math.max(v, w and w.vel.Magnitude or 0), 400) * 0.6
end
-- mph
function Vehicles.speed(player: Player): number
	local m = driving[player]
	local w = m and watch[m]
	return w and w.speed / MPH or 0
end
-- the car they sit in, at the wheel or next to it
function Vehicles.with(player: Player): Model?
	if driving[player] then
		return driving[player]
	end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local model = hum and hum.SeatPart and hum.SeatPart.Parent
	return model and model.Parent == folder and model or nil
end
-- where they will be when something the server decides now gets to the cars around them
function Vehicles.soon(player: Player): Vector3?
	local m = Vehicles.with(player)
	if m and m.PrimaryPart then
		return (Late.pose(m.PrimaryPart, Late.of(Vehicles.driver(m))))
	end
	return Vehicles.position(player)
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
-- fn(player, model) when one of a player's own cars is brought out
function Vehicles.onSpawn(fn)
	table.insert(spawnHooks, fn)
end
-- fn(player) for every bit of fresh road somebody drives
function Vehicles.onRoad(fn)
	table.insert(roadHooks, fn)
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
		Knobs = t.knobs == 1,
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
	-- The player goes to the car. Without this the seat can pull the car to the player, through walls and all
	local char = player.Character :: Model
	local root = model.PrimaryPart :: BasePart
	local before = root.CFrame
	local far = char.PrimaryPart and (char.PrimaryPart.Position - seat.Position).Magnitude or 0
	if far > 9 then
		if far > 200 then
			pcall(function()
				player:RequestStreamAroundAsync(seat.Position, 3)
			end)
		end
		player:SetAttribute("Moving", true)
		char:PivotTo(seat.CFrame * CFrame.new(0, 2, 0))
		task.wait(0.15)
		task.delay(0.6, function()
			player:SetAttribute("Moving", nil)
		end)
		if not model.Parent or seat.Occupant or hum.Health <= 0 then
			return false
		end
	end
	seat:Sit(hum)
	if far > 9 then
		task.delay(0.25, function()
			if model.Parent and (root.Position - before.Position).Magnitude > 14 and Vehicles.driver(model) == player and Vehicles.speed(player) < 40 then
				Vehicles.place(model, before * CFrame.new(0, -model:GetAttribute("RootY"), 0))
			end
		end)
	end
	return true
end

-- What hangs on this car's hook, if anything
local function onHook(model: Model): BasePart?
	local t = model:FindFirstChild("Towed")
	return t and t:IsA("Model") and t:FindFirstChild("Coupling") and t.PrimaryPart or nil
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
	local load = onHook(model)
	if load then
		load.AssemblyLinearVelocity = Vector3.zero
		load.AssemblyAngularVelocity = Vector3.zero
		load.Anchored = true
	end
	local w = watch[model]
	if w then
		w.cf, w.speed, w.vel, w.t = root.CFrame, 0, Vector3.zero, os.clock()
	end
end

-- for a moment sudden changes of speed do not count as a crash (the slow motion of a stunt jump)
function Vehicles.spare(model: Model, seconds: number)
	local w = watch[model]
	if w then
		w.grace = os.clock() + seconds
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
	local load = onHook(model)
	if load and not load.Anchored then
		load.AssemblyLinearVelocity = Vector3.zero
		load.AssemblyAngularVelocity = Vector3.zero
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
					local load = onHook(model)
					if load then
						load.Anchored = false
					end
					pcall(function()
						root:SetNetworkOwner(player)
						if load then
							load:SetNetworkOwner(player)
						end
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
					model:SetAttribute("Horn", nil)
					model:SetAttribute("Nitro", nil)
					if model.Parent and not model:GetAttribute("Burnt") then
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
			-- a cop in the passenger seat would be a bust that nobody can drive away from
			local driver = Vehicles.driver(model)
			local a, b = driver and driver:GetAttribute("Team"), player:GetAttribute("Team")
			if driver and a ~= b and (a == "Police" or b == "Police") then
				Net.send(player, "Toast", "Not with them.", "warn")
				return
			end
			Vehicles.sit(player, model, "PassengerSeat")
		end)
	end
end

-- Hangs a car on the hook of a truck by its nose. It is a trailer from then on: a ball joint at the hook, its own back
-- wheels on the road, nothing else holding it. The truck's driver simulates it (see Drive).
function Vehicles.hitch(truck: Model, load: Model): boolean
	local truckRoot, root = truck.PrimaryPart, load.PrimaryPart
	if not truckRoot or not root then
		return false
	end
	local rear = root:FindFirstChild("HubRL") :: Attachment
	local len, high = load:GetAttribute("Length"), load:GetAttribute("RootY")
	local hookAt = V3(0, 1.45 - truck:GetAttribute("RootY"), truck:GetAttribute("Length") / 2 + 1.1)
	local reach = rear.Position.Z + len / 2 + 1.3 -- hook to back axle
	-- nose up, turning around the point where the back wheels touch the road
	local tilt = math.asin(1.25 / load:GetAttribute("WheelBase"))
	local ground = V3(0, -truck:GetAttribute("RootY"), hookAt.Z + reach)
	local seat = CFrame.new(ground) * CFrame.Angles(tilt, 0, 0) * CFrame.new(0, high, -rear.Position.Z)

	for _, p in load:GetDescendants() do
		if p:IsA("BasePart") then
			p.CollisionGroup = "Cars"
			p.CanCollide = p.Name == "BodyBox" or p.Name == "RoofBox"
			p.Massless = p ~= root
		end
	end
	root.RootPriority = 0
	for _, a in { "BodyBox", "RoofBox" } do
		for _, b in { "BodyBox", "RoofBox" } do
			local n = Instance.new("NoCollisionConstraint")
			n.Part0, n.Part1 = truck:FindFirstChild(a) :: BasePart, load:FindFirstChild(b) :: BasePart
			n.Parent = load
		end
	end

	-- the lift: a bar from the hook to a cradle under the front wheels
	local function steel(size: Vector3, at: CFrame)
		local p = Instance.new("Part")
		p.Size, p.Color, p.Material = size, Color3.fromRGB(38, 40, 44), Enum.Material.Metal
		p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, true
		p.CollisionGroup = "Cars"
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.CFrame = root.CFrame * at
		local w = Instance.new("Weld")
		w.Part0, w.Part1, w.C0 = root, p, at
		w.Parent = p
		p.Parent = load
	end
	local front = root:FindFirstChild("HubFL") :: Attachment
	local tip = seat:PointToObjectSpace(hookAt)
	local r = load:GetAttribute("WheelR") or 1.5
	local under = V3(0, front.Position.Y - r * 0.8, front.Position.Z)
	steel(V3(0.7, 0.45, (tip - under).Magnitude), CFrame.lookAt((tip + under) / 2, tip))
	for _, z in { -r * 0.75, r * 0.75 } do
		steel(V3(math.abs(front.Position.X) * 2 + 1.1, 0.35, 0.45), CFrame.new(under + V3(0, 0, z)))
	end
	load.Name = "Towed"
	load.Parent = truck

	-- winched in, not teleported
	local from = root.CFrame
	local t0 = os.clock()
	while os.clock() - t0 < 1.3 do
		local a = math.clamp((os.clock() - t0) / 1.3, 0, 1)
		load:PivotTo(from:Lerp(truckRoot.CFrame * seat, a * a * (3 - 2 * a)))
		task.wait()
		if not truck.Parent or not load.Parent then
			return false
		end
	end
	load:PivotTo(truckRoot.CFrame * seat)

	local back, top = V3(0, 0, 1), V3(0, 1, 0)
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Name, a1.Name = "Hook", "Nose"
	a0.CFrame = CFrame.fromMatrix(hookAt, back, top)
	a1.CFrame = seat:ToObjectSpace(a0.CFrame)
	a0.Parent, a1.Parent = truckRoot, root
	local ball = Instance.new("BallSocketConstraint")
	ball.Name = "Coupling"
	ball.Attachment0, ball.Attachment1 = a0, a1
	ball.LimitsEnabled, ball.UpperAngle, ball.Restitution = true, 62, 0
	ball.TwistLimitsEnabled, ball.TwistLowerAngle, ball.TwistUpperAngle = true, -9, 9
	ball.Parent = load
	load.Destroying:Connect(function()
		a0:Destroy()
	end)
	CollectionService:AddTag(load, "Trailer")
	local driver = Vehicles.driver(truck)
	root.Anchored = truckRoot.Anchored
	if driver and not root.Anchored then
		pcall(function()
			root:SetNetworkOwner(driver)
		end)
	end
	return true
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

-- Is a car standing within `gap` studs of this place?
function Vehicles.near(pos: Vector3, gap: number): boolean
	for _, c in workspace.Vehicles:GetChildren() do
		local p = c:GetPivot().Position
		if (p - pos).Magnitude < gap then
			return true
		end
	end
	return false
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
	for _, p in Vehicles.inside(model) do
		Vehicles.eject(p)
	end
	for p, m in driving do
		if m == model then
			driving[p] = nil
		end
	end
	watch[model] = nil
	model:Destroy()
end

-- ----------------------------------------------------- calling a car

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include

-- Places given away a moment ago. The car for it is still on its way, and nobody else may get the same one meanwhile
local promised: { { at: Vector3, ends: number } } = {}
function Vehicles.promise(at: Vector3, seconds: number)
	table.insert(promised, { at = at, ends = os.clock() + seconds })
end
function Vehicles.taken(at: Vector3, gap: number): boolean
	local now = os.clock()
	for i = #promised, 1, -1 do
		if now > promised[i].ends then
			table.remove(promised, i)
		elseif (promised[i].at - at).Magnitude < gap then
			return true
		end
	end
	return false
end

-- A free stretch of kerb near a point, facing along the road
function Vehicles.roadside(pos: Vector3, length: number?): CFrame?
	local e, k = Roads.nearest(pos, 420)
	if not e then
		return nil
	end
	local edge = Roads.edges[e]
	local pts, kind = edge.pts, edge.data.kind
	overlap.FilterDescendantsInstances = { folder, workspace:FindFirstChild("Npc") or folder }
	local half = require(Shared.MapData).RoadTypes[kind].width / 2
	local gap = (length or 20) + 3
	for try = 0, 9 do
		local i = math.clamp(k + (try % 2 == 0 and 1 or -1) * math.ceil(try / 2) * 2, 2, math.max(2, #pts - 1))
		local dir = (pts[math.min(i + 1, #pts)] - pts[math.max(i - 1, 1)]).Unit
		local right = dir:Cross(V3(0, 1, 0)).Unit
		if (pos - pts[i]):Dot(right) < 0 then
			dir, right = -dir, -right
		end
		local at = pts[i] + right * (half - 6)
		local cf = CFrame.lookAt(at, at + dir)
		if not Vehicles.taken(at, gap) and #workspace:GetPartBoundsInBox(cf * CFrame.new(0, 3, 0), V3(9, 5, gap), overlap) == 0 then
			Vehicles.promise(at, 5)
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
	local wait = (player:GetAttribute("PassValet") and 1 or Config.SummonWait) - (os.clock() - (lastCall[player] or -99))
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
	for _, fn in spawnHooks do
		task.spawn(fn, player, model)
	end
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

Vehicles.onWreck = nil :: ((Model, number) -> ())? -- given by Burn: what happens when nothing is left of a car
Vehicles.hardHit = nil :: ((Player, Model, number, number, number, Vector3) -> ())? -- given by Oof

function Vehicles.hurt(model: Model, amount: number)
	local hp = model:GetAttribute("Hp") or 100
	if hp <= 0 then
		return
	end
	-- what it took in the last three seconds
	local w = watch[model]
	if w then
		w.harm = (os.clock() - (w.harmAt or -9) < 3 and w.harm or 0) + amount
		w.harmAt = os.clock()
	end
	hp = math.max(0, hp - amount * (1 - (model:GetAttribute("Armor") or 0)))
	model:SetAttribute("Hp", math.floor(hp * 10) / 10)
	if hp <= 0 then
		model:SetAttribute("Wrecked", true)
		if w then
			w.wreckAt = os.clock()
		end
		if Vehicles.onWreck then
			Vehicles.onWreck(model, w and w.harm or amount)
		end
	end
end

-- A crash, by the numbers in Impact. Returns the damage it did
function Vehicles.crashed(model: Model, hard: number, kind: number?, side: string?): number
	local w = watch[model]
	if w then
		w.hitAt = os.clock()
	end
	local harm = Impact.damage(math.min(hard, 240), kind, side)
	if harm > 0 then
		Vehicles.hurt(model, harm)
	end
	return harm
end

-- One more dent, "x,y,z,dx,dy,dz,depth,kind" seen from the middle of the car. Only looks: every device bends its own copy
function Vehicles.dent(model: Model, text: string)
	local n = {}
	for w in text:gmatch("[^,]+") do
		local x = tonumber(w)
		if not x or x ~= x or math.abs(x) > 20 then
			return
		end
		table.insert(n, x)
	end
	if #n ~= 8 or n[7] < 0 or n[7] > 1.31 or n[8] % 1 ~= 0 or n[8] < 1 or n[8] > 3 then
		return
	end
	local list = model:GetAttribute("Dents")
	list = list and list:split(";") or {}
	if #list >= 14 then
		table.remove(list, 1)
	end
	table.insert(list, text)
	model:SetAttribute("Dents", table.concat(list, ";"))
end

-- Pops the tyres for a while. Returns false when they are flat already
function Vehicles.flat(model: Model, seconds: number): boolean
	local now = workspace:GetServerTimeNow()
	if (model:GetAttribute("Flat") or 0) > now then
		return false
	end
	model:SetAttribute("Flat", now + seconds)
	local d = Vehicles.driver(model)
	if d then
		Net.send(d, "Toast", "Flat tires! They pump themselves up again in " .. seconds .. "s.", "warn")
	end
	return true
end

function Vehicles.fix(model: Model, to: number?)
	model:SetAttribute("Flat", nil)
	model:SetAttribute("Hp", to or 100)
	if not to then
		model:SetAttribute("Dents", nil)
	end
	model:SetAttribute("Wrecked", nil)
	model:SetAttribute("Burn", nil)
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
			w.lost = Vehicles.under(pos) and (w.lost or 0) + dt or 0
			if w.lost > 0.5 then
				-- pushed through the floor: straight back to the road, no damage
				w.lost = 0
				local cf = Vehicles.roadside(pos)
				if cf then
					Vehicles.place(model, cf)
				end
			elseif pos.Y < -13 then
				-- drove into the sea: back to the nearest road
				local cf = Vehicles.roadside(pos)
				if cf then
					Vehicles.place(model, cf)
					Vehicles.hurt(model, 15)
					Net.send(player, "Toast", "Fished you out of the water.", "warn")
				end
			elseif moved > top * 1.6 * dt + 40 then
				-- further than any car could have gone. Just after the server moved a car its old place can still
				-- come in for a moment: that is skipped as well, never taken over
				w.t = now
				if now > (w.grace or 0) then
					w.jumps = (w.jumps or 0) + 1
					if w.jumps > 5 then
						-- somebody keeps doing it: the server takes the car back
						w.jumps = 0
						pcall(root.SetNetworkOwner, root, nil)
						Vehicles.eject(player)
					end
					model:PivotTo(w.cf)
				end
			else
				w.jumps = 0
				local speed = math.min(Util.flat(vel).Magnitude, moved / dt * 1.3 + 4)
				local drop = Util.flat(w.vel).Magnitude - Util.flat(vel).Magnitude -- a hard landing is free, a wall is not
				if drop > 46 and dt < 0.4 and now > (w.grace or 0) and not w.slam then
					w.slam = { at = now, hard = drop * 0.9 }
				end
				-- the driver's device knows what it was. Only when it says nothing the server judges by itself
				if w.slam and now - w.slam.at > 0.7 then
					if (w.hitAt or -9) < w.slam.at - 0.7 then
						Vehicles.crashed(model, w.slam.hard, Impact.WALL, "front")
					end
					w.slam = nil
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
					w.road = (w.road or 0) + speed * dt
					if w.road > 400 then
						w.road -= 400
						for _, fn in roadHooks do
							task.spawn(fn, player)
						end
					end
				end
				w.cf, w.t, w.speed, w.vel = root.CFrame, now, speed, vel
			end
		end
	end
	for model, w in watch do
		if model:GetAttribute("Wrecked") and not model:GetAttribute("Burn") and not model:GetAttribute("Burnt") and now - w.wreckAt > 30 then
			Vehicles.fix(model, 35)
		end
	end
end

local feet: { [Player]: any } = {} -- where everybody on foot was a moment ago

-- People on foot: out of the ground again, and back when they were suddenly somewhere else
local function watchFeet(player: Player)
	local now, char = os.clock(), player.Character
	local root = not driving[player] and char and char.PrimaryPart
	local hum = root and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.SeatPart or hum.Health <= 0 then
		feet[player] = nil
		return
	end
	if Vehicles.under(root.Position) then
		local cf = Vehicles.roadside(root.Position)
		if cf then
			char:PivotTo(cf + V3(0, 4, 0))
		end
		feet[player] = nil
		return
	end
	local f = feet[player]
	if not f or f.char ~= char or player:GetAttribute("Moving") then
		-- the server moved them itself, that takes a moment to settle
		feet[player] = { char = char, pos = root.Position, t = now, free = now + 1.5 }
	elseif now > f.free and Util.dist2(root.Position, f.pos) > 60 * (now - f.t) + 30 then
		f.t = now
		char:PivotTo(CFrame.new(f.pos))
	else
		f.pos, f.t = root.Position, now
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
			if not on then
				m:SetAttribute("High", nil)
			end
		end
	end)
	Net.on("High", { "boolean" }, 4, function(player, on)
		local m = driving[player]
		if m then
			m:SetAttribute("High", on or nil)
			if on then
				m:SetAttribute("Lights", true)
			end
		end
	end)
	Net.on("Blinker", { "string" }, 5, function(player, side)
		local m = driving[player]
		if m then
			m:SetAttribute("Signal", (side == "L" or side == "R" or side == "both") and side or nil)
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
	Net.on("Dent", { "string", "Vector3", "number" }, 4, function(player, text, at, hard)
		local m = driving[player]
		local root = m and m.PrimaryPart
		if not root or (at - root.Position).Magnitude > 40 + Vehicles.behind(m) then
			return
		end
		hard = hard == hard and math.clamp(hard, 0, 240) or 0
		local n = text:split(",")
		if text ~= "" then
			Vehicles.dent(m, text)
		end
		local kind, side = tonumber(n[8]) or Impact.WALL, Impact.side(tonumber(n[6]) or 1)
		Vehicles.crashed(m, hard, kind, side)
		if side == "front" and Vehicles.hardHit then
			-- the hit points back at the car, so the way it was going is the other way round
			local way = root.CFrame:VectorToWorldSpace(V3(tonumber(n[4]) or 0, 0, tonumber(n[6]) or 1))
			Vehicles.hardHit(player, m, hard, kind, tonumber(n[6]) or 0, -Util.flat(way).Unit * hard * 0.93)
		end
		if hard < 14 then
			return
		end
		hard = math.min(hard, 150)
		for _, p in Players:GetPlayers() do
			local pos = p ~= player and Vehicles.position(p)
			if pos and (pos - at).Magnitude < 420 then
				Net.send(p, "Crash", m, at, hard)
			end
		end
	end)
	Net.on("Unstick", {}, 0.2, function(player)
		local m = driving[player]
		if m and (player:GetAttribute("Heat") or 0) > 0 and player:GetAttribute("Close") then
			Net.send(player, "Toast", "Not with a cop right next to you.", "warn")
			return
		end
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
		mine[player], driving[player], roadTime[player], lastCall[player], feet[player] = nil, nil, nil, nil, nil
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			local ok, err = pcall(watchCars)
			if not ok then
				warn("[Vehicles]", err)
			end
			for _, player in Players:GetPlayers() do
				ok, err = pcall(watchFeet, player)
				if not ok then
					warn("[Vehicles] on foot", err)
				end
			end
		end
	end)
end

return Vehicles
