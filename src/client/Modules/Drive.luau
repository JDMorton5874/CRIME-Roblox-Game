--[[
	Drive: how a car feels. Arcade first: four springs that look for the road, tyres that bite, a handbrake that throws the
	tail out, slipstream, a perfect start, and tricks in the air. Also sand that slows you down, the light switches, a chase
	camera, nitro and the style combo. The numbers to play with are in Config.Feel.
	Runs only for the car this player is driving.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Gears = require(Shared.Gears)
local Motors = require(Shared.Motors)
local Impact = require(Shared.Impact)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Audio = require(script.Parent.Audio)
local State = require(script.Parent.State)

local V3 = Vector3.new
local MPH = Config.MPH
local FEEL = Config.Feel
local K = Enum.KeyCode
local me = Players.LocalPlayer

local Drive = {}
Drive.touch = { left = false, right = false, gas = false, brake = false, hand = false, nitro = false } -- set by the on-screen pedals
Drive.guide = nil :: number? -- steers for whoever does not: -1 to 1, for the first minute of a new driver
local steered = 0 -- when you last did it yourself
Drive.mph = 0
Drive.gear = "N"
Drive.rpm = 0
Drive.pull, Drive.bite = 1, 0 -- see Gears
Drive.nitro = 60
Drive.boosting = false
Drive.steer = 0
Drive.slip = 0
Drive.braking = false
Drive.reverse = false
Drive.spin = false -- driven wheels turning faster than the road
Drive.push = 0 -- speeding up is above zero, slowing down below, in studs per second per second
Drive.frozen = false -- true during a race countdown
Drive.counting = false -- true during a race countdown: decides about the perfect start
Drive.draft = 0 -- slipstream, 0 to 1
Drive.slow = nil :: number? -- slow motion while flying: 0.5 is half speed
Drive.air = 0 -- seconds since the wheels left the ground
Drive.back = false -- looking over the shoulder
Drive.aim = false -- true while a gun is out, the camera then follows the mouse
Drive.combo = { score = 0, mult = 1, label = "", left = 0 }
Drive.scrape = nil :: any -- { at, along, out, speed } while the bodywork rubs along something
Drive.comp = { FL = 0, FR = 0, RL = 0, RR = 0 } -- spring travel for the wheel pictures

local car: any = nil
local ride: any = nil -- the car somebody else drives this player around in: only the camera is ours
local SAG = 0.62 -- a car on the hook. Cars that are driven use Config.Feel
-- the room a wheel has above it before it would touch its arch, measured from where it was built
local function room(r: number): number
	return r * 0.11 + FEEL.Tuck
end
Drive.room = room
-- Tyres grip best at a small angle to the way they travel and let go gently past it
local PEAK, LOOSE = 0.15, 0.7
local function hold(angle: number, sporty: number): number
	local t = math.clamp((angle - PEAK) / (LOOSE - PEAK), 0, 1)
	return 1 - t * t * (3 - 2 * t) * sporty
end
-- Loose ground: grip, and how much it drags on the wheels. Cars made for dirt feel little of it
local ground_ = {
	[Enum.Material.Sand] = { 0.74, 0.27 }, [Enum.Material.Sandstone] = { 0.88, 0.1 }, [Enum.Material.Rock] = { 0.88, 0.08 }, [Enum.Material.Ground] = { 0.84, 0.16 },
	[Enum.Material.Mud] = { 0.68, 0.32 }, [Enum.Material.Grass] = { 0.82, 0.19 }, [Enum.Material.LeafyGrass] = { 0.8, 0.21 }, [Enum.Material.Snow] = { 0.6, 0.2 },
}
local other = { 0.8, 0.22 }
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.IgnoreWater = true
local dirtOnly = RaycastParams.new()
dirtOnly.FilterType = Enum.RaycastFilterType.Include
dirtOnly.FilterDescendantsInstances = { workspace.Terrain }
dirtOnly.IgnoreWater = true

-- ------------------------------------------------------------ input

local function typing(): boolean
	return UserInputService:GetFocusedTextBox() ~= nil
end

-- lean is the stick pushed forwards or pulled back, for tricks
local function readInput()
	local t = Drive.touch
	local gas, brake, steer, hand, nitro, lean = 0, 0, 0, false, false, 0
	Drive.back = not typing() and UserInputService:IsKeyDown(K.V)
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
			elseif i.KeyCode == K.Thumbstick1 then
				if math.abs(i.Position.X) > 0.12 then
					steer = i.Position.X
				end
				lean = math.abs(i.Position.Y) > 0.25 and i.Position.Y or 0
			elseif i.KeyCode == K.ButtonR3 then
				Drive.back = Drive.back or i.UserInputState == Enum.UserInputState.Begin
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
	if math.abs(steer) > 0.05 then
		steered = os.clock()
	elseif Drive.guide and os.clock() - steered > 0.35 then
		steer = Drive.guide
	end
	if lean == 0 then
		lean = gas - brake
	end
	-- remembers when the pedal went down, for the start of a race
	Drive.gasAt = gas > 0.5 and (Drive.gasAt or os.clock()) or nil
	if Drive.frozen then
		return 0, 0, 0, true, false, 0
	end
	return gas, brake, math.clamp(steer, -1, 1), hand or t.hand, nitro or t.nitro, lean
end

-- ----------------------------------------------------------- order

-- The car is worked out inside Roblox's fixed physics step. Reading keys, playing sounds and talking to the server is not
-- allowed in there: the keys are read before it, and the rest waits in line until the step is over.
local input = { 0, 0, 0, false, false, 0 }
local line = {}
local function later(fn: any, ...)
	table.insert(line, table.pack(fn, ...))
end
local function afterwards()
	if #line == 0 then
		return
	end
	local todo = line
	line = {}
	for _, q in todo do
		task.spawn(q[1], table.unpack(q, 2, q.n))
	end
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
		later(Net.send, "Style", math.floor(total))
		later(State.fire, "styleBank", math.floor(total))
	end
	combo.score, combo.mult, combo.kinds, combo.label = 0, 1, nil, ""
end

function Drive.dropCombo()
	if combo.score > 300 then
		later(State.fire, "styleLost")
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
	local lift = Instance.new("VectorForce")
	lift.Name = "Lift"
	lift.Attachment0 = t.Attachment0
	lift.RelativeTo = Enum.ActuatorRelativeTo.World
	lift.ApplyAtCenterOfMass = true
	lift.Force = Vector3.zero
	lift.Parent = root
	c.lift = lift
	-- moment of inertia by eye: long and tall cars answer later than small and low ones
	c.long, c.wide = (model:GetAttribute("Length") or 19) / 2, (model:GetAttribute("HalfWidth") or 4) * 0.8
	c.heft = math.clamp((model:GetAttribute("Length") or 19) / 19 * ((model:GetAttribute("Height") or 5) / 4.6), 0.85, 1.7)
	return c
end

-- ----------------------------------------------------------- arcade

-- Right behind another car the air is out of the way: it pulls you along, and you keep the swing for a moment
-- after you pull out to pass
local function slipstream(c, cf: CFrame, vel: Vector3, dt: number): number
	local d = FEEL.Draft
	c.sniff = (c.sniff or 0) - dt
	if c.sniff <= 0 then
		c.sniff = 0.1
		c.behind = false
		if vel.Magnitude > 48 * MPH then
			for _, f in { workspace:FindFirstChild("Npc"), workspace:FindFirstChild("Vehicles") } do
				for _, m in f:GetChildren() do
					local r = m:IsA("Model") and m ~= c.model and m.PrimaryPart
					if r and r ~= (c.tow and c.tow.root) then
						local p = cf:PointToObjectSpace(r.Position)
						if p.Z < -9 and p.Z > -d.range and math.abs(p.X) < 7 - p.Z * 0.05 and math.abs(p.Y) < 9 and r.AssemblyLinearVelocity:Dot(cf.LookVector) > 24 * MPH then
							c.behind = true
							break
						end
					end
				end
			end
		end
	end
	Drive.draft = math.clamp(Drive.draft + (c.behind and dt / d.build or -dt / d.fade), 0, 1)
	if c.behind and Drive.draft > 0.6 then
		addStyle(dt * 170, "SLIPSTREAM", "draft")
		Drive.nitro = math.min(100, Drive.nitro + dt * 7)
	end
	return Drive.draft
end

-- Gas right on GO: the car leaps away. On it all through the countdown: the wheels spin and it goes nowhere for a moment.
local function launch(c)
	if Drive.frozen or not Drive.counting then
		c.go = nil
		return
	end
	local now = os.clock()
	if not c.go then
		c.go = now
		if Drive.gasAt and now - Drive.gasAt > FEEL.Launch.window then
			Drive.counting = false
			c.burn = now + 0.9
			later(State.fire, "start", false)
			return
		end
	end
	if Drive.gasAt then
		Drive.counting = false
		c.leap = now + FEEL.Launch.time
		later(State.fire, "start", true)
	elseif now - c.go > FEEL.Launch.window then
		Drive.counting = false
	end
end

local TURN = math.pi * 2
local times = { "", "DOUBLE ", "TRIPLE ", "INSANE " }
-- What was turned in the air, paid when the car is back on its wheels
local function land(c, up: Vector3)
	local t = c.trick
	if not t then
		return
	end
	if up.Y > 0.5 and t.down > 0.12 then
		c.trick = nil
		local rolls = math.floor((math.abs(t.roll) + 1) / TURN)
		local flips = math.floor((math.abs(t.flip) + 1) / TURN)
		local spin = math.floor((math.abs(t.spin) + 0.7) / math.pi)
		if rolls > 0 then
			addStyle(900 * rolls * (1 + (rolls - 1) * 0.5), times[math.min(rolls, 4)] .. "BARREL ROLL", "roll")
		end
		if flips > 0 then
			addStyle(1200 * flips * (1 + (flips - 1) * 0.5), times[math.min(flips, 4)] .. (t.flip > 0 and "BACKFLIP" or "FRONT FLIP"), "flip")
		end
		if spin > 0 and flips == 0 and rolls == 0 then
			addStyle(400 * spin, spin * 180 .. " SPIN", "spin")
		end
		if rolls + flips + spin > 0 then
			Drive.nitro = math.min(100, Drive.nitro + 30)
			later(Audio.play, "dap")
			later(State.fire, "trick", rolls, flips, spin)
		end
	elseif t.down > 1 then
		c.trick = nil -- landed on something else than its wheels
		Drive.dropCombo()
	end
end

-- In the air: hand plus a direction throws the car around, without it the car gets its wheels under itself
local function fly(c, cf: CFrame, vel: Vector3, ang: Vector3, steer: number, hand: boolean, lean: number, dt: number): Vector3
	local up, fwd, right = cf.UpVector, cf.LookVector, cf.RightVector
	local pace = c.pace or 1
	local down = workspace:Raycast(cf.Position, V3(0, -90, 0), params)
	local clear = (down and down.Distance or 90) - c.hubY
	local tall = c.model:GetAttribute("Height") or 5
	if hand and clear > tall * 0.6 and (steer ~= 0 or lean ~= 0) then
		c.trick = c.trick or { roll = 0, flip = 0, spin = 0, down = 0 }
		c.tricking = 0.25
	end
	local t = c.trick
	if t then
		t.roll += ang:Dot(fwd) * dt
		t.flip += ang:Dot(right) * dt
		t.spin += ang:Dot(up) * dt
	end
	local roll, flip, spin = ang:Dot(fwd), ang:Dot(right), ang:Dot(up)
	c.tricking = math.max(0, (c.tricking or 0) - dt)
	local pull = Vector3.zero
	if c.tricking > 0 and hand then
		pull = fwd * (steer * FEEL.Roll * pace - roll) * 95 + right * (-lean * FEEL.Flip * pace - flip) * 380 + up * (0 - spin) * 200
	else
		-- turn flat with the steering, and meet the ground the way it lies
		local side = V3(vel.X, math.min(vel.Y, -30), vel.Z)
		local ahead = workspace:Raycast(cf.Position, side.Unit * math.clamp(side.Magnitude * 0.7, 20, 120), params)
		local want = ahead and ahead.Normal.Y > 0.5 and ahead.Normal or V3(0, 1, 0)
		local axis = up:Cross(want)
		local a = math.acos(math.clamp(up:Dot(want), -1, 1))
		axis = axis.Magnitude > 0.05 and axis.Unit or fwd
		-- over the top it is shorter to finish the turn than to go back
		if a > 1.9 and ang:Dot(axis) < -1 then
			axis, a = -axis, TURN - a
		end
		pull = axis * math.min(a, 2) * 430 - (ang - up * spin) * 74 + up * (-steer * FEEL.Spin * pace - spin) * (steer ~= 0 and 110 or 60) + right * lean * -26
	end
	-- cars are small and gravity is strong here: a real jump needs some help to feel like flying
	c.lift.Force = V3(0, c.root.AssemblyMass * workspace.Gravity * (1 - Util.lerp(1, FEEL.AirGravity, math.clamp((clear - 2) / 5, 0, 1)) * pace * pace), 0)
	return pull * c.root.AssemblyMass
end

-- ---------------------------------------------------------- on the hook

-- A towed car is a trailer. A ball joint holds its nose, it rolls on its own back wheels and nothing steers it: it cuts
-- corners, swings wide when it is pushed, shoves the truck under braking and holds it back when you speed up.
local function uncouple(c)
	for _, w in c.tow and c.tow.wheels or {} do
		later(w.force.Destroy, w.force)
	end
	if c.tow then
		later(c.tow.stiff.Destroy, c.tow.stiff)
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
	c.lift:Destroy()
	Drive.draft, Drive.air = 0, 0
	if (c.pace or 1) ~= 1 and c.root.Parent then
		c.root.AssemblyLinearVelocity /= c.pace
	end
end

-- A hard hit throws the foot off the gas, and the engine needs a moment to pull again
local function stall(c, hard: number, car: boolean)
	c.cut = math.max(c.cut or 0, math.clamp((hard - 22) / (car and 190 or 95), 0, 1.3))
end

-- What a crash does to the car. Momentum and angular momentum decide, the tyres have next to no say while it lasts:
-- a hit in the middle stops the car, a hit on a corner spins it, and lighter cars are thrown out of the way.
local function smash(c, cf: CFrame, vel: Vector3, shock: Vector3)
	local root, model = c.root, c.model
	local into = Util.flat(shock)
	if into.Magnitude < 1 then
		return
	end
	local hard = into.Magnitude
	into = into.Unit
	local before = c.lastVel
	-- how fast it ran into it. What the physics threw it back with does not count
	local along = before:Dot(into)
	hard = math.min(hard, math.max(along, 0) + Impact.back(along))
	local halfL, halfW = (model:GetAttribute("Length") or 19) / 2, root.Size.X / 2 + 0.15
	local fwd, right = cf.LookVector, cf.RightVector
	local across = into:Cross(V3(0, 1, 0))
	local wide = math.abs(across:Dot(right)) * halfW + math.abs(across:Dot(fwd)) * halfL
	local deep = math.min(halfW / math.max(math.abs(into:Dot(right)), 0.01), halfL / math.max(math.abs(into:Dot(fwd)), 0.01))

	-- a car of the county?
	local npc = workspace:FindFirstChild("Npc")
	local other: any
	local nearest = halfL * 2 + 9
	local around = npc and npc:GetChildren() or {}
	for _, m in workspace.Vehicles:GetChildren() do
		if m ~= model and m:GetAttribute("Driver") then -- somebody else's car. A parked one stands like a wall
			table.insert(around, m)
		end
	end
	local loose = workspace:FindFirstChild("Loose")
	for _, m in loose and loose:GetChildren() or {} do
		table.insert(around, m)
	end
	for _, m in around do
		local r = m:IsA("Model") and m.PrimaryPart
		if r then
			local to = r.Position - root.Position
			local d = to.Magnitude
			if d < nearest and to:Dot(into) > 0 and math.abs(to.Y) < 6 then
				-- its bodywork has to reach the side of this car that was hit
				local p = r.CFrame:PointToObjectSpace(root.Position + into * math.min(deep, d))
				if math.abs(p.X) < r.Size.X / 2 + 3 + halfW * 0.6 and math.abs(p.Z) < r.Size.Z / 2 + 3 + halfW * 0.6 then
					other, nearest = m, d
				end
			end
		end
	end

	if other and (other.Parent == loose or other:GetAttribute("Sim") == me.UserId) then
		return false -- both cars are worked out on this device, so it is real already: see Drive.struck
	end

	-- where along the bodywork it touched: the shortest of seven feelers. What they feel says what it was
	local lever, sum = 0, 0
	local kind, closest, thing = Impact.CAR, math.huge, nil :: string?
	local at = root.Position + into * deep
	if other then
		local to = other.PrimaryPart.Position - root.Position
		lever = math.clamp(to:Dot(across) * 0.5, -wide, wide)
		at = root.Position + across * lever + into * deep
	else
		for i = -3, 3 do
			local s = i / 3 * wide * 0.92
			local hit = workspace:Raycast(root.Position + across * s + V3(0, 0.4, 0) - into * 1, into * (wide + deep + 5), params)
			if hit then
				local w = 1 / math.max(hit.Distance, 1) ^ 3
				lever += s * w
				sum += w
				if hit.Distance < closest then
					closest, kind = hit.Distance, Impact.kindOf(hit.Instance)
					thing = (hit.Instance.Parent and hit.Instance.Parent.Name or "") .. " " .. hit.Instance.Name
				end
			end
		end
		kind = closest == math.huge and Impact.WALL or kind
		lever = sum > 0 and lever / sum or 0
		local hit = workspace:Raycast(root.Position + across * lever + V3(0, 0.4, 0), into * (deep + 5), params)
		if hit then
			at = hit.Position
		else
			at += across * lever
		end
	end

	local push, spin = Vector3.zero, 0
	local closing = other and math.max((c.lastVel - other.PrimaryPart.AssemblyLinearVelocity):Dot(into), 0) or 0
	if other and closing > 28 then
		-- m1 v1 + m2 v2 = m1 v1' + m2 v2': the heavier car keeps more of its speed
		local m1, m2 = root.AssemblyMass, other.PrimaryPart.AssemblyMass / (other.Parent == npc and 0.42 or 1) -- (traffic is built lighter than it looks)
		local restitution = 0.3
		local j = (1 + restitution) * closing / (1 / m1 + 1 / m2)
		push = into * math.min(j / m2, 120)
		hard = math.min(closing, 150)
		local arm = at - other.PrimaryPart.Position
		spin = math.clamp(arm:Cross(push).Y / 62, -5, 5)
		-- For a blink both cars move as one while the metal folds. The other car belongs to the server, so it needs that
		-- blink to get going. Then this car gets back what the momentum left it.
		local was = other.PrimaryPart.AssemblyLinearVelocity:Dot(into)
		local after = along - j / m1
		root.AssemblyLinearVelocity = before + into * (math.min(after, was + 4) - along)
		c.hitOther, c.hitAt = other, os.clock()
		c.crush = { other = other.PrimaryPart, into = into, along = after, from = was + push.Magnitude * 0.4, left = 0.6 }
	elseif not other then
		-- most of the energy goes into bending metal, only a little comes back
		local now = vel:Dot(into)
		root.AssemblyLinearVelocity = vel + into * (math.max(now - hard * 0.1, -Impact.back(hard)) - now)
	end

	if hard > 40 then
		local k2 = (halfL * halfL + halfW * halfW) / 3 * 1.7
		local kick = (across * lever + into * deep):Cross(-into * hard * (other and 0.45 or 1)).Y / k2
		local nose = math.clamp(hard * 0.0035, 0, 0.45) -- a short nod, all four wheels stay on the road
		root.AssemblyAngularVelocity += V3(0, math.clamp(kick, -3.2, 3.2), 0) + V3(0, 1, 0):Cross(into) * nose
		c.stunFor = math.clamp(hard / 130, 0.25, 0.85)
		c.stun = c.stunFor
		c.loose, c.throw = 0, 0
	end
	stall(c, hard, other ~= nil)
	later(State.fire, "impact", { model = model, at = at, into = into, hard = hard, vel = root.AssemblyLinearVelocity, other = other, push = push, spin = spin, kind = kind, thing = thing, before = before })
	c.lastVel = root.AssemblyLinearVelocity
	return true
end

--[[
	This car and another one hit each other, and both are worked out on this device (see Bodies). The physics engine has
	already shared out speed and spin by their weight. Left to do: what it does to the driver, and what everybody sees.
	change: how the hit changed the speed of the other car. before: what its speed was.
]]
function Drive.struck(other: Model, at: Vector3, change: Vector3, before: Vector3)
	local c = car
	if not c or not c.root.Parent then
		return
	end
	local into = Util.flat(change)
	if into.Magnitude < 4 then
		return
	end
	into = into.Unit
	local mine = c.trace and c.trace[1] or c.lastVel
	local hard = math.clamp((mine - before):Dot(into), 0, 260)
	if hard < 12 or c.hitOther == other and os.clock() - (c.hitAt or -9) < 0.3 then
		return
	end
	c.hitOther, c.hitAt = other, os.clock()
	c.quiet = os.clock() + 0.3
	if hard > 34 then
		-- shaken: for a moment nobody holds the wheel, so the car goes where the hit sends it
		c.stunFor = math.clamp(hard / 150, 0.2, 0.75)
		c.stun, c.loose, c.throw = c.stunFor, 0, 0
		State.fire("crash", hard)
	end
	stall(c, hard, true)
	Drive.shake = math.max(Drive.shake, math.min(hard / 70, 1.3))
	if hard > 55 then
		Drive.dropCombo()
	end
	State.fire("impact", { model = c.model, at = at, into = into, hard = hard, vel = c.root.AssemblyLinearVelocity, other = other, push = change, spin = 0, real = true, kind = Impact.CAR })
end

-- Is the side of the car rubbing along something?
local function rubbing(c, cf: CFrame, vel: Vector3, speed: number)
	if speed < 22 then
		return nil
	end
	local halfL, reach = (c.model:GetAttribute("Length") or 19) / 2, c.root.Size.X / 2 + 0.55
	for _, s in { -1, 1 } do
		for _, z in { -halfL * 0.72, halfL * 0.72 } do
			local hit = workspace:Raycast(cf * V3(0, 0.3, z), cf.RightVector * s * reach, params)
			if hit and math.abs(hit.Normal.Y) < 0.4 and hit.Instance.CanCollide and hit.Instance ~= workspace.Terrain and hit.Instance.Transparency < 0.9 then
				return { at = hit.Position + hit.Normal * 0.1, along = vel.Unit, out = hit.Normal, speed = speed }
			end
		end
	end
	return nil
end

-- Is the bodywork of another car touching this one?
local function touched(c, cf: CFrame): boolean
	for _, f in { workspace:FindFirstChild("Npc") or false, workspace:FindFirstChild("Vehicles") or false, workspace:FindFirstChild("Loose") or false } do
		for _, m in f and f:GetChildren() or {} do
			local r = m:IsA("Model") and m ~= c.model and m.PrimaryPart
			if r and (r.Position - cf.Position).Magnitude < 24 then
				local p = cf:PointToObjectSpace(r.Position)
				if math.abs(p.X) < (c.root.Size.X + r.Size.X) / 2 + 4 and math.abs(p.Z) < (c.root.Size.Z + r.Size.Z) / 2 + 2 and math.abs(p.Y) < 7 then
					return true
				end
			end
		end
	end
	return false
end

-- Open country. A slope used to stop the nose and throw the car round. Now the nose goes up before it gets there: the
-- car turns around its back wheels and runs up along the ground with the speed it has. slope is the steepest ground that
-- works for this car. Off-road tires climb what is a wall for everybody else.
-- Hands back the speed and the spin the car should have, or nil when the ground ahead asks for nothing
local function climb(c, cf: CFrame, vel: Vector3, ang: Vector3, slope: number): (Vector3?, Vector3?)
	local up, fwd = cf.UpVector, cf.LookVector
	local ahead = Util.flat(fwd)
	local run = Util.flat(vel):Dot(ahead)
	if ahead.Magnitude < 0.3 or run < 1.5 then
		return nil, nil
	end
	ahead = ahead.Unit
	local across = V3(-ahead.Z, 0, ahead.X)
	-- on a road only what is right in front counts, or the car would climb the bank beside a bend
	local far = c.long + math.clamp(run * (Drive.offroad and 0.09 or 0.04), 1.5, 10)
	local feet = cf.Position - up * (c.hubY + c.wheels.FL.r)
	local tall = far * 1.8 + 3
	local spots, over = {}, 0
	for i = 1, 2 do
		local from = feet + ahead * far + across * ((i == 1 and -1 or 1) * c.wide)
		local hit = workspace:Raycast(from + V3(0, tall, 0), V3(0, -tall - 8, 0), dirtOnly)
		if not hit then
			return nil, nil
		end
		local p = hit.Position
		over = math.max(over, up:Dot(p - feet) / up.Y) -- how deep the car would dig in there, going on as it is now
		spots[i] = p
	end
	if over < 0.9 then
		return nil, nil
	end
	local rise = (spots[1] + spots[2]) / 2 - feet
	local n = (spots[2] - spots[1]):Cross(rise).Unit
	if rise.Unit.Y > math.sin(slope) or n.Y < math.cos(slope + 0.12) then
		return nil, nil
	end
	local turn = up:Cross(n)
	if turn.Magnitude < 0.01 then
		return nil, nil
	end
	local spin = turn.Unit * math.min(turn.Magnitude * 11, 5.5)
	-- the back wheels stay on the ground, so the middle of the car goes up with the nose
	local along = fwd.Y / math.max(Util.flat(fwd).Magnitude, 0.3) * run
	local want = V3(vel.X, math.max(vel.Y, along + spin:Cross(fwd * c.base / 2).Y), vel.Z)
	return want.Unit * vel.Magnitude, up * ang:Dot(up) + spin
end

local hinted = false -- once per visit: street tires hate dirt, and there is something for it
local function step(dt: number)
	local c = car
	if not c or not c.root.Parent then
		return
	end
	local root, model = c.root, c.model
	local gas, brake, steerIn, hand, nitro, lean = table.unpack(input, 1, 6)
	if (c.cut or 0) > 0 then
		c.cut -= dt
		gas, nitro = 0, false
	end
	launch(c)
	if root.Anchored then
		for _, w in c.wheels do
			w.force.Force = Vector3.zero
		end
		Drive.mph = 0
		return
	end
	-- slow motion keeps the flight exactly the same, it only takes longer: speed shrinks, gravity shrinks with its square
	local pace = c.pace or 1
	local want = Drive.slow or 1
	if pace ~= want then
		c.pace = Util.approach(pace, want, dt * (want > pace and 5 or 3.4))
		root.AssemblyLinearVelocity *= c.pace / pace
		root.AssemblyAngularVelocity *= c.pace / pace
		c.lastVel *= c.pace / pace
	end
	local cf = root.CFrame
	local up, fwd, right = cf.UpVector, cf.LookVector, cf.RightVector
	local vel, ang = root.AssemblyLinearVelocity, root.AssemblyAngularVelocity
	local mass, g = root.AssemblyMass, workspace.Gravity
	-- Two boxes that overlap for a moment push each other out of the way, upwards too. Real cars weigh two tons: they
	-- get shoved and turned round, but nothing on a flat road lifts them
	local tumble = ang - up * ang:Dot(up)
	if (c.tilt or 1) > 0.97 and c.air < 0.25 and (vel.Y - c.lastVel.Y > 7 or tumble.Magnitude > 1.6) and touched(c, cf) then
		vel = V3(vel.X, math.min(vel.Y, 3), vel.Z)
		if tumble.Magnitude > 0.7 then
			ang = up * ang:Dot(up) + tumble.Unit * 0.7
		end
		root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = vel, ang
	end
	local dirt = model:GetAttribute("Dirt") or 0
	local knobs = model:GetAttribute("Knobs") == true -- off-road tires
	c.climbing = false
	if c.air < 0.25 and up.Y > 0.35 then
		local go, spin = climb(c, cf, vel, ang, math.rad(knobs and FEEL.Slope.knobs or Util.lerp(FEEL.Slope.road, FEEL.Slope.dirt, dirt)))
		if go and spin then
			c.lastVel += go - vel -- no crash, that was us
			c.climbing = true
			vel, ang = go, spin
			root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = go, spin
		end
	end
	local v = vel:Dot(fwd)
	local flat = Util.flat(vel)
	local speed = flat.Magnitude

	-- numbers for this car
	local wrecked = model:GetAttribute("Wrecked")
	local top = (model:GetAttribute("Top") or 100) * MPH
	local pull = 60 * MPH / (model:GetAttribute("Zero") or 5) * 1.3 * FEEL.Pull
	local grip = (model:GetAttribute("Grip") or 1) * FEEL.Grip
	local slide = model:GetAttribute("Slide") or 0.4
	-- shaken after a crash: for a moment the car goes where the impact sends it
	c.stun = math.max(0, (c.stun or 0) - dt)
	local dazed = c.stun > 0 and math.clamp(c.stun / c.stunFor, 0.25, 1) or 0
	grip *= 1 - dazed * 0.55
	local axle = model:GetAttribute("Drive") or "R"
	if wrecked then
		top, pull = 32 * MPH, pull * 0.4
	else
		-- below 60 percent the engine gets weaker, so a repair is worth its money
		pull *= 1 - FEEL.Hurt * math.clamp((60 - (model:GetAttribute("Hp") or 100)) / 60, 0, 1)
	end
	local popped = (model:GetAttribute("Flat") or 0) > workspace:GetServerTimeNow()
	if popped then
		top, pull, grip = top * 0.5, pull * 0.7, grip * 0.6
	end

	-- nitro
	-- an empty tank has to fill up a bit, and the key has to be let go once. Otherwise every drop that comes in would
	-- fire it again, many times a second
	if not nitro then
		c.dry = false
	end
	local may = nitro and gas > 0.1 and not wrecked and v > 5
	if Drive.boosting then
		Drive.boosting = may and Drive.nitro > 0.5
		if Drive.nitro <= 0.5 then
			c.dry = true
		end
	else
		Drive.boosting = may and not c.dry and Drive.nitro >= 10 and os.clock() > (c.rest or 0)
	end
	if Drive.boosting then
		c.rest = os.clock() + 0.4
		Drive.nitro = math.max(0, Drive.nitro - dt * 26)
		pull *= 1.7
		top *= 1.13
	else
		Drive.nitro = math.min(100, Drive.nitro + dt * ((model:GetAttribute("Mastery") or 0) >= 7 and 4.55 or 3.5))
	end
	local draft = slipstream(c, cf, vel, dt)
	pull *= 1 + FEEL.Draft.pull * draft
	top *= 1 + FEEL.Draft.top * draft
	local now = os.clock()
	if now < (c.leap or 0) then
		pull *= FEEL.Launch.pull
	elseif now < (c.burn or 0) then
		pull *= 0.3
	end
	if Drive.boosting ~= c.wasBoosting then
		c.wasBoosting = Drive.boosting
		later(Net.send, "Nitro", Drive.boosting)
		if Drive.boosting then
			if now > (c.roar or 0) then
				c.roar = now + 1.5
				later(Audio.play, "nitro")
			end
		end
	end

	-- steering gets calmer with speed
	local ease = math.clamp(math.abs(v) / (240 * MPH), 0, 1) ^ 0.55
	local limit = grip * g * 0.95 / math.max(speed, 20) -- the most the tyres can turn this car, radians per second
	-- all the way over is never much more than the tyres can use, so a tap stays a tap at 200
	local lock = math.min(math.rad(Util.lerp(39, 7, ease)), math.atan(1.5 * limit * c.base / math.max(speed, 20)))
	local rush = lock / (Util.lerp(0.12, 0.3, ease) * c.heft)
	-- measured in the plane of the car. Measured flat, a car that climbs a hill at an angle seemed to slide and steered itself back down
	local slip = speed > 9 and math.atan2(vel:Dot(right), math.abs(v)) or 0
	Drive.slip = slip
	if math.abs(slip) > 0.14 and v > 0 and steerIn * slip > 0 then -- more wheel to catch a slide, never to make one worse
		lock *= 1 + math.min(math.abs(slip) * 2.2, 1.6)
	end
	local target = steerIn * lock
	if popped then
		target += math.sin(os.clock() * 13) * 0.035 * math.min(1, speed / 60)
	end
	if (c.loose or 0) > 0 and v > 0 then
		target = slip * 0.92 + steerIn * lock * 0.22 -- in a slide the front wheels point where the car is going
	elseif math.abs(slip) > 0.1 and v > 10 then
		target += slip * 0.55
	end
	Drive.steer = Util.approach(Drive.steer, math.clamp(target, -0.85, 0.85), dt * (math.abs(slip) > 0.14 and 7 or steerIn == 0 and math.max(rush * 1.5, 0.6) or rush))
	local steer = Drive.steer

	-- The tail comes out when the handbrake asks for it, and the gas keeps it out. Tail-happy cars also let go when
	-- they are thrown into a corner on full gas.
	-- All of it lives on momentum: too slow and the handbrake only stops the car, and every slide burns the speed it needs.
	local from, to = FEEL.DriftFrom * MPH, FEEL.DriftTo * MPH
	local way_ = steerIn > 0.9 and 1 or steerIn < -0.9 and -1 or 0
	c.throw = slide > 0.6 and gas > 0.9 and way_ ~= 0 and way_ == c.thrown and speed > from * 1.35 and speed < 125 and (c.throw or 0) + dt or 0
	c.thrown = way_
	local out_ = (c.loose or 0) > 0
	if (hand and speed > (out_ and to or from) and (math.abs(steerIn) > 0.15 or math.abs(slip) > 0.12)) or c.throw > 1 then
		c.loose = 0.3
	elseif out_ then
		c.loose = gas > 0.2 and speed > to and math.abs(slip) > 0.1 and 0.3 or c.loose - dt
	end
	c.pulled = hand and (c.pulled or 0) + dt or 0 -- how long the handbrake has been on
	local drifting = (c.loose or 0) > 0 and v > 0
	local rearGrip = drifting and (hand and Util.lerp(0.62, 0.42, slide) or Util.lerp(0.95, 0.7, slide)) or hand and 0.8 or 1.32 -- the rear holds longer than the front: pushed too hard a car runs wide, it does not spin
	-- how fast the way the car really goes is bending, right is above zero
	local course = c.lastFlat and speed > 8 and flat:Cross(c.lastFlat).Y / (speed * speed) / dt or 0
	c.course = (c.course or 0) + (course - (c.course or 0)) * math.min(1, dt * 12)
	c.lastFlat = flat
	local reverse = brake > 0.1 and v < 3 and gas < 0.1
	local braking = brake > 0.1 and not reverse
	Drive.braking, Drive.reverse = braking or (hand and speed > 6), reverse and v < 1

	local grounded, offroad = 0, 0
	local weight = mass * g / 4
	local k = weight / FEEL.Sag
	local damp = 2 * math.sqrt(k * mass / 4)
	-- between two gears the engine lets go for a moment
	if c.box then
		pull *= 0.45 + 0.55 * c.box.pull
	end
	-- an engine has a power band: it pulls best in the middle of a gear and runs out of breath at the end of it.
	-- An electric motor pulls the same all the way
	if model:GetAttribute("Engine") ~= "volt" and c.box then
		pull *= 1 - FEEL.Band * 0.5 + FEEL.Band * math.sin(math.pi * math.clamp(c.box.rpm * 1.12 - 0.06, 0, 1))
	end
	-- The tyres of a car that comes down from a flight are light and scrambling for a moment. Without this a car that
	-- lands a little sideways bites at once and is thrown over
	c.settle = math.max(0, (c.settle or 0) - dt)
	local bite = 1 - 0.55 * c.settle / FEEL.Landing
	local spinning = now < (c.burn or 0) and gas > 0.5
	-- feet off the pedals and stopped: it stays put, also on a slope
	local parked = gas < 0.05 and not reverse and speed < 3
	local ground = Vector3.zero
	local fcf = CFrame.fromAxisAngle(up, -steer)
	local driven = axle == "A" and 4 or 2
	local was = c.squeeze or { FL = FEEL.Sag, FR = FEEL.Sag, RL = FEEL.Sag, RR = FEEL.Sag }
	local squeeze = {}
	for name, w in c.wheels do
		local hubPos = w.hub.WorldPosition
		local reach = c.hubY + FEEL.Sag + FEEL.Ride
		-- a ball instead of a thin ray, so the wheel rolls over a kerb instead of jumping up it
		local ball = w.r * 0.75
		local hit = workspace:Spherecast(hubPos + up * 2.2, ball, -up * (reach + 2.2 - ball), params)
		if hit then
			grounded += 1
			local comp = reach + 2.2 - ball - hit.Distance
			Drive.comp[name] = comp - FEEL.Sag - FEEL.Ride
			squeeze[name] = comp
			local pv = root:GetVelocityAtPosition(hubPos)
			local n = hit.Normal:Dot(up) > 0.9 and hit.Normal or up
			ground += n
			-- a spring, a damper that works harder on the way back down, and a bar that lets the other side help in a corner
			local rise = pv:Dot(up)
			local load = k * comp - damp * (rise < 0 and FEEL.Bump or FEEL.Rebound) * rise
			load += k * FEEL.Bar * (comp - was[name:sub(1, 1) .. (name:sub(2, 2) == "L" and "R" or "L")])
			load = math.clamp(load, 0, weight * 4.5)
			-- the end stop: whatever is left of the way decides how hard it has to brake, and it never throws the car back
			local rest = FEEL.Sag + FEEL.Ride + room(w.r) - comp
			if rest < 0.22 and rise < 0 then
				load += mass / 4 * math.min(rise * rise / (2 * math.max(rest, 0.03)), -rise / dt * 0.8)
			end
			if rest < 0 then
				load += k * 4 * -rest
			end
			local dir = w.front and fcf:VectorToWorldSpace(fwd) or fwd
			dir = (dir - n * dir:Dot(n)).Unit
			local side = dir:Cross(n)
			local vl, vs = pv:Dot(dir), pv:Dot(side)
			local mu = grip * bite * (w.front and 1.12 or rearGrip)
			local soil = nil
			if hit.Instance == workspace.Terrain then
				offroad += 1
				soil = not knobs and (ground_[hit.Material] or other) or nil
				mu *= soil and Util.lerp(soil[1], 1, dirt) or 1.08
			end
			-- twice the weight on a tyre is a bit less than twice the grip, so the outside wheels give up first
			local most = mu * math.max(load, weight * 0.35) * math.clamp(1.09 - 0.09 * load / weight, 0.8, 1.06)
			local angle = math.abs(vl) + math.abs(vs) > 6 and math.atan2(math.abs(vs), math.abs(vl)) or 0
			local side_ = most * hold(angle, (1 - FEEL.Skid) * (w.front and 0.7 or drifting and Util.lerp(0.8, 1.25, slide) or 0.3))
			local fy = math.clamp(-vs * mass / 4 * 13, -side_, side_)
			local fx = 0
			if soil then
				-- loose ground drags on the wheels
				fx -= vl * mass / 4 * Util.lerp(soil[2], soil[2] * 0.22, dirt)
			end
			local pulls = axle == "A" or (axle == "F") == w.front
			if gas > 0.05 and pulls then
				local ratio = math.clamp(v / (top * (soil and Util.lerp(0.7, 0.95, dirt) or 1)), 0, 1.2)
				-- low gears pull harder, and harder still uphill
				local low = 1 + (0.7 + math.clamp(dir.Y, 0, 0.4) * 3) * math.clamp(1 - ratio * 2.2, 0, 1)
				local push = v < -4 and 1.6 or math.max(0, 1 - ratio ^ 2.2) * low
				fx += gas * mass * pull * push / driven
			elseif reverse and pulls then
				fx -= brake * mass * 34 * math.max(0, 1 + v / (34 * MPH)) / driven
			end
			if braking then
				-- more brake at the front, where the weight goes
				fx -= math.sign(vl) * math.min(math.abs(vl) * mass / 4 * 10, brake * mass / 4 * (w.front and 124 or 84) * FEEL.Brakes * (model:GetAttribute("Brake") or 1))
			elseif gas < 0.05 and not reverse then
				-- off the gas the engine brakes, harder at high revs
				fx -= math.sign(vl) * math.min(math.abs(vl) * mass / 4 * (parked and 24 or 4), mass / 4 * (parked and 30 or 6 + 8 * Drive.rpm))
			end
			if hand and not w.front then
				fx = -math.sign(vl) * math.min(math.abs(vl) * mass / 4 * 8, mass / 4 * (gas > 0.5 and drifting and Util.lerp(14, 52, math.clamp((c.pulled - 0.5) / 1.2, 0, 1)) or 62))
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
			Drive.comp[name] = Util.approach(Drive.comp[name], -FEEL.Droop, dt * 5)
			squeeze[name] = 0
			w.force.Force = Vector3.zero
		end
	end
	c.squeeze = squeeze
	c.tilt = grounded > 0 and ground.Magnitude > 0.1 and ground.Unit.Y or 1
	-- A rock, a kerb stone, the nose of a low wall: the momentum carries the car up and over it. Real walls stay walls.
	c.hop = (c.hop or 0) - dt
	if speed > 12 and grounded > 0 and c.hop <= 0 and v > 0 and not c.climbing then
		local ahead = V3(fwd.X, 0, fwd.Z).Unit
		local nose = root.Position + ahead * ((model:GetAttribute("Length") or 19) / 2 - 1.5)
		local floor = root.Position.Y - c.hubY - (c.wheels.FL.r or 1.5) + 0.2
		local far = 3.5 + speed * 0.05
		local low = workspace:Raycast(V3(nose.X, floor + 1.15, nose.Z), ahead * far, params)
		if low and low.Normal.Y < 0.75 then
			local limit_ = FEEL.Climb + (knobs and 1.8 or dirt)
			if not workspace:Raycast(V3(nose.X, floor + limit_, nose.Z), ahead * (low.Distance + 2.5), params) then
				local top_ = workspace:Raycast(V3(low.Position.X, floor + limit_ + 0.3, low.Position.Z) + ahead * 0.8, V3(0, -limit_ - 1, 0), params)
				local high = top_ and top_.Position.Y - floor or limit_ * 0.7
				local kick = math.clamp(high / math.max(low.Distance / speed, 0.07), 8, 40)
				c.hop = 0.22
				root.AssemblyLinearVelocity += V3(0, kick * 0.62, 0)
				root.AssemblyAngularVelocity += right * (kick * 0.045)
			end
		end
	end
	Drive.offroad = offroad >= 3
	if Drive.offroad and not knobs and dirt < 0.5 and gas > 0.5 and not hinted and model:GetAttribute("Kind") == "own" then
		c.slog = (c.slog or 0) + dt
		if c.slog > 5 then
			hinted = true
			later(State.fire, "slog")
		end
	end
	Drive.spin = spinning
	roll(c, parked)

	-- a helping hand: turns the nose the way you steer
	local assist = Vector3.zero
	if grounded >= 2 then
		if c.air > 0.35 then
			c.settle = FEEL.Landing
			later(State.fire, "touchdown", -(c.fell or 0))
		end
		c.air = 0
		c.lift.Force = Vector3.zero
		if c.trick then
			c.trick.down += dt
			land(c, up)
		end
		local want = v * math.tan(steer) / c.base
		local gain = 105 / c.heft
		-- never faster than the tyres can follow, so the car does not swap ends at speed. The handbrake may do that.
		local more = Util.lerp(1.35, 1.04, math.clamp(speed / 150, 0, 1))
		want = math.clamp(want, -limit * more, limit * more)
		gain *= 1 - dazed * 0.93
		if not drifting and v > 20 and dazed == 0 then
			-- past the grip of the tyres the nose washes wide and the car stays behind it, it never swaps ends by accident
			local over = math.clamp((math.abs(slip) - 0.1) / 0.16, 0, 1)
			want += (c.course + slip * 4 - want) * over
			gain *= 1 + over * 3
		end
		if drifting then
			-- a slide holds the angle you ask for: more wheel, more angle, let go and it comes back
			-- The angle grows with the momentum that is there to feed it.
			local angle = -steerIn * (hand and Util.lerp(0.5, 0.78, slide) or Util.lerp(0.26, 0.62, slide)) * math.clamp(0.45 + (speed - to) / 70, 0.45, 1)
			want = math.clamp(c.course + (slip - angle) * (hand and 5.2 or 4.4), -3.6, 3.6)
			gain = 640
			-- it does not eat the speed as long as the foot stays down, and it still goes round the corner
			if speed > 1 then
				local way = flat.Unit
				local tail = math.min(math.abs(math.sin(slip)), 0.85)
				-- fast slides scrub speed off, slow ones are carried a little so they do not die halfway through a corner
				local keep = FEEL.Carry * math.clamp(1.25 - c.pulled, 0, 1) * math.clamp(1.45 - speed / (78 * MPH), -0.35, 1)
				c.lift.Force = mass * (way * gas * tail * keep + V3(-way.Z, 0, way.X) * steerIn * tail * FEEL.Bend * math.min(1, speed / 60))
			end
		end
		assist = up * ((-want - ang:Dot(up)) * mass * gain)
		-- keeps the body level with the road: no rolling over in corners or on kerbs
		local level = ground.Magnitude > 0.1 and ground.Unit or up
		local flatSpin = ang - up * ang:Dot(up)
		-- loose enough to lean into corners, tight enough to stay on its wheels
		assist += (up:Cross(level) * 190 - flatSpin * 15) * mass * (1 - dazed * 0.6)
		-- weight transfer: the body leans on its outer wheels, tall cars more than low ones
		local sideways = math.clamp(c.course * v, -260, 260)
		c.leanNow = (c.leanNow or 0) + (sideways - (c.leanNow or 0)) * math.min(1, dt * 6)
		assist -= fwd * (c.leanNow * mass * FEEL.Lean * math.clamp((model:GetAttribute("Height") or 5) / 5, 0.7, 1.6))
		-- sits back under power and dips its nose when braking, tall cars more than low ones
		c.push = (c.push or 0) + ((v - (c.lastV or v)) / dt - (c.push or 0)) * math.min(1, dt * 7)
		Drive.push = c.push
		local tall = math.clamp((model:GetAttribute("Height") or 5) / 5, 0.7, 1.5)
		assist += right * (mass * 460 * FEEL.Dive * tall * math.clamp(c.push / 48, -1.2, 1))
		-- pressed onto the road at speed
		root:ApplyImpulse(-up * mass * math.min(speed * speed * FEEL.Press, FEEL.PressMax) * dt)
	elseif up.Y < 0.55 and speed < 45 and c.air > 0.4 and workspace:Raycast(root.Position, V3(0, -7, 0), params) then
		-- lying on its side or roof: left and right rock it back onto its wheels
		c.air += dt
		c.lift.Force = Vector3.zero
		if c.trick then
			c.trick.down += dt
			land(c, up)
		end
		assist = (fwd * (steerIn * 4.6 - ang:Dot(fwd)) * (steerIn ~= 0 and 190 or 0) - ang * 8) * mass
	else
		c.air += dt
		c.fell = vel.Y
		assist = fly(c, cf, vel, ang, steerIn, hand, lean, dt)
	end
	Drive.air = c.air
	c.torque.Torque = assist

	local crush = c.crush
	if crush then
		crush.left -= dt
		local gone = not crush.other.Parent or crush.left <= 0
		if gone or crush.other.AssemblyLinearVelocity:Dot(crush.into) > crush.from then
			c.crush = nil
			local have = root.AssemblyLinearVelocity:Dot(crush.into)
			if not gone and have < crush.along then
				root.AssemblyLinearVelocity += crush.into * (crush.along - have) * 0.9
				c.quiet = os.clock() + 0.2
			end
		end
	end

	-- upside down for a while: put it back on its wheels
	-- full throttle and going nowhere: offer the way out
	if (gas > 0.5 or brake > 0.5) and speed < 4 and not Drive.frozen then
		c.pinned = (c.pinned or 0) + dt
		if c.pinned > 2 then
			c.pinned = -4
			later(State.fire, "stuck")
		end
	else
		c.pinned = math.max(0, (c.pinned or 0) - dt * 2)
	end
	if up.Y < 0.25 and speed < 14 then
		c.flipped += dt
		if c.flipped > 1.2 then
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
			later(Net.send, "Blinker", "")
		end
	else
		c.turned = nil
	end

	-- crashes
	-- coming down on the wheels is a landing, not a crash
	local shock = c.lastVel - vel
	if up.Y > 0.6 and shock.Y < 0 then
		shock = Util.flat(shock)
	end
	local hitBy = shock.Magnitude
	local struck = hitBy > 15 and c.lastVel.Magnitude > 13 and os.clock() > (c.quiet or 0)
	-- at high speed the physics needs two steps for one hit, so it is looked at when it is over
	local early = struck and not c.early
	c.early = early
	if struck and not early then
		local done = smash(c, cf, vel, shock)
		if done ~= false then
			c.quiet = os.clock() + 0.35
			if hitBy > 34 then
				later(State.fire, "crash", hitBy)
			end
			Drive.shake = math.max(Drive.shake, math.min(hitBy / 60, 1.4))
			if hitBy > 55 then
				Drive.dropCombo()
			end
		end
		if done then
			vel = c.lastVel
			v = vel:Dot(fwd)
		end
	end
	if not early then
		c.lastVel = vel
	end
	c.lastV = v
	-- how fast it was in the last tenth of a second, to know what it was like before a hit
	c.trace = c.trace or {}
	table.insert(c.trace, vel)
	if #c.trace > 7 then
		table.remove(c.trace, 1)
	end
	Drive.scrape = rubbing(c, cf, vel, speed)
	if Drive.scrape then
		-- metal on stone takes speed as well
		root.AssemblyLinearVelocity -= vel.Unit * math.min((10 + speed * 0.14) * dt, speed)
		c.lastVel = root.AssemblyLinearVelocity
	end

	-- gears: the dial, the sound, and a short breath when the box changes up
	local ratio = math.clamp(math.abs(v) / (c.pace or 1) / math.max(top, 1), 0, 1.1)
	c.box = c.box or Gears.new(Motors.of(model).box)
	Gears.step(c.box, ratio, gas, gas > 0.1 and (grounded < 2 or spinning), dt)
	if c.box.changed then
		later(State.fire, "gear", c.box.changed, gas)
	end
	Drive.rpm, Drive.pull, Drive.bite = c.box.rpm, c.box.pull, c.box.bite
	Drive.gear = Drive.reverse and "R" or speed < 2 and gas < 0.05 and "N" or tostring(c.box.gear)
	Drive.gas = gas
	Drive.mph = speed / MPH / (c.pace or 1)
	Drive.ratio = ratio

	-- style
	if c.broke and c.broke > 0 then
		addStyle(90 * c.broke, "SMASHED", "smash")
		c.broke = 0
	end
	if grounded >= 3 and math.abs(slip) > 0.24 and speed > 40 and v > 0 then
		addStyle(speed * math.min(math.abs(slip), 1) * dt * 5.4, "DRIFT", "drift")
		Drive.nitro = math.min(100, Drive.nitro + dt * 13)
		Drive.sliding = true
	else
		Drive.sliding = hand and speed > 20 and grounded > 0
	end
	if c.air > 0.4 and speed > 40 then
		addStyle(dt * 520, "AIR TIME", "air")
		combo.left = math.max(combo.left, 1) -- a long flight never ends the combo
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
						later(Audio.play, "swish")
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

local cam = { dir = V3(0, 0, -1), yaw = 0, pitch = 0, idle = 9, fov = 70, pull = 0, y = nil :: number? }
Drive.shake = 0
local noise = 0

local function cameraStep(dt: number)
	local c = car or ride
	local camera = workspace.CurrentCamera
	if not c or not c.root.Parent then
		return
	end
	if Drive.photo then
		return -- another part of the game is showing something
	end
	camera.CameraType = Enum.CameraType.Scriptable
	if c == ride then
		Drive.back = not typing() and UserInputService:IsKeyDown(K.V)
	end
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
	elseif Drive.air > 0.15 and speed > 16 then
		aimAt = vel.Unit -- the car may turn, the view flies on
	end
	if not Drive.aim then
		local k = 1 - math.exp(-dt * Util.lerp(6.4, 4.4, math.clamp(speed / 160, 0, 1))) -- swings round a moment after the car
		cam.dir = cam.dir:Lerp(aimAt, k)
		cam.dir = cam.dir.Magnitude > 0.05 and Util.flat(cam.dir).Unit or aimAt
	end
	local turn = CFrame.fromAxisAngle(V3(0, 1, 0), Drive.back and math.pi or cam.yaw)
	local dir = turn:VectorToWorldSpace(cam.dir)
	-- The view follows the height a little late, so you see the body work on its springs, and falls back when the car pulls
	local high = root.Position.Y
	cam.y = cam.y and math.clamp(cam.y + (high - cam.y) * (1 - math.exp(-dt * 11)), high - 1.4, high + 1.4) or high
	cam.pull += (math.clamp((Drive.push or 0) / 48, -1.2, 1) - cam.pull) * (1 - math.exp(-dt * 3.2))
	local focus = V3(root.Position.X, cam.y + tall * 0.55 + 0.8, root.Position.Z)
	local ratio = math.clamp(speed / 270, 0, 1.2)
	local dist = Drive.aim and len * 0.72 + 3 or len * 0.9 + 7 + ratio * 3.4 + cam.pull * 2.2 + (c.tow and c.tow.len * 0.8 or 0)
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
	local fov = Drive.aim and 62 or 68 + 20 * math.min(ratio, 1) ^ 1.3 + (Drive.boosting and 9 or 0) + Drive.draft * 5 + math.min(Drive.air, 1) * 5
	cam.fov += (fov - cam.fov) * math.min(1, dt * 5)
	camera.FieldOfView = cam.fov
end

-- ---------------------------------------------------- getting in and out

-- back to Roblox's own camera
local function release()
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = 70
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	local hum = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		camera.CameraSubject = hum
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	end
end

local function takeCamera(root: BasePart)
	local look = Util.flat(root.CFrame.LookVector)
	cam.dir = look.Magnitude > 0.05 and look.Unit or cam.dir
	cam.yaw, cam.pitch, cam.idle = 0, 0, 9
	params.FilterDescendantsInstances = { workspace.Map, workspace.Terrain }
end

local function stop()
	Drive.scrape = nil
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
	release()
	State.set("driving", nil)
end

local function begin(model: Model)
	stop()
	Drive.lightsTouched = false
	car = setup(model)
	takeCamera(car.root)
	local hum = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	end
	State.set("driving", model)
end

-- Riding along with somebody, or nil when that is over
local function along(model: Model?)
	if model == State.riding then
		return
	end
	local root = model and model.PrimaryPart
	ride = root and { model = model, root = root } or nil
	if root then
		cam.y = nil
		takeCamera(root)
	else
		Drive.back = false
		if not car then
			release()
		end
	end
	State.set("riding", model)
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
		end
		along(seat and seat.Name == "PassengerSeat" and model or nil)
		if not car then
			-- passengers must not pop out by jumping by accident either
			hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, seat == nil)
		end
	end
	hum:GetPropertyChangedSignal("SeatPart"):Connect(check)
	hum.Died:Connect(function()
		stop()
		along(nil)
	end)
	check()
end

-- the next change of speed is no crash: something small broke off
function Drive.calm(seconds: number)
	if car then
		car.quiet = math.max(car.quiet or 0, os.clock() + seconds)
		car.lastVel = car.root.AssemblyLinearVelocity
	end
end

-- a strong push for a while, and a full tank
function Drive.shove(seconds: number)
	if car then
		car.leap = os.clock() + seconds
		Drive.nitro = 100
	end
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
	State.on("smash", function()
		if car then
			car.broke = (car.broke or 0) + 1
		end
	end)
	-- A force stays the same until it is set again. On a phone that draws 20 pictures a second that would be long enough
	-- for the springs to push far past their goal, and the car would hop. So the car is worked out 60 times for every
	-- second of physics, no matter how many pictures the device manages.
	RunService.PreSimulation:Connect(function()
		if car then
			input = table.pack(readInput())
		end
	end)
	RunService.PostSimulation:Connect(afterwards)
	RunService:BindToSimulation(function(dt)
		if car then
			step(math.min(dt, 0.1))
		end
	end, Enum.StepFrequency.Hz60)
	RunService:BindToRenderStep("CarCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if car or ride then
			cameraStep(math.min(dt, 0.1))
		end
	end)
	if me.Character then
		task.spawn(watchCharacter, me.Character)
	end
	me.CharacterAdded:Connect(watchCharacter)
	me.CharacterRemoving:Connect(function()
		stop()
		along(nil)
	end)
	-- another player drove into this car. Their device has worked out the momentum, this one owns the car and moves it
	Net.on("Rammed", function(by: Model?, push: Vector3, spin: number)
		local c = car
		if not c or not c.root.Parent or c.root.Anchored or (c.hitOther == by and os.clock() - (c.hitAt or -9) < 0.7) then
			return -- (when both felt the same crash, each has its share already)
		end
		local hard = push.Magnitude
		c.quiet = os.clock() + 0.35
		c.root.AssemblyLinearVelocity += push + V3(0, math.min(hard * 0.06, 6), 0)
		c.root.AssemblyAngularVelocity += V3(0, spin, 0)
		c.lastVel = c.root.AssemblyLinearVelocity
		if hard > 30 then
			c.stunFor = math.clamp(hard / 150, 0.2, 0.6)
			c.stun, c.loose, c.throw = c.stunFor, 0, 0
		end
		Drive.shake = math.max(Drive.shake, math.min(hard / 60, 1.4))
	end)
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
