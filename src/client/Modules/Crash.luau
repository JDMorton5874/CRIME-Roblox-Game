--[[
	Crash: what an accident looks and sounds like. The bodywork really bends: every car mesh becomes an EditableMesh
	the first time it is hit and the corners around the impact are pushed in. Sparks, glass and small pieces fly off,
	and metal that rubs along a wall throws sparks.
	A dent is one line of text, "x,y,z,dx,dy,dz,depth,kind", seen from the middle of the car. The driver's device makes it,
	the server keeps the list on the car as the attribute Dents, and every device bends its own copy. How deep it goes is
	in Impact. A pole leaves a deep groove from the bumper to the hood, a wall flattens the whole side, a car folds it.
	Where a device has no room for bending meshes the rest still works.
]]
local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Impact = require(ReplicatedStorage.Shared.Impact)
local Net = require(ReplicatedStorage.Shared.Net)
local Audio = require(script.Parent.Audio)
local Crunch = require(script.Parent.Crunch)
local Drive = require(script.Parent.Drive)
local State = require(script.Parent.State)

local V3 = Vector3.new
local rgb = Color3.fromRGB
local Crash = {}
local rng = Random.new()

local MOST = 8 -- cars with bent bodywork at the same time, the furthest one gives its place away
local DEEP = 2 -- studs a corner can move in all, however often it is hit
local soft = { Cabin = true, Boom = true, Boom2 = true, Bucket = true, Plate = true }

-- ------------------------------------------------------------ bending

local bent: { [Model]: any } = {}
-- Roblox only lets a running game bend meshes when Experience Settings > Security > Allow Mesh / Image APIs is on.
-- One mesh is tried first: without that switch the cars stay smooth and nothing else changes.
local able: boolean? = nil

local function open(p: MeshPart)
	local ok, em = pcall(function()
		local em = AssetService:CreateEditableMeshAsync(Content.fromUri(p.MeshId), { FixedSize = true })
		-- without the permission a mesh can still come back, it just cannot be read
		return #em:GetVertices() > 0 and em or nil
	end)
	return ok and em or nil
end
local function allowed(visual: Instance): boolean
	if able == nil then
		able = false
		local p = visual:FindFirstChild("Lens") or visual:FindFirstChild("Body")
		local em = p and p:IsA("MeshPart") and open(p)
		if em then
			em:Destroy()
			able = true
		end
	end
	return able == true
end

