--[[
	CarFx: what every car looks and sounds like while it moves. Wheels, headlights, brake and reverse lights,
	indicators, sirens, engines, tyre smoke, skid marks and damage smoke. All of it is local to this device.
]]
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Audio = require(script.Parent.Audio)
local Drive = require(script.Parent.Drive)
local State = require(script.Parent.State)

local V3 = Vector3.new
local rgb = Color3.fromRGB
local CarFx = {}
local cars: { [Model]: any } = {}

local WHITE, WARM, DIM = rgb(236, 244, 255), rgb(214, 220, 228), rgb(150, 156, 164)
local RED, DARKRED = rgb(255, 34, 28), rgb(116, 16, 14)
local AMBER, DARKAMBER = rgb(255, 160, 30), rgb(140, 84, 20)
local NEON, PLAIN = Enum.Material.Neon, Enum.Material.SmoothPlastic

local ray = RaycastParams.new()
ray.FilterType = Enum.RaycastFilterType.Include
ray.IgnoreWater = true

local function emitter(parent, o)
	local e = Instance.new("ParticleEmitter")
	for k, v in o do
		(e :: any)[k] = v
	end
	e.Enabled = false
	e.Parent = parent
	return e
end

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

local function smallLamp(root, name, cf, color)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = V3(0.62, 0.24, 0.12)
	p.Color = color
	p.Material = NEON
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Massless = false, false, false, false, true
	p.Transparency = 1
	p.CFrame = root.CFrame * cf
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = root, p
	w.Parent = p
	p.Parent = root
	return p
end

local function register(model: Model)
	if cars[model] then
		return
	end
	local root = model.PrimaryPart or model:WaitForChild("Root", 8)
	local visual = model:WaitForChild("Visual", 8)
	if not root or not visual or not model.Parent then
		return
	end
	local c = {
		model = model, root = root, welds = {}, spin = 0, role = model:GetAttribute("Role"), r = model:GetAttribute("WheelR") or 1.6,
		base = model:GetAttribute("WheelBase") or 11, lastV = 0, brake = 0, steer = 0, rpm = 0,
		front = visual:FindFirstChild("LightF"), rear = visual:FindFirstChild("LightR"), side = visual:FindFirstChild("LightA"),
		engine = model:GetAttribute("Engine") or "four",
	}
	for _, n in { "FL", "FR", "RL", "RR" } do
		local w = root:FindFirstChild("Wheel" .. n)
		local hub = root:FindFirstChild("Hub" .. n)
		if w and w:IsA("Weld") then
			c.welds[n] = { weld = w, pos = w.C0.Position, turn = w.C0.Rotation, hub = hub, front = n:sub(1, 1) == "F", comp = 0 }
		end
	end
	for _, s in { "L", "R" } do
		local head, tail, smoke = root:FindFirstChild("Head" .. s), root:FindFirstChild("Tail" .. s), root:FindFirstChild("Smoke" .. s)
		c["head" .. s] = head and head:FindFirstChild("Beam")
		if smoke then
			c["smoke" .. s] = emitter(smoke, {
				Texture = SMOKE, Rate = 34, Lifetime = NumberRange.new(0.7, 1.3), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(35, 35),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 6.5) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(1, 1) }),
				Color = ColorSequence.new(rgb(226, 228, 232)), RotSpeed = NumberRange.new(-60, 60), Rotation = NumberRange.new(0, 360), LightInfluence = 0.9, Acceleration = V3(0, 3, 0),
			})
			local x = smoke.Position
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			a.Position, b.Position = V3(x.X - 0.42, x.Y - 0.16, x.Z - 0.4), V3(x.X + 0.42, x.Y - 0.16, x.Z - 0.4)
			a.Parent, b.Parent = root, root
			local t = Instance.new("Trail")
			t.Attachment0, t.Attachment1 = a, b
			t.Color = ColorSequence.new(rgb(18, 18, 20))
			t.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.7, 0.55), NumberSequenceKeypoint.new(1, 1) })
			t.Lifetime = 5
			t.MinLength = 0.5
			t.LightInfluence = 1
			t.Enabled = false
			t.Parent = root
			c["skid" .. s] = t
		end
		-- reverse and indicator lamps, one per side
		if tail and head then
			local sign = s == "L" and -1 or 1
			local tp, hp = tail.Position, head.Position
			c["rev" .. s] = smallLamp(root, "Reverse" .. s, CFrame.new(tp.X - sign * 0.7, tp.Y - 0.42, tp.Z + 0.06), rgb(255, 255, 250))
			c["blinkR" .. s] = smallLamp(root, "BlinkR" .. s, CFrame.new(tp.X + sign * 0.35, tp.Y - 0.42, tp.Z + 0.02), AMBER)
			c["blinkF" .. s] = smallLamp(root, "BlinkF" .. s, CFrame.new(hp.X + sign * 0.5, hp.Y - 0.45, hp.Z - 0.35), AMBER)
		end
	end
	local mid = root:FindFirstChild("TailMid")
	c.glow = mid and mid:FindFirstChild("TailGlow")
	local ex = root:FindFirstChild("Exhaust")
	if ex then
		c.flame = emitter(ex, {
			Texture = FIRE, Rate = 90, Lifetime = NumberRange.new(0.08, 0.16), Speed = NumberRange.new(18, 30), EmissionDirection = Enum.NormalId.Front, SpreadAngle = Vector2.new(6, 6),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.3), NumberSequenceKeypoint.new(1, 0.2) }), Color = ColorSequence.new(rgb(120, 200, 255), rgb(60, 90, 255)), LightEmission = 1, LockedToPart = true,
		})
	end
	local hood = root:FindFirstChild("HeadL")
	if hood then
		local at = Instance.new("Attachment")
		at.Name = "Hood"
		at.Position = V3(0, hood.Position.Y + 0.7, hood.Position.Z + 2.2)
		at.Parent = root
		c.damage = emitter(at, {
			Texture = SMOKE, Rate = 16, Lifetime = NumberRange.new(0.9, 1.7), Speed = NumberRange.new(4, 8), SpreadAngle = Vector2.new(18, 18),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9), NumberSequenceKeypoint.new(1, 5) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) }), Color = ColorSequence.new(rgb(70, 72, 78)), LightInfluence = 0.9,
		})
	end
	local bar = model:FindFirstChild("LightBar")
	if bar then
		c.lensA, c.lensB = bar:FindFirstChild("LensA"), bar:FindFirstChild("LensB")
	end
	cars[model] = c
