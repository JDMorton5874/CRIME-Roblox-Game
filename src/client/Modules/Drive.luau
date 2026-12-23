--[[
	Drive: how a car feels. Four springs that look for the road, tyres that grip until they don't,
	a chase camera, nitro and the style combo. Runs only for the car this player is driving.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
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
Drive.frozen = false -- true during a race countdown
Drive.aim = false -- true while a gun is out, the camera then follows the mouse
Drive.combo = { score = 0, mult = 1, label = "", left = 0 }
Drive.comp = { FL = 0, FR = 0, RL = 0, RR = 0 } -- spring travel for the wheel pictures

local car: any = nil
local SAG = 0.5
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

local function clear(c)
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
	k, damp = k, damp * soft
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
			local load = k * comp - damp * pv:Dot(up)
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
				mu *= Util.lerp(0.84, 1, dirt)
			end
			local most = mu * math.max(load, weight * 0.35)
			local fy = math.clamp(-vs * mass / 4 * 13, -most, most)
			local fx = 0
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
				fx -= math.sign(vl) * math.min(math.abs(vl) * mass / 4 * 10, brake * mass / 4 * 104 * (model:GetAttribute("Brake") or 1))
			elseif gas < 0.05 and not reverse then
				fx -= math.sign(vl) * math.min(math.abs(vl) * mass / 4 * 4, mass / 4 * 9)
			end
			if hand and not w.front then
				fx = -math.sign(vl) * math.min(math.abs(vl) * mass / 4 * 8, mass / 4 * 46)
			end
			local total = math.sqrt(fx * fx + fy * fy)
			if total > most * 1.15 then
				local s = most * 1.15 / total
				fx *= s
				fy *= s
			end
			-- hills: real gravity is far stronger than a car's engine at this scale, so the slope is mostly
			-- carried for the driver. Up still feels slower than flat, down still feels faster.
			local hill = mass / 4 * g * dir.Y
			w.force.Force = up * load + dir * (fx + hill * (dir.Y * v > 0 and 1.02 or 0.85)) + side * (fy + mass / 4 * g * side.Y * n.Y * 0.9)
		else
			Drive.comp[name] = Util.approach(Drive.comp[name], -SAG, dt * 4)
			w.force.Force = Vector3.zero
		end
	end
	Drive.offroad = offroad >= 3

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
		assist += (up:Cross(level) * 260 - flatSpin * 24) * mass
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
			root.CFrame = CFrame.lookAt(root.Position + V3(0, 3, 0), root.Position + V3(0, 3, 0) + look)
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
	else
		c.flipped = 0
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

	-- gears are only for the ears and the dial
	local ratio = math.clamp(math.abs(v) / math.max(top, 1), 0, 1.1)
	local gears = 6
	local gear = math.clamp(math.ceil(ratio ^ 0.78 * gears), 1, gears)
	local lo, hi = ((gear - 1) / gears) ^ (1 / 0.78), (gear / gears) ^ (1 / 0.78)
	local rpm = math.clamp((ratio - lo) / (hi - lo), 0, 1)
	rpm = gear == 1 and rpm or 0.36 + rpm * 0.64
	if gas > 0.1 and grounded < 2 then
		rpm = 1
	end
	Drive.rpm += (rpm - Drive.rpm) * math.min(1, dt * 11)
	Drive.gear = Drive.reverse and "R" or speed < 2 and gas < 0.05 and "N" or tostring(gear)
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
						Audio.play("open", 0.8, 1.3)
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
	local dist = Drive.aim and len * 0.72 + 3 or len * 0.9 + 7 + ratio * 3.4
	local lift = Drive.aim and 3.4 or tall * 0.46 + 3.9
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
	Drive.mph, Drive.steer, Drive.gear, Drive.sliding, Drive.boosting = 0, 0, "N", false, false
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
function Drive.push(dir: Vector3)
	if car then
		car.root:ApplyImpulse(dir * car.root.AssemblyMass)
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
