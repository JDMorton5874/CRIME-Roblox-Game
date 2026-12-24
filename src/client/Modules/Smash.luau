--[[
	Smash: street furniture that gives way. Lamps, cacti, benches, bins and beach umbrellas break off when a car hits
	them and fly away, a hydrant leaves a fountain. Everything stands again a little later. It only happens on this
	device: the county itself never changes, so nobody can leave a mess for others.
	Breaking something costs speed every time, and below the speed it takes the thing just stops the car. Trees and rocks
	never break.
]]
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Impact = require(ReplicatedStorage.Shared.Impact)
local Audio = require(script.Parent.Audio)
local Drive = require(script.Parent.Drive)
local State = require(script.Parent.State)

local V3 = Vector3.new
local rgb = Color3.fromRGB
local Smash = {}
local rng = Random.new()

-- its part of the weight of car and thing together, how wide it is, sound (volume of the knock),
-- need: the speed in studs per second it takes to break it
local kinds = {
	LampModern = { 0.06, 1.1, 0.7, need = 34 }, LampTwin = { 0.08, 1.2, 0.8, need = 38 }, LampClassic = { 0.05, 1, 0.6, need = 28 },
	Cactus = { 0.07, 1.8, 0.35, need = 14, soft = true }, Umbrella = { 0.01, 1.4, 0.2, need = 0, soft = true }, Bush = { 0.03, 1.8, 0.12, need = 8, soft = true },
	Bench = { 0.05, 2.8, 0.5, need = 20 }, Bin = { 0.04, 1.2, 0.5, need = 10 }, Hydrant = { 0.05, 1, 0.6, need = 24 }, Cone = { 0, 1, 0.12, need = 0, soft = true }, PicketFence = { 0.03, 3.4, 0.35, need = 12 },
	Crate = { 0.07, 2.2, 0.5, need = 12 }, Planter = { 0.16, 3, 0.5, need = 26 }, Vending = { 0.14, 2, 0.6, need = 24 }, Charger = { 0.08, 1.6, 0.5, need = 24 }, Pump = { 0.12, 2.2, 0.6, need = 26 }, Barrier = { 0.07, 3.4, 0.45, need = 16 },
}
local BACK = 22 -- seconds until it stands again
local CELL = 32

local grid: { [number]: { MeshPart } } = {}
local down: { [MeshPart]: number } = {}

local function key(x: number, z: number): number
	return math.floor(x / CELL) * 4096 + math.floor(z / CELL)
end
local function foot(p: MeshPart): Vector3
	local o = p:GetAttribute("Offset")
	return o and (p.CFrame * CFrame.new(-o)).Position or p.Position - V3(0, p.Size.Y / 2, 0)
end

local function add(p: any)
	if p:IsA("MeshPart") and kinds[p.Name] and p.Anchored then
		local at = foot(p)
		local k = key(at.X, at.Z)
		grid[k] = grid[k] or {}
		table.insert(grid[k], p)
	end
end
local function drop(p: any)
	if p:IsA("MeshPart") and kinds[p.Name] then
		local at = foot(p)
		local list = grid[key(at.X, at.Z)]
		local i = list and table.find(list, p)
		if i then
			table.remove(list, i)
		end
		down[p] = nil
	end
end

-- what belongs to it: a lamp is a small model with its glass and its light
local function pieces(p: MeshPart): { Instance }
	local m = p.Parent
	if m and m:IsA("Model") and m.Name == "Lamp" then
		return m:GetDescendants()
	end
	return { p }
end

local function hide(p: MeshPart, on: boolean)
	for _, o in pieces(p) do
		if o:IsA("BasePart") then
			o.LocalTransparencyModifier = on and 1 or 0
			if o:GetAttribute("WasSolid") == nil then
				o:SetAttribute("WasSolid", o.CanCollide)
			end
			o.CanCollide = not on and o:GetAttribute("WasSolid") == true
		elseif o:IsA("Light") then
			o.Brightness = on and 0 or (o:GetAttribute("Was") or o.Brightness)
		end
	end
end

local function fountain(at: Vector3)
	local a = Instance.new("Attachment")
	a.WorldPosition = at + V3(0, 0.4, 0)
	a.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Rate, e.Lifetime, e.Speed = 90, NumberRange.new(1.1, 1.7), NumberRange.new(34, 46)
	e.SpreadAngle, e.Acceleration = Vector2.new(7, 7), V3(0, -48, 0)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(0.5, 2.2), NumberSequenceKeypoint.new(1, 3.4) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.7, 0.6), NumberSequenceKeypoint.new(1, 1) })
	e.Color = ColorSequence.new(rgb(206, 230, 244))
	e.LightInfluence = 0.9
	e.Parent = a
	task.delay(BACK - 5, function()
		e.Enabled = false
	end)
	Debris:AddItem(a, BACK - 2)
