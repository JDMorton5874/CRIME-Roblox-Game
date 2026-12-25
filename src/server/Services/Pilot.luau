--[[
	Pilot: eyes and hands of a car without a person in it.
	It looks along a fan of paths the car could really drive, from full left to full right, sees which of them are free
	of walls, of holes and of other cars at the moment it would get there, and takes the best one. How far the best path
	is free also says how fast it may go. (The idea is called context steering, from Andrew Fray's chapter in Game AI Pro 2.)
]]
local Players = game:GetService("Players")
local Util = require(game:GetService("ReplicatedStorage").Shared.Util)
local Late = require(script.Parent.Late)

local V3 = Vector3.new
local UP = V3(0, 1, 0)
local Pilot = {}

Pilot.Grip = 80 -- studs per second squared a car holds in a corner. u.skill multiplies it
Pilot.Radius = 15 -- the tightest circle
Pilot.Brakes = 58
Pilot.Drift = 0.35 -- how far away from its nose a car can move and still be steered by that, in radians
local WIDE = 8.4 -- two cars closer than this touch
local BODY = V3(9.2, 3, 2) -- what has to fit through, well above every kerb
local FAN = { 0, 0.16, -0.16, 0.36, -0.36, 0.64, -0.64, 1, -1 }
local TIMES = { 0.2, 0.45, 0.75, 1.1, 1.6, 2.2 }

local solid = RaycastParams.new()
solid.FilterType = Enum.RaycastFilterType.Include
solid.RespectCanCollide = true
solid.FilterDescendantsInstances = { workspace:WaitForChild("Map") }
local floor = RaycastParams.new()
floor.FilterType = Enum.RaycastFilterType.Include
floor.IgnoreWater = true
floor.FilterDescendantsInstances = { workspace.Map, workspace.Terrain }

-- every car around, looked at once per step for all drivers together
local cars: { any } = {}
function Pilot.refresh(units: { any }, folder: Instance)
	table.clear(cars)
	for _, u in units do
		table.insert(cars, { root = u.root, pos = u.pos, vel = Util.flat(u.root.AssemblyLinearVelocity), dir = u.dir, model = u.model, unit = u })
	end
	for _, m in folder:GetChildren() do
		local root = m:IsA("Model") and m.PrimaryPart
		if root then
			local id = m:GetAttribute("Driver")
			local pos, dir = Late.pose(root, id and Late.of(Players:GetPlayerByUserId(id)) or 0)
			table.insert(cars, { root = root, pos = pos, vel = Util.flat(root.AssemblyLinearVelocity), dir = dir, model = m })
		end
	end
end

-- Right of way between two cars that stop each other: cops, then rivals, then everybody else. After that whoever is
-- further ahead in the line, and then the one who was there first
local importance = { cop = 1, runner = 2, hunter = 3, traffic = 4 }
function Pilot.first(a: any, b: any): boolean
	local x, y = importance[a.kind] or 5, importance[b.kind] or 5
	if x ~= y then
		return x < y
	elseif (a.rank or 9) ~= (b.rank or 9) then
		return (a.rank or 9) < (b.rank or 9)
	end
	return a.born < b.born
end

-- a point on the circle the car drives when it turns k radians per stud
local function onPath(pos: Vector3, dir: Vector3, left: Vector3, k: number, s: number): Vector3
	if math.abs(k) < 1e-4 then
		return pos + dir * s
	end
	return pos + dir * (math.sin(k * s) / k) + left * ((1 - math.cos(k * s)) / k)
end

-- flat distance from a point to a car, seen as a line from its nose to its tail
local function toCar(p: Vector3, at: Vector3, dir: Vector3): number
	local rel = Util.flat(p - at)
	return (rel - dir * math.clamp(rel:Dot(dir), -5.5, 5.5)).Magnitude
end

-- How far this path is free, whether it leaves the road, and which car is in the way
local function look(u, pos, left, k, reach, speed, near): (number, boolean, any?)
	local free, by = reach, nil
	for _, t in TIMES do
		local s = speed * t
		if s > reach + 4 then
			break
		end
		-- the front half of the car is what arrives first
		local p = onPath(pos, u.way, left, k, math.min(s, reach) + 5)
		for _, c in near do
			local d = toCar(p, c.pos + c.vel * t, c.dir)
			if d < WIDE and d < c.now - 0.4 and s < free then
				free, by = s, c.model
			end
		end
		if free < reach then
			break
		end
	end
	local a = pos - V3(0, u.rootY, 0)
	local off = false
	local parts = math.abs(k) * reach > 0.9 and 3 or 2 -- the tighter the bend, the shorter the straight pieces
	local piece = reach / parts
	for i = 1, parts do
		local s = piece * i
		if s - piece >= free then
			break
		end
		local b = onPath(pos, u.way, left, k, s)
		local ground = workspace:Raycast(V3(b.X, a.Y + 10, b.Z), V3(0, -44, 0), floor)
		if not ground or math.abs(ground.Position.Y - a.Y) > piece * 0.62 + 1.5 then
			free, by = math.min(free, s - piece), nil -- a hole or a cliff
			break
		end
		off = off or ground.Instance == workspace.Terrain
		b = ground.Position
		local from = a + V3(0, 4.7, 0)
		local to = b + V3(0, 4.7, 0)
		if (to - from).Magnitude > 0.5 then
			local wall = workspace:Blockcast(CFrame.lookAt(from, to), BODY, to - from, solid)
			if wall and wall.Normal.Y < 0.5 then
				local room = s - piece + wall.Distance
				if room < free then
					free, by = room, nil
				end
				break
			end
		end
		a = b
	end
	return free, off, by
end

-- Which side has more room to turn around? If both have the same it is the left one, because everybody drives on the right
local function roomier(pos: Vector3, dir: Vector3, left: Vector3): number
	local from = pos + V3(0, 2.4, 0)
	local function room(way: Vector3): number
		local hit = workspace:Spherecast(from, 2, way.Unit * 36, solid)
		return hit and hit.Distance or 36
	end
	return room(dir + left) + room(left) >= room(dir - left) + room(-left) - 5 and 1 or -1
end

--[[
	Where to turn and how fast, to get to goal. Returns radians per stud (left is positive) and a speed.
	o.road: rather stays on the road. o.touch: a model it does not mind hitting.
]]
function Pilot.think(u: any, goal: Vector3, want: number, o: any?): (number, number)
	local now = os.clock()
	if now < (u.thinkAt or 0) and u.k then
		return u.k, math.min(want, u.safe or want)
	end
	u.thinkAt = now + 0.09
	local pos, speed = u.pos, math.max(math.abs(u.speed), 9)
	local way = u.way
	local left = UP:Cross(way)
	local most = math.min(1 / Pilot.Radius, Pilot.Grip * (u.skill or 1) / (speed * speed))
	local to = Util.flat(goal - pos)
	local dist = math.max(to.Magnitude, 0.1)
	local angle = math.atan2(way:Cross(to).Y, way:Dot(to))
	-- the circle that goes exactly through the goal. To turn around it picks a side once and stays with it
	local ideal
	if math.abs(angle) > 1.5 then
		u.turning = u.turning or (math.abs(angle) < 2.2 and math.sign(angle) or roomier(pos, way, left))
		ideal = u.turning * most
	else
		u.turning = nil
		ideal = math.clamp(2 * math.sin(angle) / dist, -most, most)
	end
	local need = math.clamp(16 + speed * 1.15, 26, 130)
	need = math.min(need, dist + 8)

	local near = {}
	for _, c in cars do
		if c.root ~= u.root and not (o and o.touch == c.model) and math.abs(c.pos.Y - pos.Y) < 11 and Util.dist2(c.pos, pos) < need + 40 then
			c.now = toCar(pos + u.dir * 5, c.pos, c.dir)
			table.insert(near, { pos = c.pos, vel = c.vel, dir = c.dir, now = c.now, model = c.model })
		end
	end

	-- The way back at speed: handbrake, and the car swings around. Needs room to slide
	if u.stunts and math.abs(angle) > 2.1 and speed > 30 and speed < 72 and now > (u.spinAt or 0) then
		u.spinAt = now + 1.5
		local slide = speed * speed / 78 + 14
		if look(u, pos, left, 0, slide, speed, near) >= slide then
			u.spin, u.spinSide, u.spinAt = now + 1.5, u.turning, now + 5
		end
	end

	local best, bestScore, bestFree, bestBy = ideal, -math.huge, 0, nil
	for i = 0, #FAN do
		local k = i == 0 and ideal or FAN[i] * most
		local reach = math.min(need, 2.4 / math.max(math.abs(k), 0.001))
		local free, off, by = look(u, pos, left, k, reach, speed, near)
		local bad = off and o and o.road
		if i == 0 and free >= reach and not bad then
			best, bestFree = k, need
			break -- nothing in the way: no need to look any further
		end
		local score = 1 - math.abs(k - ideal) / (2 * most) + 1.9 * math.min(free / reach, 1) - math.abs(k - (u.k or 0)) / most * 0.12
		if bad then
			score -= 0.55
		end
		if score > bestScore then
			best, bestScore, bestFree, bestBy = k, score, free >= reach and need or free, by
		end
	end
	u.k = best
	u.by = bestBy
	u.free = bestFree
	u.blocked = bestFree < need
	u.safe = bestFree < need and math.sqrt(2 * Pilot.Brakes * math.max(0, bestFree - 7)) or math.huge
	-- far too fast for where it wants to go
	if math.abs(angle) > 0.8 and speed > 30 then
		u.safe = math.min(u.safe, math.max(24, speed * 0.86))
	end
	return best, math.min(want, u.safe)
end

--[[
	Down the road. The fan above sees what is right in front of the car, this looks along the line it is going to drive, as
	far as it takes to brake: who is in my lane, how fast are they, is the other lane better, and does somebody cross?
	p and s: the points of the line and how far each is from the start, at: where the car is. Returns the point to steer to
	and the speed, both changed for the cars ahead.
]]
local GAP = 17 -- from the middle of one car to the middle of the next
local LANES = { 0, 11, -10 } -- its own, the one to the left, the edge of the road
local EASY = 50 -- studs per second squared it plans to brake with
local CRAWL = 14
local AHEAD = { 0.35, 0.7, 1.05, 1.4, 1.8, 2.2 } -- seconds
-- How fast you can come up behind somebody: slow enough to stop when he does. (Peter Gipps, 1981)
local function behindOf(gap: number, his: number): number
	return math.max(0, math.sqrt(math.max(0, 56 + 2 * EASY * (gap - GAP) + his * his * 0.83)) - 7.5)
end
function Pilot.lane(u: any, p: { Vector3 }, s: { number }, at: number, n: number, to: Vector3, want: number): (Vector3, number)
	local now = os.clock()
	local pos, speed = u.pos, math.max(u.speed, 0)
	if now >= (u.laneAt or 0) then
		u.laneAt = now + 0.1
		local range = speed * speed / (2 * EASY) + 34
		local limit = { math.huge, math.huge, math.huge }
		for _, c in cars do
			if c.root ~= u.root and math.abs(c.pos.Y - pos.Y) < 16 and Util.dist2(c.pos, pos) < range + 12 then
				-- the closest piece of the line
				local best, j = 15, nil
				for i = at, n do
					if s[i] - s[at] > range then
						break
					end
					local d = Util.dist2(p[i], c.pos)
					if d < best then
						best, j = d, i
					end
				end
				-- somebody from the side: where will he be when I get there?
				local v = c.vel.Magnitude
				if v > 8 and math.abs(c.vel:Dot(u.dir)) < v * 0.75 and speed > 14 and not (c.unit and Pilot.first(u, c.unit) and v < 40) then
					local i = at
					for _, t in AHEAD do
						local far = speed * t
						while i < n and s[i] - s[at] < far do
							i += 1
						end
						if s[i] - s[at] < far - 8 or far > range then
							break
						end
						if Util.dist2(p[i], c.pos + c.vel * t) < 9.5 then
							local stop = math.sqrt(2 * EASY * math.max(far - 18, 0))
							for l in limit do
								limit[l] = math.min(limit[l], stop)
							end
							break
						end
					end
				end
				if j and j > at then
					local way = Util.flat(p[math.min(j + 1, n)] - p[j - 1])
					way = way.Magnitude > 0.1 and way.Unit or u.dir
					local aside = Util.flat(c.pos - p[j]):Dot(UP:Cross(way))
					local gap, with = s[j] - s[at], c.vel:Dot(way)
					for l, shift in LANES do
						if math.abs(aside - shift) < 7 then
							-- a car that comes towards us leaves less room
							local room = with < -4 and gap * speed / (speed - with) - 12 or gap
							limit[l] = math.min(limit[l], behindOf(room, math.max(with, 0)))
						end
					end
				end
			end
		end
		-- changes lanes only when it is worth it, and goes back as soon as its own is free
		local mine = u.lane or 1
		local pick = 1
		for l = 2, #LANES do
			local better = l == mine and 1 or 1.2
			if limit[1] < want * 0.92 and limit[l] > limit[pick] * better + (l == mine and 0 or 6) then
				pick = l
			end
		end
		u.lane, u.limit = pick, limit[pick]
	end
	local goal = LANES[u.lane or 1]
	local shift = u.shift or 0
	shift += math.clamp(goal - shift, -0.5, 0.5) -- 15 studs per second, at 30 steps
	u.shift = shift
	if math.abs(shift) > 0.3 then
		local way = Util.flat(to - pos)
		if way.Magnitude > 1 then
			to += UP:Cross(way.Unit) * shift
		end
	end
	-- it never stops because of this, only slows down to walking pace: what is really close the fan sees better
	return to, math.min(want, math.max(u.limit or want, CRAWL))
end

-- The same for a car that drives freely: whoever is straight ahead, as far as it takes to brake
function Pilot.ahead(u: any, want: number): number
	local pos, speed = u.pos, math.max(u.speed, 0)
	local range = speed * speed / (2 * EASY) + 30
	for _, c in cars do
		if c.root ~= u.root and math.abs(c.pos.Y - pos.Y) < 14 then
			local rel = Util.flat(c.pos - pos)
			local far = rel:Dot(u.dir)
			if far > 4 and far < range and (rel - u.dir * far).Magnitude < 7.5 then
				want = math.min(want, math.max(behindOf(far, math.max(c.vel:Dot(u.dir), 0)), CRAWL))
			end
		end
	end
	return want
end

-- Is there room for this car over there, coming from where it is now?
function Pilot.room(u: any, there: Vector3): boolean
	for _, c in cars do
		if c.root ~= u.root and math.abs(c.pos.Y - there.Y) < 8 and toCar(there, c.pos, c.dir) < 13 then
			return false
		end
	end
	local from = u.root.Position + V3(0, 2.4, 0)
	local way = Util.flat(there - u.root.Position)
	return way.Magnitude < 0.5 or workspace:Spherecast(from, 2.5, way + way.Unit * 9, solid) == nil
end

-- Is there room to back up?
function Pilot.behind(u: any): boolean
	local pos = u.pos
	for _, c in cars do
		if c.root ~= u.root and math.abs(c.pos.Y - pos.Y) < 8 and toCar(pos - u.dir * 13, c.pos, c.dir) < 8 then
			return false
		end
	end
	return workspace:Spherecast(pos + V3(0, 2.4, 0), 2, u.dir * -17, solid) == nil
end

return Pilot
