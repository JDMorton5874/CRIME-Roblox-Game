--[[
	Path: a way to drive, thought through to its end before the car gets there.
	It takes the points of a route, rounds the corners the way a driver takes them, keeps to the right lane, and works out
	from the end back to the start how fast the car may be at every point. So it brakes before a corner and not in it.
]]
local Roads = require(script.Parent.Roads)
local Util = require(script.Parent.Util)

local V3 = Vector3.new
local UP = V3(0, 1, 0)
local Path = {}

local STEP = 7 -- studs between two points of a finished path
local SLOW = 20 -- no corner is taken slower than this
local KEEP = 6 -- points of the old way it still drives before a new one begins

-- the same line with a point every STEP studs
local function even(raw: { Vector3 }): { Vector3 }
	local out, rest = { raw[1] }, STEP
	for i = 2, #raw do
		local a, b = raw[i - 1], raw[i]
		local len = (b - a).Magnitude
		local at = rest
		while at <= len do
			table.insert(out, a:Lerp(b, at / len))
			at += STEP
		end
		rest = at - len
	end
	if (out[#out] - raw[#raw]).Magnitude > 1 then
		table.insert(out, raw[#raw])
	end
	return out
end

-- Every point becomes the middle of its neighbours. That turns corners into arcs and leaves straight roads alone
local function rounded(p: { Vector3 }, round: number): { Vector3 }
	local n, most = #p, math.floor(round / STEP)
	local sum = { [0] = Vector3.zero }
	for i = 1, n do
		sum[i] = sum[i - 1] + p[i]
	end
	local out = table.create(n)
	for i = 1, n do
		local w = math.min(most, i - 1, n - i)
		out[i] = (sum[i + w] - sum[i - w - 1]) / (2 * w + 1)
	end
	return out
end

--[[
	o.side: studs to the right of the line. o.round: how wide it takes corners. o.grip, o.brakes: what the car can do.
	p: the points, v: the speed allowed at each of them, s: how far each is from the start, at: where the car is
]]
function Path.make(raw: { Vector3 }, o: any): any
	local line = even(raw)
	local mid = rounded(line, o.round)
	local n = #mid
	local p, s, v = table.create(n), { 0 }, table.create(n, math.huge)
	for i = 1, n do
		local d = Util.flat(mid[math.min(i + 1, n)] - mid[math.max(i - 1, 1)])
		p[i] = d.Magnitude > 0.01 and mid[i] + d.Unit:Cross(UP) * (o.side or 0) or mid[i]
	end
	for i = 2, n do
		s[i] = s[i - 1] + Util.dist2(p[i], p[i - 1])
	end
	for i = 2, n - 1 do
		local a, b = Util.flat(p[i] - p[i - 1]), Util.flat(p[i + 1] - p[i])
		local la, lb = a.Magnitude, b.Magnitude
		if la > 0.1 and lb > 0.1 then
			local bend = math.acos(math.clamp(a:Dot(b) / (la * lb), -1, 1)) / ((la + lb) / 2)
			v[i] = math.max(SLOW, math.sqrt(o.grip / math.max(bend, 0.0004)))
		end
	end
	for i = n - 1, 1, -1 do
		v[i] = math.min(v[i], math.sqrt(v[i + 1] ^ 2 + 2 * o.brakes * (s[i + 1] - s[i])))
	end
	return { line = line, p = p, s = s, v = v, n = n, at = 1, off = 0 }
end

-- Moves along with the car. Returns the point it steers to, `ahead` studs further on, and the speed allowed here
function Path.follow(t: any, pos: Vector3, speed: number, ahead: number): (Vector3, number)
	local at, best = t.at, Util.dist2(t.p[t.at], pos)
	for i = t.at + 1, math.min(t.at + 14, t.n) do
		local d = Util.dist2(t.p[i], pos)
		if d < best then
			at, best = i, d
		end
	end
	t.at, t.off = at, best
	local function index(far: number): number
		local i = at
		while i < t.n and t.s[i] < far do
			i += 1
		end
		return i
	end
	local want = t.s[at] + ahead
	local i = index(want)
	local to = t.p[i]
	if t.s[i] < want then
		-- the way ends before that: straight on
		local d = Util.flat(t.p[t.n] - t.p[math.max(t.n - 1, 1)])
		to += d.Magnitude > 0.1 and d.Unit * (want - t.s[i]) or Vector3.zero
	elseif i > at then
		to = t.p[i - 1]:Lerp(to, (want - t.s[i - 1]) / math.max(t.s[i] - t.s[i - 1], 0.01))
	end
	return to, math.min(t.v[at], t.v[index(t.s[at] + math.max(speed, 0) * 0.16)])
end

function Path.left(t: any): number
	return t.s[t.n] - t.s[t.at]
end

local function append(out: { Vector3 }, more: { Vector3 })
	for _, p in more do
		table.insert(out, p)
	end
end

--[[
	The way along the roads to goal. It gets a new one when the goal has moved, and keeps the piece it is just driving on,
	so the line under its wheels never jumps.
]]
function Path.to(u: any, pos: Vector3, goal: Vector3, now: number): any
	local t = u.path
	if t and t.goal and now < (u.nextRoute or 0) and Util.dist2(t.goal, goal) < 60 then
		return t
	end
	u.nextRoute = now + 1.2
	local raw
	local k = t and t.at + KEEP
	if t and t.goal and t.off < 20 and k + 2 < #t.line then
		local from = t.line[k]
		local dir = Util.flat(from - t.line[k - 2])
		if dir.Magnitude > 0.1 and dir:Dot(u.dir) > 0 then
			dir = dir.Unit
			local more = Roads.route(from, goal)
			-- the first point of it can lie a little behind
			while #more > 1 and Util.flat(more[1] - from):Dot(dir) < 3 and Util.dist2(more[1], from) < 18 do
				table.remove(more, 1)
			end
			if Util.flat(more[1] - from):Dot(dir) > 0 then
				raw = table.move(t.line, math.max(1, t.at - 5), k, 1, {})
				append(raw, more)
			end
		end
	end
	if not raw then
		raw = Roads.route(pos, goal)
		-- it is already past the first points
		while #raw > 2 and Util.flat(raw[1] - pos):Dot(u.dir) < 0 and Util.flat(raw[2] - pos):Dot(u.dir) > 0 do
			table.remove(raw, 1)
		end
	end
	-- a road point right before the goal would make it turn on the spot at the end
	while #raw > 2 and Util.dist2(raw[#raw - 1], goal) < 15 do
		table.remove(raw, #raw - 1)
	end
	if #raw < 2 then
		raw = { pos, goal }
	end
	t = Path.make(raw, { side = 6, round = 28, grip = 78 * (u.skill or 1), brakes = 46 })
	t.goal = goal
	u.path = t
	return t
end

return Path
