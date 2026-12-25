--[[
	CarFx: what every car looks and sounds like while it moves. Wheels, running lights, headlights, high beam, brake and
	reverse lights, indicators, sirens, engines, tyre smoke, dust, skid marks, damage smoke and the arm of the bucket
	truck. The lamps are parts of the car's own body. All of it is local to this device.
]]
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Gears = require(ReplicatedStorage.Shared.Gears)
local Motors = require(ReplicatedStorage.Shared.Motors)
local Audio = require(script.Parent.Audio)
local Drive = require(script.Parent.Drive)
local Engines = require(script.Parent.Engines)
local State = require(script.Parent.State)
local FEEL = Config.Feel

local V3 = Vector3.new
local rgb = Color3.fromRGB
local CarFx = {}
local cars: { [Model]: any } = {}

local WHITE, DIM = rgb(236, 244, 255), rgb(206, 212, 220)
local RED, DARKRED = rgb(255, 34, 28), rgb(116, 16, 14)
local AMBER, DARKAMBER = rgb(255, 160, 30), rgb(150, 92, 20)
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

local PALE = rgb(226, 228, 232)
-- what comes out of a hurt engine: how much, its color, how thin it is, how big a cloud gets, how long it lasts
local STAGES = {
	{ 7, rgb(232, 236, 240), 0.76, 3.4, 1.1 },
	{ 10, rgb(170, 172, 176), 0.68, 4.6, 1.5 },
	{ 13, rgb(104, 105, 109), 0.62, 5.6, 1.9 },
	{ 15, rgb(76, 76, 80), 0.6, 6.6, 2.3 },
	{ 15, rgb(62, 60, 60), 0.6, 8.5, 2.9 },
}
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"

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
		front = visual:FindFirstChild("LightF"), day = visual:FindFirstChild("LightD"), rear = visual:FindFirstChild("LightR"), side = visual:FindFirstChild("LightA"),
		white = visual:FindFirstChild("LightW"), blinkL = visual:FindFirstChild("BlinkL"), blinkR = visual:FindFirstChild("BlinkR"),
		boom = root:FindFirstChild("BoomJoint"), boom2 = root:FindFirstChild("Boom2Joint"), bucket = root:FindFirstChild("BucketJoint"), lift = 0,
		engine = model:GetAttribute("Engine") or "four",
	}
	for _, n in { "FL", "FR", "RL", "RR" } do
		local w = root:FindFirstChild("Wheel" .. n)
		local hub = root:FindFirstChild("Hub" .. n)
		if w and w:IsA("Weld") then
			c.welds[n] = { weld = w, pos = w.C0.Position, turn = w.C0.Rotation, hub = hub, front = n:sub(1, 1) == "F", side = w.C0.Position.X > 0 and 1 or -1, comp = 0 }
		end
	end
	for _, s in { "L", "R" } do
		local head, smoke = root:FindFirstChild("Head" .. s), root:FindFirstChild("Smoke" .. s)
		c["head" .. s] = head and head:FindFirstChild("Beam")
		c.power = c.power or c["head" .. s] and c["head" .. s].Brightness
		if smoke then
			c["smoke" .. s] = emitter(smoke, {
				Texture = SMOKE, Rate = 34, Lifetime = NumberRange.new(0.7, 1.3), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(35, 35),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 6.5) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.62), NumberSequenceKeypoint.new(1, 1) }),
				Color = ColorSequence.new(rgb(226, 228, 232)), RotSpeed = NumberRange.new(-60, 60), Rotation = NumberRange.new(0, 360), LightInfluence = 0.9, Acceleration = V3(0, 3, 0),
			})
			c["dust" .. s] = emitter(smoke, {
				Texture = SMOKE, Rate = 26, Lifetime = NumberRange.new(0.9, 1.7), Speed = NumberRange.new(3, 8), SpreadAngle = Vector2.new(40, 40),
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 9) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1) }),
				Color = ColorSequence.new(rgb(222, 196, 152)), RotSpeed = NumberRange.new(-40, 40), Rotation = NumberRange.new(0, 360), LightInfluence = 0.9, Acceleration = V3(0, 2, 0),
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
	-- a headlight that got a real hit is dark until the car is repaired
	local function lamps()
		c.out = {}
		for text in (model:GetAttribute("Dents") or ""):gmatch("[^;]+") do
			local n = text:split(",")
			if #n == 7 and (tonumber(n[7]) or 0) > 0.3 then
				for _, s in { "L", "R" } do
					local h = root:FindFirstChild("Head" .. s)
					if h and (V3(tonumber(n[1]) or 0, h.Position.Y, tonumber(n[3]) or 0) - h.Position).Magnitude < 2.8 then
						c.out[s] = true
					end
				end
			end
		end
	end
	model:GetAttributeChangedSignal("Dents"):Connect(lamps)
	lamps()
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
-- Which side blinks. The player's own switch counts; the county's own drivers do it by themselves
local function signalOf(model: Model, c: any, v: number): string?
	if model:GetAttribute("Wrecked") or (model:GetAttribute("Alarm") or 0) > workspace:GetServerTimeNow() then
		return "both"
	end
	local set = model:GetAttribute("Signal")
	if set then
		return set
	end
	if c.role and c.role ~= "runner" and math.abs(v) < 62 and math.abs(c.steer) > 0.2 then
		return c.steer < 0 and "L" or "R"
	end
	return nil
