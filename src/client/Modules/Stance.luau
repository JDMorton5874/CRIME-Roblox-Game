--[[
	Stance: how somebody holds a gun. Both hands are on it, the chest turns to where it points, the head looks there and the
	legs go where the person walks. Between shots of a phone player it hangs low. Every device works that out by itself for
	everybody it shows, players and officers: only the direction is sent.
	Roblox's own animations keep running underneath. This only bends the joints that matter, after them and before the physics.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Gear = require(ReplicatedStorage.Shared.Gear)
local Net = require(ReplicatedStorage.Shared.Net)

local V3 = Vector3.new
local UP, ZERO = V3(0, 1, 0), Vector3.zero
local me = Players.LocalPlayer
local Stance = {}

--[[
	at: where the grip is while it points at something, low: where it rests. Both seen from the middle between the shoulders
	of a normal body: right, up, ahead. down and across: how far the muzzle hangs down and to the left while it rests
	turn: how far the chest stands sideways, so the left arm gets further to the front
	fore: where the left hand holds on, seen from the grip
	eye: where the grip is in first person, seen from the camera: right, up, ahead
]]
local pistol = { at = V3(0.05, 0.2, 1.4), low = V3(0.12, -0.62, 0.95), down = 0.95, across = 0.25, turn = 0, eye = V3(0.36, -0.52, 1.3), fore = CFrame.new(-0.12, -0.08, -0.03) * CFrame.Angles(0, -0.5, 0) }
local function long(z: number, y: number): any
	return { at = V3(0.44, 0.02, 0.95), low = V3(0.42, -0.5, 0.8), down = 0.6, across = 0.75, turn = -0.5, eye = V3(0.42, -0.5, 1.0), fore = CFrame.new(-0.04, y, z) * CFrame.Angles(-1.25, 0, 0.5) }
end
local holds = { Pistol = pistol, Taser = pistol, SMG = long(-0.86, 0.02), Shotgun = long(-1.3, 0.1), Rifle = long(-1.38, 0.08), Marksman = long(-1.2, 0.12) }
Stance.holds = holds

local TWIST = 1.15 -- how far the upper body turns away from the legs, in radians
local ARM = 1.58 -- shoulder to wrist of a normal body
local FAR = 320 -- studs from which nobody sees how a gun is held

local held: { [Model]: any } = {}
local heard: { [number]: Vector3 } = {} -- where other players point, as their own device says

-- ------------------------------------------------------- the skeleton

local function joint(part: Instance?, name: string): any
	local j = part and part:FindFirstChild(name)
	if j and j:IsA("AnimationConstraint") and j.Attachment0 and j.Attachment1 then
		return { j = j, a = j.Attachment0.CFrame, b = j.Attachment1.CFrame }
	elseif j and j:IsA("Motor6D") then
		return { j = j, a = j.C0, b = j.C1 }
	end
	return nil
end

-- a turn that puts x and the bone on their axes
local function frame(x: Vector3, bone: Vector3): CFrame
	return CFrame.fromMatrix(ZERO, x, -bone, x:Cross(-bone))
end
-- one arm: how long its two bones are and how they lie in their parts. Not every body has them straight down the middle
local function limb(char: Model, side: string): any
	local upper, lower, hand = char:FindFirstChild(side .. "UpperArm"), char:FindFirstChild(side .. "LowerArm"), char:FindFirstChild(side .. "Hand")
	local s, e, w = joint(upper, side .. "Shoulder"), joint(lower, side .. "Elbow"), joint(hand, side .. "Wrist")
	if not s or not e or not w then
		return nil
	end
	local one, two = e.a.Position - s.b.Position, w.a.Position - e.b.Position
	if one.Magnitude < 0.05 or two.Magnitude < 0.05 then
		return nil
	end
	local function own(bone: Vector3): CFrame
		local b = bone.Unit
		local x = V3(1, 0, 0) - b * b.X
		return frame(x.Unit, b):Inverse()
	end
	return { s = s, e = e, w = w, one = one.Magnitude, two = two.Magnitude, f1 = own(one), f2 = own(two) }
end

local function mix(j: any, want: CFrame, w: number)
	j.j.Transform = w >= 0.999 and want or j.j.Transform:Lerp(want, w)
	j.last = j.j.Transform
end
-- nothing animates this joint any more, so it goes back to straight
local function let(j: any?)
	if j and j.last and j.j.Transform == j.last then
		j.j.Transform = CFrame.identity
	end
end

-- Bends an arm so its hand is where it should be. pole: which way the elbow points
local function reach(a: any, chest: CFrame, hand: CFrame, pole: Vector3, w: number)
	local from = (chest * a.s.a).Position
	local to = (hand * a.w.b).Position - from
	local d = math.clamp(to.Magnitude, math.abs(a.one - a.two) + 0.05, a.one + a.two - 0.01)
	local n = to.Unit
	local side = pole - n * pole:Dot(n)
	side = side.Magnitude > 0.05 and side.Unit or UP
	local along = (a.one * a.one - a.two * a.two + d * d) / (2 * d)
	local elbow = from + n * along + side * math.sqrt(math.max(a.one * a.one - along * along, 0))
	local wrist = from + n * d
	local hinge = side:Cross(n)
	local upper = CFrame.new(from) * frame(hinge, (elbow - from).Unit) * a.f1 * CFrame.new(-a.s.b.Position)
	local lower = CFrame.new(elbow) * frame(hinge, (wrist - elbow).Unit) * a.f2 * CFrame.new(-a.e.b.Position)
	local palm = CFrame.new(wrist) * hand.Rotation * CFrame.new(-a.w.b.Position)
	mix(a.s, (chest * a.s.a):Inverse() * upper * a.s.b, w)
	mix(a.e, (upper * a.e.a):Inverse() * lower * a.e.b, w)
	mix(a.w, (lower * a.w.a):Inverse() * palm * a.w.b, w)
end

-- ----------------------------------------------------- every frame

local upright = {
	[Enum.HumanoidStateType.Running] = true, [Enum.HumanoidStateType.RunningNoPhysics] = true, [Enum.HumanoidStateType.Jumping] = true,
	[Enum.HumanoidStateType.Freefall] = true, [Enum.HumanoidStateType.Landed] = true,
}

-- in first person Roblox hides the whole body. The arms stay, they hold the gun
local function arms(char: Model, clear: number)
	for _, name in { "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperArm", "LeftLowerArm", "LeftHand" } do
		local p = char:FindFirstChild(name)
		if p and p:IsA("BasePart") and p.LocalTransparencyModifier ~= clear then
			p.LocalTransparencyModifier = clear
		end
	end
end

local function forget(char: Model, s: any)
	held[char] = nil
	for _, j in { s.hips, s.waist, s.neck, s.right.s, s.right.e, s.right.w, s.left.s, s.left.e, s.left.w } do
		let(j)
	end
	if s.mine then
		s.hum.AutoRotate = true
		if s.first then
			arms(char, 1)
		end
	end
end

-- walking backwards is the same step the other way round
local function stride(s: any, back: boolean)
	if not back and not s.back then
		return
	end
	s.back = back
	local animator = s.hum:FindFirstChildOfClass("Animator")
	for _, t in animator and animator:GetPlayingAnimationTracks() or {} do
		if t.Name:find("Walk") or t.Name:find("Run") then
			local v = math.abs(t.Speed) * (back and -1 or 1)
			if t.Speed ~= v then
				t:AdjustSpeed(v)
			end
		end
	end
end

local function step(dt: number)
	local eye = workspace.CurrentCamera.CFrame.Position
	for char, s in held do
		local root = s.root
		if not char.Parent or not root.Parent or s.hum.Health <= 0 then
			forget(char, s)
			continue
		end
		local foot = s.hum.SeatPart == nil and not s.hum.PlatformStand
		s.w = math.clamp(s.w + (foot and not s.gone and dt or -dt) * 8, 0, 1)
		if s.w <= 0 then
			if s.gone then
				forget(char, s)
			elseif s.mine then
				s.hum.AutoRotate = true
			end
			continue
		end
		local want = foot and not s.gone and s.want or nil
		if s.mine then
			local turn = want ~= nil and upright[s.hum:GetState()] == true
			s.hum.AutoRotate = not turn
			local flat = want and V3(want.X, 0, want.Z) or ZERO
			if turn and flat.Magnitude > 0.05 then
				local k = 1 - math.exp(-dt * (s.first and 60 or 15))
				root.CFrame = CFrame.new(root.Position) * root.CFrame.Rotation:Lerp(CFrame.lookAt(ZERO, flat), k)
			end
		elseif (root.Position - eye).Magnitude > FAR then
			continue
		end
		local w = s.w * s.w * (3 - 2 * s.w)
		s.up += ((want and 1 or 0) - s.up) * (1 - math.exp(-dt * 16))
		if want then
			s.dir = s.dir:Lerp(want, 1 - math.exp(-dt * (s.first and 60 or 26)))
			s.dir = s.dir.Magnitude > 0.05 and s.dir.Unit or want
		end
		s.kick *= math.exp(-dt * 13)
		local at = root.CFrame
		local rel = at:VectorToObjectSpace(s.dir)
		local yaw = math.clamp(math.atan2(-rel.X, -rel.Z), -TWIST, TWIST) * s.up
		local pitch = math.clamp(math.asin(math.clamp(rel.Y, -1, 1)), -1.1, 1.1) * s.up

		-- the legs go where the person walks, backwards when that is closer
		local v = at:VectorToObjectSpace(root.AssemblyLinearVelocity)
		local walk, back = 0, false
		if v.X * v.X + v.Z * v.Z > 9 then
			walk = math.atan2(-v.X, -v.Z)
			if math.abs(walk) > 1.75 then
				walk -= math.sign(walk) * math.pi
				back = true
			end
			walk = math.clamp(walk, -1.1, 1.1)
		end
		if s.mine then
			stride(s, back)
		end
		s.legs += (walk * w - s.legs) * (1 - math.exp(-dt * 11))
		local hips = s.hips
		-- far away bodies are not animated every frame: then the pose under it is still the same one
		local under = hips.j.Transform
		if hips.last and under == hips.last then
			under = hips.under
		end
		hips.under = under
		hips.j.Transform = CFrame.Angles(0, s.legs, 0) * under
		hips.last = hips.j.Transform
		local low = at * hips.a * hips.last * hips.b:Inverse()

		-- the chest
		local k = s.hold
		local base = low * s.waist.a
		local chest = at.Rotation * CFrame.Angles(0, yaw + k.turn, 0) * CFrame.Angles(pitch * 0.35, 0, 0)
		mix(s.waist, base.Rotation:Inverse() * chest * s.waist.b.Rotation, w * 0.92)
		local body = base * s.waist.last * s.waist.b:Inverse()

		-- the gun, and a hand on each end of it
		local rest = CFrame.Angles(0, k.across, 0) * CFrame.Angles(-k.down, 0, 0)
		local aim = at.Rotation * rest:Lerp(CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0), s.up)
		local mid = (body * s.right.s.a).Position:Lerp((body * s.left.s.a).Position, 0.5)
		local o = k.low:Lerp(k.at, s.up) * s.scale
		local place = at.Rotation * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
		local gun = CFrame.new(mid + place:VectorToWorldSpace(V3(o.X, o.Y, -o.Z + s.kick * 0.5))) * aim * CFrame.Angles(s.kick, 0, 0)
		if s.first then
			local e = k.eye
			gun = workspace.CurrentCamera.CFrame * CFrame.new(e.X, e.Y, -e.Z + s.kick * 0.5) * CFrame.Angles(s.kick * 0.6, 0, 0)
		end
		local out = at.RightVector
		reach(s.right, body, gun * s.grip, out * 0.5 - UP, w)
		reach(s.left, body, gun * k.fore * s.hand, out * -0.55 - UP, w)

		-- and the eyes on the target
		if s.neck then
			local look = at.Rotation * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch * 0.8, 0, 0)
			mix(s.neck, (body * s.neck.a).Rotation:Inverse() * look * s.neck.b.Rotation, w * 0.9)
		end
	end