local function ready(model: Model)
	local b = bent[model]
	if b then
		return b
	end
	local root, visual = model.PrimaryPart, model:FindFirstChild("Visual")
	if not root or not visual or not allowed(visual) or bent[model] then
		return bent[model]
	end
	-- room for this one?
	local n, far, fd = 0, nil, 0
	local eye = workspace.CurrentCamera.CFrame.Position
	for m, o in bent do
		n += 1
		local d = m.PrimaryPart and (m.PrimaryPart.Position - eye).Magnitude or math.huge
		if d > fd and m ~= State.driving then
			far, fd = m, d
		end
	end
	if n >= MOST then
		if not far then
			return nil
		end
		Crash.smooth(far)
	end
	b = { layers = {}, seen = {}, waiting = 0, queue = {} }
	bent[model] = b
	for _, p in visual:GetChildren() do
		if p:IsA("MeshPart") and not soft[p.Name] then
			b.waiting += 1
			task.spawn(function()
				local em = open(p)
				if em and bent[model] == b and p.Parent then
					local toCar = root.CFrame:Inverse() * p.CFrame
					local ids = em:GetVertices()
					local first = table.create(#ids)
					for i, id in ids do
						first[i] = em:GetPosition(id)
					end
					table.insert(b.layers, { part = p, mesh = em, ids = ids, first = first, now = table.clone(first), scale = p.Size / p.MeshSize, toCar = toCar, plain = p:Clone(), live = false })
				elseif em then
					em:Destroy()
				end
				b.waiting -= 1
				if b.waiting == 0 then
					b.done = true
					for _, d in b.queue do
						Crash.bend(model, d)
					end
					table.clear(b.queue)
				end
			end)
		end
	end
	return b
end

-- Pushes the metal around one point in
function Crash.bend(model: Model, d)
	local b = ready(model)
	if not b then
		return
	end
	if not b.done then
		table.insert(b.queue, d)
		return
	end
	local pole, wall = d.kind == Impact.POLE, d.kind == Impact.WALL
	local reach = pole and 1.5 + d.depth * 1.6 or wall and 4.2 + d.depth * 2 or 2.6 + d.depth * 2.1
	local side = d.dir:Cross(V3(0, 1, 0))
	for _, l in b.layers do
		local back, moved = l.toCar.Rotation:Inverse(), false
		for i, id in l.ids do
			local at = l.toCar * (l.now[i] * l.scale)
			local off = at - d.at
			local along = off:Dot(d.dir)
			-- a pole is as tall as the car, and a wall is everywhere: for them only the way across counts
			local far = pole and math.max(math.abs(off:Dot(side)), along * 0.45) or wall and math.max(math.abs(off:Dot(side)) * 0.8, along * 0.9) or off.Magnitude
			if far < reach and math.abs(off.Y) < 5 then
				local f = (1 - (far / reach) ^ 2) ^ 2
				if wall then
					-- everything ends up on one plane, so what stuck out furthest goes in furthest
					f = math.clamp((d.depth - along) / d.depth, 0, 1.6) * (1 - (far / reach) ^ 4)
				end
				-- Sheet metal folds, it does not make a bowl: wide creases, and what is above the hit buckles upwards the way
				-- a hood does. Everything is measured in the car, so lamps and trim go exactly where the body around them goes
				local crease = math.noise(at.X * 0.62 + 3.1, at.Y * 0.7, at.Z * 0.62)
				local ridge = math.abs(math.noise(at.X * 0.34, 7.7, at.Z * 0.34)) * 2
				local above = math.clamp((at.Y - d.at.Y - 0.2) * 0.8, 0, 1)
				local push = d.dir * (d.depth * f * (1 + crease * 0.85)) + side * (crease * f * d.depth * 0.3) + V3(0, f * d.depth * (above * ridge * 0.62 - 0.08), 0)
				local to = l.now[i] + (back * push) / l.scale
				local all = (to - l.first[i]) * l.scale
				if all.Magnitude > DEEP then
					to = l.first[i] + all.Unit * DEEP / l.scale
				end
				l.now[i] = to
				l.mesh:SetPosition(id, to)
				moved = true
			end
		end
		if moved and not l.live then
			l.live = true
			task.spawn(function()
				local ok, np = pcall(function()
					return AssetService:CreateMeshPartAsync(Content.fromObject(l.mesh))
				end)
				if ok and l.part.Parent then
					l.part:ApplyMesh(np)
				end
			end)
		end
	end
end

-- Back to how it left the factory
function Crash.smooth(model: Model)
	local glass = model:FindFirstChild("Visual") and (model :: any).Visual:FindFirstChild("Glass")
	if glass and glass:IsA("BasePart") then
		glass.LocalTransparencyModifier = 0
	end
	local b = bent[model]
	if not b then
		return
	end
	bent[model] = nil
	for _, l in b.layers do
		if l.live and l.part.Parent then
			pcall(l.part.ApplyMesh, l.part, l.plain)
		end
		l.plain:Destroy()
		l.mesh:Destroy()
	end
end

local function read(text: string)
	local n = {}
	for w in text:gmatch("[^,]+") do
		table.insert(n, tonumber(w) or 0)
	end
	local dir = V3(n[4] or 0, n[5] or 0, n[6] or 0)
	if #n < 7 or dir.Magnitude < 0.1 then
		return nil
	end
	return { at = V3(n[1], n[2], n[3]), dir = dir.Unit, depth = n[7], kind = n[8] or Impact.CAR }
end

local function catchUp(model: Model)
	local all = model:GetAttribute("Dents")
	if not all or all == "" then
		Crash.smooth(model)
		return
	end
	local root = model.PrimaryPart
	if not root or (root.Position - workspace.CurrentCamera.CFrame.Position).Magnitude > 320 then
		return
	end
	local b = ready(model)
	if not b then
		return
	end
	for text in all:gmatch("[^;]+") do
		if not b.seen[text] then
			b.seen[text] = true
			local d = read(text)
			if d then
				Crash.bend(model, d)
			end
		end
	end
end

-- -------------------------------------------------------------- pieces

local scrap: Folder
local function burst(at: Vector3, o, n: number)
	local a = Instance.new("Attachment")
	a.WorldPosition = at
	a.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	for k, v in o do
		(e :: any)[k] = v
	end
	e.Enabled = false
	e.Parent = a
	e:Emit(n)
	Debris:AddItem(a, 2.5)
end
local SPARK = {
	Texture = "rbxasset://textures/particles/sparkles_main.dds", Lifetime = NumberRange.new(0.25, 0.7), Speed = NumberRange.new(18, 46), SpreadAngle = Vector2.new(70, 70), Acceleration = V3(0, -90, 0), Drag = 1.5,
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.34), NumberSequenceKeypoint.new(1, 0.05) }), Color = ColorSequence.new(rgb(255, 226, 150), rgb(255, 120, 30)), LightEmission = 1, LightInfluence = 0, Orientation = Enum.ParticleOrientation.VelocityParallel,
	Squash = NumberSequence.new(1.6),
}
local PUFF = {
	Texture = "rbxasset://textures/particles/smoke_main.dds", Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(4, 13), SpreadAngle = Vector2.new(80, 80), Drag = 3,
	Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 5.5) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 1) }),
	Color = ColorSequence.new(rgb(150, 148, 144)), LightInfluence = 0.9, RotSpeed = NumberRange.new(-60, 60), Rotation = NumberRange.new(0, 360),
}