end

-- The arm of the bucket truck: turns, lifts and slides out until the bucket is next to what needs fixing
local function arm(c: any, dt: number)
	local goal = c.model:GetAttribute("Reach")
	local want = goal and 1 or 0
	if want == 0 and c.lift == 0 then
		return
	end
	c.lift = math.clamp(c.lift + math.sign(want - c.lift) * dt * 0.42, 0, 1)
	if math.abs(want - c.lift) < 0.005 then
		c.lift = want
	end
	if goal then
		c.reach = goal
	end
	if not c.reach then
		return
	end
	local pivot = c.model:GetAttribute("Boom")
	local to = c.root.CFrame:PointToObjectSpace(c.reach) - pivot
	local wide = math.sqrt(to.X * to.X + to.Z * to.Z)
	local t = c.lift * c.lift * (3 - 2 * c.lift)
	-- first up, then around, then out
	local pitch = math.clamp(math.atan2(to.Y + 0.8, wide), 0.12, 1.25) * math.min(1, t * 1.9)
	local yaw = math.atan2(to.X, to.Z) * math.clamp(t * 2.2 - 0.6, 0, 1)
	local out = math.clamp(to.Magnitude - 9.4 - 2.4, 0, 8.4) * math.clamp(t * 2.4 - 1.4, 0, 1)
	local turn = CFrame.new(pivot) * CFrame.Angles(0, yaw, 0)
	local rod = turn * CFrame.Angles(-pitch, 0, 0)
	c.boom.C0 = rod
	c.boom2.C0 = rod * CFrame.new(0, 0, out)
	c.bucket.C0 = CFrame.new((rod * CFrame.new(0, 0, 9.4 + out)).Position) * turn.Rotation * CFrame.new(0, 0, -9.4)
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
				for _, k in { "smokeL", "smokeR", "dustL", "dustR", "skidL", "skidR", "flame", "damage" } do
					if c[k] then
						c[k].Enabled = false
					end
				end
				if c.headL then
					c.headL.Enabled, c.headR.Enabled = false, false
				end
				if c.voice then
					Engines.hush(c.voice)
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
			local springs = not own and d < (c.role and 100 or 130) and not parked
			local most = Drive.room(c.r)
			local flat = (model:GetAttribute("Flat") or 0) > workspace:GetServerTimeNow() and 0.42 or 0
			c.soil = false
			for n, w in c.welds do
				local comp = 0
				if own then
					comp = Drive.comp[n]
				elseif springs then
					local up = cf.UpVector
					local p = w.hub.WorldPosition
					local hit = workspace:Raycast(p + up * 1.5, -up * (c.r + 2.4), ray)
					comp = hit and c.r + 1.5 - hit.Distance or -FEEL.Droop
					c.soil = c.soil or hit ~= nil and hit.Instance == workspace.Terrain
				end
				-- never higher than its arch and never lower than the spring reaches
				w.comp += (math.clamp(comp, -FEEL.Droop, most) - w.comp) * math.min(1, dt * (own and 45 or 20))
				-- a wheel that is pushed up leans in at the top, so it goes behind the fender and not through it
				local lean = w.side * (0.02 + math.max(w.comp, 0) * 0.28)
				w.weld.C0 = CFrame.new(w.pos + V3(-w.side * math.max(w.comp, 0) * 0.3, w.comp - flat, 0)) * CFrame.Angles(0, w.front and -math.clamp(c.steer, -0.5, 0.5) or 0, 0) * CFrame.Angles(0, 0, lean) * CFrame.Angles(-c.spin, 0, 0) * w.turn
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
		local high = on and model:GetAttribute("High") == true
		lamp(c.day, used and not parked, WHITE, DIM)
		lamp(c.front, on, WHITE, DIM)
		if c.headL then
			local beam = on and (own or d < 240)
			c.headL.Enabled = beam and not c.out.L
			c.headR.Enabled = beam and (own or d < 110) and not c.out.R
			if beam and c.high ~= high then
				c.high = high
				for _, l in { c.headL, c.headR } do
					l.Brightness = c.power * (high and 2.1 or 1)
					l.Range = (own or high) and 60 or 48
				end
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
		lamp(c.white, reversing and used, rgb(255, 255, 250), rgb(198, 200, 204))
		local signal = (used or (model:GetAttribute("Alarm") or 0) > workspace:GetServerTimeNow()) and signalOf(model, c, v) or nil
		lamp(c.blinkL, flash and (signal == "L" or signal == "both"), AMBER, DARKAMBER)
		lamp(c.blinkR, flash and (signal == "R" or signal == "both"), AMBER, DARKAMBER)
		if own and signal and c.tick ~= flash then
			c.tick = flash
			Audio.play("click", 0.35, flash and 0.75 or 0.62)
		end
		if c.boom then
			arm(c, dt)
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
				Audio.wail(c.siren, 0, false, 1)
			end
		end

		-- smoke and skids
		local sliding
		if own then
			sliding = (Drive.sliding or Drive.spin) and not Drive.offroad
		else
			sliding = not parked and not c.role and math.abs(vel:Dot(cf.RightVector)) > 17
		end
		local dusty = own and Drive.offroad and Drive.mph > 14 or not own and c.soil and math.abs(v) > 26
		for _, s in { "L", "R" } do
			if c["smoke" .. s] then
				c["dust" .. s].Enabled = dusty == true and d < 260
				if dusty then
					c["dust" .. s].Color = ColorSequence.new(root.Position.X > 1010 and root.Position.Z > -120 and rgb(222, 196, 152) or rgb(150, 138, 112))
				end
				c["smoke" .. s].Enabled = sliding == true and d < 260
				local tint = model:GetAttribute("SmokeColor") or PALE
				if c["tint" .. s] ~= tint then
					c["tint" .. s] = tint
					c["smoke" .. s].Color = ColorSequence.new(tint)
					c["smoke" .. s].LightEmission = tint == PALE and 0 or 0.35 -- a color has to shine a little or it looks like dirt
				end
				c["skid" .. s].Enabled = sliding == true and d < 200
			end
		end
		if c.flame then
			c.flame.Enabled = own and Drive.boosting or not own and model:GetAttribute("Nitro") == true
			local hot = model:GetAttribute("FlameColor")
			if c.hot ~= hot then
				c.hot = hot
				c.flame.Color = hot and ColorSequence.new(hot:Lerp(WHITE, 0.45), hot) or ColorSequence.new(rgb(120, 200, 255), rgb(60, 90, 255))
			end
		end
		if c.damage then
			-- first the radiator steams, then the smoke gets darker and thicker. What comes after that is in Blast
			local hp = model:GetAttribute("Hp") or 100
			local burning = model:GetAttribute("Burn") ~= nil or model:GetAttribute("Burnt") == true
			local stage = burning and 5 or hp <= 0 and 4 or hp < 18 and 3 or hp < 38 and 2 or hp < 58 and 1 or 0
			c.damage.Enabled = stage > 0 and d < 420
			if stage ~= c.stage then
				c.stage = stage
				if stage > 0 then
					local look = STAGES[stage]
					c.damage.Rate = look[1]
					c.damage.Color = ColorSequence.new(look[2])
					c.damage.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, look[3]), NumberSequenceKeypoint.new(1, 1) })
					c.damage.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, look[4]) })
					c.damage.Lifetime = NumberRange.new(look[5] * 0.6, look[5])
				end
			end
		end

		-- rainbow paint
		local body = model.Visual:FindFirstChild("Body")
		if body and body:GetAttribute("Holo") and d < 200 then
			body.Color = Color3.fromHSV((now * 0.12) % 1, 0.65, 1)
		end

		if used and (own or d < 190) then
			table.insert(heard, c)
		elseif c.voice then
			Engines.hush(c.voice)
		end
		local horn = model:GetAttribute("Horn")
		if horn and not c.horn then
			local m = Motors.of(model)
			c.horn = Audio.horn(m.horn, root, 260)
			c.horn.PlaybackSpeed = 0.94 + 0.06 * m.tune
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
			if c.voice and c.voice.near ~= own then
				Engines.drop(c.voice)
				c.voice = nil
			end
			if not c.voice then
				c.voice = Engines.voice(c.model, c.root, 210, own)
			end
			local load, bite, quick = 0, 0, 5
			if own then
				-- the foot, and what is left of it while the box changes gear
				c.rpm, bite = Drive.rpm, Drive.bite
				load, quick = (Drive.gas or 0) * Drive.pull, Drive.pull < 1 and 34 or 11
			else
				-- the same gearbox for everybody else, read from how fast the car moves
				local v = c.root.AssemblyLinearVelocity.Magnitude
				c.pace = (c.pace or v) + (v - (c.pace or v)) * math.min(1, dt * 6)
				c.box = c.box or Gears.new(Motors.of(c.model).box)
				Gears.step(c.box, math.clamp(c.pace / ((c.model:GetAttribute("Top") or 120) * Config.MPH), 0, 1), 0, false, dt)
				c.rpm = c.box.rpm
				load = (v > c.pace + 0.4 and 0.9 or v < c.pace - 0.6 and 0.15 or 0.55) * c.box.pull
			end
			c.load = (c.load or load) + (load - (c.load or load)) * math.min(1, dt * quick)
			Engines.rev(c.voice, c.rpm, c.load, bite, dt)
		elseif c.voice then
			Engines.hush(c.voice)
		end
	end
	table.sort(sirens, function(a, b)
		return a.d < b.d
	end)
	for i, c in sirens do
		if i <= 3 then
			local own = State.driving == c.model
			if not c.siren then
				local big = (c.model:GetAttribute("Height") or 0) > 5.4
				c.siren = Audio.siren(c.model:GetAttribute("Bar") == "rescue" and "rescue" or big and "sheriff" or "police", c.root)
			end
			-- fast right behind you, or while its driver leans on the horn
			local fast = c.model:GetAttribute("Horn") ~= nil or not own and c.d < 100 and State.heat() > 0
			Audio.wail(c.siren, own and 0.028 or 0.038, fast, dt) -- three of them are as loud as the music
		elseif c.siren then
			Audio.wail(c.siren, 0, false, dt)
		end
	end

	-- your own tyres
	local mine = State.driving and cars[State.driving]
	if mine then
		if not mine.squeal then
			mine.squeal = Audio.loop(Audio.tyres, mine.root, 160)
			mine.squeal.PlaybackRegionsEnabled = true
			mine.squeal.LoopRegion = Audio.tyresPart
		end
		local want = (Drive.sliding or Drive.spin) and not Drive.offroad and math.clamp(Drive.mph / 90, 0.15, 0.55) * 0.5 or 0
		mine.squeal.Volume += (want - mine.squeal.Volume) * math.min(1, dt * 9)

		-- the road under the wheels: louder and higher with speed, so slowing down can be heard
		if not mine.road then
			mine.road = Audio.loop(Audio.road, mine.root, 160)
			local tone = Instance.new("EqualizerSoundEffect")
			tone.LowGain, tone.MidGain, tone.HighGain = 2, -3, -14
			tone.Parent = mine.road
			-- a soft scrub when the brakes work hard. The same rubber as a skid, with the shriek taken out
			mine.scrub = Audio.loop(Audio.tyres, mine.root, 120)
			mine.scrub.PlaybackRegionsEnabled = true
			mine.scrub.LoopRegion = Audio.tyresPart
			mine.scrub.PlaybackSpeed = 0.55
			local dull = Instance.new("EqualizerSoundEffect")
			dull.LowGain, dull.MidGain, dull.HighGain = 0, -16, -40
			dull.Parent = mine.scrub
		end
		local pace = math.clamp(Drive.mph / 130, 0, 1)
		mine.road.Volume += ((pace ^ 1.3 * (Drive.offroad and 0.62 or 0.42)) - mine.road.Volume) * math.min(1, dt * 6)
		mine.road.PlaybackSpeed = 0.7 + pace * 0.75
		local hard = Drive.braking and not Drive.offroad and math.clamp((-Drive.push - 35) / 90, 0, 1) * math.clamp(Drive.mph / 45, 0, 1) or 0
		mine.scrub.Volume += (hard * 0.14 - mine.scrub.Volume) * math.min(1, dt * (hard > 0 and 7 or 4))
		mine.scrub.PlaybackSpeed = 0.42 + pace * 0.22
	end
	-- somebody who got out hears nothing of it any more
	for _, c in cars do
		if c.road and c ~= mine and c.road.Volume > 0 then
			c.road.Volume, c.scrub.Volume = 0, 0
			if c.squeal then
				c.squeal.Volume = 0
			end
		end
	end
