--[[
	Limp: a body that goes down. What flies and falls is a double that only exists on this device, with weight, joints that
	bend as far as people do, and a skin that touches the ground, walls and cars. The real character stays where it is, out
	of sight, so nothing in the game can be thrown off by it. When the player is back on their feet the double is gone.
	No blood, nothing comes off.

	Head first into something solid at more than 100 mph (Impact.flies): the driver goes out through the windshield. This
	device sees that at once, the server confirms it a moment later.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Impact = require(ReplicatedStorage.Shared.Impact)
local Net = require(ReplicatedStorage.Shared.Net)
local Util = require(ReplicatedStorage.Shared.Util)
local Audio = require(script.Parent.Audio)
local Drive = require(script.Parent.Drive)
local Puff = require(script.Parent.Puff)
local State = require(script.Parent.State)

local V3 = Vector3.new
local me = Players.LocalPlayer
local Limp = {}

local MOST = 150 -- studs per second a body can have
local FAR = 500 -- studs from which it is worth showing

-- how far a joint gives way when nobody holds it any more: to the sides, then backwards and forwards. The joints newer
-- bodies come with are made for standing up, with their ankles somebody lying down looks like a table
local bends = {
	Neck = { 45, -50, 50 }, Waist = { 28, -45, 35 }, Shoulder = { 110, -85, 85 }, Elbow = { 18, -2, 132 }, Wrist = { 45, -40, 40 },
	Hip = { 45, -28, 80 }, Knee = { 7, -120, 2 }, Ankle = { 42, -50, 45 },
}
-- somebody flying through a windshield: arms in front of the head, legs trailing
local dive = { Shoulder = 150, Elbow = 35, Hip = 18, Knee = -32, Waist = -8, Neck = 12, Ankle = -20 }

local function lookup(list: { [string]: any }, name: string): any
	for k, v in list do
		if name:find(k) then
			return v
		end
	end
	return nil
end

local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include
ground.RespectCanCollide = true

local bodies: { [Model]: any } = {} -- [real character] = its double

local function skin(char: Model): { any }
	local list = {}
	for _, d in char:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			table.insert(list, d)
		end
	end
	return list
end
local function fade(list: { any }, clear: number)
	for _, d in list do
		d.LocalTransparencyModifier = clear
	end
end

local function drop(char: Model)
	local b = bodies[char]
	if not b then
		return
	end
	bodies[char] = nil
	b.double:Destroy()
	if char.Parent then
		fade(b.skin, 0)
	end
	if b.mine and Drive.photo == b then
		Drive.photo = nil
		workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	end
end

-- The joints of a double: which part hangs on which, and where
local function jointsOf(double: Model, root: BasePart?)
	local list = {}
	for _, j in double:GetDescendants() do
		if j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then
			local a, b = j.Attachment0, j.Attachment1
			table.insert(list, { name = j.Name, joint = j, p0 = a.Parent, p1 = b.Parent, c0 = a.CFrame, c1 = b.CFrame })
		elseif j:IsA("Motor6D") and j.Part0 and j.Part1 then
			table.insert(list, { name = j.Name, joint = j, p0 = j.Part0, p1 = j.Part1, c0 = j.C0, c1 = j.C1, stiff = true })
		end
	end
	for i = #list, 1, -1 do
		if list[i].p0 == root or list[i].p1 == root then
			table.remove(list, i)
		end
	end
	return list
end

-- two parts of a body that sit next to each other do not push each other away
local function apart(a: Instance?, b: Instance?)
	if a and b then
		local n = Instance.new("NoCollisionConstraint")
		n.Part0, n.Part1 = a :: BasePart, b :: BasePart
		n.Parent = a
	end
end

-- vel: the speed it flies off with. at: where it starts and which way it faces, nil for right where the character is
function Limp.body(char: Model, vel: Vector3, spin: Vector3, at: CFrame?): Model?
	if bodies[char] or not char.Parent then
		return nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	local torso = char:FindFirstChild("LowerTorso") or char:FindFirstChild("Torso")
	if not root or not torso then
		return nil
	end
	char.Archivable = true
	local double = char:Clone()
	double.Name = "Limp"
	for _, d in double:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Sound") or d:IsA("BillboardGui") or d:IsA("Tool") or d:IsA("ForceField") then
			d:Destroy()
		end
	end
	for _, tag in CollectionService:GetTags(double) do
		CollectionService:RemoveTag(double, tag)
	end
	local hum = double:FindFirstChildOfClass("Humanoid")
	if hum then
		-- only there so the clothes stay on, it must not try to stand up
		hum.RequiresNeck, hum.BreakJointsOnDeath, hum.AutomaticScalingEnabled = false, false, false
		hum.PlatformStand = true
		hum:ChangeState(Enum.HumanoidStateType.Physics)
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	local dRoot = double:FindFirstChild("HumanoidRootPart") :: BasePart
	local base = double:FindFirstChild(torso.Name) :: BasePart
	double.PrimaryPart = base
	local joints = jointsOf(double, dRoot)
	dRoot:Destroy()

	if at then
		-- pose it part by part, from the hips outwards
		base.CFrame = at
		local placed, left = { [base] = true }, #joints
		for _ = 1, 8 do
			for _, j in joints do
				if placed[j.p0] and not placed[j.p1] then
					local turn = lookup(dive, j.name) or 0
					j.p1.CFrame = j.p0.CFrame * j.c0 * CFrame.Angles(math.rad(turn), 0, 0) * j.c1:Inverse()
					placed[j.p1] = true
					left -= 1
				end
			end
			if left <= 0 then
				break
			end
		end
	end

	local limbs = {}
	for _, j in joints do
		if j.stiff then
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			-- the ball bends around its own x axis, people bend around theirs, which points sideways
			a.CFrame, b.CFrame = j.c0, j.c1
			a.Parent, b.Parent = j.p0, j.p1
			local s = Instance.new("BallSocketConstraint")
			s.Name = j.name
			s.Attachment0, s.Attachment1 = a, b
			s.Parent = j.p0
		end
		apart(j.p0, j.p1)
		j.joint:Destroy()
	end
	for _, s in double:GetDescendants() do
		if s:IsA("BallSocketConstraint") then
			local limit = lookup(bends, s.Name) or { 40, -45, 45 }
			s.LimitsEnabled, s.TwistLimitsEnabled = true, true
			s.UpperAngle, s.TwistLowerAngle, s.TwistUpperAngle = limit[1], limit[2], limit[3]
			s.MaxFrictionTorque = 5
			s.Restitution = 0
		end
	end
	for _, pair in { { "LeftUpperLeg", "RightUpperLeg" }, { "UpperTorso", "LeftUpperLeg" }, { "UpperTorso", "RightUpperLeg" }, { "LowerTorso", "LeftLowerLeg" }, { "LowerTorso", "RightLowerLeg" }, { "Head", "LowerTorso" } } do
		apart(double:FindFirstChild(pair[1]), double:FindFirstChild(pair[2]))
	end
	for _, p in double:GetDescendants() do
		if p:IsA("BasePart") then
			local limb = p.Parent == double
			p.Anchored = false
			p.CollisionGroup = "Body"
			p.CanCollide, p.CanTouch, p.CanQuery = limb, false, false
			p.Massless = not limb
			p.CustomPhysicalProperties = PhysicalProperties.new(1, 0.42, 0.02, 3, 1) -- cloth on asphalt slides quite far
			p.LocalTransparencyModifier = 0
			if limb then
				table.insert(limbs, p)
			end
		end
	end
	double.Parent = workspace
	vel = vel.Magnitude > MOST and vel.Unit * MOST or vel
	local mid = base.Position
	for _, p in limbs do
		p.AssemblyLinearVelocity = vel + spin:Cross(p.Position - mid)
		p.AssemblyAngularVelocity = spin
	end

	local head = double:FindFirstChild("Head") or base
	local core = { base, double:FindFirstChild("UpperTorso") or base, head }
	local b = { double = double, base = base, limbs = limbs, core = core, last = {}, vel = vel, age = 0, thud = 0, dir = Util.flat(vel), skin = skin(char) }
	fade(b.skin, 1)
	for _, p in core do
		b.last[p] = p.Position
	end
	b.dir = b.dir.Magnitude > 4 and b.dir.Unit or Util.flat(workspace.CurrentCamera.CFrame.LookVector).Unit
	b.mine = me.Character == char
	b.officer = char:HasTag("Officer")
	if b.officer then
		Puff.word(mid)
		for _, name in { "Cap", "Helmet" } do
			local hat = double:FindFirstChild(name, true)
			if hat then
				Puff.hat(hat, vel * 0.7)
			end
		end
	end
	bodies[char] = b
	if b.mine then
		Drive.photo = b -- the camera belongs to the body now
		b.eye, b.look = workspace.CurrentCamera.CFrame.Position, mid
	end
	return double
end

-- before every step of the physics: a Humanoid keeps switching off the arms and legs of its body, so they would sink into
-- the ground, and Roblox's own camera keeps showing the character that is hidden
local function hold()
	for _, b in bodies do
		for _, p in b.limbs do
			p.CanCollide = true
		end
		fade(b.skin, 1)
	end
end

-- after every step of the physics
local function step(dt: number)
	for char, b in bodies do
		b.age += dt
		-- an officer does not lie around: he is gone in a cloud (see Puff)
		if b.officer and b.age > 1.35 then
			if b.base.Parent and not b.puffed then
				b.puffed = true
				Puff.at(b.base.Position)
				for _, d in b.double:GetDescendants() do
					if d:IsA("BasePart") or d:IsA("Decal") then
						d.LocalTransparencyModifier = 1
					end
				end
			end
			continue
		end
		if not char.Parent or b.age > 9 or not b.base.Parent then
			drop(char)
			continue
		end
		-- Nothing passes through anything solid, however fast it is
		for _, p in b.core do
			local from, to = b.last[p], p.Position
			local way = to - from
			if way.Magnitude > 0.05 and way.Magnitude < 40 then
				local hit = workspace:Raycast(from, way, ground)
				if hit then
					local back = hit.Position + hit.Normal * (p.Size.Y / 2 + 0.05) - to
					for _, q in b.limbs do
						q.CFrame += back
						local v = q.AssemblyLinearVelocity
						q.AssemblyLinearVelocity = v - hit.Normal * math.min(v:Dot(hit.Normal), 0)
					end
				end
			end
		end
		for _, p in b.core do
			b.last[p] = p.Position
		end
		-- muscles and cloth take the spin out of it, and no knock makes it faster than it came
		local calm = math.exp(-dt * 1.6)
		for _, p in b.limbs do
			local v, w = p.AssemblyLinearVelocity, p.AssemblyAngularVelocity
			if v.Magnitude > MOST then
				p.AssemblyLinearVelocity = v.Unit * MOST
			end
			p.AssemblyAngularVelocity = w.Magnitude > 22 and w.Unit * 22 or w * calm
		end
		local v = b.base.AssemblyLinearVelocity
		local knock = (v - b.vel).Magnitude
		b.vel = v
		if knock > 16 and b.age - b.thud > 0.14 then
			b.thud = b.age
			local r = b.car and b.car.PrimaryPart
			local onCar = r and (r.Position - b.base.Position).Magnitude < 13
			Audio.take(onCar and "bodyCar" or "bodyRoad", b.base.Position, math.clamp(knock / 62, 0.2, 1), 0.96 + math.random() * 0.1, { min = 24, range = 260 })
			if b.mine then
				Drive.shake = math.max(Drive.shake, math.clamp(knock / 90, 0, 0.8))
			end
		end
	end
end

-- the camera stays behind the flight and comes a little closer
local function watch(dt: number)
	for _, b in bodies do
		if b.mine and Drive.photo == b then
			local camera = workspace.CurrentCamera
			camera.CameraType = Enum.CameraType.Scriptable
			b.look = b.look:Lerp(b.base.Position + V3(0, 0.6, 0), 1 - math.exp(-dt * 9))
			local want = b.look - b.dir * 15 + V3(0, 7.5, 0)
			local hit = workspace:Raycast(b.look, want - b.look, ground)
			if hit then
				want = hit.Position + hit.Normal * 0.6
			end
			b.eye = b.eye:Lerp(want, 1 - math.exp(-dt * 2.6))
			Drive.shake = math.max(0, Drive.shake - dt * 2.6)
			local s = Drive.shake * 0.4
			local t = os.clock() * 24
			camera.CFrame = CFrame.lookAt(b.eye, b.look) * CFrame.new(math.noise(t, 1) * s, math.noise(t, 7) * s, 0)
			camera.Focus = CFrame.new(b.look)
			camera.FieldOfView += (64 - camera.FieldOfView) * math.min(1, dt * 3)
		end
	end
end

-- Out through the windshield. vel: how fast the car was before it stopped
function Limp.out(char: Model, model: Model, vel: Vector3)
	local root = model.PrimaryPart
	local dir = Util.flat(vel)
	if not root or bodies[char] or dir.Magnitude < 20 or (root.Position - workspace.CurrentCamera.CFrame.Position).Magnitude > FAR then
		return
	end
	local speed = dir.Magnitude
	dir = dir.Unit
	-- it starts over the hood, right in front of the glass, so it never sits inside of the bodywork
	local hum = char:FindFirstChildOfClass("Humanoid")
	local seat = hum and hum.SeatPart or model:FindFirstChild("DriverSeat")
	local top, front = root.Position.Y + root.Size.Y / 2, 0
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p.Name == "BodyBox" then
			top = p.Position.Y + p.Size.Y / 2
		elseif p:IsA("BasePart") and p.Name == "RoofBox" then
			front = root.CFrame:PointToObjectSpace(p.Position).Z - p.Size.Z / 2
			-- the frame of the windshield is out of the way for as long as it takes to get through
			if p.CanCollide then
				p.CanCollide = false
				task.delay(0.3, function()
					p.CanCollide = true
				end)
			end
		end
	end
	local x = seat and seat:IsA("BasePart") and root.CFrame:PointToObjectSpace(seat.Position).X * 0.6 or 0
	local at = root.CFrame * V3(x, 0, front - 0.4)
	at = V3(at.X, math.max(top, root.Position.Y) + 1.9, at.Z)
	-- glass, wheel and dashboard take almost half of the speed
	local fly = dir * speed * 0.56 + V3(0, 11, 0)
	local side = dir:Cross(V3(0, 1, 0))
	local tumble = dir * (math.random() < 0.5 and -1 or 1) * (1.5 + math.random() * 2)
	local double = Limp.body(char, fly, side * -2.4 + tumble + V3(0, math.random(-10, 10) / 14, 0), CFrame.lookAt(at, at + dir) * CFrame.Angles(-math.rad(68), 0, 0))
	if double then
		bodies[char].car = model
	end
	State.fire("windshield", { model = model, at = at, vel = fly })
end

function Limp.start()
	ground.FilterDescendantsInstances = { workspace:WaitForChild("Map"), workspace.Terrain }
	RunService.PreSimulation:Connect(hold)
	RunService.PostSimulation:Connect(step)
	RunService:BindToRenderStep("Limp", Enum.RenderPriority.Camera.Value + 2, watch)

	State.on("impact", function(i)
		local char = me.Character
		if not char or i.model ~= State.driving or i.other or me:GetAttribute("Opening") then
			return
		end
		local d = i.model.PrimaryPart.CFrame:VectorToObjectSpace(i.into)
		if Impact.flies(i.hard, i.kind, -d.Z) then
			Limp.out(char, i.model, i.before)
			-- if the server saw it differently everything goes on as if nothing had been
			task.delay(1.6, function()
				local hum = char:FindFirstChildOfClass("Humanoid")
				if hum and hum.Health > 0 then
					drop(char)
				end
			end)
		end
	end)
	-- somebody went down. model: the car they flew out of, nil when they were on foot
	Net.on("Limp", function(char: Model?, vel: Vector3, model: Model?)
		if not char or not char.PrimaryPart or bodies[char] then
			return
		end
		if model then
			Limp.out(char, model, vel)
		elseif (char.PrimaryPart.Position - workspace.CurrentCamera.CFrame.Position).Magnitude < FAR then
			local side = Util.flat(vel):Cross(V3(0, 1, 0))
			Limp.body(char, vel, side.Magnitude > 1 and side.Unit * -3 or V3(1, 0, 0.4))
		end
	end)
	me.CharacterAdded:Connect(function(new)
		for char, b in bodies do
			if b.mine and char ~= new then
				drop(char)
			end
		end
	end)
end

return Limp
