--[[
	Officers: what a cop does when you are on foot. The cruiser stops, the officer gets out and runs after you. Next to you
	for a moment means you are caught (Heat). With one or two stars that is all they want. From three stars on they carry a
	gun: they shout first, then they shoot, and not very well while you run. You can shoot back or run them over, and then
	they go down like everybody else in this county. When you drive off they run back to their car and the chase goes on.
	In a car chase nobody gets out.
]]
local CollectionService = game:GetService("CollectionService")
local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Gear = require(Shared.Gear)
local Net = require(Shared.Net)
local Uniforms = require(Shared.Uniforms)
local Util = require(Shared.Util)
local Cops = require(script.Parent.Cops)
local Heat = require(script.Parent.Heat)
local Late = require(script.Parent.Late)
local Npc = require(script.Parent.Npc)
local Oof = require(script.Parent.Oof)
local Smoke = require(script.Parent.Smoke)
local Vehicles = require(script.Parent.Vehicles)

local V3 = Vector3.new
local UP = V3(0, 1, 0)
local Officers = {}
Officers.shot = nil :: ((Player, string, number, Vector3) -> ())? -- given by Combat: what a bullet of theirs does

local MOST = 8 -- on the whole server
local SPEED = { 14.4, 15.4, 16.4, 17, 17.6 } -- you run 16
local HP = { 90, 100, 130, 170, 190 }
local AIM = { 0, 0, 0.62, 0.78, 0.92 } -- how well they shoot
local ARMS = { {}, {}, { "Pistol" }, { "Pistol", "SMG", "Shotgun" }, { "SMG", "Shotgun", "Rifle" } }
local REACH = { Pistol = 75, SMG = 62, Shotgun = 38, Rifle = 115 }
local HURTS = { Pistol = 7, SMG = 4, Shotgun = 13, Rifle = 8 }
local GRAB = 6.5 -- studs from which they have you
local shouts = {
	stop = { "Stop right there!", "Hey! Police!", "Don't make me run!", "Freeze!" },
	gun = { "Drop it! Hands up!", "Police! On the ground!", "Last warning!" },
	gone = { "He's in a car! Go, go!", "Back to the car!" },
}

local folder = workspace:FindFirstChild("Officers") or Instance.new("Folder")
folder.Name = "Officers"
folder.Parent = workspace
local list: { any } = {}
local byModel: { [Model]: any } = {}
local rng = Random.new()

local function anim(hum: Humanoid, id: number): AnimationTrack
	local a = Instance.new("Animation")
	a.AnimationId = "rbxassetid://" .. id
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
	local t = animator:LoadAnimation(a)
	t.Priority = Enum.AnimationPriority.Core
	return t
end