local quiet = RaycastParams.new()
quiet.FilterType = Enum.RaycastFilterType.Include

-- a loose piece: thin plates of painted metal, dark plastic and glass
local function piece(at: Vector3, vel: Vector3, size: Vector3, color: Color3, material: Enum.Material, clear: number)
	local p = Instance.new("Part")
	p.Size, p.Color, p.Material, p.Transparency = size, color, material, clear
	p.CFrame = CFrame.new(at) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
	p.CollisionGroup = "Npc"
	p.CanTouch, p.CanQuery, p.CastShadow = false, false, false
	p.CustomPhysicalProperties = PhysicalProperties.new(0.4, 0.5, 0.25)
	p.AssemblyLinearVelocity = vel
	p.AssemblyAngularVelocity = V3(rng:NextNumber(-20, 20), rng:NextNumber(-20, 20), rng:NextNumber(-20, 20))
	p.Parent = scrap
	Debris:AddItem(p, rng:NextNumber(3.5, 6))
end

local function scatter(model: Model, at: Vector3, away: Vector3, vel: Vector3, hard: number)
	if not scrap or #scrap:GetChildren() > 40 then
		return
	end
	local body = model:FindFirstChild("Visual") and model.Visual:FindFirstChild("Body")
	local paint = body and body.Color or rgb(90, 90, 96)
	local function throw()
		return vel * rng:NextNumber(0.3, 0.8) + away * rng:NextNumber(6, 24) + V3(rng:NextNumber(-13, 13), rng:NextNumber(8, 28), rng:NextNumber(-13, 13))
	end
	for _ = 1, math.floor(math.clamp((hard - 40) / 16, 0, 5)) do
		piece(at, throw(), V3(rng:NextNumber(0.5, 1.5), 0.08, rng:NextNumber(0.3, 0.8)), rng:NextNumber() < 0.55 and paint or rgb(28, 29, 32), Enum.Material.SmoothPlastic, 0)
	end
	for _ = 1, math.floor(math.clamp((hard - 55) / 9, 0, 9)) do
		piece(at + V3(0, 1, 0), throw(), V3(rng:NextNumber(0.12, 0.35), 0.05, rng:NextNumber(0.12, 0.35)), rgb(196, 222, 232), Enum.Material.Glass, 0.35)
	end
end

