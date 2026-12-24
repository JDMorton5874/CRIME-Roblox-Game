--[[
	MapCoast: the west side of the county. A promenade next to the highway, a wide flat beach you can drive onto anywhere,
	Palm Pier with the ferris wheel, and the sea: water as far as you can see, with a line of buoys where the county ends.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local mapSource = ReplicatedStorage.Shared.MapData:Clone()
mapSource.Parent = script
local Map = require(mapSource)
local Props = require(script.Parent.Props)
local B = require(script.Parent.Build)
local R = require(script.Parent.MapRoads)
local Terrain = require(script.Parent.MapTerrain)

local V3 = Vector3.new
local rgb = Color3.fromRGB
local Mat = Enum.Material
local rad = math.rad
local Coast = {}
local PIER = 120 -- z of the pier

local function fresh(name)
	local f = R.folder(name)
	f:ClearAllChildren()
	return f
end
local function sand(x, z)
	return Terrain.at(x, z)
end

-- points on the sea side of the highway, 0.4 past the tarmac, from north to south
local function edgeLine()
	local out = {}
	for _, e in Map.Edges do
		local pts = Map.path(e, 12)
		local hw = Map.RoadTypes[e.kind].width / 2
		local mid = pts[#pts // 2]
		if e.kind == "highway" and mid.X < -1120 then
			for i, p in pts do
				local a, b = pts[math.max(1, i - 1)], pts[math.min(#pts, i + 1)]
				local d = ((b - a) * V3(1, 0, 1)).Unit
				local s = V3(-d.Z, 0, d.X)
				if s.X > 0 then
					s = -s
				end
				if p.Z > -446 and p.Z < 446 then
					table.insert(out, { at = V3(p.X, p.Y, p.Z) + s * (hw + 0.4), out = s })
				end
			end
		end
	end
	table.sort(out, function(a, b)
		return a.at.Z < b.at.Z
	end)
	local clean = {}
	for _, p in out do
		if #clean == 0 or (p.at - clean[#clean].at).Magnitude > 2 then
			table.insert(clean, p)
		end
	end
	return clean
end

-- ------------------------------------------------------------- the beach

function Coast.beach()
	local f = fresh("Beach")
	local line = edgeLine()
	local slab, kerb = rgb(214, 204, 186), rgb(236, 232, 222)
	for i = 1, #line - 1 do
		local a, b = line[i], line[i + 1]
		local out = (a.out + b.out).Unit
		local m = (a.at + b.at) / 2
		local len = (b.at - a.at).Magnitude + 0.5
		local cf = CFrame.lookAt(m, m + out) -- looks out to sea
		B.part(f, cf * CFrame.new(0, -0.9, -9), V3(len, 2.4, 18), slab, Mat.Concrete, "Pavement", { Name = "Promenade", CastShadow = false })
		B.part(f, cf * CFrame.new(0, -0.88, -18.4), V3(len, 2.4, 0.9), kerb, Mat.Concrete, nil, { Name = "PromenadeEdge", CastShadow = false })
		local z = m.Z
		if i % 3 == 1 and math.abs(z - PIER) > 34 then
			Props.put(f, "Palm", cf * CFrame.new(0, -0.2, -15.4) * CFrame.Angles(0, z, 0))
		elseif i % 6 == 3 and math.abs(z - PIER) > 34 then
			B.lamp(f, "modern", cf * CFrame.new(0, 0.2, -3) * CFrame.Angles(0, math.pi, 0))
		elseif i % 6 == 0 and math.abs(z - PIER) > 34 then
			Props.put(f, "Bench", cf * CFrame.new(0, 0.3, -13) * CFrame.Angles(0, 0, 0))
		end
	end

	local rng = Random.new(18)
	local towels = { rgb(232, 88, 80), rgb(70, 170, 210), rgb(250, 200, 80), rgb(120, 200, 140), rgb(240, 236, 226) }
	local shades = { rgb(255, 255, 255), rgb(255, 214, 120), rgb(150, 214, 236), rgb(255, 176, 176) }
	local function open(x, z)
		return math.abs(z - PIER) > 44 and not (math.abs(z + 210) < 34 and x > -1356 and x < -1304) and not (math.abs(z - 300) < 34 and x > -1356 and x < -1304)
	end
	for row, x0 in { -1296, -1334, -1370 } do
		for z = -420, 420, 34 do
			local x, zz = x0 + rng:NextNumber(-9, 9), z + rng:NextNumber(-9, 9) + row * 11
			if open(x, zz) and rng:NextNumber() < 0.72 then
				local y = sand(x, zz)
				Props.put(f, "Umbrella", CFrame.new(x, y - 0.3, zz) * CFrame.Angles(0, rng:NextNumber(0, 6), 0), 1, { Color = shades[rng:NextInteger(1, #shades)] })
				for _ = 1, rng:NextInteger(0, 2) do
					local a = rng:NextNumber(0, 6.28)
					local tx, tz = x + math.cos(a) * 7.5, zz + math.sin(a) * 7.5
					B.part(f, CFrame.new(tx, sand(tx, tz) + 0.12, tz) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4) + math.pi / 2, 0.03), V3(3, 0.12, 6), towels[rng:NextInteger(1, #towels)], Mat.Fabric, nil, B.ghost)
				end
			end
		end
	end
	for _, z in { -330, -60, 380 } do
		Props.put(f, "Lifeguard", CFrame.new(-1392, sand(-1392, z) - 0.7, z) * CFrame.Angles(0, rad(90), 0))
	end
	-- two volleyball fields
	for _, z in { -210, 300 } do
		local y = sand(-1330, z)
		for _, s in { -1, 1 } do
			B.part(f, CFrame.new(-1330 + s * 14, y + 4, z), V3(0.5, 9, 0.5), rgb(236, 236, 230), Mat.Metal)
		end
		B.part(f, CFrame.new(-1330, y + 6.3, z), V3(27.6, 2.6, 0.1), rgb(250, 250, 250), Mat.Fabric, nil, { CanCollide = false, Transparency = 0.45, CastShadow = false })
		B.part(f, CFrame.new(-1330, y + 7.7, z), V3(27.6, 0.3, 0.2), rgb(255, 190, 60), Mat.Fabric, nil, B.ghost)
		for _, s in { -1, 1 } do
			B.part(f, CFrame.new(-1330 + s * 14, y + 0.1, z), V3(0.5, 0.12, 48), rgb(70, 120, 200), Mat.Fabric, nil, B.ghost)
			B.part(f, CFrame.new(-1330, y + 0.1, z + s * 24), V3(28, 0.12, 0.5), rgb(70, 120, 200), Mat.Fabric, nil, B.ghost)
		end
	end
	-- huts at the edge of the sand
	for _, h in { { -140, "SURF 18", rgb(62, 150, 190), rgb(255, 236, 190) }, { 214, "ICE & EASY", rgb(240, 130, 150), rgb(255, 255, 255) }, { 392, "THE LAST WAVE", rgb(240, 190, 80), rgb(60, 44, 34) } } do
		local x, z = -1276, h[1]
		local y = sand(x, z) - 0.6
		B.box(f, x, y, z, 14, 1.4, 24, rgb(150, 118, 86), Mat.WoodPlanks)
		B.box(f, x + 4, y + 1.4, z, 5, 9, 22, h[3], Mat.WoodPlanks)
		B.box(f, x - 3, y + 1.4, z, 1.4, 3.4, 22, rgb(236, 226, 206), Mat.WoodPlanks)
		for _, s in { -10.4, 10.4 } do
			B.box(f, x - 3, y + 4.8, z + s, 0.6, 5.6, 0.6, rgb(236, 226, 206), Mat.Wood)
		end
		for k = 0, 5 do
			B.part(f, CFrame.new(x - 1, y + 11, z - 10 + k * 4) * CFrame.Angles(0, 0, rad(8)), V3(14, 0.5, 4), k % 2 == 0 and h[3] or rgb(250, 248, 240), Mat.Fabric)
		end
		B.sign(f, CFrame.new(x + 6.8, y + 14, z) * CFrame.Angles(0, rad(-90), 0), 20, 3.6, h[2], { color = h[4], back = h[3]:Lerp(Color3.new(0, 0, 0), 0.35), far = 420 })
	end
	-- planks on the sand: small ramps for whoever comes with too much speed
	for _, r in { { -1318, 40, 0 }, { -1352, -120, 180 }, { -1340, 214, 0 }, { -1322, -300, 180 } } do
		local y = sand(r[1], r[2])
		local cf = CFrame.new(r[1], y - 0.4, r[2]) * CFrame.Angles(0, rad(r[3]), 0)
		local w = Instance.new("WedgePart")
		w.Name = "SandRamp"
		w.Anchored = true
		w.Size = V3(16, 4.6, 24)
		w.CFrame = cf * CFrame.new(0, 2.3, 0) * CFrame.Angles(0, math.pi, 0)
		w.Material, w.Color = Mat.WoodPlanks, rgb(176, 138, 96)
		w.TopSurface, w.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		w.CanTouch = false
		w.Parent = f
	end
	return #f:GetChildren()
end

-- ------------------------------------------------------------ Palm Pier

local WOOD, DARK, WHITE = rgb(164, 130, 94), rgb(104, 80, 60), rgb(240, 238, 230)
local DECK = 2.8

function Coast.pier()
	local f = fresh("Pier")
	local z = PIER
	-- the way up: from the promenade straight onto the planks
	local x0, y0, x1 = -1257, 0.32, -1292
	local run = CFrame.lookAt(V3(x0, y0, z), V3(x1, DECK, z))
	local len = (V3(x1, DECK, z) - V3(x0, y0, z)).Magnitude
	B.part(f, run * CFrame.new(0, -0.8, -len / 2), V3(44, 1.6, len + 0.4), WOOD, Mat.WoodPlanks, nil, { Name = "PierRamp" })
	B.box(f, (x0 + x1) / 2 - 6, -3, z, 26, 3.6, 40, DARK, Mat.WoodPlanks)

	local function deck(xa, xb, half)
		-- boards across, in strips, so the wood does not look like one big sheet
		local n = math.round((xa - xb) / 12)
		for k = 0, n - 1 do
			local a = xa - (xa - xb) * k / n
			local b = xa - (xa - xb) * (k + 1) / n
			B.box(f, (a + b) / 2, DECK - 1.6, z, a - b + 0.02, 1.6, half * 2, WOOD:Lerp(DARK, (k * 7 % 5) / 22), Mat.WoodPlanks, nil, { Name = "Deck" })
		end
		for _, s in { -1, 1 } do
			B.box(f, (xa + xb) / 2, DECK - 2.8, z + s * (half - 1), xa - xb, 1.4, 1.2, DARK, Mat.Wood)
		end
	end
	deck(x1, -1426, 22)
	deck(-1426, -1536, 50)
	-- piles with crossed beams, down to the bottom of the sea
	local function row(x, half)
		local ends = {}
		for _, s in half > 30 and { -46, -23, 0, 23, 46 } or { -18, 18 } do
			local low = sand(x, z + s) - 4
			B.part(f, CFrame.new(x, (low + DECK - 1.8) / 2, z + s) * CFrame.Angles(0, 0, rad(90)), V3(DECK - 1.8 - low, 2.6, 2.6), DARK, Mat.Wood, nil, { Shape = Enum.PartType.Cylinder })
			table.insert(ends, s)
		end
		for i = 1, #ends - 1 do
			if sand(x, z) < -3 then
				local a, b = V3(x, DECK - 2.6, z + ends[i]), V3(x, -9, z + ends[i + 1])
				B.part(f, CFrame.lookAt((a + b) / 2, b), V3(0.7, 0.9, (b - a).Magnitude), DARK, Mat.Wood)
				a, b = V3(x, DECK - 2.6, z + ends[i + 1]), V3(x, -9, z + ends[i])
				B.part(f, CFrame.lookAt((a + b) / 2, b), V3(0.7, 0.9, (b - a).Magnitude), DARK, Mat.Wood)
			end
		end
	end
	for x = -1304, -1420, -24 do
		row(x, 22)
	end
	for x = -1434, -1532, -24 do
		row(x, 50)
	end

	-- railing: posts, two rails, and a wall cars cannot see but feel
	local function fence(a, b)
		local d = b - a
		local n = math.max(1, math.round(d.Magnitude / 8))
		local m = (a + b) / 2
		local look = CFrame.lookAt(m, b)
		for _, y in { 1.7, 3.2 } do
			B.part(f, look * CFrame.new(0, y, 0), V3(0.45, 0.45, d.Magnitude), WHITE, Mat.Wood, nil, { CanCollide = false })
		end
		for k = 0, n do
			local p = a:Lerp(b, k / n)
			B.box(f, p.X, p.Y, p.Z, 0.6, 3.6, 0.6, WHITE, Mat.Wood, nil, { CanCollide = false })
		end
		B.part(f, look * CFrame.new(0, 3, 0), V3(0.8, 6, d.Magnitude), WHITE, Mat.SmoothPlastic, nil, { Transparency = 1, CastShadow = false, Name = "RailWall", CustomPhysicalProperties = PhysicalProperties.new(1, 0.05, 0.1, 100, 1) })
	end
	local y = DECK
	for _, s in { -1, 1 } do
		fence(V3(x0 - 6, y0 + 0.4, z + s * 21.4), V3(x1, y, z + s * 21.4))
		fence(V3(x1, y, z + s * 21.4), V3(-1426, y, z + s * 21.4))
		fence(V3(-1426, y, z + s * 21.4), V3(-1426, y, z + s * 49.4))
		fence(V3(-1426, y, z + s * 49.4), V3(-1535.4, y, z + s * 49.4))
	end
	fence(V3(-1535.4, y, z - 49.4), V3(-1535.4, y, z + 49.4))

	-- the gate
	local pink = rgb(255, 120, 210)
	for _, s in { -1, 1 } do
		B.box(f, -1262, 0, z + s * 23.4, 3.4, 24, 3.4, rgb(248, 244, 236), Mat.Concrete)
		B.box(f, -1262, 24, z + s * 23.4, 4.4, 1.4, 4.4, rgb(240, 130, 150), Mat.SmoothPlastic)
		B.neon(f, CFrame.new(-1260.2, 12, z + s * 23.4), V3(0.2, 19, 0.5), pink)
	end
	B.box(f, -1262, 17.4, z, 2.6, 6.6, 46.8, rgb(38, 44, 66), Mat.SmoothPlastic)
	B.sign(f, CFrame.new(-1260.5, 20.7, z) * B.dirs.E, 40, 5.4, "PALM PIER", { color = pink, back = rgb(38, 44, 66), depth = 0.2, far = 1100, glow = 3 })
	B.sign(f, CFrame.new(-1263.5, 20.7, z) * B.dirs.W, 40, 5.4, "SEE YOU SOON", { color = rgb(255, 214, 120), back = rgb(38, 44, 66), depth = 0.2, far = 500, glow = 3 })
	for k = 0, 22 do
		for _, yy in { 17.6, 23.8 } do
			B.neon(f, CFrame.new(-1260.4, yy, z - 22 + k * 2), V3(0.4, 0.4, 0.4), k % 2 == 0 and rgb(255, 226, 160) or pink)
		end
	end

	-- stalls: the middle stays wide enough for two cars
	local stalls = { { -1322, -1, "CORN DOGS", rgb(226, 70, 60) }, { -1360, -1, "RING IT", rgb(66, 140, 210) }, { -1398, -1, "SALTY'S", rgb(56, 160, 130) }, { -1362, 1, "WIN A PRIZE", rgb(236, 160, 50) }, { -1400, 1, "PIER TACOS", rgb(150, 90, 190) } }
	for _, s in stalls do
		local zz = z + s[2] * 16
		B.box(f, s[1], y, zz + s[2] * 2.4, 22, 9, 4, s[4], Mat.WoodPlanks)
		B.box(f, s[1], y, zz - s[2] * 2.8, 22, 3.4, 1.2, WHITE, Mat.WoodPlanks)
		for _, e in { -10.6, 10.6 } do
			B.box(f, s[1] + e, y + 3.4, zz - s[2] * 2.8, 0.6, 6, 0.6, WHITE, Mat.Wood)
		end
		for k = 0, 5 do
			B.part(f, CFrame.new(s[1] - 9.2 + k * 3.68, y + 9.9, zz - s[2] * 0.4) * CFrame.Angles(rad(s[2] * 9), 0, 0), V3(3.7, 0.4, 10), k % 2 == 0 and s[4] or rgb(252, 250, 244), Mat.Fabric)
		end
		B.sign(f, CFrame.new(s[1], y + 12.2, zz - s[2] * 1) * CFrame.Angles(0, s[2] > 0 and 0 or math.pi, 0), 18, 3, s[3], { color = rgb(255, 255, 255), back = s[4]:Lerp(Color3.new(0, 0, 0), 0.45), far = 300 })
		local l = B.neon(f, CFrame.new(s[1], y + 8.6, zz), V3(14, 0.2, 0.8), rgb(255, 236, 200), "LampGlass")
		B.light(l, 26, 1.4, rgb(255, 226, 180))
	end
	for k, x in { -1304, -1342, -1380, -1418 } do
		for _, s in { -1, 1 } do
			B.lamp(f, "classic", CFrame.new(x, y, z + s * 20))
			-- coloured bulbs from lamp to lamp
			if x > -1418 then
				for q = 1, 6 do
					local t = q / 7
					local bulb = B.neon(f, CFrame.new(x - 38 * t, y + 12.9 - math.sin(t * math.pi) * 2.6, z + s * 20), V3(0.5, 0.5, 0.5), ({ rgb(255, 90, 90), rgb(255, 210, 90), rgb(110, 220, 150), rgb(110, 180, 255) })[(q + k) % 4 + 1])
					bulb.Shape = Enum.PartType.Ball
				end
				-- the wire they hang on
				local last
				for q = 0, 7 do
					local t = q / 7
					local p = V3(x - 38 * t, y + 13.2 - math.sin(t * math.pi) * 2.6, z + s * 20)
					if last then
						B.part(f, CFrame.lookAt((last + p) / 2, p), V3(0.12, 0.12, (p - last).Magnitude), rgb(30, 30, 34), Mat.SmoothPlastic, nil, B.ghost)
					end
					last = p
				end
			end
		end
	end

	-- arcade and carousel corner on the plaza
	B.building(f, -1446, z + 34, 34, 26, 1, "stuccoPink", { y = y, faces = { "S", "E" }, roof = false })
	B.sign(f, CFrame.new(-1446, y + 19, z + 20.4), 26, 5, "ARCADE", { color = rgb(120, 240, 255), clear = true, far = 700, glow = 3 })
	B.building(f, -1446, z - 34, 34, 26, 1, "stuccoMint", { y = y, faces = { "N", "E" }, roof = false })
	B.sign(f, CFrame.new(-1446, y + 19, z - 20.4) * B.dirs.S, 26, 5, "BUMPER CARS", { color = rgb(255, 200, 90), clear = true, far = 700, glow = 3 })

	-- the wheel stands on its own stage, with steps up to the cabins
	local wx = -1496
	B.box(f, wx, y, z, 26, 1.6, 60, rgb(74, 78, 90), Mat.DiamondPlate)
	B.box(f, wx + 15, y, z, 6, 0.8, 24, rgb(100, 104, 116), Mat.DiamondPlate)
	B.box(f, wx + 11, y + 1.6, z, 7, 1.6, 18, WOOD, Mat.WoodPlanks) -- where you get in
	for _, s in { -1, 1 } do
		B.part(f, CFrame.new(wx + 13, y + 3, z + s * 14), V3(8, 0.4, 0.4), rgb(250, 200, 70), Mat.Metal)
		for _, e in { -4, 4 } do
			B.box(f, wx + 13 + e, y + 0.8, z + s * 14, 0.4, 2.4, 0.4, rgb(250, 200, 70), Mat.Metal)
		end
	end
	B.box(f, wx + 20, y, z + 18, 7, 9, 7, rgb(214, 60, 70), Mat.WoodPlanks)
	B.box(f, wx + 20, y + 9, z + 18, 9, 1, 9, WHITE, Mat.WoodPlanks)
	B.sign(f, CFrame.new(wx + 24.6, y + 7.4, z + 18) * B.dirs.E, 6, 1.8, "TICKETS", { color = rgb(255, 230, 160), back = rgb(60, 20, 26), depth = 0.2, far = 200 })
	local cf = CFrame.new(wx, y + 1.6, z) * CFrame.Angles(0, rad(90), 0)
	Props.put(f, "FerrisBase", cf)
	-- concrete feet under the legs
	for _, a in { -20, 20 } do
		for _, b in { -7, 7 } do
			B.part(f, cf * CFrame.new(a, 0.6, b), V3(5, 3, 5), rgb(150, 150, 152), Mat.Concrete)
		end
	end
	local wheel = B.model(f, "FerrisWheel")
	local hub = cf * CFrame.new(0, 50, 0)
	local w = Props.put(wheel, "FerrisWheel", hub)
	w.Name = "Wheel"
	local hues = { rgb(255, 80, 90), rgb(255, 180, 50), rgb(90, 220, 140), rgb(70, 170, 255), rgb(190, 120, 255) }
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2
		local c = Props.put(wheel, "FerrisCabin", hub * CFrame.new(math.cos(a) * 40, math.sin(a) * 40, 0), 1, { Color = hues[k % 5 + 1] })
		c.Name = "Cabin"
		c:SetAttribute("Angle", a)
	end
	wheel:SetAttribute("Hub", hub)
	CollectionService:AddTag(wheel, "FerrisWheel")
	for k = 0, 39 do
		local a = k / 40 * math.pi * 2
		local bulb = B.neon(wheel, hub * CFrame.new(math.cos(a) * 40, math.sin(a) * 40, -4.6), V3(0.9, 0.9, 0.4), hues[k % 5 + 1])
		bulb.Name = "Bulb"
		bulb:SetAttribute("Angle", a)
	end
	return #f:GetDescendants()
end

-- --------------------------------------------------------------- the sea

local FAR = 9000
function Coast.sea()
	local f = fresh("Sea")
	-- Beyond the real water a flat sheet carries on to the horizon, all around the county
	local S = 2000
	local holes = { x0 = -2100, x1 = 3104, z0 = -1600, z1 = 2040 } -- the county and its real water
	local n = 0
	local model = Instance.new("Model")
	model.Name = "Horizon"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model.Parent = f
	local function sheet(x0, x1, z0, z1)
		local nx, nz = math.ceil((x1 - x0) / S), math.ceil((z1 - z0) / S)
		for i = 0, nx - 1 do
			for j = 0, nz - 1 do
				local w, d = (x1 - x0) / nx, (z1 - z0) / nz
				B.part(model, CFrame.new(x0 + (i + 0.5) * w, -9.6, z0 + (j + 0.5) * d), V3(w, 2, d), Coast.water, Mat.SmoothPlastic, nil, { CanCollide = false, CanQuery = false, CastShadow = false, Name = "Horizon", Reflectance = 0.12 })
				n += 1
			end
		end
	end
	sheet(-FAR, holes.x0, -FAR, FAR)
	sheet(holes.x1, FAR + 1500, -FAR, FAR)
	sheet(holes.x0, holes.x1, -FAR, holes.z0)
	sheet(holes.x0, holes.x1, holes.z1, FAR)

	-- the line of buoys, a little in front of the wall nobody can see
	local at = {}
	for z = 1452, -1470, -58 do
		table.insert(at, V3(-1556, -8, z))
	end
	table.insert(at, 1, V3(-1556, -8, 1476))
	for x = -1500, 1030, 58 do
		table.insert(at, 1, V3(x, -8, 1476))
	end
	local last
	for i, p in at do
		if Terrain.waterDepth(p.X, p.Z) > 6 then
			local red = i % 2 == 0
			B.part(f, CFrame.new(p + V3(0, 0.3, 0)) * CFrame.Angles(0, 0, rad(90)), V3(2.6, 5, 5), red and rgb(214, 52, 42) or rgb(248, 246, 240), Mat.SmoothPlastic, nil, { Shape = Enum.PartType.Cylinder, CanCollide = false, Name = "Buoy" })
			B.part(f, CFrame.new(p + V3(0, 3.4, 0)) * CFrame.Angles(0, 0, rad(90)), V3(4, 1.1, 1.1), red and rgb(248, 246, 240) or rgb(214, 52, 42), Mat.SmoothPlastic, nil, { Shape = Enum.PartType.Cylinder, CanCollide = false, Name = "Buoy" })
			local top = B.neon(f, CFrame.new(p + V3(0, 5.7, 0)), V3(0.9, 0.9, 0.9), rgb(255, 90, 60))
			top.Shape = Enum.PartType.Ball
			if last and (last - p).Magnitude < 90 then
				B.part(f, CFrame.lookAt((last + p) / 2 + V3(0, 0.5, 0), p + V3(0, 0.5, 0)), V3(0.35, 0.35, (p - last).Magnitude - 4), rgb(244, 178, 60), Mat.Fabric, nil, { CanCollide = false, CanQuery = false, Name = "BuoyRope" })
			end
			if i % 7 == 0 then
				local face = p.X < -1550 and B.dirs.E or CFrame.identity
				for _, turn in { CFrame.identity } do
					B.sign(f, CFrame.new(p + V3(0, 8.6, 0)) * face * turn, 13, 4.6, "OPEN SEA\nNOTHING BUT WATER FROM HERE", { color = rgb(24, 24, 28), back = rgb(250, 190, 40), lit = false, far = 260 })
				end
			end
			last = p
		else
			last = nil
		end
	end
	return n .. " sheets, " .. #f:GetChildren() .. " things"
end
Coast.water = rgb(34, 92, 118)

return Coast