end

local function hit(p: MeshPart, car: Model, root: BasePart, vel: Vector3, own: boolean)
	local kind = kinds[p.Name]
	down[p] = os.clock()
	local at = foot(p)
	for _, o in pieces(p) do
		if o:IsA("Light") and o:GetAttribute("Was") == nil then
			o:SetAttribute("Was", o.Brightness)
		end
	end
	hide(p, true)
	local speed = vel.Magnitude
	local c = p:Clone()
	c:ClearAllChildren()
	c.LocalTransparencyModifier = 0
	c.Anchored, c.CanCollide, c.Massless = false, true, false
	c.CollisionGroup = "Npc" -- it never stops the car that is right on top of it
	c.CustomPhysicalProperties = PhysicalProperties.new(0.3, 0.6, 0.15)
	local n = Instance.new("NoCollisionConstraint")
	n.Part0, n.Part1, n.Parent = c, car:FindFirstChild("BodyBox") or root, c
	local away = (V3(at.X, 0, at.Z) - V3(root.Position.X, 0, root.Position.Z))
	away = away.Magnitude > 0.1 and away.Unit or vel.Unit
	c.Parent = workspace
	c.AssemblyLinearVelocity = vel * rng:NextNumber(0.75, 1) + away * 8 + V3(0, math.min(speed * 0.2, 26) + 4, 0)
	-- it is hit at the foot, so the top falls back over the car
	c.AssemblyAngularVelocity = V3(0, 1, 0):Cross(vel.Unit) * -math.clamp(speed / 18, 1.5, 7) + V3(0, rng:NextNumber(-3, 3), 0)
	Debris:AddItem(c, 6)
	Audio.at("bump", at, kind[3], kind.soft and 1.35 or rng:NextNumber(0.95, 1.15))
	if p.Name == "Hydrant" then
		fountain(at)
	end
	if own then
		-- bending and breaking it takes energy, and then it flies along with the car
		local flat = V3(vel.X, 0, vel.Z)
		local was = flat.Magnitude
		local lost = was - Impact.through(was, kind.need, kind[1])
		root.AssemblyLinearVelocity -= flat.Unit * lost
		Drive.calm(0.25)
		Drive.shake = math.max(Drive.shake, math.clamp(lost / 26, 0.05, 0.9))
		State.fire("smash", p.Name)
		if not kind.soft then
			State.fire("graze", { model = car, at = at + V3(0, 1.8, 0), into = flat.Unit, hard = math.min(kind.need * 1.15, was), lost = lost })
		end
	end
	task.delay(BACK, function()
		-- not in front of somebody's nose
		while p.Parent and State.position() and (State.position() - at).Magnitude < 45 do
			task.wait(2)
		end
		if p.Parent then
			hide(p, false)
		end
		down[p] = nil
	end)
end

local function check(car: Model, own: boolean)
	local root = car.PrimaryPart
	if not root then
		return
	end
	local vel = root.AssemblyLinearVelocity
	if vel.Magnitude < 14 then
		return
	end
	local cf = root.CFrame
	local halfW, halfL = root.Size.X / 2, (car:GetAttribute("Length") or 19) / 2
	local pos = root.Position
	local cx, cz = math.floor(pos.X / CELL), math.floor(pos.Z / CELL)
	for ox = -1, 1 do
		for oz = -1, 1 do
			local list = grid[(cx + ox) * 4096 + cz + oz]
			if list then
				for _, p in list do
					local kind = kinds[p.Name]
					if not down[p] and vel.Magnitude > kind.need then
						local at = foot(p)
						local rel = cf:PointToObjectSpace(at + V3(0, 1.5, 0))
						if math.abs(rel.X) < halfW + kind[2] * 0.6 and math.abs(rel.Z) < halfL + kind[2] * 0.6 + vel.Magnitude * 0.016 and math.abs(rel.Y) < 4.5 then
							hit(p, car, root, vel, own)
						end
					end
				end
			end
		end
	end
end

function Smash.start()
	local map = workspace:WaitForChild("Map")
	for _, p in map:GetDescendants() do
		add(p)
	end
	map.DescendantAdded:Connect(function(p)
		task.defer(add, p)
	end)
	map.DescendantRemoving:Connect(drop)
	local since = 0
	RunService.PostSimulation:Connect(function(dt)
		local mine = State.driving
		if mine then
			check(mine, true)
		end
		since += dt
		if since > 0.09 then
			since = 0
			local eye = workspace.CurrentCamera.CFrame.Position
			for _, m in CollectionService:GetTagged("Car") do
				local r = m ~= mine and m:IsA("Model") and m.PrimaryPart
				if r and not r.Anchored and (r.Position - eye).Magnitude < 180 then
					check(m, false)
				end
			end
		end
	end)
end

return Smash