end

-- ------------------------------------------------------- for the others

-- char takes this gun in its hands. handle: the part at its grip, welded to the right hand. False while that weld is missing
function Stance.take(char: Model, handle: BasePart, id: string): boolean
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	local rightHand, leftHand = char:FindFirstChild("RightHand"), char:FindFirstChild("LeftHand")
	local hips, waist = joint(char:FindFirstChild("LowerTorso"), "Root"), joint(char:FindFirstChild("UpperTorso"), "Waist")
	local right, left = limb(char, "Right"), limb(char, "Left")
	local weld = rightHand and rightHand:FindFirstChild("RightGrip")
	local l = leftHand and leftHand:FindFirstChild("LeftGripAttachment")
	if not hum or not root or not hips or not waist or not right or not left or not weld or not l or not holds[id] then
		return false
	end
	local old = held[char]
	held[char] = {
		hum = hum, root = root, handle = handle, hold = holds[id], mine = char == me.Character,
		hips = hips, waist = waist, neck = joint(char:FindFirstChild("Head"), "Neck"), right = right, left = left,
		-- from the grip of the gun to the hand that holds it
		grip = weld.C1 * weld.C0:Inverse(), hand = l.CFrame:Inverse(),
		scale = (right.one + right.two) / ARM, w = old and old.w or 0, up = 0, legs = old and old.legs or 0, kick = 0,
		dir = root.CFrame.LookVector, want = old and old.want or nil,
	}
	return true