-- what everybody close by sees and hears
local function show(model: Model, at: Vector3, away: Vector3, vel: Vector3, hard: number, kind: number?, thing: string?)
	local eye = workspace.CurrentCamera.CFrame.Position
	if (at - eye).Magnitude > 420 then
		return
	end
	Crunch.hit(model, at, hard, kind, thing, model == State.driving)
	burst(at, SPARK, math.floor(math.clamp(hard / 3.4, 6, 34)))
	if hard > 55 then
		burst(at, PUFF, math.floor(math.clamp(hard / 9, 5, 14)))
	end
	scatter(model, at, away, vel, hard)
end

local function line(v: Vector3): string
	return string.format("%.1f,%.1f,%.1f", v.X, v.Y, v.Z)
end

-- one text for one dent, seen from the middle of that car
local function dentText(model: Model, at: Vector3, into: Vector3, hard: number, kind: number?): string?
	local root = model.PrimaryPart
	local depth = Impact.depth(hard, kind)
	if not root or depth < 0.03 then
		return nil
	end
	local p, d = root.CFrame:PointToObjectSpace(at), root.CFrame:VectorToObjectSpace(into)
	return line(p) .. "," .. string.format("%.2f,%.2f,%.2f", d.X, d.Y, d.Z) .. "," .. string.format("%.2f,%d", depth, kind or Impact.CAR)
end

local function own(text: string?, model: Model)
	if not text then
		return
	end
	if model:GetAttribute("Kind") == "parked" then
		-- a parked car only exists on this device, so this device also keeps its list
		local all = model:GetAttribute("Dents")
		model:SetAttribute("Dents", all and all .. ";" .. text or text)
	end
	local b = ready(model)
	if b and not b.seen[text] then
		b.seen[text] = true
		Crash.bend(model, read(text))
	end
end

-- i = { model, at, into (the way it was pushed against), hard, vel, other (car of the county), push, spin }
State.on("impact", function(i)
	show(i.model, i.at, -i.into, i.vel, i.hard, i.kind, i.thing)
	local mine = dentText(i.model, i.at, -i.into, i.hard, i.kind)
	own(mine, i.model)
	local theirs = i.other and dentText(i.other, i.at, i.into, i.hard * 1.1)
	if i.other then
		own(theirs, i.other)
		if i.push.Magnitude > 1 and i.other:GetAttribute("Kind") ~= "parked" then
			Net.send("Knock", i.other, i.push, i.spin, theirs)
		end
	end
	if mine or i.hard > 14 then
		Net.send("Dent", mine or "", i.at, i.hard)
	end
end)

-- somebody left through the windshield: no window survives that
State.on("windshield", function(w)
	local visual = w.model:FindFirstChild("Visual")
	local glass = visual and visual:FindFirstChild("Glass")
	if glass and glass:IsA("BasePart") then
		glass.LocalTransparencyModifier = 0.82
	end
	Audio.at("glass", w.at, 1.4, 0.9)
	for _ = 1, 16 do
		piece(w.at + V3(rng:NextNumber(-2.4, 2.4), rng:NextNumber(-0.8, 0.6), rng:NextNumber(-1, 1)), w.vel * rng:NextNumber(0.25, 0.8) + V3(rng:NextNumber(-9, 9), rng:NextNumber(2, 16), rng:NextNumber(-9, 9)), V3(rng:NextNumber(0.12, 0.42), 0.05, rng:NextNumber(0.12, 0.42)), rgb(196, 222, 232), Enum.Material.Glass, 0.35)
	end
end)

-- your car comes down from a flight. down: how fast it was falling
State.on("touchdown", function(down: number)
	local root = State.driving and State.driving.PrimaryPart
	if root and down > 46 then
		Crunch.land(State.driving, root.Position - V3(0, 2, 0), math.clamp((down - 46) / 95, 0, 1))
	end
end)

-- a lamp or a bench broke off: it leaves its mark, but most of the speed is still there
State.on("graze", function(i)
	local text = dentText(i.model, i.at, -i.into, i.hard, Impact.POLE)
	own(text, i.model)
	if text then
		Net.send("Dent", text, i.at, i.lost)
	end
end)

