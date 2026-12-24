--[[
	Smash: street furniture that gives way. Lamps, cacti, benches, bins and beach umbrellas break off when a car hits
	them and fly away, a hydrant leaves a fountain. Everything stands again a little later. It only happens on this
	device: the county itself never changes, so nobody can leave a mess for others.
	The thin street trees downtown snap too, but only with some speed. Forest trees and rocks are solid in the map.
]]
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")

local Audio = require(script.Parent.Audio)
local Drive = require(script.Parent.Drive)
local State = require(script.Parent.State)

local V3 = Vector3.new
local rgb = Color3.fromRGB
local Smash = {}
local rng = Random.new()

-- share of the speed it costs, how wide it is, sound (volume of the knock)
local kinds = {
	LampModern = { 0.1, 1.1, 0.7 }, LampTwin = { 0.12, 1.2, 0.8 }, LampClassic = { 0.07, 1, 0.6 },
	Cactus = { 0.06, 1.8, 0.35, soft = true }, Umbrella = { 0.01, 1.4, 0.2, soft = true }, Bush = { 0.02, 1.8, 0.12, soft = true },
	Bench = { 0.06, 2.8, 0.5 }, Bin = { 0.03, 1.2, 0.5 }, Hydrant = { 0.06, 1, 0.6 }, Cone = { 0, 1, 0.12, soft = true }, PicketFence = { 0.02, 3.4, 0.35 },
	Crate = { 0.05, 2.2, 0.5 }, Planter = { 0.1, 3, 0.5 }, Vending = { 0.1, 2, 0.6 }, Charger = { 0.08, 1.6, 0.5 }, Pump = { 0.1, 2.2, 0.6 }, Barrier = { 0.06, 3.4, 0.45 },
	TreeA = { 0.16, 1.7, 0.8, from = 48 }, TreeB = { 0.16, 1.9, 0.8, from = 48 }, TreeRed = { 0.16, 1.7, 0.8, from = 48 }, Palm = { 0.16, 1.5, 0.8, from = 48 },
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

local function gives(p: Instance): boolean
	local kind = p:IsA("MeshPart") and kinds[p.Name]
	return kind and (not kind.from or p:FindFirstAncestor("Downtown") ~= nil) or false
end

local function add(p: any)
	if gives(p) and p.Anchored then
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
	local trunks = kinds[p.Name].from and workspace.Map:FindFirstChild("Trunks")
	if trunks then
		-- what stops you at a tree is an unseen post where its trunk is
		local at = foot(p)
		for _, t in trunks:GetChildren() do
			local d = (t :: BasePart).Position - at
			if math.abs(d.X) < 1.5 and math.abs(d.Z) < 1.5 then
				return { p, t }
			end
		end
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
		root.AssemblyLinearVelocity -= V3(vel.X, 0, vel.Z) * kind[1]
		Drive.calm(0.25)
		Drive.shake = math.max(Drive.shake, kind[1] * 5)
		State.fire("smash", p.Name)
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
					if not down[p] and vel.Magnitude > (kind.from or 0) then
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
