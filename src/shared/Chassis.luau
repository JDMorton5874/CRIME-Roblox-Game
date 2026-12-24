--[[
	Chassis: the body of a car that no person drives, as a real thing with weight.
	Newton: nothing in here puts a car anywhere. The engine, the brakes and the grip of its two axles push it, each with a
	limited force, and the physics engine works out the rest. A hit changes its speed and its spin by weight, it slides on
	until the tires have stopped it, and whoever hit it gets the same push back.
	Only its height above the road and which way is up are held by springs that never let go, so no car is ever thrown
	into the sky by a kerb.
	It runs wherever the car is simulated: on the server, or on the device of the player next to it (see Npc and Bodies).
]]
local Config = require(script.Parent.Config)

local V3 = Vector3.new
local UP = V3(0, 1, 0)
local ZERO = Vector3.zero
local Chassis = {}

-- what the tires hold, in studs per second squared, by who the car belongs to
local GRIP = { traffic = 84, parked = 90 }
local GRIP_CHASE = 116 -- cops, runners and rival crews
-- a push of 1 is 40 percent more grip and power, see Cops
Chassis.Push = 0.4
local SLIDE = 46 -- studs per second squared a car loses while it slides on locked wheels
local HARD = 9 -- a sudden change of speed above this, that the car did not cause itself, was a hit

local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
ground.IgnoreWater = true
local listed = false

-- the places where something pushes or holds the car. The server makes them once, everybody else finds them
function Chassis.prepare(root: BasePart)
	local function at(name: string, z: number): Attachment
		local a = Instance.new("Attachment")
		a.Name = name
		a.Position = V3(0, 0, z)
		a.Parent = root
		return a
	end
	at("AxleF", (root:FindFirstChild("HubFL") :: Attachment).Position.Z)
	at("AxleB", (root:FindFirstChild("HubRL") :: Attachment).Position.Z)
	local level = at("Level", 0)
	level.Axis, level.SecondaryAxis = UP, V3(1, 0, 0)
end

-- holder is a place nobody else sees: forces are the business of whoever simulates the car
function Chassis.new(model: Model, holder: Instance, role: string?): any
	local root = model.PrimaryPart
	local f = root and root:FindFirstChild("AxleF")
	local b = root and root:FindFirstChild("AxleB")
	local l = root and root:FindFirstChild("Level")
	if not root or not f or not b or not l then
		return nil
	end
	if not listed then
		listed = true
		ground.FilterDescendantsInstances = { workspace:WaitForChild("Map"), workspace.Terrain }
	end
	local mass = root.AssemblyMass
	local function force(at): VectorForce
		local v = Instance.new("VectorForce")
		v.Attachment0 = at
		v.RelativeTo = Enum.ActuatorRelativeTo.World
		v.ApplyAtCenterOfMass = false
		v.Force = ZERO
		v.Parent = holder
		return v
	end
	local ride = Instance.new("LinearVelocity")
	ride.Attachment0 = l
	ride.RelativeTo = Enum.ActuatorRelativeTo.World
	ride.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	ride.LineDirection = UP
	ride.LineVelocity = 0
	ride.ForceLimitsEnabled = true
	ride.MaxForce = 0
	ride.Parent = holder
	local level = Instance.new("AlignOrientation")
	level.Mode = Enum.OrientationAlignmentMode.OneAttachment
	level.Attachment0 = l
	level.AlignType = Enum.AlignType.PrimaryAxisParallel
	level.PrimaryAxis = UP
	level.MaxTorque = mass * 4000
	level.MaxAngularVelocity = 6
	level.Responsiveness = 18
	level.Parent = holder
	return {
		model = model, root = root, mass = mass, front = force(f), back = force(b), ride = ride, level = level, a = -f.Position.Z, b = b.Position.Z,
		rootY = (model:GetAttribute("RootY") or 2) + Config.Feel.Ride, grip = GRIP[role] or GRIP_CHASE, base = GRIP[role] or GRIP_CHASE, brakes = 64, air = 0, dip = 0, lean = 0, window = 0, on = true,
	}
end

-- how much better than normal this car holds the road right now
function Chassis.push(c: any, push: number)
	c.grip = c.base * (1 + push * Chassis.Push)
end

function Chassis.free(c: any)
	for _, i in { c.front, c.back, c.ride, c.level } do
		i:Destroy()
	end
end

-- on: this device works the car out. Off: somebody else does
function Chassis.set(c: any, on: boolean)
	if c.on ~= on then
		c.on = on
		c.front.Enabled, c.back.Enabled, c.ride.Enabled, c.level.Enabled = on, on, on, on
		c.was, c.window = nil, 0
	end
end

-- One axle: dir is where its wheels point, side is right of that. A tire only has so much grip for everything together,
-- and once it slides it holds less
local function tire(v: Vector3, dir: Vector3, side: Vector3, drive: number, half: number, grip: number): Vector3
	local across = -v:Dot(side) * half * 13
	local all, most = math.sqrt(drive * drive + across * across), grip * half
	local share = all > most and most * 0.86 / all or 1
	return (dir * drive + side * across) * share
end
-- wheels that do not turn: friction against whatever way it slides
local function locked(v: Vector3, half: number, grip: number): Vector3
	local s = v.Magnitude
	return s < 0.05 and ZERO or v * (-math.min(grip * half, s * half * 11) / s)
