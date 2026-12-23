--[[
	Drive: how a car feels. Four springs that look for the road, tyres with a real grip curve, a gearbox that takes a
	breath between gears, sand that slows you down, the light switches, a chase camera, nitro and the style combo.
	Runs only for the car this player is driving.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Gears = require(Shared.Gears)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Audio = require(script.Parent.Audio)
local State = require(script.Parent.State)

local V3 = Vector3.new
local MPH = Config.MPH
local K = Enum.KeyCode
local me = Players.LocalPlayer

local Drive = {}
Drive.touch = { left = false, right = false, gas = false, brake = false, hand = false, nitro = false } -- set by the on-screen pedals
Drive.mph = 0
Drive.gear = "N"
Drive.rpm = 0
Drive.nitro = 60
Drive.boosting = false
Drive.steer = 0
Drive.slip = 0
Drive.braking = false
Drive.reverse = false
Drive.spin = false -- driven wheels turning faster than the road
Drive.push = 0 -- speeding up is above zero, slowing down below, in studs per second per second
Drive.frozen = false -- true during a race countdown
Drive.aim = false -- true while a gun is out, the camera then follows the mouse
Drive.combo = { score = 0, mult = 1, label = "", left = 0 }
Drive.comp = { FL = 0, FR = 0, RL = 0, RR = 0 } -- spring travel for the wheel pictures

local car: any = nil
local SAG = 0.5
-- Tyres grip best at a small angle to the way they travel and let go gently past it
local PEAK, LOOSE = 0.15, 0.7
local function hold(angle: number, sporty: number): number
	local t = math.clamp((angle - PEAK) / (LOOSE - PEAK), 0, 1)
	return 1 - t * t * (3 - 2 * t) * sporty
end
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.IgnoreWater = true

-- ------------------------------------------------------------ input

local function typing(): boolean
	return UserInputService:GetFocusedTextBox() ~= nil
end

local function readInput()
	if Drive.frozen then
		return 0, 0, 0, true, false
	end
	local t = Drive.touch
	local gas, brake, steer, hand, nitro = 0, 0, 0, false, false
	if not typing() then
		local function down(k)
			return UserInputService:IsKeyDown(k)
		end
		if down(K.W) or down(K.Up) then
			gas = 1
		end
		if down(K.S) or down(K.Down) then
			brake = 1
		end
		if down(K.A) or down(K.Left) then
			steer -= 1
		end
		if down(K.D) or down(K.Right) then
			steer += 1
		end
		hand = down(K.Space)
		nitro = down(K.LeftShift)
	end
	if UserInputService.GamepadEnabled then
		for _, i in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if i.KeyCode == K.ButtonR2 then
				gas = math.max(gas, i.Position.Z)
			elseif i.KeyCode == K.ButtonL2 then
				brake = math.max(brake, i.Position.Z)
			elseif i.KeyCode == K.Thumbstick1 and math.abs(i.Position.X) > 0.12 then
				steer = i.Position.X
			elseif i.KeyCode == K.ButtonX then
				hand = hand or i.UserInputState == Enum.UserInputState.Begin
			elseif i.KeyCode == K.ButtonA then
				nitro = nitro or i.UserInputState == Enum.UserInputState.Begin
			end
		end
	end
	if t.gas then
		gas = 1
	end
	if t.brake then
		brake = 1
	end
	if t.left then
		steer = -1
	elseif t.right then
		steer = 1
	end
	return gas, brake, math.clamp(steer, -1, 1), hand or t.hand, nitro or t.nitro
end

-- ------------------------------------------------------------ style

local combo = Drive.combo
local function addStyle(points: number, label: string, kind: string)
	if combo.kinds == nil or combo.left <= 0 then
		combo.kinds = {}
		combo.score = 0
		combo.mult = 1
	end
	if not combo.kinds[kind] then
		combo.kinds[kind] = true
		local n = 0
		for _ in combo.kinds do
			n += 1
		end
		combo.mult = 1 + (n - 1) * 0.5
	end
	combo.score += points
	combo.label = label
	combo.left = 1.7
end

local function bank()
	local total = combo.score * combo.mult
	if total >= 250 then
		Net.send("Style", math.floor(total))
		State.fire("styleBank", math.floor(total))
	end
	combo.score, combo.mult, combo.kinds, combo.label = 0, 1, nil, ""
end

function Drive.dropCombo()
	if combo.score > 300 then
		State.fire("styleLost")
	end
	combo.score, combo.mult, combo.kinds, combo.left, combo.label = 0, 1, nil, 0, ""
end

-- ---------------------------------------------------------- physics

local function setup(model: Model)
	local root = model.PrimaryPart :: BasePart
	local c = {
		model = model, root = root, mass = root.AssemblyMass, wheels = {}, air = 0, flipped = 0, lastVel = Vector3.zero, near = {},
		base = model:GetAttribute("WheelBase"), hubY = model:GetAttribute("HubY"),
	}
	for _, name in { "FL", "FR", "RL", "RR" } do
		local hub = root:FindFirstChild("Hub" .. name) :: Attachment
		local f = Instance.new("VectorForce")
		f.Name = "Tyre" .. name
		f.Attachment0 = hub
		f.RelativeTo = Enum.ActuatorRelativeTo.World
		f.ApplyAtCenterOfMass = false
		f.Force = Vector3.zero
		f.Parent = root
		c.wheels[name] = { hub = hub, force = f, front = name:sub(1, 1) == "F", r = hub:GetAttribute("Radius") }
	end
	local t = Instance.new("Torque")
	t.Name = "Assist"
	t.Attachment0 = root:FindFirstChild("Mass") :: Attachment
	t.RelativeTo = Enum.ActuatorRelativeTo.World
	t.Torque = Vector3.zero
	t.Parent = root
	c.torque = t
	return c
end

-- ---------------------------------------------------------- on the hook

-- A towed car is a trailer. A ball joint holds its nose, it rolls on its own back wheels and nothing steers it: it cuts
-- corners, swings wide when it is pushed, shoves the truck under braking and holds it back when you speed up.
local function uncouple(c)
	for _, w in c.tow and c.tow.wheels or {} do
		w.force:Destroy()
	end
	if c.tow then
		c.tow.stiff:Destroy()
	end
	c.tow = nil
end

local function couple(c)
	local load = c.model:FindFirstChild("Towed")
	local root = load and load:FindFirstChild("Coupling") and load.PrimaryPart
	if c.tow and c.tow.root == root then
		return c.tow
	end
	uncouple(c)
	if not root then
		return nil
	end
	local t = { root = root, wheels = {}, hubY = load:GetAttribute("HubY"), len = load:GetAttribute("Length") or 19 }
	local nose = root:FindFirstChild("Nose")
	if not nose then
		return nil
	end
	for _, name in { "RL", "RR" } do
		local hub = root:FindFirstChild("Hub" .. name) :: Attachment
		local f = Instance.new("VectorForce")
		f.Name = "Roll" .. name
		f.Attachment0 = hub
		f.RelativeTo = Enum.ActuatorRelativeTo.World
		f.ApplyAtCenterOfMass = false
		f.Force = Vector3.zero
		f.Parent = root
		table.insert(t.wheels, { hub = hub, force = f, r = hub:GetAttribute("Radius") or 1.5 })
		-- how much of its weight sits on the back wheels, the rest hangs on the hook
		t.share = math.abs(nose.Position.Z) / (math.abs(nose.Position.Z) + hub.Position.Z)
	end
	-- the hook is not a perfect ball: it takes the edge off every swing, so the load feels heavy instead of nervous
	local stiff = Instance.new("Torque")
	stiff.Name = "Stiff"
	stiff.Attachment0 = nose
	stiff.RelativeTo = Enum.ActuatorRelativeTo.World
	stiff.Torque = Vector3.zero
	stiff.Parent = root
	t.stiff = stiff
	c.tow = t
	return t
end

local function roll(c, parked: boolean)
	local t = couple(c)
	if not t then
		return
	end
	local root = t.root
	if root.Anchored then
		for _, w in t.wheels do
			w.force.Force = Vector3.zero
		end
		t.stiff.Torque = Vector3.zero
		return
	end
	local cf = root.CFrame
	local up, fwd = cf.UpVector, cf.LookVector
	local half, g = root.AssemblyMass / 2, workspace.Gravity
	local swing = (root.AssemblyAngularVelocity - c.root.AssemblyAngularVelocity):Dot(up)
	t.stiff.Torque = up * (-swing * half * 2 * t.len * t.len / 12 * 3.2)
	local weight = half * g * t.share
	local k = weight / SAG
	local damp = 2 * math.sqrt(k * half) * 0.45
	local reach = t.hubY + SAG
	for _, w in t.wheels do
		local at = w.hub.WorldPosition
		local ball = w.r * 0.75
		local hit = workspace:Spherecast(at + up * 2.2, ball, -up * (reach + 2.2 - ball), params)
		if hit then
			local pv = root:GetVelocityAtPosition(at)
			local n = hit.Normal:Dot(up) > 0.9 and hit.Normal or up
			local load = math.clamp(k * (reach + 2.2 - ball - hit.Distance) - damp * pv:Dot(up), 0, weight * 4)
			local dir = (fwd - n * fwd:Dot(n)).Unit
			local side = dir:Cross(n)
			local vl, vs = pv:Dot(dir), pv:Dot(side)
			local loose = hit.Instance == workspace.Terrain
			local most = math.max(load, weight * 0.35) * (loose and 0.75 or 0.95)
			local fy = math.clamp(-vs * half * 9, -most, most)
			local fx = -math.sign(vl) * math.min(math.abs(vl) * half * 6, half * (parked and 24 or loose and 7 or 2.4))
			w.force.Force = n * load + dir * (fx + half * g * dir.Y * (parked and 1 or 0.93)) + side * (fy + half * g * side.Y * n.Y * 0.93)
		else
			w.force.Force = Vector3.zero
		end
	end
end

local function clear(c)
	uncouple(c)
	for _, w in c.wheels do
		w.force:Destroy()
	end
	c.torque:Destroy()
end

local function step(dt: number)
	local c = car
	if not c or not c.root.Parent then
		return
	end
	local root, model = c.root, c.model
	local gas, brake, steerIn, hand, nitro = readInput()
	if root.Anchored then
		for _, w in c.wheels do
			w.force.Force = Vector3.zero
		end
		Drive.mph = 0
		return
	end
	local cf = root.CFrame
	local up, fwd, right = cf.UpVector, cf.LookVector, cf.RightVector
	local vel, ang = root.AssemblyLinearVelocity, root.AssemblyAngularVelocity
	local mass, g = root.AssemblyMass, workspace.Gravity
	local v = vel:Dot(fwd)
	local flat = Util.flat(vel)
	local speed = flat.Magnitude

	-- numbers for this car
	local wrecked = model:GetAttribute("Wrecked")
	local top = (model:GetAttribute("Top") or 100) * MPH
	local pull = 60 * MPH / (model:GetAttribute("Zero") or 5) * 1.3
	local grip = model:GetAttribute("Grip") or 1
	local slide = model:GetAttribute("Slide") or 0.4
	local dirt = model:GetAttribute("Dirt") or 0
	local axle = model:GetAttribute("Drive") or "R"
	if wrecked then
		top, pull = 32 * MPH, pull * 0.4
	end
	local popped = (model:GetAttribute("Flat") or 0) > workspace:GetServerTimeNow()
	if popped then
		top, pull, grip = top * 0.5, pull * 0.7, grip * 0.6
	end

	-- nitro
	Drive.boosting = nitro and gas > 0.1 and Drive.nitro > 1 and not wrecked and v > 5
	if Drive.boosting then
		Drive.nitro = math.max(0, Drive.nitro - dt * 26)
		pull *= 1.7
		top *= 1.13
	else
		Drive.nitro = math.min(100, Drive.nitro + dt * 2.5)
	end
	if Drive.boosting ~= c.wasBoosting then
		c.wasBoosting = Drive.boosting
		Net.send("Nitro", Drive.boosting)
		if Drive.boosting then
			Audio.play("nitro")
		end
	end

	-- steering gets calmer with speed
	local ease = math.clamp(math.abs(v) / (240 * MPH), 0, 1) ^ 0.55
	local lock = math.rad(Util.lerp(37, 6.2, ease))
	local slip = speed > 9 and math.atan2(flat:Dot(right), math.abs(flat:Dot(fwd))) or 0
	Drive.slip = slip
	if math.abs(slip) > 0.14 and v > 0 then
		lock *= 1 + math.min(math.abs(slip) * 2.2, 1.6)
	end
	local target = steerIn * lock
	if popped then
		target += math.sin(os.clock() * 13) * 0.035 * math.min(1, speed / 60)
	end
	if math.abs(slip) > 0.1 and v > 10 then
		target += slip * 0.55 -- front wheels look where the car is going
	end
	Drive.steer = Util.approach(Drive.steer, math.clamp(target, -0.85, 0.85), dt * (steerIn == 0 and 4.2 or 2.9))
	local steer = Drive.steer

	local drifting = hand or (math.abs(slip) > 0.2 and gas > 0.2 and speed > 34)
	local rearGrip = hand and Util.lerp(0.62, 0.4, slide) or drifting and Util.lerp(1.02, 0.66, slide) or 1.12
	local reverse = brake > 0.1 and v < 3 and gas < 0.1
	local braking = brake > 0.1 and not reverse
	Drive.braking, Drive.reverse = braking or (hand and speed > 6), reverse and v < 1

	local grounded, offroad = 0, 0
	local weight = mass * g / 4
	local k = weight / SAG
	local damp = 2 * math.sqrt(k * mass / 4) * 0.62
	-- slow devices take bigger steps, stiff springs would shake there
	local soft = math.clamp(1 / 50 / dt, 0.45, 1)
	damp *= soft
	-- between two gears the engine lets go for a moment
	c.shift = math.max(0, (c.shift or 0) - dt)
	if c.shift > 0 then
		pull *= 0.55
	end
	local spinning = false
	-- feet off the pedals and stopped: it stays put, also on a slope
	local parked = gas < 0.05 and not reverse and speed < 3
	local ground = Vector3.zero
	local fcf = CFrame.fromAxisAngle(up, -steer)
	local driven = axle == "A" and 4 or 2
	for name, w in c.wheels do
		local hubPos = w.hub.WorldPosition
		local reach = c.hubY + SAG
		-- a ball instead of a thin ray, so the wheel rolls over a kerb instead of jumping up it
		local ball = w.r * 0.75
		local hit = workspace:Spherecast(hubPos + up * 2.2, ball, -up * (reach + 2.2 - ball), params)
		if hit then
			grounded += 1
			local comp = reach + 2.2 - ball - hit.Distance
			Drive.comp[name] = comp - SAG
			local pv = root:GetVelocityAtPosition(hubPos)
			local n = hit.Normal:Dot(up) > 0.9 and hit.Normal or up
			ground += n
			-- softer when a bump pushes the wheel up, firmer when the car comes back down
			local rise = pv:Dot(up)
			local load = k * comp - damp * (rise < 0 and 0.72 or 1.3) * rise
			if comp > SAG * 2.1 then
				load += (comp - SAG * 2.1) * k * 3
			end
			load = math.clamp(load, 0, weight * 4.5)
			local dir = w.front and fcf:VectorToWorldSpace(fwd) or fwd
			dir = (dir - n * dir:Dot(n)).Unit
			local side = dir:Cross(n)
			local vl, vs = pv:Dot(dir), pv:Dot(side)
			local mu = grip * (w.front and 1.12 or rearGrip)
			if hit.Instance == workspace.Terrain then
				offroad += 1
				mu *= Util.lerp(0.8, 1, dirt)
			end
			-- twice the weight on a tyre is a bit less than twice the grip, so the outside wheels give up first
			local most = mu * math.max(load, weight * 0.35) * math.clamp(1.09 - 0.09 * load / weight, 0.8, 1.06)
			local angle = math.abs(vl) + math.abs(vs) > 6 and math.atan2(math.abs(vs), math.abs(vl)) or 0
			local side_ = most * hold(angle, w.front and 0.1 or Util.lerp(0.1, 0.24, slide))
			local fy = math.clamp(-vs * mass / 4 * 13, -side_, side_)
			local fx = 0
			if hit.Instance == workspace.Terrain then
				-- loose ground drags on the wheels
				fx -= vl * mass / 4 * Util.lerp(0.22, 0.05, dirt)
			end
			local pulls = axle == "A" or (axle == "F") == w.front
			if gas > 0.05 and pulls then
				local ratio = math.clamp(v / (top * (offroad > 0 and Util.lerp(0.7, 0.95, dirt) or 1)), 0, 1.2)
				-- low gears pull harder, and harder still uphill
				local low = 1 + (0.7 + math.clamp(dir.Y, 0, 0.4) * 3) * math.clamp(1 - ratio * 2.2, 0, 1)
				local push = v < -4 and 1.6 or math.max(0, 1 - ratio ^ 2.2) * low
				fx += gas * mass * pull * push / driven
			elseif reverse and pulls then
				fx -= brake * mass * 34 * math.max(0, 1 + v / (34 * MPH)) / driven
			end
			if braking then
				-- more brake at the front, where the weight goes
				fx -= math.sign(vl) * math.min(math.abs(vl) * mass / 4 * 10, brake * mass / 4 * (w.front and 124 or 84) * (model:GetAttribute("Brake") or 1))
			elseif gas < 0.05 and not reverse then
				fx -= math.sign(vl) * math.min(math.abs(vl) * mass / 4 * (parked and 24 or 4), mass / 4 * (parked and 30 or 9))
			end
			if hand and not w.front then
				fx = -math.sign(vl) * math.min(math.abs(vl) * mass / 4 * 8, mass / 4 * 46)
			end
			local total = math.sqrt(fx * fx + fy * fy)
			if total > most * 1.15 then
				local s = most * 1.15 / total
				if pulls and gas > 0.5 and math.abs(fx) > most * 0.98 and v < 90 then
					spinning = true
				end
				fx *= s
				fy *= s
			end
			-- hills: real gravity is far stronger than a car's engine at this scale, so the slope is mostly
			-- carried for the driver. Up still feels slower than flat, down still feels faster.
			local hill = mass / 4 * g * dir.Y
			w.force.Force = (c.tow and n or up) * load + dir * (fx + hill * (parked and 1 or dir.Y * v > 0 and 1.02 or 0.85)) + side * (fy + mass / 4 * g * side.Y * n.Y * (parked and 1 or 0.9))
		else
			Drive.comp[name] = Util.approach(Drive.comp[name], -SAG, dt * 4)
			w.force.Force = Vector3.zero
		end
	end
	Drive.offroad = offroad >= 3
	Drive.spin = spinning
	roll(c, parked)

	-- a helping hand: turns the nose the way you steer, and keeps the wheels down in the air
	local assist = Vector3.zero
	if grounded >= 2 then
		c.air = 0
		local want = v * math.tan(steer) / c.base
		local most = grip * g * 0.95 / math.max(speed, 20)
		want = math.clamp(want, -most * 1.5, most * 1.5)
		local gain = drifting and 52 or 105
		assist = up * ((-want - ang:Dot(up)) * mass * gain)
		-- keeps the body level with the road: no rolling over in corners or on kerbs
		local level = ground.Magnitude > 0.1 and ground.Unit or up
		local flatSpin = ang - up * ang:Dot(up)
		-- loose enough to lean into corners, tight enough to stay on its wheels
		assist += (up:Cross(level) * 190 - flatSpin * 15) * mass
		-- sits back under power and dips its nose when braking, tall cars more than low ones
		c.push = (c.push or 0) + ((v - (c.lastV or v)) / dt - (c.push or 0)) * math.min(1, dt * 7)
		Drive.push = c.push
		local tall = math.clamp((model:GetAttribute("Height") or 5) / 5, 0.7, 1.5)
		assist += right * (mass * 460 * tall * math.clamp(c.push / 48, -1, 1))
		-- pressed onto the road at speed
		root:ApplyImpulse(-up * mass * math.min(speed * speed * 0.00042, 38) * dt)
	else
		c.air += dt
		local axis = up:Cross(V3(0, 1, 0))
		assist = (axis * 190 - ang * 26 + right * (gas - brake) * -14 + V3(0, -steerIn * 34, 0)) * mass
	end
	c.torque.Torque = assist

	-- upside down for a while: put it back on its wheels
	-- full throttle and going nowhere: offer the way out
	if (gas > 0.5 or brake > 0.5) and speed < 4 and not Drive.frozen then
		c.pinned = (c.pinned or 0) + dt
		if c.pinned > 2 then
			c.pinned = -4
			State.fire("stuck")
		end
	else
		c.pinned = math.max(0, (c.pinned or 0) - dt * 2)
	end
	if up.Y < 0.25 and speed < 14 then
		c.flipped += dt
		if c.flipped > 1.5 then
			c.flipped = 0
			local look = Util.flat(fwd)
			look = look.Magnitude > 0.1 and look.Unit or V3(0, 0, -1)
			-- what hangs on the hook turns over together with the truck
			local load = c.tow and c.tow.root
			local behind = load and cf:ToObjectSpace(load.CFrame)
			root.CFrame = CFrame.lookAt(root.Position + V3(0, 3, 0), root.Position + V3(0, 3, 0) + look)
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			if load then
				load.CFrame = root.CFrame * behind
				load.AssemblyLinearVelocity = Vector3.zero
				load.AssemblyAngularVelocity = Vector3.zero
			end
		end
	else
		c.flipped = 0
	end

	-- an indicator switches itself off after the corner
	local signal = model:GetAttribute("Signal")
	if signal == "L" or signal == "R" then
		local turned = signal == "L" and -steer or steer
		if turned > 0.16 then
			c.turned = signal
		elseif c.turned == signal and math.abs(steer) < 0.05 then
			c.turned = nil
			Net.send("Blinker", "")
		end
	else
		c.turned = nil
	end

	-- crashes
	local hitBy = (c.lastVel - vel).Magnitude
	if hitBy > 34 and c.lastVel.Magnitude > 24 and os.clock() > (c.quiet or 0) then
		c.quiet = os.clock() + 0.35
		Audio.at("crash", root.Position, math.clamp(hitBy / 90, 0.35, 1.2), 1.1 - math.min(hitBy / 400, 0.3))
		State.fire("crash", hitBy)
		Drive.shake = math.min(hitBy / 60, 1.4)
		if hitBy > 55 then
			Drive.dropCombo()
		end
	end
	c.lastVel = vel
	c.lastV = v

	-- gears: the dial, the sound, and a short breath when the box changes up
	local ratio = math.clamp(math.abs(v) / math.max(top, 1), 0, 1.1)
	c.box = c.box or Gears.new()
	if Gears.step(c.box, ratio, gas, gas > 0.1 and (grounded < 2 or spinning), dt) and gas > 0.4 and grounded >= 2 and model:GetAttribute("Engine") ~= "volt" then
		c.shift = 0.16
	end
	Drive.rpm = c.box.rpm
	Drive.gear = Drive.reverse and "R" or speed < 2 and gas < 0.05 and "N" or tostring(c.box.gear)
	Drive.gas = gas
	Drive.mph = speed / MPH
	Drive.ratio = ratio

	-- style
	if grounded >= 3 and math.abs(slip) > 0.24 and speed > 40 and v > 0 then
		addStyle(speed * math.min(math.abs(slip), 1) * dt * 5.4, "DRIFT", "drift")
		Drive.nitro = math.min(100, Drive.nitro + dt * 13)
		Drive.sliding = true
	else
		Drive.sliding = hand and speed > 20 and grounded > 0
	end
	if c.air > 0.55 and speed > 40 then
		addStyle(dt * 520, "AIR TIME", "air")
		Drive.nitro = math.min(100, Drive.nitro + dt * 16)
	end
	if ratio > 0.93 and top > 100 * MPH then
		c.fast = (c.fast or 0) + dt
		if c.fast > 1.5 then
			addStyle(dt * 130, "FLAT OUT", "fast")
		end
	else
		c.fast = 0
	end
	c.scan = (c.scan or 0) - dt
	if c.scan <= 0 and speed > 62 * MPH then
		c.scan = 0.07
		for _, f in { workspace:FindFirstChild("Npc"), workspace:FindFirstChild("Vehicles") } do
			for _, m in f:GetChildren() do
				local r = m:IsA("Model") and m ~= model and m.PrimaryPart
				if r then
					local d = (r.Position - root.Position).Magnitude
					if d < 15.5 and not c.near[m] and (r.AssemblyLinearVelocity - vel).Magnitude > 48 then
						c.near[m] = os.clock()
						addStyle(320, "NEAR MISS", "near")
						Drive.nitro = math.min(100, Drive.nitro + 9)
						Audio.play("whoosh", 0.8, 1.2)
					elseif d > 60 and c.near[m] and os.clock() - c.near[m] > 4 then
						c.near[m] = nil
					end
				end
			end
		end
	end
	if combo.left > 0 then
		combo.left -= dt
		if combo.left <= 0 then
			bank()
		end
	end
end

-- ----------------------------------------------------------- camera

local cam = { dir = V3(0, 0, -1), yaw = 0, pitch = 0, idle = 9, fov = 70 }
Drive.shake = 0
local noise = 0

local function cameraStep(dt: number)
	local c = car
	local camera = workspace.CurrentCamera
	if not c or not c.root.Parent then
		return
	end
	if Drive.photo then
		return -- another part of the game is showing something
	end
	camera.CameraType = Enum.CameraType.Scriptable
	local root = c.root
	local vel = Util.flat(root.AssemblyLinearVelocity)
	local fwd = Util.flat(root.CFrame.LookVector)
	fwd = fwd.Magnitude > 0.05 and fwd.Unit or cam.dir
	local len = c.model:GetAttribute("Length") or 19
	local tall = c.model:GetAttribute("Height") or 5
	local speed = vel.Magnitude

	-- mouse and right stick look around
	local delta = UserInputService:GetMouseDelta()
	local looking = Drive.aim or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	if Drive.aim and UserInputService.MouseEnabled then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	elseif looking then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
	else
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	local dx, dy = 0, 0
	if looking then
		dx, dy = -delta.X * 0.0042, -delta.Y * 0.0042
	end
	if UserInputService.GamepadEnabled then
		for _, i in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if i.KeyCode == K.Thumbstick2 and i.Position.Magnitude > 0.16 then
				dx -= i.Position.X * dt * 3.4
				dy += i.Position.Y * dt * 2.2
			end
		end
	end
	if Drive.swipe then
		dx -= Drive.swipe.X * 0.0062
		dy -= Drive.swipe.Y * 0.0062
		Drive.swipe = nil
	end
	if dx ~= 0 or dy ~= 0 or Drive.aim then
		cam.idle = 0
	else
		cam.idle += dt
	end
	cam.yaw += dx
	cam.pitch = math.clamp(cam.pitch + dy, -0.9, 0.42)
	if cam.idle > 1.3 and not Drive.aim then
		local k = math.min(1, dt * 3.4)
		cam.yaw -= cam.yaw * k
		cam.pitch -= cam.pitch * k
	end

	-- the camera drifts towards where the car is going, not only where it points
	local aimAt = fwd
	if speed > 16 and vel:Dot(fwd) > 0 then
		aimAt = (fwd * 0.62 + vel.Unit * 0.38).Unit
	end
	if Drive.reverse and speed > 4 then
		aimAt = fwd
	end
	if not Drive.aim then
		local k = 1 - math.exp(-dt * 6.2)
		cam.dir = cam.dir:Lerp(aimAt, k)
		cam.dir = cam.dir.Magnitude > 0.05 and Util.flat(cam.dir).Unit or aimAt
	end
	local turn = CFrame.fromAxisAngle(V3(0, 1, 0), cam.yaw)
	local dir = turn:VectorToWorldSpace(cam.dir)
	local focus = root.Position + V3(0, tall * 0.55 + 0.8, 0)
	local ratio = math.clamp(speed / 270, 0, 1.2)
	local dist = Drive.aim and len * 0.72 + 3 or len * 0.9 + 7 + ratio * 3.4 + (c.tow and c.tow.len * 0.8 or 0)
	local lift = Drive.aim and 3.4 or tall * 0.46 + 3.9 + (c.tow and 5 or 0)
	local pitch = cam.pitch
	local back = -dir * (dist * math.cos(pitch)) + V3(0, lift - math.sin(pitch) * dist, 0)
	local hit = workspace:Raycast(focus, back, params)
	if hit then
		back = back.Unit * math.max(hit.Distance - 1.2, 3)
	end
	local at = focus + back
	Drive.shake = math.max(0, Drive.shake - dt * 2.6)
	noise += dt * 24
	local rough = Drive.shake * 0.5 + (Drive.offroad and speed > 30 and 0.05 or 0) + math.max(0, ratio - 0.72) * 0.1
	local jitter = V3(math.noise(noise, 1), math.noise(noise, 7), 0) * rough
	local look = focus + dir * 14 + V3(0, Drive.aim and math.sin(pitch) * 14 + 0.6 or math.sin(pitch) * 10, 0)
	camera.CFrame = CFrame.lookAt(at, look) * CFrame.new(jitter) * CFrame.Angles(0, 0, Drive.aim and 0 or -Drive.steer * 0.05 * math.min(1, speed / 90))
	camera.Focus = root.CFrame
	local fov = Drive.aim and 62 or 68 + 20 * math.min(ratio, 1) ^ 1.3 + (Drive.boosting and 9 or 0)
	cam.fov += (fov - cam.fov) * math.min(1, dt * 5)
	camera.FieldOfView = cam.fov
end

-- ---------------------------------------------------- getting in and out

local function stop()
	if not car then
		return
	end
	local c = car
	car = nil
	pcall(clear, c)
	if combo.score > 0 then
		bank()
	end
	combo.left = 0
	Drive.mph, Drive.steer, Drive.gear, Drive.sliding, Drive.boosting, Drive.spin = 0, 0, "N", false, false, false
	for k in Drive.touch do
		Drive.touch[k] = false
	end
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = 70
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	local hum = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		camera.CameraSubject = hum
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	end
	State.set("driving", nil)
end

local function begin(model: Model)
	stop()
	Drive.lightsTouched = false
	car = setup(model)
	cam.dir = Util.flat(car.root.CFrame.LookVector).Unit
	cam.yaw, cam.pitch, cam.idle = 0, 0, 9
	params.FilterDescendantsInstances = { workspace.Map, workspace.Terrain }
	local hum = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	end
	State.set("driving", model)
end

local function watchCharacter(char: Model)
	local hum = char:WaitForChild("Humanoid", 20) :: Humanoid
	if not hum then
		return
	end
	local function check()
		local seat = hum.SeatPart
		local model = seat and seat.Parent
		if seat and seat.Name == "DriverSeat" and model and model:IsA("Model") then
			if not car or car.model ~= model then
				begin(model)
			end
		else
			stop()
			-- passengers must not pop out by jumping by accident either
			hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, seat == nil)
		end
	end
	hum:GetPropertyChangedSignal("SeatPart"):Connect(check)
	hum.Died:Connect(stop)
	check()
end

function Drive.exit()
	Net.send("Exit")
end
function Drive.lights()
	if car then
		Drive.lightsTouched = true
		Net.send("Lights", not car.model:GetAttribute("Lights"))
		Audio.play("click", 0.8, 0.8)
	end
end
function Drive.high()
	if car then
		Drive.lightsTouched = true
		Net.send("High", not car.model:GetAttribute("High"))
		Audio.play("click", 0.8, 0.95)
	end
end
-- side is "L", "R" or "both". Pressing the same one again switches it off
function Drive.signal(side: string)
	if car then
		Net.send("Blinker", car.model:GetAttribute("Signal") == side and "" or side)
	end
end
function Drive.siren()
	if car and car.model:GetAttribute("Bar") then
		Net.send("Siren", not car.model:GetAttribute("Siren"))
	end
end
function Drive.horn(on: boolean)
	if car then
		Net.send("Horn", on)
	end
end
function Drive.unstick()
	if car and Drive.mph < 14 then
		Net.send("Unstick")
	end
end

function Drive.start()
	RunService.PreSimulation:Connect(function(dt)
		if car then
			step(math.min(dt, 0.1))
		end
	end)
	RunService:BindToRenderStep("CarCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if car then
			cameraStep(math.min(dt, 0.1))
		end
	end)
	if me.Character then
		task.spawn(watchCharacter, me.Character)
	end
	me.CharacterAdded:Connect(watchCharacter)
	me.CharacterRemoving:Connect(stop)
	Net.on("Placed", function(cf: CFrame)
		if car then
			car.root.CFrame = cf
			car.root.AssemblyLinearVelocity = Vector3.zero
			car.root.AssemblyAngularVelocity = Vector3.zero
			car.lastVel = Vector3.zero
			cam.dir = Util.flat(cf.LookVector).Unit
		end
	end)
	UserInputService.InputBegan:Connect(function(input, used)
		if used or typing() then
			return
		end
		local k = input.KeyCode
		if car then
			if k == K.F or k == K.ButtonY then
				Drive.exit()
			elseif k == K.L or k == K.DPadUp then
				Drive.lights()
			elseif k == K.U then
				Drive.high()
			elseif k == K.Z then
				Drive.signal("L")
			elseif k == K.C then
				Drive.signal("R")
			elseif k == K.X then
				Drive.signal("both")
			elseif k == K.J or k == K.DPadDown then
				Drive.siren()
			elseif k == K.H or k == K.ButtonL3 then
				Drive.horn(true)
			elseif k == K.R and not Drive.aim then
				Drive.unstick()
			end
		elseif k == K.F or k == K.ButtonY then
			local hum = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.SeatPart then
				Net.send("Exit")
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == K.H or input.KeyCode == K.ButtonL3 then
			Drive.horn(false)
		end
	end)
	-- headlights look after themselves unless the player took over
	task.spawn(function()
		while true do
			task.wait(1)
			if car and State.setting("autolights", true) and not Drive.lightsTouched then
				local t = game:GetService("Lighting").ClockTime
				local dark = t < 6.4 or t > 18
				if dark ~= (car.model:GetAttribute("Lights") == true) then
					Net.send("Lights", dark)
				end
			end
		end
	end)
end

return Drive