end

local function forget(model: Model)
	cars[model] = nil
end

local function lamp(part: BasePart?, on: boolean, bright: Color3, dark: Color3)
	if part and (part.Material == NEON) ~= on then
		part.Material = on and NEON or PLAIN
		part.Color = on and bright or dark
	end
end
local function show(part: BasePart?, on: boolean)
	if part then
		local t = on and 0 or 1
		if part.Transparency ~= t then
			part.Transparency = t
		end
	end
end

local function update(dt: number)
	local eye = workspace.CurrentCamera.CFrame.Position
	local clock = Lighting.ClockTime
	local dark = clock < 6.4 or clock > 18
	local now = os.clock()
	local flash = now * 2.6 % 1 < 0.5
	local strobe = math.floor(now * 9) % 4
	ray.FilterDescendantsInstances = { workspace:FindFirstChild("Map"), workspace.Terrain }
	local heard, sirens = {}, {}

	for model, c in cars do
		local root = c.root
		if not root.Parent then
			cars[model] = nil
			continue
		end
		local d = (root.Position - eye).Magnitude
		c.d = d
		if d > 520 then
			if not c.asleep then
				c.asleep = true
				for _, k in { "smokeL", "smokeR", "skidL", "skidR", "flame", "damage" } do
					if c[k] then
						c[k].Enabled = false
					end
				end
				if c.headL then
					c.headL.Enabled, c.headR.Enabled = false, false
				end
				if c.sound then
					c.sound.Volume = 0
				end
			end
			continue
		end
		c.asleep = false
		local own = State.driving == model
		local cf = root.CFrame
		local vel = root.AssemblyLinearVelocity
		local v = vel:Dot(cf.LookVector)
		local parked = root.Anchored

		-- wheels
		if d < 300 and not (parked and c.still) then
			c.still = parked
			c.spin = (c.spin + v / c.r * dt) % (math.pi * 2)
			local steer
			if own then
				steer = Drive.steer
			else
				local yaw = -root.AssemblyAngularVelocity:Dot(cf.UpVector)
				steer = math.clamp(math.atan(yaw * c.base / math.max(math.abs(v), 14)), -0.6, 0.6)
			end
			c.steer += (steer - c.steer) * math.min(1, dt * 12)
			local springs = not own and not c.role and d < 130 and not parked
			for n, w in c.welds do
				local comp = 0
				if own then
					comp = Drive.comp[n]
				elseif springs then
					local up = cf.UpVector
					local p = w.hub.WorldPosition
					local hit = workspace:Raycast(p + up * 1.5, -up * (c.r + 2.4), ray)
					comp = hit and math.clamp(c.r + 1.5 - hit.Distance, -0.5, 0.9) or -0.45
				end
				w.comp += (math.clamp(comp, -0.45, 0.75) - w.comp) * math.min(1, dt * 22)
				w.weld.C0 = CFrame.new(w.pos + V3(0, w.comp, 0)) * CFrame.Angles(0, w.front and -c.steer or 0, 0) * CFrame.Angles(-c.spin, 0, 0) * w.turn
			end
		end

		-- lights
		local decel = (c.lastV - v) / math.max(dt, 0.001)
		c.lastV = v
		c.brake = decel > 16 and v > 3 and 0.22 or math.max(0, c.brake - dt)
		local braking = own and Drive.braking or not own and c.brake > 0
		local reversing = own and Drive.reverse or not own and v < -2
		local on = model:GetAttribute("Lights") == true or c.role ~= nil and dark
		local used = own or c.role ~= nil or model:GetAttribute("Driver") ~= nil
		on = on and used
		lamp(c.front, on or own and used, WHITE, DIM)
		if c.headL then
			local beam = on and (own or d < 240)
			c.headL.Enabled = beam
			c.headR.Enabled = beam and (own or d < 110)
			if own and beam then
				c.headL.Range, c.headR.Range = 60, 60
			end
		end
		local bright = braking
		lamp(c.rear, on or bright, RED, DARKRED)
		if c.rear and c.rear.Material == NEON then
			c.rear.Color = bright and rgb(255, 56, 44) or rgb(176, 20, 18)
		end
		if c.glow then
			c.glow.Enabled = (on or bright or reversing) and d < 160
			c.glow.Brightness = reversing and 1.4 or bright and 2.2 or 0.7
			c.glow.Color = reversing and not bright and WHITE or RED
		end
		show(c.revL, reversing and used)
		show(c.revR, reversing and used)
		local signal = used and math.abs(v) < 62 and math.abs(c.steer) > 0.2 and (c.steer < 0 and "L" or "R") or nil
		if model:GetAttribute("Wrecked") or (model:GetAttribute("Alarm") or 0) > workspace:GetServerTimeNow() then
			signal = "both"
		end
		for _, s in { "L", "R" } do
			local b = flash and (signal == s or signal == "both") or false
			show(c["blinkF" .. s], b)
			show(c["blinkR" .. s], b)
		end
		lamp(c.side, on, AMBER, DARKAMBER)

		-- light bar
		if c.lensA then
			local s = model:GetAttribute("Siren")
			local a, b = s and strobe < 2, s and strobe >= 2
			for _, q in { { c.lensA, a }, { c.lensB, b } } do
				if (q[1].Material == NEON) ~= (q[2] == true) then
					q[1].Material = q[2] and NEON or PLAIN
					q[1].Glow.Enabled = q[2] == true and d < 260
				end
			end
			if s and model:GetAttribute("Bar") ~= "amber" then
				table.insert(sirens, c)
			elseif c.siren then
				c.siren.Volume = 0
			end
		end

		-- smoke and skids
		local sliding
		if own then
			sliding = Drive.sliding and not Drive.offroad
		else
			sliding = not parked and not c.role and math.abs(vel:Dot(cf.RightVector)) > 17
		end
		for _, s in { "L", "R" } do
			if c["smoke" .. s] then
				c["smoke" .. s].Enabled = sliding == true and d < 260
				c["skid" .. s].Enabled = sliding == true and d < 200
			end
		end
		if c.flame then
			c.flame.Enabled = own and Drive.boosting or not own and model:GetAttribute("Nitro") == true
		end
		if c.damage then
			local hp = model:GetAttribute("Hp") or 100
			c.damage.Enabled = hp < 45 and d < 260
			if hp < 45 then
				c.damage.Rate = hp <= 0 and 26 or 10
			end
		end

		-- rainbow paint
		local body = model.Visual:FindFirstChild("Body")
		if body and body:GetAttribute("Holo") and d < 200 then
			body.Color = Color3.fromHSV((now * 0.12) % 1, 0.65, 1)
		end

		if used and (own or d < 190) then
			table.insert(heard, c)
		elseif c.sound then
			c.sound.Volume = 0
		end
		local horn = model:GetAttribute("Horn")
		if horn and not c.horn then
			c.horn = Audio.loop(Audio.horn, root, 260)
			c.horn.Volume = 0.55
			c.horn.PlaybackSpeed = c.base > 14 and 0.55 or 1
		elseif not horn and c.horn then
			c.horn:Destroy()
			c.horn = nil
		end
	end

	-- only the closest few engines and sirens make noise
	table.sort(heard, function(a, b)
		return a.d < b.d
	end)
	for i, c in heard do
		local own = State.driving == c.model
		if i <= 7 or own then
			local e = Audio.engines[c.engine] or Audio.engines.four
			if not c.sound then
				c.sound = Audio.loop(e.id, c.root, 210)
			end
			local rpm
			if own then
				rpm = Drive.rpm
			else
				local top = (c.model:GetAttribute("Top") or 120) * Config.MPH
				local r = math.clamp(c.root.AssemblyLinearVelocity.Magnitude / top, 0, 1)
				local g = math.clamp(math.ceil(r ^ 0.78 * 6), 1, 6)
				local lo, hi = ((g - 1) / 6) ^ (1 / 0.78), (g / 6) ^ (1 / 0.78)
				rpm = (g == 1 and 0 or 0.36) + math.clamp((r - lo) / (hi - lo), 0, 1) * (g == 1 and 1 or 0.64)
			end
			c.rpm += (rpm - c.rpm) * math.min(1, dt * 9)
			c.sound.PlaybackSpeed = e.low + (e.high - e.low) * c.rpm
			local loud = own and 0.55 + 0.45 * (Drive.gas or 0) or 0.75
			c.sound.Volume = e.volume * loud * (0.55 + 0.45 * c.rpm)
		elseif c.sound then
			c.sound.Volume = 0
		end
	end
	table.sort(sirens, function(a, b)
		return a.d < b.d
	end)
	for i, c in sirens do
		if i <= 3 then
			if not c.siren then
				c.siren = Audio.loop(Audio.siren, c.root, 420)
				c.siren.TimePosition = math.random() * 40
			end
			c.siren.Volume = State.driving == c.model and 0.16 or 0.3
		elseif c.siren then
			c.siren.Volume = 0
		end
	end

	-- your own tyres
	local mine = State.driving and cars[State.driving]
	if mine then
		if not mine.squeal then
			mine.squeal = Audio.loop(Audio.tyres, mine.root, 160)
			mine.squeal.PlaybackRegionsEnabled = true
			mine.squeal.LoopRegion = NumberRange.new(1.2, 3.4)
		end
		local want = Drive.sliding and not Drive.offroad and math.clamp(Drive.mph / 90, 0.15, 0.55) or 0
		mine.squeal.Volume += (want - mine.squeal.Volume) * math.min(1, dt * 9)
	end
end

function CarFx.get(model: Model)
	return cars[model]
end

function CarFx.start()
	for _, m in CollectionService:GetTagged("Car") do
		task.spawn(register, m)
	end
	CollectionService:GetInstanceAddedSignal("Car"):Connect(register)
	CollectionService:GetInstanceRemovedSignal("Car"):Connect(forget)
	RunService.PreRender:Connect(update)
end

return CarFx