-- a car of the county ran into something that is not you, and this device works it out
State.on("clash", function(i)
	local model: Model, change: Vector3 = i.model, i.change
	local root = model.PrimaryPart
	if not root then
		return
	end
	local hard = change.Magnitude
	local into = change.Unit
	local d = root.CFrame:VectorToObjectSpace(into)
	local reach = math.min(root.Size.X / 2 / math.max(math.abs(d.X), 0.01), root.Size.Z / 2 / math.max(math.abs(d.Z), 0.01))
	local at = root.Position - into * reach + V3(0, 0.4, 0)
	local text = dentText(model, at, into, hard * 1.2)
	if hard > 14 then
		show(model, at, -into, root.AssemblyLinearVelocity, hard * 1.2)
	end
	own(text, model)
	if model:GetAttribute("Kind") ~= "parked" then
		Net.send("Knock", model, change, 0, text)
	end
end)

-- -------------------------------------------------------------- rubbing

local rub: any
local function scrape(dt: number)
	local s = Drive.scrape
	if not rub then
		if not s then
			return
		end
		local a = Instance.new("Attachment")
		a.Parent = workspace.Terrain
		local e = Instance.new("ParticleEmitter")
		for k, v in SPARK do
			(e :: any)[k] = v
		end
		e.Rate, e.Speed, e.SpreadAngle, e.Enabled = 70, NumberRange.new(10, 34), Vector2.new(28, 28), false
		e.Parent = a
		rub = { at = a, fire = e, sound = Audio.loop(Audio.scrape, a, 140), hold = 0 }
	end
	rub.hold = s and 0.12 or rub.hold - dt
	if s then
		-- sparks fly backwards, away from the wall
		rub.at.WorldCFrame = CFrame.lookAt(s.at, s.at - s.along + s.out * 0.35) * CFrame.Angles(-math.pi / 2, 0, 0)
		rub.speed = s.speed
	end
	local on = rub.hold > 0 and (rub.speed or 0) > 22
	rub.fire.Enabled = on
	rub.sound.Volume += ((on and math.clamp(rub.speed / 160, 0.1, 0.34) or 0) - rub.sound.Volume) * math.min(1, dt * 12)
	rub.sound.PlaybackSpeed = 0.8 + math.clamp((rub.speed or 0) / 260, 0, 0.5)
end

-- --------------------------------------------------------------- start

local function watch(model: Model)
	if not model:IsA("Model") then
		return
	end
	model:GetAttributeChangedSignal("Dents"):Connect(function()
		catchUp(model)
	end)
end

function Crash.count(): number
	local n = 0
	for _ in bent do
		n += 1
	end
	return n
end
Crash.bent = bent

function Crash.start()
	scrap = Instance.new("Folder")
	scrap.Name = "Scrap"
	scrap.Parent = workspace
	for _, m in CollectionService:GetTagged("Car") do
		watch(m)
	end
	CollectionService:GetInstanceAddedSignal("Car"):Connect(watch)
	CollectionService:GetInstanceRemovedSignal("Car"):Connect(function(m)
		Crash.smooth(m :: Model)
	end)
	Net.on("Crash", function(model: Model?, at: Vector3, hard: number)
		if model and model.PrimaryPart and model ~= State.driving then
			local out = at - model.PrimaryPart.Position
			show(model, at, out.Magnitude > 0.1 and out.Unit or V3(0, 1, 0), model.PrimaryPart.AssemblyLinearVelocity, hard)
		end
	end)
	-- your own car is made ready while you drive off, so the very first bump already bends it
	State.on("driving", function(model)
		if model then
			task.delay(2, function()
				if State.driving == model then
					ready(model)
				end
			end)
		end
	end)
	RunService.PreRender:Connect(scrape)
	-- cars that come into view later still get their dents
	task.spawn(function()
		while true do
			task.wait(1.5)
			for _, m in CollectionService:GetTagged("Car") do
				if m:GetAttribute("Dents") then
					local b = bent[m]
					if not b or not b.done then
						catchUp(m)
					end
				end
			end
		end
	end)
end

return Crash