end
-- where to point it, as a direction in the world. nil: it hangs low. first: seen through the eyes of this person
function Stance.point(char: Model, dir: Vector3?, first: boolean?)
	local s = held[char]
	if s then
		s.want = dir and dir.Magnitude > 0.01 and dir.Unit or nil
		s.first = first == true
		if s.first and not s.gone then
			arms(char, 0)
		end
	end
end
function Stance.kick(char: Model, n: number)
	local s = held[char]
	if s then
		s.kick = math.min(s.kick + n, 0.5)
	end
end
function Stance.drop(char: Model)
	local s = held[char]
	if s then
		s.gone = true
	end
end
-- the middle between the shoulders of whoever this is
function Stance.chest(char: Model): Vector3?
	local t = char:FindFirstChild("UpperTorso") or char.PrimaryPart
	return t and t.Position + UP * 0.35 or nil
end

-- players take guns out and put them away
local function follow(player: Player)
	local function person(char: Model)
		local function added(t: Instance)
			local id = t:IsA("Tool") and t:GetAttribute("Gear")
			if not id or not holds[id] then
				return
			end
			for _ = 1, 40 do
				local handle = t:FindFirstChild("Handle")
				if t.Parent ~= char or handle and Stance.take(char, handle, id) then
					break
				end
				task.wait(0.05)
			end
		end
		char.ChildAdded:Connect(added)
		char.ChildRemoved:Connect(function(t)
			local s = held[char]
			if s and s.handle.Parent == t then
				s.gone = true
			end
		end)
		for _, c in char:GetChildren() do
			task.spawn(added, c)
		end
	end
	if player.Character then
		task.spawn(person, player.Character)
	end
	player.CharacterAdded:Connect(person)
end

function Stance.start()
	for id in holds do
		assert(Gear.list[id], id)
	end
	Players.PlayerAdded:Connect(follow)
	for _, p in Players:GetPlayers() do
		follow(p)
	end
	Players.PlayerRemoving:Connect(function(p)
		heard[p.UserId] = nil
	end)
	Net.on("Aim", function(who, dir)
		local p = who ~= me.UserId and Players:GetPlayerByUserId(who)
		if p and p.Character then
			Stance.point(p.Character, dir)
		end
	end)
	RunService.PreSimulation:Connect(step)
	-- tell the others where this player points: often while it moves, now and then while it does not
	local last, sent = nil :: Vector3?, 0
	RunService.Heartbeat:Connect(function()
		local s = me.Character and held[me.Character]
		if not s or s.gone then
			last = nil
			return
		end
		local dir = s.want or ZERO
		local now = os.clock()
		if now - sent > 0.12 and (not last or (last - dir).Magnitude > 0.03) or now - sent > 1.5 then
			last, sent = dir, now
			Net.quick("Aim", dir)
		end
	end)
end

return Stance