end

-- the back wheels of a car on somebody's hook
local trailers = {}
local function trailing(dt: number)
	local eye = workspace.CurrentCamera.CFrame.Position
	for model, t in trailers do
		local root = t.root
		if not root.Parent then
			trailers[model] = nil
		elseif not root.Anchored and (root.Position - eye).Magnitude < 260 then
			t.spin = (t.spin + root.AssemblyLinearVelocity:Dot(root.CFrame.LookVector) / t.r * dt) % (math.pi * 2)
			for _, w in t.wheels do
				w.weld.C0 = CFrame.new(w.pos) * CFrame.Angles(-t.spin, 0, 0) * w.turn
			end
		end
	end
end
local function trailer(model: Model)
	local root = model.PrimaryPart or model:WaitForChild("Root", 8) :: any
	if not root then
		return
	end
	local t = { root = root, spin = 0, r = model:GetAttribute("WheelR") or 1.5, wheels = {} }
	for _, n in { "RL", "RR" } do
		local w = root:FindFirstChild("Wheel" .. n)
		if w and w:IsA("Weld") then
			table.insert(t.wheels, { weld = w, pos = w.C0.Position, turn = w.C0.Rotation })
		end
	end
	trailers[model] = t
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
	for _, m in CollectionService:GetTagged("Trailer") do
		task.spawn(trailer, m)
	end
	CollectionService:GetInstanceAddedSignal("Trailer"):Connect(trailer)
	RunService.PreRender:Connect(update)
	RunService.PreRender:Connect(trailing)
end

return CarFx
