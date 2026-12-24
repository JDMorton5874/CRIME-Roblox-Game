--[[
	Roads: questions about the road network. Used by the GPS, the traffic, the cops and the races.
]]
local Map = require(script.Parent.MapData)
local Drives = require(script.Parent.MapDrives)

local Roads = {}
local STEP = 12
local CELL = 72

-- every edge as a list of points plus the distance walked to each of them
local edges = {}
local grid = {}
for i, e in Map.Edges do
	local pts = Map.path(e, STEP)
	local at = { 0 }
	for k = 2, #pts do
		at[k] = at[k - 1] + (pts[k] - pts[k - 1]).Magnitude
	end
	edges[i] = { data = e, pts = pts, at = at, length = at[#at] }
	if e.kind ~= "runway" then
		for k, p in pts do
			local key = math.floor(p.X / CELL) * 10000 + math.floor(p.Z / CELL)
			grid[key] = grid[key] or {}
			table.insert(grid[key], { i, k })
		end
	end
end
Roads.edges = edges

function Roads.node(id: string): Vector3
	local n = Map.Nodes[id]
	return Vector3.new(n[1], n[3] or 0, n[2])
end

-- Closest road point. Returns edge index, point index, distance, position.
function Roads.nearest(pos: Vector3, reach: number?): (number?, number?, number, Vector3?)
	local cx, cz = math.floor(pos.X / CELL), math.floor(pos.Z / CELL)
	local best, be, bk = math.huge, nil, nil
	local max = math.ceil((reach or 900) / CELL)
	for r = 0, max do
		for x = cx - r, cx + r do
			for z = cz - r, cz + r do
				if math.max(math.abs(x - cx), math.abs(z - cz)) == r then
					local list = grid[x * 10000 + z]
					if list then
						for _, q in list do
							local p = edges[q[1]].pts[q[2]]
							local d = (p.X - pos.X) ^ 2 + (p.Z - pos.Z) ^ 2 + ((p.Y - pos.Y) * 1.5) ^ 2
							if d < best then
								best, be, bk = d, q[1], q[2]
							end
						end
					end
				end
			end
		end
		if be and best < ((r - 0.5) * CELL) ^ 2 then
			break
		end
	end
	if not be then
		return nil, nil, math.huge, nil
	end
	return be, bk, math.sqrt(best), edges[be].pts[bk]
end

local cost = { highway = 0.72, avenue = 0.9, street = 1, mountain = 1.1, desert = 1, runway = 1.4 }

-- Shortest way between two node ids. Returns a list of { edge index, forward }.
function Roads.search(starts: { [string]: number }, goals: { [string]: number }): ({ any }?, string?, string?)
	local dist, from, done = {}, {}, {}
	for id, d in starts do
		dist[id] = d
	end
	local bestGoal, bestCost = nil, math.huge
	while true do
		local u, du = nil, math.huge
		for id, d in dist do
			if not done[id] and d < du then
				u, du = id, d
			end
		end
		if not u or du >= bestCost then
			break
		end
		done[u] = true
		if goals[u] and du + goals[u] < bestCost then
			bestGoal, bestCost = u, du + goals[u]
		end
		for _, e in Map.EdgesAt[u] or {} do
			if e.kind ~= "runway" or goals[e.a] or goals[e.b] then
				local v = e.a == u and e.b or e.a
				local nd = du + edges[e.index].length * cost[e.kind]
				if nd < (dist[v] or math.huge) then
					dist[v] = nd
					from[v] = { e.index, e.a == u, u }
				end
			end
		end
	end
	if not bestGoal then
		return nil
	end
	local out, at = {}, bestGoal
	while from[at] do
		table.insert(out, 1, { from[at][1], from[at][2] })
		at = from[at][3]
	end
	return out, at, bestGoal
end

-- Best way in or out of the car park this place is in: { road point, lot point }, or nil
local function driveway(p: Vector3, other: Vector3): ({ Vector3 }?, any?)
	local best, bd, lot = nil, math.huge, nil
	for _, d in Drives do
		if p.X > d[5] - 4 and p.X < d[6] + 4 and p.Z > d[7] - 4 and p.Z < d[8] + 4 and math.abs(p.Y) < 12 then
			local cost = math.sqrt((d[1] - other.X) ^ 2 + (d[2] - other.Z) ^ 2) + math.sqrt((d[3] - p.X) ^ 2 + (d[4] - p.Z) ^ 2)
			if cost < bd then
				best, bd, lot = { Vector3.new(d[1], 0.2, d[2]), Vector3.new(d[3], 0.7, d[4]) }, cost, d
			end
		end
	end
	return best, lot
end

-- A line of points along the roads from one place to another
local function onRoads(a: Vector3, b: Vector3): { Vector3 }
	local ea, ka = Roads.nearest(a)
	local eb, kb = Roads.nearest(b)
	if not ea or not eb then
		return { a, b }
	end
	local A, B2 = edges[ea], edges[eb]
	local out = {}
	if ea == eb then
		for k = ka, kb, ka <= kb and 1 or -1 do
			table.insert(out, A.pts[k])
		end
		table.insert(out, b)
		return out
	end
	local ca, cb = cost[A.data.kind], cost[B2.data.kind]
	local path, first, last = Roads.search(
		{ [A.data.a] = A.at[ka] * ca, [A.data.b] = (A.length - A.at[ka]) * ca },
		{ [B2.data.a] = B2.at[kb] * cb, [B2.data.b] = (B2.length - B2.at[kb]) * cb }
	)
	if not path then
		return { a, b }
	end
	if first == A.data.a then
		for k = ka, 1, -1 do
			table.insert(out, A.pts[k])
		end
	else
		for k = ka, #A.pts do
			table.insert(out, A.pts[k])
		end
	end
	for _, s in path do
		local pts = edges[s[1]].pts
		if s[2] then
			for k = 2, #pts do
				table.insert(out, pts[k])
			end
		else
			for k = #pts - 1, 1, -1 do
				table.insert(out, pts[k])
			end
		end
	end
	if last == B2.data.a then
		for k = 2, kb do
			table.insert(out, B2.pts[k])
		end
	else
		for k = #B2.pts - 1, kb, -1 do
			table.insert(out, B2.pts[k])
		end
	end
	table.insert(out, b)
	return out
end

function Roads.route(a: Vector3, b: Vector3): { Vector3 }
	local out, la = driveway(a, b)
	local into, lb = driveway(b, a)
	if la and lb and la[5] == lb[5] and la[7] == lb[7] then
		return { a, b }
	end
	local pts = onRoads(out and out[1] or a, into and into[1] or b)
	if out then
		table.insert(pts, 1, out[1])
		table.insert(pts, 1, out[2])
		table.insert(pts, 1, a)
	end
	if into then
		table.insert(pts, into[2])
		table.insert(pts, b)
	end
	return pts
end

-- in the middle of an intersection?
function Roads.atNode(pos: Vector3, reach: number): boolean
	for id, n in Map.Nodes do
		if (pos.X - n[1]) ^ 2 + (pos.Z - n[2]) ^ 2 < reach * reach and #(Map.EdgesAt[id] or {}) > 2 then
			return true
		end
	end
	return false
end

function Roads.length(pts: { Vector3 }): number
	local d = 0
	for i = 2, #pts do
		d += (pts[i] - pts[i - 1]).Magnitude
	end
	return d
end

-- Middle of a lane, counted from the centre line outwards
function Roads.lane(kind: string, k: number): number
	if kind == "highway" then
		return 9 + 12 * (k - 1)
	elseif kind == "avenue" then
		return 6.5 + 12 * (k - 1)
	elseif kind == "runway" then
		return 11
	end
	return 7
end

function Roads.name(pos: Vector3): string
	local e, _, d = Roads.nearest(pos, 220)
	if e and d < 90 then
		return edges[e].data.name
	end
	return ""
end

local areas = {
	{ "Garage Row", 226, 654, -124, 124 },
	{ "Redline Park", 372, 828, 124, 490 },
	{ "Fort 18", 1380, 1640, 80, 390 },
	{ "Dustbowl Airstrip", 1260, 1500, 600, 1400 },
	{ "Dustbowl Clinic", 1750, 1910, 225, 345 },
	{ "Dry Creek", 1710, 1900, 1060, 1220 },
	{ "Salt Lake", 2090, 2490, 790, 1080 },
	{ "Rattlesnake Oil", 2370, 2630, -50, 100 },
	{ "Ohmic Solar", 2540, 2740, 710, 890 },
	{ "Plane Boneyard", 1950, 2210, 1240, 1380 },
	{ "Last Stop", 2380, 2590, 1240, 1370 },
	{ "Rattlesnake Desert", 1660, 3100, -300, 1500 },
	{ "Dustbowl", 1020, 1700, -60, 1500 },
	{ "Rustport", -720, 480, 742, 1130 },
	{ "Palm Strip", -1450, -1010, -480, 480 },
	{ "Maple Heights", -990, -20, -1020, -500 },
	{ "Old Town", -760, -520, 0, 240 },
	{ "Downtown", -1010, 226, -500, 500 },
	{ "Switchback", 430, 1500, -1500, -260 },
}
function Roads.area(pos: Vector3): string
	for _, a in areas do
		if pos.X > a[2] and pos.X < a[3] and pos.Z > a[4] and pos.Z < a[5] then
			return a[1]
		end
	end
	return "The County"
end

return Roads