end

--[[
	k: how sharp it turns, radians per stud, left is positive. go: the speed the driver is after, below zero is backwards.
	pull: what the engine can do, below zero is the handbrake: the back slides, the front swings around.
	limp: nobody is driving right now, the wheels are locked.
	Returns how a hit changed its speed, a moment after one.
]]
function Chassis.step(c: any, dt: number, k: number, go: number, pull: number, limp: boolean): Vector3?
	local root = c.root
	local cf, vel = root.CFrame, root.AssemblyLinearVelocity
	local pos = cf.Position
	local f = V3(cf.LookVector.X, 0, cf.LookVector.Z)
	f = f.Magnitude > 0.05 and f.Unit or V3(0, 0, -1)
	local r = f:Cross(UP)
	local v = V3(vel.X, 0, vel.Z)
	local w = root.AssemblyAngularVelocity.Y
	local m = c.mass
	local half = m / 2

	-- Was it hit? A collision takes a few steps, so it is added up first
	local hit = nil
	if c.was and (v - c.was).Magnitude > HARD + 130 * dt then
		if c.window <= 0 then
			c.before = c.was
		end
		c.window = 0.05
	end
	if c.window > 0 then
		c.window -= dt
		if c.window <= 0 then
			hit = v - c.before
		end
	end
	c.was = v

	-- the road under its nose, its middle and its tail
	local here = workspace:Raycast(pos + V3(0, 6, 0), V3(0, -34, 0), ground)
	local nose = workspace:Raycast(pos + f * 9 + V3(0, 7, 0), V3(0, -34, 0), ground)
	local tail = workspace:Raycast(pos - f * 7 + V3(0, 7, 0), V3(0, -34, 0), ground)
	local y, slope = here and here.Position.Y, 0
	if nose and tail and math.abs(nose.Position.Y - tail.Position.Y) < 11 then
		slope = math.clamp((nose.Position.Y - tail.Position.Y) / 16, -0.7, 0.7)
		y = math.max(y or -math.huge, (nose.Position.Y * 7 + tail.Position.Y * 9) / 16)
	end
	if not y or pos.Y - c.rootY - y > 1.4 then
		-- in the air: nothing but gravity
		c.air += dt
		c.ride.MaxForce, c.level.MaxTorque = 0, m * 250
		c.front.Force, c.back.Force = ZERO, ZERO
		return hit
	end
	c.air = 0
	local vl = v:Dot(f)
	c.ride.MaxForce = m * workspace.Gravity * 3.6
	c.ride.LineVelocity = math.clamp((y + c.rootY - pos.Y) * 9, -60, 34) + slope * vl
	c.level.MaxTorque = m * 4000

	local soft = here and here.Instance == workspace.Terrain and 0.8 or 1
	-- how fast the road runs under each axle: the car's own speed and its spin
	local vf, vb = v - r * (w * c.a), v + r * (w * c.b)
	local along = 0
	if limp then
		c.front.Force = locked(vf, half, SLIDE * soft)
		c.back.Force = locked(vb, half, SLIDE * soft)
	elseif pull < 0 then
		local fdir = CFrame.fromAxisAngle(UP, k > 0 and 0.65 or -0.65):VectorToWorldSpace(f)
		c.front.Force = tire(vf, fdir, fdir:Cross(UP), 0, half, c.grip * soft)
		c.back.Force = locked(vb, half, SLIDE * 0.7 * soft)
	else
		local need = (go - vl) * (go < vl and 8 or 3.5) -- eases onto the gas, but a brake comes on at once
		if go < 0 then
			along = vl > 1 and math.max(need, -c.brakes) or math.clamp(need, -34, c.brakes)
		elseif need > 0 then
			along = vl < -1 and math.min(need, c.brakes) or math.min(need, pull * math.clamp(1.25 - math.abs(vl) / 330, 0.4, 1.2))
		else
			along = math.max(need, -c.brakes)
		end
		local turn = CFrame.fromAxisAngle(UP, math.clamp(math.atan(k * (c.a + c.b)), -0.65, 0.65))
		local fdir = turn:VectorToWorldSpace(f)
		local braking = along * vl < 0
		-- the engine drives the back wheels, the brakes work on all four and harder in front. The back holds a little
		-- longer than the front: too fast into a corner and it runs wide, it does not swap ends by itself
		local share = braking and 0.56 or 0
		c.front.Force = tire(vf, fdir, fdir:Cross(UP), along * m * share, half, c.grip * soft)
		c.back.Force = tire(vb, f, r, along * m * (1 - share), half, c.grip * soft * 1.08)
	end

	-- leans out of corners, dips on the brakes. Small, and never sudden
	c.dip += (math.clamp(-along * 0.00034, -0.013, 0.022) - c.dip) * math.min(1, dt * 7)
	c.lean += (math.clamp(w * vl * 0.00052, -0.042, 0.042) - c.lean) * math.min(1, dt * 7)
	local n = V3(-f.X * slope, 1, -f.Z * slope)
	if here and here.Normal.Y > 0.7 then
		n += r * (here.Normal:Dot(r) - n:Dot(r))
	end
	c.level.PrimaryAxis = (n.Unit + f * c.dip + r * c.lean).Unit
	return hit
end

return Chassis
