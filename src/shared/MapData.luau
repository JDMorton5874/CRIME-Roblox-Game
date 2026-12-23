--[[
	MapData: the county as data. The map builder, the GPS, the NPC drivers and the minimap all read this,
	so a road only ever has to be described once.
	x is east, z is south. Heights come from HeightAt.
]]
local MapData = {}

MapData.Bounds = { x0 = -1560, x1 = 3040, z0 = -1560, z1 = 1480 }

-- width is the drivable width in studs, limit is in mph
MapData.RoadTypes = {
	highway = { width = 84, limit = 110, lanes = 3, laneW = 12, split = true },
	avenue = { width = 52, limit = 60, lanes = 2, laneW = 12 },
	street = { width = 40, limit = 45, lanes = 1, laneW = 14 },
	mountain = { width = 34, limit = 55, lanes = 1, laneW = 14 },
	desert = { width = 36, limit = 70, lanes = 1, laneW = 14 },
	runway = { width = 92, limit = 220, lanes = 2, laneW = 20 },
}

-- ---------------------------------------------------------------- nodes
-- { x, z, y? }  y is only given where the road leaves the ground
local N = {}
local cols = { -1000, -760, -520, -280, -40, 200 }
local rows = { -480, -240, 0, 240, 480 }
for i, x in cols do
	for j, z in rows do
		N["C" .. i .. j] = { x, z }
	end
end

-- Route 18, the ring highway, clockwise from the north-west
local ring = {
	{ "R1", -1190, -480 },
	{ "R2", -1200, -820 },
	{ "R3", -1070, -1110 },
	{ "R4", -760, -1255 },
	{ "R5", -520, -1280 },
	{ "R6", -180, -1255, 6 },
	{ "R7", 160, -1130, 18 },
	{ "R8", 430, -950, 30 },
	{ "R9", 660, -720, 30 },
	{ "R10", 850, -480, 18 },
	{ "R11", 960, -220, 6 },
	{ "R12", 985, 40 },
	{ "R13", 1010, 320 },
	{ "R14", 985, 640 },
	{ "R15", 820, 890 },
	{ "R16", 520, 1000 },
	{ "R17", 200, 1010 },
	{ "R18", -40, 1010 },
	{ "R19", -280, 1010 },
	{ "R20", -520, 1010 },
	{ "R21", -790, 985, 12 },
	{ "R22", -1030, 880, 24 },
	{ "R23", -1170, 690, 16 },
	{ "R24", -1205, 480 },
	{ "R25", -1200, 240 },
	{ "R26", -1195, 0 },
	{ "R27", -1190, -240 },
}
for _, r in ring do
	N[r[1]] = { r[2], r[3], r[4] }
end

-- Garage Row, suburbs, docks, mountain, desert
for id, p in {
	G1 = { 420, 0 },
	G2 = { 640, 0 },
	S1 = { -760, -740 },
	S2 = { -760, -1000 },
	S3 = { -520, -740 },
	S4 = { -520, -1000 },
	S5 = { -280, -740 },
	S6 = { -280, -1000 },
	S7 = { -40, -740 },
	S8 = { -40, -1000 },
	D1 = { -520, 830 },
	D2 = { -280, 830 },
	D3 = { -40, 830 },
	D4 = { 200, 830 },
	M1 = { 520, -1150, 62 },
	M2 = { 720, -1240, 112 },
	M3 = { 925, -1228, 168 },
	M4 = { 1090, -1290, 224 },
	M5 = { 1250, -1160, 262 },
	M6 = { 1180, -960, 214 },
	M7 = { 1330, -800, 150 },
	M8 = { 1230, -600, 96 },
	M9 = { 1290, -400, 52 },
	M10 = { 1130, -270, 22 },
	E1 = { 1220, 330, 4 },
	E2 = { 1330, 560, 6 },
	E3 = { 1230, 820, 6 },
	E4 = { 1100, 930, 4 },
	E5 = { 1420, 300, 5 },
	E6 = { 1290, 440, 5 },
	A1 = { 1440, 640, 6 },
	A2 = { 1440, 1360, 6 },
	-- the deep desert
	B1 = { 1700, 470, 8 },
	B2 = { 1980, 300, 14 },
	B3 = { 2330, 160, 26 },
	B4 = { 2680, 280, 30 },
	B5 = { 2860, 620, 22 },
	B6 = { 2760, 980, 14 },
	B7 = { 2420, 1200, 8 },
	B8 = { 2040, 1190, 6 },
	B9 = { 1780, 900, 6 },
	BC = { 2250, 690, 5 },
} do
	N[id] = p
end
MapData.Nodes = N