local function say(o, kind: string)
	if os.clock() - (o.said or -9) < 3 then
		return
	end
	o.said = os.clock()
	local t = shouts[kind]
	Net.near(o.root.Position, 160, "Say", o.model, t[rng:NextInteger(1, #t)])
end

-- ------------------------------------------------------ out of the car

-- the place next to a door: left for the driver, right for the other one
local function door(u, side: number): Vector3?
	local root = u.root
	local wide = root.Size.X / 2 + 2.2
	for _, s in { side, -side } do
		local to = root.CFrame:VectorToWorldSpace(V3(s * wide, 0, 0.5))
		local from = root.Position + UP * 1.2
		if not workspace:Raycast(from, to * 1.25, Vehicles.groundParams) then
			local floor = Vehicles.ground(root.Position + to)
			if floor and math.abs(floor.Position.Y - root.Position.Y) < 7 then
				return floor.Position
			end
		end
	end
	return nil
end

local function make(u, target: Player, side: number): boolean
	local at = door(u, side)
	if not at then
		return false
	end
	local stars = math.clamp(Heat.get(target), 1, 5)
	local model = Uniforms.officer(stars, rng)
	local hum, root = model:FindFirstChildOfClass("Humanoid") :: Humanoid, model:FindFirstChild("HumanoidRootPart") :: BasePart
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.BreakJointsOnDeath, hum.RequiresNeck = false, false
	hum.MaxHealth, hum.Health = HP[stars], HP[stars]
	hum.WalkSpeed = SPEED[stars]
	hum.UseJumpPower, hum.JumpPower = true, 46
	for _, s in { Enum.HumanoidStateType.FallingDown, Enum.HumanoidStateType.Ragdoll, Enum.HumanoidStateType.Swimming, Enum.HumanoidStateType.Seated } do
		hum:SetStateEnabled(s, false)
	end
	model.PrimaryPart = root
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	local pos = Vehicles.position(target) or at + u.dir
	local look = Util.flat(pos - at)
	model:PivotTo(CFrame.lookAt(at, at + (look.Magnitude > 1 and look or u.dir)) + UP * (hum.HipHeight + root.Size.Y / 2 + 0.1))
	model.Parent = folder
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	-- turns him towards you while his feet go somewhere else. Setting his CFrame would stop him every time
	local mid = Instance.new("Attachment")
	mid.Name = "Mid"
	mid.Parent = root
	local turn = Instance.new("AlignOrientation")
	turn.Mode, turn.Attachment0 = Enum.OrientationAlignmentMode.OneAttachment, mid
	turn.MaxTorque, turn.Responsiveness, turn.Enabled = 1e6, 28, false
	turn.Parent = root
	CollectionService:AddTag(model, "Officer")
	local o = {
		model = model, hum = hum, root = root, unit = u, target = target, side = side, stars = stars, born = os.clock(), idle = anim(hum, 507766388), run = anim(hum, 913376220), air = anim(hum, 507767968),
		turn = turn, pos = root.Position, still = 0, burst = 0, nextShot = 0, seen = os.clock(),
	}
	o.idle:Play(0)
	table.insert(list, o)
	byModel[model] = o
	u.out = (u.out or 0) + 1
	return true
end

-- the car is empty for good and stands there for a while
local function abandon(u)
	if u.dead or u.kind ~= "cop" then
		return
	end
	u.kind, u.target = "parked", nil
	u.gone = os.clock() + 35
	u.model:SetAttribute("Role", "parked")
	u.model:SetAttribute("Siren", nil)
end

local function leave(o)
	local i = table.find(list, o)
	if i then
		table.remove(list, i)
	end
	byModel[o.model] = nil
	local u = o.unit
	u.out = math.max((u.out or 1) - 1, 0)
end

-- somebody got back in: with everybody on board the car goes on
local function aboard(o)
	leave(o)
	o.model:Destroy()
end

local function gone(o)
	leave(o)
	o.unit.crew = (o.unit.crew or 1) - 1
	if o.unit.crew <= 0 then
		abandon(o.unit)
	end
end

function Officers.of(model: Model): any?
	return byModel[model]
end

-- He falls over, says OOF and is gone in a cloud (see the client's Puff). No blood, nobody dies
local function down(o, vel: Vector3)
	if o.down then
		return
	end
	o.down = true
	gone(o)
	o.model:SetAttribute("Aim", nil)
	Oof.fall(o.model, vel)
	o.hum.Health = 0
	local model = o.model
	task.delay(2.6, function()
		model:Destroy()
	end)
end

-- returns true if that was it
function Officers.hurt(model: Model, amount: number, push: Vector3): boolean
	local o = byModel[model]
	if not o or o.down then
		return false
	end
	o.angry = os.clock()
	o.flinch = os.clock() + 0.5 -- and he lets go of you
	if o.hum.Health - amount <= 0 then
		down(o, push)
		return true
	end
	o.hum:TakeDamage(amount)
	return false
end
function Officers.stun(model: Model, secs: number)
	local o = byModel[model]
	if o then
		o.stun = os.clock() + secs
	end
end

-- how many of them could grab this player right now
function Officers.grip(player: Player): number
	local n = 0
	for _, o in list do
		if o.target == player and not o.back and o.near and os.clock() > (o.stun or 0) then
			n += 1
		end
	end
	return n
end
function Officers.sees(player: Player): boolean
	for _, o in list do
		if o.target == player and o.sees then
			return true
		end
	end
	return false
end
-- somebody shoots around here
function Officers.around(pos: Vector3, range: number): number
	local n = 0
	for _, o in list do
		if Util.dist2(o.root.Position, pos) < range then
			n += 1
		end
	end
	return n
end

-- ------------------------------------------------------------- walking

local function clear(a: Vector3, b: Vector3): boolean
	return workspace:Raycast(a, b - a, Vehicles.groundParams) == nil
end

-- straight at it when nothing is in the way, else around it
local function go(o, goal: Vector3, now: number)
	local pos = o.root.Position
	local way = Util.flat(goal - pos)
	local direct = way.Magnitude < 140 and math.abs(goal.Y - pos.Y) < 7 and clear(pos - UP * 1.2, goal - UP * 1.2) and clear(pos + UP * 1.4, goal + UP * 1.4)
	if direct then
		o.path = nil
	elseif now > (o.nextPath or 0) and not o.asking then
		o.nextPath, o.asking = now + 0.9, true
		task.spawn(function()
			local path = PathfindingService:CreatePath({ AgentRadius = 1.8, AgentHeight = 5.2, AgentCanJump = true, AgentCanClimb = false })
			local ok = pcall(path.ComputeAsync, path, pos, goal)
			o.asking = false
			if ok and path.Status == Enum.PathStatus.Success then
				o.path, o.at = path:GetWaypoints(), 2
			end
		end)
	end
	local to = goal
	if o.path then
		local p = o.path[o.at]
		while p and Util.dist2(p.Position, pos) < 2.6 do
			o.at += 1
			p = o.path[o.at]
			if p and p.Action == Enum.PathWaypointAction.Jump then
				o.hum.Jump = true
			end
		end
		if p then
			to = p.Position
		else
			o.path = nil
		end
	end
	-- a fence, a wall as high as his knee, or simply stuck
	local dir = Util.flat(to - pos)
	if dir.Magnitude > 1 then
		local ahead = dir.Unit * 3.4
		if workspace:Raycast(pos - UP * 1.6, ahead, Vehicles.groundParams) and not workspace:Raycast(pos + UP * 2.6, ahead, Vehicles.groundParams) then
			o.hum.Jump = true
		end
	end
	o.hum:MoveTo(to)
	o.moving = true
end

-- a car comes straight at him: out of the way, if he is quick enough
local function traffic(o, now: number): boolean
	local pos = o.root.Position
	for _, m in Vehicles.folder:GetChildren() do
		local r = m:IsA("Model") and m.PrimaryPart
		if r and (r.Position - pos).Magnitude < 90 then
			local driver = Vehicles.driver(m)
			local at, look = Late.pose(r, Late.of(driver))
			local vel = Util.flat(r.AssemblyLinearVelocity)
			local speed = vel.Magnitude
			if speed > 15 then
				local box = CFrame.lookAt(at, at + look)
				local p = box:PointToObjectSpace(pos)
				if math.abs(p.X) < r.Size.X / 2 + 1 and math.abs(p.Z) < (m:GetAttribute("Length") or 19) / 2 + 1 and math.abs(p.Y) < 6 then
					if driver and driver:GetAttribute("Team") == "Street" then
						Heat.atLeast(driver, 3)
						Net.send(driver, "HitMark", "oof")
					end
					down(o, vel * 0.62 + UP * math.clamp(speed * 0.22, 9, 30))
					return true
				end
				local rel = Util.flat(pos - at)
				local along = rel:Dot(vel.Unit)
				local side = rel - vel.Unit * along
				if along > 0 and along / speed < 0.95 and side.Magnitude < 6.5 and now > (o.dodged or 0) then
					o.dodged = now + 1.6
					if rng:NextNumber() < 0.6 then
						local away = side.Magnitude > 0.4 and side.Unit or vel.Unit:Cross(UP)
						o.leap, o.leapTo = now + 0.55, pos + away * 11
						o.hum.Jump = speed > 60
					end
				end
			end
		end
	end
	return false
end

local function fire(o, at: Vector3, d: number, running: boolean, car: Model?)
	local id = o.gun
	local info = Gear.list[id]
	local muzzle = o.model:FindFirstChild("Head").Position
	local chance = math.clamp(1.08 - d / 105, 0.16, 0.85) * AIM[o.stars] * (running and 0.55 or 1)
	local hit = rng:NextNumber() < chance
	local miss = rng:NextUnitVector() * rng:NextNumber(1.6, 3.8)
	local to = at + (hit and rng:NextUnitVector() * 0.4 or miss)
	local ray = to - muzzle
	if not hit then
		to = muzzle + ray.Unit * math.min(info.range, d + 60)
		local wall = workspace:Raycast(muzzle, to - muzzle, Vehicles.groundParams)
		to = wall and wall.Position or to
	end
	Net.near(muzzle, 420, "Shot", 0, id, muzzle, to, o.model)
	if hit then
		if car then
			Vehicles.hurt(car, info.carDamage * 0.4)
		elseif Officers.shot then
			Officers.shot(o.target, id, HURTS[id] * (1 - 0.35 * d / REACH[id]), muzzle)
		end
	end
end

local function think(o, now: number)
	local root, hum = o.root, o.hum
	local t = o.target
	local char = t.Parent and t.Character
	local troot = char and char:FindFirstChild("HumanoidRootPart")
	local thum = char and char:FindFirstChildOfClass("Humanoid")
	local stars = t.Parent and Heat.get(t) or 0
	local pos = root.Position
	o.moving, o.near = false, false
	if traffic(o, now) then
		return
	end
	if now < (o.stun or 0) then
		o.model:SetAttribute("Aim", nil)
		hum:MoveTo(pos)
		return
	end
	if now < (o.leap or 0) then
		hum.WalkSpeed = 27
		hum:MoveTo(o.leapTo)
		o.moving = true
		return
	end
	local alive = troot and thum and thum.Health > 0 and stars > 0 and not t:GetAttribute("Moving")
	local car = alive and Vehicles.with(t)
	local d = troot and (troot.Position - pos).Magnitude or math.huge
	if alive and car and not o.back and (d > 34 or Vehicles.speed(t) > 7) then
		o.back = now
		say(o, "gone")
	elseif not alive and not o.back then
		o.back = now
	elseif o.back and alive and not car then
		o.back = nil -- on foot again
	end
	if stars > o.stars then
		o.stars = math.clamp(stars, 1, 5)
	end

	-- eyes. Smoke hides you from them too
	local head = o.model:FindFirstChild("Head")
	o.sees = alive and head and d < Config.SightRange and not Smoke.covers(troot.Position) and (d < 30 or Util.flat(root.CFrame.LookVector):Dot(Util.flat(troot.Position - pos).Unit) > -0.2) and clear(head.Position, troot.Position + UP * 1.2) or false
	if o.sees then
		o.seen, o.where = now, troot.Position
	end

	if o.back then
		hum.AutoRotate, o.turn.Enabled = true, false
		o.model:SetAttribute("Aim", nil)
		local u = o.unit
		local home = not u.dead and u.hp > 0 and u.kind == "cop" and door(u, o.side)
		hum.WalkSpeed = 19
		if home and Util.dist2(home, pos) < 150 then
			if Util.dist2(home, pos) < 4.5 or now - o.back > 14 then
				aboard(o)
				return
			end
			go(o, home + UP * 3, now)
		else
			-- no car any more: he goes his way when nobody is close
			local near = math.huge
			for _, p in Players:GetPlayers() do
				local q = Vehicles.position(p)
				near = q and math.min(near, Util.dist2(q, pos)) or near
			end
			if near > 110 or now - o.back > 16 then
				gone(o)
				o.model:Destroy()
			end
		end
		return
	end

	-- where he thinks you are
	local goal = o.sees and troot.Position + troot.AssemblyLinearVelocity * V3(0.22, 0, 0.22) or now - o.seen < 3.5 and troot.Position or o.where or troot.Position
	local running = Util.flat(troot.AssemblyLinearVelocity).Magnitude > 9
	local hostile = (t:GetAttribute("Hostile") or 0) > workspace:GetServerTimeNow() or now - (o.angry or -99) < 8
	local speed = SPEED[o.stars]

	if o.stars >= 3 and not o.gun then
		local arms = ARMS[o.stars]
		o.gun = arms[rng:NextInteger(1, #arms)]
		Uniforms.arm(o.model, o.gun)
	end
	-- the closest one goes for you unless you shoot, the others keep their distance and cover him
	local first = true
	for _, q in list do
		if q ~= o and q.target == t and not q.back and q.d and q.d < d - 2 then
			first = false
		end
	end
	o.d = d
	local shoots = o.gun and o.sees and d < REACH[o.gun] and (hostile or not first or d > 26)
	o.model:SetAttribute("Aim", o.gun and o.sees and d < 130 and t.UserId or nil)
	if shoots then
		if not o.warned then
			o.warned = now
			o.nextShot = now + 1.5
			say(o, "gun")
		end
		if now >= o.nextShot and now > (o.flinch or 0) then
			if o.burst <= 0 then
				o.burst = o.gun == "Shotgun" and 1 or rng:NextInteger(2, 4)
			end
			o.burst -= 1
			o.nextShot = now + (o.burst > 0 and math.max(1 / Gear.list[o.gun].rate, 0.13) or rng:NextNumber(0.9, 1.9) * (o.stars == 3 and 1.35 or 1))
			fire(o, troot.Position + UP * 0.4, d, running, car or nil)
		end
		speed *= 0.72
	elseif now - o.born < 2 or d < 40 then
		say(o, "stop")
	end
	hum.WalkSpeed = now < (o.flinch or 0) and speed * 0.4 or speed

	o.near = o.sees and d < GRAB and not car and now > (o.flinch or 0)
	if o.near and d < 3.4 then
		hum:MoveTo(pos)
	elseif shoots and hostile and d < 30 and d > 9 then
		-- cover fire: now and then a few steps to the side
		if now > (o.nextStep or 0) then
			o.nextStep = now + rng:NextNumber(1.4, 2.8)
			local side = Util.flat(troot.Position - pos).Unit:Cross(UP) * rng:NextNumber(-9, 9)
			o.stepTo = pos + side
		end
		if o.stepTo and Util.dist2(o.stepTo, pos) > 1.5 then
			go(o, o.stepTo, now)
		else
			hum:MoveTo(pos)
		end
	else
		go(o, goal, now)
	end
	-- looks at you, not where his feet go
	local flat = Util.flat(troot.Position - pos)
	local face = o.gun ~= nil and o.sees and flat.Magnitude > 1
	if face then
		o.turn.CFrame = CFrame.lookAt(Vector3.zero, flat)
	end
	hum.AutoRotate, o.turn.Enabled = not face, face
	-- lost you for good, or cannot get anywhere
	o.still = o.moving and (pos - o.pos).Magnitude < 0.35 and d > 9 and o.still + 0.1 or 0
	if o.still > 0.7 then
		hum.Jump = true
	end
	if o.still > 6 or now - o.seen > 14 or d > 330 then
		o.back = now
		o.still = 0
	end
end

-- the legs. The client's Stance does the rest
local function move(o)
	local v = Util.flat(o.root.AssemblyLinearVelocity).Magnitude
	local flying = o.hum.FloorMaterial == Enum.Material.Air
	local want = flying and "air" or v > 1.5 and "run" or "idle"
	if want ~= o.does then
		if o.does then
			o[o.does]:Stop(0.15)
		end
		o.does = want
		o[want]:Play(0.15)
	end
	if want == "run" then
		o.run:AdjustSpeed(math.clamp(v / 15.5, 0.4, 1.8))
	end
end

function Officers.start()
	-- the cruiser has stopped close to somebody on foot. Returns true when they are out
	Cops.getOut = function(u, target: Player): boolean
		if #list >= MOST then
			return false
		end
		u.crew = u.crew or (Heat.get(target) >= 4 and 2 or 1)
		local first = make(u, target, -1)
		if first and u.crew > 1 and #list < MOST then
			task.delay(0.5, function()
				if not u.dead and (u.out or 0) > 0 and (u.out or 0) < (u.crew or 1) then
					make(u, target, 1)
				end
			end)
		end
		return first
	end
	Npc.eyes, Npc.grip = Officers.sees, Officers.grip
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.1 then
			return
		end
		acc = 0
		local now = os.clock()
		for _, o in table.clone(list) do
			if not o.model.Parent or not o.root.Parent or o.root.Position.Y < -30 then
				gone(o)
				o.model:Destroy()
			else
				local ok, err = pcall(think, o, now)
				if not ok then
					warn("[Officers]", err)
					gone(o)
					o.model:Destroy()
				elseif not o.down and o.model.Parent then
					move(o)
					o.pos = o.root.Position
				end
			end
		end
	end)
end

return Officers
