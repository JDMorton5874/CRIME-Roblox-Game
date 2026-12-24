--[[
	Bodies: the cars without a person in them that this device works out, because you are the one next to them.
	1. Traffic and cops. The server hands them over (attribute Sim) and keeps sending what their drivers want (Cmd).
	2. Parked cars. They stand in the map as scenery. When you come close a real car with weight takes their place, and
	   when you are gone the scenery is back.
	So in a crash both cars are worked out here, together, by the physics engine: action and reaction in the same moment.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Cars = require(Shared.Cars)
local Chassis = require(Shared.Chassis)
local Util = require(Shared.Util)
local Drive = require(script.Parent.Drive)
local State = require(script.Parent.State)

local V3 = Vector3.new
local me = Players.LocalPlayer
local rng = Random.new()
local Bodies = {}

local holder: Folder -- forces
local loose: Folder -- parked cars that are real right now
local bodies: { [Model]: any } = {}

-- the point of a car's box that is closest to a place
local function nearest(root: BasePart, to: Vector3): Vector3
	local p = root.CFrame:PointToObjectSpace(to)
	local s = root.Size / 2
	return root.CFrame * V3(math.clamp(p.X, -s.X, s.X), math.clamp(p.Y, -s.Y, s.Y), math.clamp(p.Z, -s.Z, s.Z))
end

-- Do these two cars touch? Returns where
function Bodies.touch(a: BasePart, b: BasePart): Vector3?
	if (a.Position - b.Position).Magnitude > 34 then
		return nil
	end
	local p = nearest(b, nearest(a, b.Position))
	local q = nearest(a, p)
	return (p - q).Magnitude < 3.4 and (p + q) / 2 or nil
end

local function struck(model: Model, b, change: Vector3)
	local hard = change.Magnitude
	b.limp = math.max(b.limp, math.clamp(hard / 50, 0.35, 2))
	local mine = State.driving and State.driving.PrimaryPart
	local at = mine and Bodies.touch(mine, b.root)
	if at then
		Drive.struck(model, at, change, b.before or Vector3.zero)
	elseif os.clock() > (b.told or 0) then
		b.told = os.clock() + 0.3
		State.fire("clash", { model = model, change = change })
	end
	if b.parked then
		b.moved = true
		if hard > 16 and not b.alarm then
			local long = rng:NextNumber(5, 9)
			b.alarm = os.clock() + long
			model:SetAttribute("Alarm", workspace:GetServerTimeNow() + long)
		end
	end
end

-- ------------------------------------------------------- traffic and cops

local function check(model: Model)
	local root = model.PrimaryPart
	local want = model:GetAttribute("Sim") == me.UserId and root ~= nil
	local b = bodies[model]
	if want and not b then
		local c = Chassis.new(model, holder, model:GetAttribute("Role") == "traffic" and 84 or 98)
		if c then
			c.limp = 0
			bodies[model] = c
		end
	elseif not want and b and not b.parked then
		Chassis.free(b)
		bodies[model] = nil
	end
end
local function watch(model: Model)
	if model:IsA("Model") and model:GetAttribute("Role") then
		model:GetAttributeChangedSignal("Sim"):Connect(function()
			check(model)
		end)
		check(model)
	end
end
local function forget(model: Model)
	local b = bodies[model]
	if b then
		Chassis.free(b)
		bodies[model] = nil
	end
end

-- ------------------------------------------------------------ parked cars

local MOST = 6
local idOf: { [string]: string } = {} -- mesh of a body = which car it is
local scenery: { any } = {} -- { model, box, id, color }
local awake: { any } = {}

local function addScenery(model: Instance)
	if model.Name ~= "Parked" or not model:IsA("Model") then
		return
	end
	local box, body = model:FindFirstChild("Box"), model:FindFirstChild("Body")
	local id = body and body:IsA("MeshPart") and idOf[body.MeshId]
	if not id or not box then
		return
	end
	for _, s in scenery do
		if s.model == model then
			return
		end
	end
	table.insert(scenery, { model = model, box = box, id = id, color = (body :: MeshPart).Color })
end

local function hide(s, on: boolean)
	for _, p in s.model:GetDescendants() do
		if p:IsA("BasePart") then
			p.LocalTransparencyModifier = on and 1 or 0
		end
	end
	s.box.CanCollide = not on
end

local function wake(s)
	local model = ReplicatedStorage.Assets.Cars[s.id]:Clone()
	local root = model.PrimaryPart
	for _, n in { "DriverSeat", "PassengerSeat" } do
		local seat = model:FindFirstChild(n)
		if seat then
			seat:Destroy()
		end
	end
	Cars.paint(model, s.id, { paint = s.color, finish = "Gloss" })
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CollisionGroup = p.CanCollide and "Cars" or "Npc"
			p.Anchored = false
		end
	end
	model:SetAttribute("CarId", s.id)
	model:SetAttribute("Kind", "parked")
	model:SetAttribute("Hp", 100)
	model:PivotTo(s.box.CFrame)
	Chassis.prepare(root)
	model.Parent = loose
	local b = Chassis.new(model, holder, 90)
	if not b then
		model:Destroy()
		return
	end
	hide(s, true)
	b.parked, b.limp, b.since, b.rootY = s, math.huge, os.clock(), model:GetAttribute("RootY") or b.rootY
	bodies[model] = b
	s.car = model
	table.insert(awake, s)
	CollectionService:AddTag(model, "Car")
end
local function sleep(s)
	local i = table.find(awake, s)
	if i then
		table.remove(awake, i)
	end
	if s.car then
		forget(s.car)
		s.car:Destroy()
		s.car = nil
	end
	if s.model.Parent then
		hide(s, false)
	end
end

local function parked()
	local car = State.driving
	local root = car and car.PrimaryPart
	local pos = root and root.Position or State.position()
	if not pos then
		return
	end
	for i = #awake, 1, -1 do
		local s = awake[i]
		local b = s.car and bodies[s.car]
		local d = b and Util.dist2(b.root.Position, pos) or math.huge
		-- one nobody touched goes back as soon as it can, a wreck stays until you cannot see it any more
		if not b or not s.model.Parent or d > (b.moved and 210 or 90) then
			sleep(s)
		elseif b.alarm then
			-- somebody loved this car
			local on = os.clock() < b.alarm
			local beat = on and os.clock() % 0.8 < 0.4
			s.car:SetAttribute("Horn", beat or nil)
			if not on then
				b.alarm = nil
			end
		end
	end
	if not root or root.Anchored then
		return
	end
	local vel = Util.flat(root.AssemblyLinearVelocity)
	local reach = 30 + vel.Magnitude * 0.6
	local best, bd = nil, reach
	for i = #scenery, 1, -1 do
		local s = scenery[i]
		if not s.model.Parent or not s.box.Parent then
			table.remove(scenery, i)
		elseif not s.car then
			local to = Util.flat(s.box.Position - pos)
			local d = to.Magnitude
			if d < bd and math.abs(s.box.Position.Y - pos.Y) < 14 and (d < 26 or to:Dot(vel) > 0) then
				best, bd = s, d
			end
		end
	end
	if best then
		if #awake >= MOST then
			-- room for the closer one: the furthest that was never touched goes back
			local far, fd = nil, bd + 10
			for _, s in awake do
				local b = bodies[s.car]
				local d = b and Util.dist2(b.root.Position, pos) or math.huge
				if d > fd and not (b and b.moved and d < 90) then
					far, fd = s, d
				end
			end
			if not far then
				return
			end
			sleep(far)
		end
		wake(best)
	end
end

-- ----------------------------------------------------------------- start

local function step(dt: number)
	local clock = workspace:GetServerTimeNow()
	for model, b in bodies do
		local root = b.root
		if not root.Parent then
			forget(model)
		elseif not b.parked and root.ReceiveAge > 0 then
			b.was = nil -- on its way to this device, somebody else still moves it
		else
			local cmd = not b.parked and model:GetAttribute("Cmd") or V3(0, 0, 0)
			local rest = b.limp > 0 or (model:GetAttribute("Limp") or 0) > clock or model:GetAttribute("Wrecked") == true
			local change = Chassis.step(b, math.min(dt, 0.1), cmd.X, cmd.Y, cmd.Z, rest)
			b.limp = math.max(0, b.limp - dt)
			if change and change.Magnitude > 7 then
				struck(model, b, change)
			end
		end
	end
end

function Bodies.start()
	holder = Instance.new("Folder")
	holder.Name = "Forces"
	holder.Parent = workspace
	loose = Instance.new("Folder")
	loose.Name = "Loose"
	loose.Parent = workspace
	for _, m in ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Cars"):GetChildren() do
		local body = m:FindFirstChild("Visual") and m.Visual:FindFirstChild("Body")
		if body and body:IsA("MeshPart") then
			idOf[body.MeshId] = idOf[body.MeshId] or m.Name
		end
	end
	for _, m in CollectionService:GetTagged("Car") do
		watch(m :: Model)
	end
	CollectionService:GetInstanceAddedSignal("Car"):Connect(watch)
	CollectionService:GetInstanceRemovedSignal("Car"):Connect(forget)
	local map = workspace:WaitForChild("Map")
	for _, d in map:GetDescendants() do
		addScenery(d)
	end
	map.DescendantAdded:Connect(function(d)
		if d.Name == "Parked" then
			task.delay(0.5, addScenery, d)
		end
	end)
	RunService.PreSimulation:Connect(step)
	task.spawn(function()
		while true do
			task.wait(0.08)
			local ok, err = pcall(parked)
			if not ok then
				warn("[Bodies]", err)
				task.wait(3)
			end
		end
	end)
end

return Bodies