-- ---------------------------------------------------------------- edges
-- { a, b, type, name, via points... }
local E = {}
local function road(a, b, kind, name, via)
	table.insert(E, { a = a, b = b, kind = kind, name = name, via = via })
end

local colNames = { "Harbor Ave", "Union Ave", "Bridge Ave", "Grand Ave", "Court Ave", "Mill Ave" }
local rowNames = { "Maple St", "Second St", "Eighteen Blvd", "Copper St", "Quay St" }
for i = 1, 6 do
	for j = 1, 4 do
		road("C" .. i .. j, "C" .. i .. (j + 1), (i == 3 or i == 4) and "avenue" or "street", colNames[i])
	end
end
for j = 1, 5 do
	for i = 1, 5 do
		road("C" .. i .. j, "C" .. (i + 1) .. j, j == 3 and "avenue" or "street", rowNames[j])
	end
end
for i = 1, #ring do
	road(ring[i][1], ring[i % #ring + 1][1], "highway", "Route 18")
end
road("C11", "R1", "street", "Maple St")
road("C13", "R26", "avenue", "Eighteen Blvd")
road("C15", "R24", "street", "Quay St")
road("C63", "G1", "avenue", "Garage Row")
road("G1", "G2", "avenue", "Garage Row")
road("G2", "R12", "avenue", "Sunset Link", { { 820, 10 } })
-- suburbs
road("C21", "S1", "street", "Union Ave")
road("S1", "S2", "street", "Union Ave")
road("C31", "S3", "avenue", "Bridge Ave")
road("S3", "S4", "avenue", "Bridge Ave")
road("S4", "R5", "avenue", "Bridge Ave")
road("C41", "S5", "street", "Grand Ave")
road("S5", "S6", "street", "Grand Ave")
road("C51", "S7", "street", "Court Ave")
road("S7", "S8", "street", "Court Ave")
road("S1", "S3", "street", "Birch Ln")
road("S3", "S5", "street", "Birch Ln")
road("S5", "S7", "street", "Birch Ln")
road("S2", "S4", "street", "Hilltop Dr")
road("S4", "S6", "street", "Hilltop Dr")
road("S6", "S8", "street", "Hilltop Dr")
road("S7", "R7", "street", "Quarry Rd", { { 60, -800, 2 }, { 140, -940, 10 } })
-- docks
road("C35", "D1", "avenue", "Rustport Bridge", { { -520, 560, 6 }, { -520, 655, 17 }, { -520, 750, 6 } })
road("D1", "R20", "avenue", "Bridge Ave")
road("D1", "D2", "street", "Dock Rd")
road("D2", "D3", "street", "Dock Rd")
road("D3", "D4", "street", "Dock Rd")
road("D2", "R19", "street", "Crane St")
road("D3", "R18", "street", "Anchor St")
road("D4", "R17", "street", "Mill Ave")
road("C65", "D4", "street", "Mill Causeway", { { 200, 560, 5 }, { 200, 740, 5 } })
-- mountain
road("R8", "M1", "mountain", "Switchback Pass", { { 470, -1050, 42 } })
road("M1", "M2", "mountain", "Switchback Pass")
road("M2", "M3", "mountain", "Switchback Pass", { { 830, -1260, 140 } })
road("M3", "M4", "mountain", "Switchback Pass", { { 990, -1210, 190 } })
road("M4", "M5", "mountain", "Switchback Pass", { { 1190, -1280, 246 } })
road("M5", "M6", "mountain", "Switchback Pass", { { 1240, -1050, 240 } })
road("M6", "M7", "mountain", "Switchback Pass", { { 1230, -870, 184 } })
road("M7", "M8", "mountain", "Switchback Pass", { { 1330, -700, 122 } })
road("M8", "M9", "mountain", "Switchback Pass", { { 1220, -500, 74 } })
road("M9", "M10", "mountain", "Switchback Pass", { { 1240, -310, 36 } })
road("M10", "R11", "mountain", "Switchback Pass", { { 1040, -240, 12 } })
-- desert
road("R13", "E1", "desert", "Dustbowl Rd")
road("E1", "E5", "desert", "Fort Rd")
road("E1", "E6", "desert", "Dustbowl Rd")
road("E2", "E3", "desert", "Dustbowl Rd", { { 1310, 700, 6 } })
road("E3", "E4", "desert", "Dustbowl Rd")
road("E4", "R15", "desert", "Dustbowl Rd", { { 960, 940, 2 } })
road("E2", "A1", "desert", "Airstrip Rd")
road("A1", "A2", "runway", "Dustbowl Airstrip")
road("E6", "B1", "desert", "Salt Rd", { { 1420, 452, 5 }, { 1560, 480, 7 } })
for _, p in { { "B1", "B2" }, { "B2", "B3" }, { "B3", "B4" }, { "B4", "B5" }, { "B5", "B6" }, { "B6", "B7" }, { "B7", "B8" }, { "B8", "B9" }, { "B9", "B1" } } do
	road(p[1], p[2], "desert", "Rattlesnake Loop")
end
road("B9", "BC", "desert", "Canyon Cut", { { 2010, 770, 5 } })
road("BC", "B4", "desert", "Canyon Cut", { { 2470, 540, 15 } })
road("E6", "E2", "desert", "Dustbowl Rd")
MapData.Edges = E

-- ------------------------------------------------------------ geometry

local function nodeY(p)
	return p[3] or 0
end

-- Control points of an edge as Vector3s
local function controls(e)
	local pts = {}
	local a, b = N[e.a], N[e.b]
	table.insert(pts, Vector3.new(a[1], nodeY(a), a[2]))
	for _, v in e.via or {} do
		table.insert(pts, Vector3.new(v[1], v[3] or 0, v[2]))
	end
	table.insert(pts, Vector3.new(b[1], nodeY(b), b[2]))
	return pts
end

local curved = { highway = true, mountain = true, desert = true }

-- The neighbour that continues the same named road, so curves flow through nodes
local byNode = {}
for i, e in E do
	e.index = i
	for _, id in { e.a, e.b } do
		byNode[id] = byNode[id] or {}
		table.insert(byNode[id], e)
	end
end
MapData.EdgesAt = byNode

local function beyond(e, nodeId, fallback)
	for _, o in byNode[nodeId] do
		if o ~= e and o.name == e.name and o.kind == e.kind then
			local c = controls(o)
			return o.a == nodeId and c[2] or c[#c - 1]
		end
	end
	return fallback
end

local function catmull(p0, p1, p2, p3, t)
	-- centripetal form keeps tight bends from looping
	local function knot(ti, a, b)
		return ti + math.max((b - a).Magnitude, 1e-3) ^ 0.5
	end
	local t0 = 0
	local t1 = knot(t0, p0, p1)
	local t2 = knot(t1, p1, p2)
	local t3 = knot(t2, p2, p3)
	local tt = t1 + (t2 - t1) * t
	local a1 = p0 * ((t1 - tt) / (t1 - t0)) + p1 * ((tt - t0) / (t1 - t0))
	local a2 = p1 * ((t2 - tt) / (t2 - t1)) + p2 * ((tt - t1) / (t2 - t1))
	local a3 = p2 * ((t3 - tt) / (t3 - t2)) + p3 * ((tt - t2) / (t3 - t2))
	local b1 = a1 * ((t2 - tt) / (t2 - t0)) + a2 * ((tt - t0) / (t2 - t0))
	local b2 = a2 * ((t3 - tt) / (t3 - t1)) + a3 * ((tt - t1) / (t3 - t1))
	return b1 * ((t2 - tt) / (t2 - t1)) + b2 * ((tt - t1) / (t2 - t1))
end

-- Half width of the widest other road that meets this one at a node, or nil when the road just carries on
local function meets(e, id)
	local w = nil
	for _, o in byNode[id] do
		if o ~= e and (o.name ~= e.name or o.kind ~= e.kind) then
			w = math.max(w or 0, MapData.RoadTypes[o.kind].width / 2)
		end
	end
	return w
end
-- Where roads meet, all of them stay level until they are clear of each other
local function landing(e, id, out, from, to, dir)
	local w = meets(e, id)
	if not w then
		return
	end
	local y0, along = nodeY(N[id]), 0
	for i = from, to, dir do
		if i ~= from then
			along += Vector3.new(out[i].X - out[i - dir].X, 0, out[i].Z - out[i - dir].Z).Magnitude
		end
		local t = math.clamp((along - w - 8) / 60, 0, 1)
		t = t * t * (3 - 2 * t)
		if t >= 1 then
			break
		end
		out[i] = Vector3.new(out[i].X, y0 + (out[i].Y - y0) * t, out[i].Z)
	end
end

-- Points along an edge about every `step` studs, from a to b. Cached.
local cache = {}
function MapData.path(e, step: number?): { Vector3 }
	local s = step or 12
	local key = e.index * 1000 + s
	if cache[key] then
		return cache[key]
	end
	local c = controls(e)
	local raw = {}
	local smooth = curved[e.kind] or #c > 2
	if smooth then
		local first = beyond(e, e.a, c[1] * 2 - c[2])
		local last = beyond(e, e.b, c[#c] * 2 - c[#c - 1])
		local pts = table.clone(c)
		table.insert(pts, 1, first)
		table.insert(pts, last)
		for i = 2, #pts - 2 do
			for k = 0, 23 do
				table.insert(raw, catmull(pts[i - 1], pts[i], pts[i + 1], pts[i + 2], k / 24))
			end
		end
		table.insert(raw, c[#c])
	else
		raw = c
	end
	-- even spacing
	local total = 0
	for i = 2, #raw do
		total += (raw[i] - raw[i - 1]).Magnitude
	end
	local n = math.max(1, math.round(total / s))
	local gap = total / n
	local out = { raw[1] }
	local want, walked = gap, 0
	for i = 2, #raw do
		local d = (raw[i] - raw[i - 1]).Magnitude
		while want <= walked + d + 1e-6 and #out < n do
			table.insert(out, raw[i - 1]:Lerp(raw[i], math.clamp((want - walked) / d, 0, 1)))
			want += gap
		end
		walked += d
	end
	table.insert(out, raw[#raw])
	landing(e, e.a, out, 1, #out, 1)
	landing(e, e.b, out, #out, 1, -1)
	e.length = total
	cache[key] = out
	return out
end

for _, e in E do
	MapData.path(e, 12)
end

-- ---------------------------------------------------------------- places
-- yaw is in degrees; 0 faces north (-z)
MapData.Places = {
	PoliceHQ = { x = -880, z = -360, name = "County Police HQ", icon = "badge" },
	Bank = { x = -400, z = -120, name = "First County Bank", icon = "bank" },
	Hospital = { x = -160, z = -360, name = "Mercy Hospital", icon = "cross" },
	Plaza = { x = -400, z = 120, name = "Eighteen Plaza", icon = "music" },
	OldTown = { x = -640, z = 120, name = "Old Town Lot", icon = "star" },
	AutoMall = { x = -160, z = 360, name = "County Auto Mall", icon = "car" },
	Atelier = { x = -1100, z = 250, name = "Serafino Atelier", icon = "car" },
	Gallery = { x = -640, z = -120, name = "Kessler and Ohmic Gallery", icon = "car" },
	Tuner = { x = 80, z = 360, name = "Torque Lab", icon = "wrench" },
	Tower = { x = 1262, z = -1192, name = "Lookout Tower", icon = "eye" },
	Fort = { x = 1500, z = 230, name = "Fort 18", icon = "shield" },
	Airstrip = { x = 1440, z = 1000, name = "Dustbowl Airstrip", icon = "flag" },
	Clinic = { x = 1826, z = 284, y = 11, name = "Dustbowl Clinic", icon = "cross" },
	DryCreek = { x = 1806, z = 1140, y = 6, name = "Dry Creek", icon = "star" },
	SaltLake = { x = 2290, z = 935, y = 3, name = "Salt Lake", icon = "flag" },
	OilField = { x = 2500, z = 25, y = 27, name = "Rattlesnake Oil", icon = "wrench" },
	SolarFarm = { x = 2640, z = 800, y = 18, name = "Ohmic Solar", icon = "wrench" },
}

-- Drop-offs for hot cars. Never the nearest one is used.
MapData.DropOffs = {
	{ id = "Dock", x = -160, z = 920, y = 0, name = "Rustport Chop Dock", yaw = 0 },
	{ id = "Barn", x = -640, z = -1110, y = 0, name = "Old Orchard Barn", yaw = 180 },
	{ id = "Hangar", x = 1330, z = 1010, y = 6, name = "Dustbowl Hangar", yaw = 90 },
	{ id = "Boneyard", x = 2080, z = 1312, y = 6, name = "Plane Boneyard", yaw = 0 },
}

MapData.Resprays = {
	{ x = 80, z = -120, y = 0, name = "Quick Dip Downtown", yaw = 180 },
	{ x = -880, z = 360, y = 0, name = "Quick Dip Harbor", yaw = 0 },
	{ x = 1120, z = 420, y = 1, name = "Quick Dip Desert", yaw = 90 },
	{ x = 80, z = 920, y = 0, name = "Quick Dip Docks", yaw = 180 },
	{ x = 2520, z = 1304, y = 8, name = "Quick Dip Last Stop", yaw = 180 },
}

MapData.GarageRow = { x0 = 250, spacing = 66, z = 0, depth = 66, width = 60, setback = 40 }

-- Garage n (1 to 12): six on the north side, six on the south side of Garage Row
function MapData.garage(n: number): CFrame
	local g = MapData.GarageRow
	local north = n <= 6
	local k = (n - 1) % 6
	local x = g.x0 + k * g.spacing + 20
	local z = north and -g.setback or g.setback
	-- the CFrame sits at the door on the ground and looks out at the street
	return CFrame.new(x, 0, z) * CFrame.Angles(0, north and math.pi or 0, 0)
end

MapData.Water = {
	level = -9,
	channel = { x0 = -1600, x1 = 470, z0 = 560, z1 = 742 },
}

return MapData
