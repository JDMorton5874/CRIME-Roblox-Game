--[[
	MapCounty: everything outside downtown. Palm Strip, Maple Heights, Rustport, the desert,
	Switchback, Redline Park, highway furniture and the scattered trees.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local mapSource = ReplicatedStorage.Shared.MapData:Clone()
mapSource.Parent = script
local Map = require(mapSource)
local Props = require(script.Parent.Props)
local B = require(script.Parent.Build)
local R = require(script.Parent.MapRoads)
local City = require(script.Parent.MapCity)
local Terrain = require(script.Parent.MapTerrain)
local roadSource = ReplicatedStorage.Shared.Roads:Clone()
local driveSource = ReplicatedStorage.Shared.MapDrives:Clone()
roadSource.Parent, driveSource.Parent = script, script
local Roads = require(roadSource)

local V3 = Vector3.new
local rgb = Color3.fromRGB
local Mat = Enum.Material
local rad = math.rad
local County = {}

local function fresh(name)
	local f = R.folder(name)
	f:ClearAllChildren()
	return f
end

local function pad(parent, x, z, w, d, y, color, mat, variant)
	-- every lot gets a low ramp all around, so a car can roll in from any side
	local top = (y or 0) + 0.4
	for k = 0, 3 do
		local along, out = k % 2 == 0 and w or d, k % 2 == 0 and d or w
		local turn = CFrame.new(x, 0, z) * CFrame.Angles(0, k * math.pi / 2, 0)
		local e = turn * CFrame.new(0, 0, -(out / 2 + 9))
		local low = math.max(Terrain.at(e.X, e.Z) - 0.3, top - 6)
		local high = top - low
		if high > 0.45 and Terrain.waterDepth(e.X, e.Z) < -4 and top < 200 then
			local run = math.max(6, high * 5)
			local r = Instance.new("WedgePart")
			r.Name = "LotRamp"
			r.Anchored = true
			r.Size = V3(along, high, run)
			r.CFrame = turn * CFrame.new(0, low + high / 2, -(out / 2 + run / 2))
			r.Material = mat or Mat.Asphalt
			r.MaterialVariant = variant or (mat == nil and "RoadPlain" or "")
			r.Color = color or rgb(255, 255, 255)
			r.CastShadow = false
			r.Parent = parent
		end
	end
	return B.box(parent, x, (y or 0) - 2.6, z, w, 3, d, color or rgb(255, 255, 255), mat or Mat.Asphalt, variant or (mat == nil and "RoadPlain" or nil), { CastShadow = false })
end

local function ground(x, z)
	return Terrain.at(x, z)
end

-- ------------------------------------------------------------ Palm Strip

function County.palmStrip()
	local f = fresh("PalmStrip")
	local px = -1084
	local pave = function(z0, z1)
		B.box(f, px, -2.6, (z0 + z1) / 2, 116, 3.15, z1 - z0, rgb(224, 216, 200), Mat.Concrete, "Pavement", { CastShadow = false })
	end
	pave(-456, -28)
	pave(28, 456)

	-- motel: fronts only, two floors around a car park
	local m = B.model(f, "Motel")
	pad(m, px + 4, -340, 84, 120, 0.7)
	B.building(m, px - 34, -340, 36, 132, 2, "stuccoMint", { shop = false, roof = false })
	B.building(m, px + 10, -424, 84, 36, 2, "stuccoMint", { shop = false, roof = false })
	B.box(m, px + 48, 0.5, -278, 3, 44, 3, rgb(60, 64, 72), Mat.Metal)
	B.sign(m, CFrame.new(px + 48, 38, -281) * CFrame.Angles(0, 0, 0), 26, 12, "BLUE HERON\nMOTEL", { color = rgb(110, 230, 255), back = rgb(28, 24, 48), far = 900, glow = 3 })
	B.sign(m, CFrame.new(px + 48, 38, -275) * B.dirs.S, 26, 12, "BLUE HERON\nMOTEL", { color = rgb(110, 230, 255), back = rgb(28, 24, 48), far = 900, glow = 3 })
	B.parked(m, "Kitsune", CFrame.new(px + 2, 0.86, -372) * CFrame.Angles(0, rad(90), 0))
	B.parked(m, "Grit", CFrame.new(px + 2, 0.86, -330) * CFrame.Angles(0, rad(90), 0))
	B.spot("hot", CFrame.new(px + 2, 0.86, -314) * CFrame.Angles(0, rad(90), 0), 2, "Blue Heron Motel")

	-- filling station
	local g = B.model(f, "Fuel")
	pad(g, px, -190, 104, 96, 0.7)
	B.box(g, px, 15.6, -190, 66, 3, 40, rgb(236, 238, 240), Mat.SmoothPlastic)
	B.neon(g, CFrame.new(px, 17, -210.4), V3(66, 1, 0.4), rgb(255, 72, 60))
	B.neon(g, CFrame.new(px, 17, -169.6), V3(66, 1, 0.4), rgb(255, 72, 60))
	for _, x in { -24, 24 } do
		B.box(g, px + x, 0.6, -190, 2, 15, 2, rgb(210, 212, 214), Mat.Metal)
		for _, z in { -8, 8 } do
			Props.put(g, "Pump", CFrame.new(px + x, 0.8, -190 + z))
		end
		local l = B.neon(g, CFrame.new(px + x, 15.4, -190), V3(12, 0.3, 20), rgb(255, 252, 246))
		B.light(l, 40, 2, rgb(255, 250, 240), true)
	end
	B.building(g, px + 34, -130, 36, 36, 1, "stucco", { faces = { "N", "E" }, roof = false })
	B.sign(g, CFrame.new(px, 21, -211), 30, 5, "FUEL 18", { color = rgb(255, 255, 255), back = rgb(206, 44, 38), far = 800 })
	B.sign(g, CFrame.new(px, 21, -169) * B.dirs.S, 30, 5, "FUEL 18", { color = rgb(255, 255, 255), back = rgb(206, 44, 38), far = 800 })
	B.spot("hot", CFrame.new(px - 36, 0.86, -150), 2, "Fuel 18")
	B.spot("call", CFrame.new(px + 6, 0.86, -232), 1, "Fuel 18")

	-- diner
	local d = B.model(f, "Diner")
	B.box(d, px + 6, 0.55, -76, 70, 13, 30, rgb(216, 220, 224), Mat.Metal, "PaintChrome")
	B.box(d, px + 6, 4, -60.7, 62, 6, 0.6, rgb(255, 255, 255), Mat.Concrete, "ShopGlass")
	B.box(d, px + 6, 13.5, -76, 72, 1.6, 32, rgb(206, 44, 58), Mat.SmoothPlastic)
	for k = 0, 2 do
		B.neon(d, CFrame.new(px + 6, 2 + k * 4.8, -60.3), V3(70, 0.35, 0.3), k == 1 and rgb(80, 230, 255) or rgb(255, 70, 120))
	end
	B.sign(d, CFrame.new(px + 6, 20.4, -62) * B.dirs.S, 56, 8, "SUNRISE DINER", { color = rgb(255, 208, 96), clear = true, far = 900, glow = 3 })
	B.spot("crate", CFrame.new(px - 30, 0.6, -46), 1)

	-- surf shops
	local s = B.model(f, "Shops")
	B.building(s, px - 14, 66, 48, 36, 1, "stuccoPink", { faces = { "N", "W" } })
	B.building(s, px + 34, 66, 36, 36, 2, "stucco", { faces = { "N", "E" } })
	B.building(s, px + 28, 128, 48, 48, 2, "stuccoMint", { faces = { "W", "E" } })

	-- Serafino Atelier
	local a = B.model(f, "Atelier")
	local az = 250
	B.box(a, px, 0.5, az, 88, 1, 70, rgb(236, 232, 226), Mat.Marble)
	B.box(a, px, 21, az, 94, 3, 76, rgb(248, 246, 242), Mat.SmoothPlastic)
	B.box(a, px + 43, 1.5, az, 2, 20, 70, rgb(248, 246, 242), Mat.Concrete)
	for k = 0, 5 do
		B.box(a, px - 43, 1.5, az - 33 + k * 13.2, 1, 20, 1, rgb(40, 40, 44), Mat.SmoothPlastic)
	end
	for _, z in { -34.5, 34.5 } do
		B.box(a, px, 1.5, az + z, 86, 19.5, 0.5, rgb(160, 196, 208), Mat.Glass, nil, { Transparency = 0.72 })
	end
	local red = rgb(255, 48, 44)
	B.sign(a, CFrame.new(px - 48, 29, az) * B.dirs.W, 66, 9, "SERAFINO", { color = red, clear = true, far = 1100, glow = 3 })
	B.neon(a, CFrame.new(px - 47.4, 22, az), V3(0.3, 0.6, 76), red)
	for k, id in { "Falce", "Notturna" } do
		local z = az - 17 + (k - 1) * 34
		local disc = B.part(a, CFrame.new(px - 6, 1.9, z) * CFrame.Angles(0, 0, math.pi / 2), V3(0.8, 25, 25), rgb(28, 28, 32), Mat.SmoothPlastic, "PaintGloss")
		disc.Shape = Enum.PartType.Cylinder
		B.parked(a, id, CFrame.new(px - 6, 2.3, z) * CFrame.Angles(0, rad(115), 0), k == 1 and rgb(196, 18, 16) or rgb(58, 24, 96))
		local l = B.neon(a, CFrame.new(px - 6, 20.8, z), V3(14, 0.4, 3), rgb(255, 250, 240))
		B.light(l, 44, 2, rgb(255, 246, 232), true)
	end
	local door = B.part(a, CFrame.new(px - 54, 0.72, az), V3(12, 0.3, 26), red, Mat.Neon, nil, { CanCollide = false, Transparency = 0.55, Name = "DealerPad" })
	door:SetAttribute("Dealer", "Atelier")
	CollectionService:AddTag(door, "DealerPad")
	B.spot("hot", CFrame.new(px + 4, 0.6, 336) * CFrame.Angles(0, rad(90), 0), 4, "Behind the Atelier")

	-- beach car park
	pad(f, px, 402, 100, 80, 0.7)
	B.bays(f, CFrame.new(px, 0.84, 386), 6, 14, 22)
	B.parked(f, "Pocket", CFrame.new(px - 21, 0.86, 386))
	B.parked(f, "Warden", CFrame.new(px + 21, 0.86, 386))
	B.spot("hot", CFrame.new(px + 7, 0.86, 386), 1, "Beach car park")

	for z = -444, 444, 37 do
		if math.abs(z) > 34 then
			Props.put(f, "Palm", CFrame.new(-1136, 0.4, z) * CFrame.Angles(0, z, 0))
			if z % 2 == 0 then
				B.lamp(f, "modern", CFrame.new(-1030, 0.55, z) * B.dirs.E)
			end
		end
	end
end

-- ------------------------------------------------------------- suburbs

local walls = { rgb(240, 226, 200), rgb(206, 220, 226), rgb(224, 206, 196), rgb(214, 224, 200), rgb(236, 236, 232), rgb(226, 196, 150) }
local roofs = { rgb(92, 70, 62), rgb(66, 72, 82), rgb(120, 66, 52), rgb(80, 86, 76) }

local function house(parent, cf, k)
	local m = B.model(parent, "House")
	local two = k % 3 ~= 1
	local wall, roof = walls[k % #walls + 1], roofs[k % #roofs + 1]
	local flip = k % 2 == 0 and 1 or -1
	local function p(x, y, z, sx, sy, sz, col, mat, var, o)
		return B.part(m, cf * CFrame.new(x * flip, y + sy / 2, z), V3(sx, sy, sz), col, mat, var, o)
	end
	local h = two and 24 or 12
	p(-5, 0, 0, 24, h, 24, wall, Mat.Concrete, "FacadeStucco")
	local g = Props.put(m, "Gable", cf * CFrame.new(-5 * flip, h, 0))
	g.Size = V3(27, 8, 28)
	g.CFrame = cf * CFrame.new(-5 * flip, h + 4, 0)
	g.Color = roof
	g.Material = Mat.RoofShingles
	p(13, 0, 3, 13, 11, 18, wall, Mat.Concrete)
	p(13, 11, 3, 14.4, 1, 19.4, roof, Mat.RoofShingles)
	p(13, 0.2, -6.2, 10, 8.6, 0.5, rgb(236, 236, 232), Mat.Metal, "FacadeMetal")
	p(-5, 0, -12.4, 4, 8, 0.6, roof, Mat.Wood)
	p(-5, 8.6, -14.6, 9, 0.6, 5.4, roof, Mat.RoofShingles)
	for _, x in { -9, -1 } do
		p(x, 0, -16.6, 0.7, 8.6, 0.7, rgb(244, 242, 236), Mat.Wood)
	end
	local lamp = B.neon(m, cf * CFrame.new(-1.6 * flip, 7.4, -12.8), V3(0.5, 0.9, 0.4), rgb(255, 214, 150), "LampGlass")
	B.light(lamp, 18, 1.4, rgb(255, 206, 140))
	p(13, -0.7, -21, 11, 0.9, 29, rgb(196, 194, 190), Mat.Concrete)
	p(-5, -0.7, -24, 4, 0.86, 22, rgb(206, 202, 194), Mat.Pavement)
	Props.put(m, "Bush", cf * CFrame.new(-13 * flip, 0, -14))
	Props.put(m, "Bush", cf * CFrame.new(3.6 * flip, 0, -14), 0.9)
	if k % 2 == 0 then
		Props.put(m, k % 4 == 0 and "TreeRed" or "TreeA", cf * CFrame.new(-17 * flip, -0.4, -26), 0.8)
	end
	if k % 5 == 0 then
		B.parked(m, ({ "Pocket", "Warden", "Regent", "Grit" })[k % 4 + 1], cf * CFrame.new(13 * flip, 0.24, -20))
	end
	return m
end

function County.suburbs()
	local f = fresh("MapleHeights")
	local xs = { { -740, -546 }, { -494, -300 }, { -260, -60 } }
	local zs = { { -720, -500 }, { -980, -760 } }
	local k = 0
	for ci, cx in xs do
		for ri, cz in zs do
			local m = B.model(f, "Cell" .. ci .. ri)
			for _, side in { -1, 1 } do
				local zEdge = side < 0 and cz[1] or cz[2]
				for h = 0, 3 do
					k += 1
					local x = cx[1] + 25 + h * (cx[2] - cx[1] - 50) / 3
					local z = zEdge - side * 44
					local y = ground(x, z) + 0.5
					local cf = CFrame.new(x, y, z) * (side < 0 and CFrame.identity or B.dirs.S)
					house(m, cf, k)
					if h == 2 and side == 1 then
						local fl = k % 2 == 0 and 1 or -1
						B.spot("hot", cf * CFrame.new(13 * fl, 0.24, -20), 1, "Maple Heights driveway")
					end
				end
				for t = 0, 2 do
					local x = cx[1] + 40 + t * 56
					B.lamp(m, "classic", CFrame.new(x + 18, ground(x + 18, zEdge - side * 5), zEdge - side * 5))
				end
			end
			for q = 0, 4 do
				Props.put(m, "PicketFence", CFrame.new(cx[1] + 40 + q * 26, ground(cx[1] + 40 + q * 26, (cz[1] + cz[2]) / 2), (cz[1] + cz[2]) / 2))
			end
			B.spot("call", CFrame.new((cx[1] + cx[2]) / 2, 0.3, cz[2] - 8), 1, "Maple Heights")
			task.wait()
		end
	end
	-- school field
	local s = B.model(f, "Field")
	local fx, fz = -885, -760
	local y = 0.6
	B.box(s, fx, y - 2.8, fz, 190, 3, 130, rgb(150, 78, 58), Mat.Pavement, nil, { CastShadow = false })
	B.box(s, fx, y - 2.6, fz, 160, 3, 86, rgb(74, 124, 62), Mat.Grass, nil, { CastShadow = false })
	for i = -5, 5 do
		B.part(s, CFrame.new(fx + i * 13, y + 0.44, fz), V3(0.7, 0.1, 80), rgb(236, 238, 236), Mat.SmoothPlastic, nil, B.ghost)
	end
	for _, sg in { -1, 1 } do
		Props.put(s, "GoalPost", CFrame.new(fx + sg * 76, y + 0.4, fz) * CFrame.Angles(0, rad(90), 0))
		for r = 0, 3 do
			B.box(s, fx, y + r * 2, fz + sg * (72 + r * 3), 90, 2, 3, rgb(168, 172, 178), Mat.Metal)
		end
		B.lamp(s, "twin", CFrame.new(fx + sg * 60, y - 0.4, fz + sg * 58))
	end
	B.building(s, fx, -610, 144, 48, 2, "brick", { shop = false })
	B.sign(s, CFrame.new(fx, 20, -634.6), 90, 6, "MAPLE HEIGHTS HIGH", { color = rgb(255, 230, 170), clear = true, far = 700 })
	B.spot("crate", CFrame.new(fx, y + 0.4, fz), 2)
	B.spot("hot", CFrame.new(fx + 86, 0.4, -566) * CFrame.Angles(0, rad(90), 0), 2, "School car park")
end

-- -------------------------------------------------------------- Rustport

function County.docks()
	local f = fresh("Rustport")
	local conc = rgb(158, 158, 156)
	local function wall(x, z, sx, sz)
		B.box(f, x, -34, z, sx, 34.3, sz, conc, Mat.Concrete)
	end
	-- quay walls along the channel and the harbour
	for x = -1200, 420, 180 do
		if x > -1130 then
			wall(x, 557, 180, 6)
		end
		if x > -700 then
			wall(x + 0, 745, 180, 6)
		end
	end
	wall(473, 651, 6, 194)
	for x = -610, 930, 180 do
		wall(x, 1089, 180, 6)
	end
	wall(-703, 916, 6, 346)
	B.box(f, -115, -2.6, 1072, 1150, 2.9, 34, rgb(214, 212, 206), Mat.Concrete, "Pavement", { CastShadow = false })

	-- Chop Dock: a warehouse you can drive into
	local c = B.model(f, "ChopDock")
	local d = Map.DropOffs[1]
	pad(c, d.x, 907, 200, 108, 0.5)
	local steel = rgb(120, 98, 84)
	B.box(c, d.x - 38, 0, d.z - 6, 2, 30, 76, steel, Mat.Metal, "FacadeMetal")
	B.box(c, d.x + 38, 0, d.z - 6, 2, 30, 76, steel, Mat.Metal, "FacadeMetal")
	B.box(c, d.x, 0, d.z + 32, 78, 30, 2, steel, Mat.Metal, "FacadeMetal")
	B.box(c, d.x, 30, d.z - 6, 82, 2, 80, rgb(74, 68, 66), Mat.Metal, "FacadeMetal")
	B.box(c, d.x, 20, d.z - 44, 78, 10, 2, steel, Mat.Metal, "FacadeMetal")
	local gr = rgb(120, 255, 90)
	B.sign(c, CFrame.new(d.x, 25, d.z - 45.4), 60, 8, "CHOP DOCK", { color = gr, back = rgb(20, 24, 20), far = 900, glow = 3 })
	for k = 0, 1 do
		local l = B.neon(c, CFrame.new(d.x, 29.4, d.z - 24 + k * 34), V3(30, 0.5, 2), rgb(210, 255, 200))
		B.light(l, 50, 1.8, rgb(200, 255, 190), true)
	end
	Props.put(c, "Crate", CFrame.new(d.x - 30, 0.4, d.z + 24))
	Props.put(c, "Crate", CFrame.new(d.x - 25, 0.4, d.z + 25))
	Props.put(c, "Crate", CFrame.new(d.x - 28, 4.4, d.z + 24.4))

	-- tow yard
	local t = B.model(f, "TowYard")
	pad(t, -400, 907, 200, 108, 0.5)
	B.building(t, -468, 876, 36, 36, 1, "office", { faces = { "N", "E" }, y = 0.4, roof = false })
	B.sign(t, CFrame.new(-400, 22, 856), 70, 9, "RUSTPORT TOWING", { color = rgb(255, 190, 40), back = rgb(26, 28, 32), far = 900 })
	for _, x in { -430, -370 } do
		B.box(t, x, 0.4, 856.6, 1.6, 18, 1.6, rgb(60, 62, 68), Mat.Metal)
	end
	for k = 0, 2 do
		Props.put(t, "Wrecks", CFrame.new(-470 + k * 33, 0.4, 946))
	end
	for k = 0, 5 do
		B.spot("tow", CFrame.new(-420 + k * 18, 0.6, 896), 1, "Bay " .. (k + 1))
	end
	local drop = B.part(t, CFrame.new(-340, 0.6, 940), V3(34, 0.3, 30), rgb(255, 190, 40), Mat.Neon, nil, { CanCollide = false, Transparency = 0.6, Name = "TowDrop" })
	CollectionService:AddTag(drop, "TowDrop")

	-- warehouse and respray
	local w = B.model(f, "Warehouses")
	pad(w, 80, 907, 200, 108, 0.5)
	local r = table.clone(Map.Resprays[4])
	r.curb = 0.4
	City.respray(w, r)
	B.box(w, 146, 0, 910, 44, 26, 100, rgb(90, 118, 126), Mat.Metal, "FacadeMetal")
	B.box(w, 146, 26, 910, 47, 2, 103, rgb(58, 64, 70), Mat.Metal)
	B.box(w, 14, 0, 910, 40, 22, 90, rgb(146, 82, 62), Mat.Metal, "FacadeMetal")
	B.box(w, 14, 22, 910, 43, 2, 93, rgb(58, 60, 66), Mat.Metal)
	B.spot("hot", CFrame.new(112, 0.6, 940), 3, "Rustport warehouses")

	-- tank farm
	local k = B.model(f, "Tanks")
	pad(k, 330, 872, 180, 154, 0.4, rgb(186, 184, 178), Mat.Concrete)
	for _, p in { { 290, 840 }, { 370, 840 }, { 290, 930 }, { 370, 930 } } do
		Props.put(k, "Tank", CFrame.new(p[1], 0.3, p[2]))
	end
	B.spot("hot", CFrame.new(330, 0.5, 886) * CFrame.Angles(0, rad(90), 0), 3, "Tank farm")
	B.spot("call", CFrame.new(330, 0.5, 966), 2, "Tank farm")

	-- container yard at the west end
	local y = B.model(f, "Containers")
	pad(y, -616, 846, 150, 190, 0.4, rgb(176, 174, 170), Mat.Concrete)
	local kinds = { "ContainerRed", "ContainerBlue", "ContainerTeal", "ContainerSand" }
	local rng = Random.new(77)
	for zi = 0, 4 do
		for xi = 0, 3 do
			if not (xi == 2 or zi == 3) then
				for lv = 0, rng:NextInteger(0, 2) do
					Props.put(y, kinds[rng:NextInteger(1, 4)], CFrame.new(-672 + xi * 27, 0.4 + lv * 8.7, 790 + zi * 32), 1, { CanCollide = lv == 0, CanQuery = lv == 0 })
				end
			end
		end
	end
	B.spot("hot", CFrame.new(-618, 0.6, 886), 3, "Container yard")
	B.spot("crate", CFrame.new(-600, 0.5, 925), 2)

	-- quay cranes, stacks and a ship
	local q = B.model(f, "Quay")
	for i, x in { -420, -160, 100 } do
		Props.put(q, "Crane", CFrame.new(x, 0.3, 1070) * B.dirs.S)
		for s = 0, 2 do
			Props.put(q, kinds[(i + s) % 4 + 1], CFrame.new(x + 60 + s * 26, 0.3, 1066) * CFrame.Angles(0, rad(90), 0), 1, { CanCollide = true, CanQuery = true })
		end
	end
	Props.put(q, "Ship", CFrame.new(-120, -6, 1138) * CFrame.Angles(0, rad(90), 0))
	local lh = Props.put(q, "Lighthouse", CFrame.new(-676, 0, 1062))
	lh.CanCollide = true
	local lampPart = B.neon(q, CFrame.new(-676, 83.5, 1062), V3(5, 9, 5), rgb(255, 240, 190))
	lampPart.Name = "LighthouseLamp"
	CollectionService:AddTag(lampPart, "Lighthouse")
	for x = -480, 180, 110 do
		B.lamp(q, "modern", CFrame.new(x, 0.3, 850) * B.dirs.N)
		B.lamp(q, "modern", CFrame.new(x, 0.3, 1056) * B.dirs.N)
	end
end

-- ----------------------------------------------------- barn, desert, fort

function County.barn()
	local f = fresh("Orchard")
	local d = Map.DropOffs[2]
	local red = rgb(158, 48, 40)
	pad(f, d.x, d.z + 12, 74, 92, 0.4, rgb(150, 130, 104), Mat.Ground)
	local z = d.z - 6
	B.box(f, d.x - 24, 0, z, 2, 22, 56, red, Mat.WoodPlanks)
	B.box(f, d.x + 24, 0, z, 2, 22, 56, red, Mat.WoodPlanks)
	B.box(f, d.x, 0, z - 28, 50, 22, 2, red, Mat.WoodPlanks)
	B.box(f, d.x, 17, z + 28, 50, 5, 2, rgb(244, 240, 232), Mat.WoodPlanks)
	local g = Props.put(f, "Gable", CFrame.new(d.x, 22, z))
	g.Size = V3(58, 16, 54)
	g.CFrame = CFrame.new(d.x, 30, z) * CFrame.Angles(0, rad(90), 0)
	g.Color = rgb(74, 70, 70)
	g.Material = Mat.RoofShingles
	B.sign(f, CFrame.new(d.x, 19.6, z + 29.3) * B.dirs.S, 36, 3.6, "OLD ORCHARD", { color = rgb(160, 60, 44), clear = true, glow = 1 })
	local l = B.neon(f, CFrame.new(d.x, 21, z), V3(3, 0.6, 3), rgb(255, 214, 150))
	B.light(l, 46, 1.8, rgb(255, 206, 140))
	for i = 0, 4 do
		for _, s in { -1, 1 } do
			local x, zz = d.x + s * (50 + (i % 2) * 14), d.z - 40 + i * 22
			Props.put(f, "TreeRed", CFrame.new(x, ground(x, zz) - 0.4, zz), 0.7)
		end
	end
end

function County.desert()
	local f = fresh("Dustbowl")
	local d = Map.DropOffs[3]
	-- hangar drop-off, opening towards the runway (east)
	local h = B.model(f, "Hangar")
	pad(h, 1334.5, 1010, 119, 150, 5.82) -- stops where the runway starts
	local cream = rgb(206, 190, 160)
	B.box(h, d.x - 34, 6, d.z, 2, 34, 78, cream, Mat.Metal, "FacadeMetal")
	B.box(h, d.x, 6, d.z - 38, 70, 34, 2, cream, Mat.Metal, "FacadeMetal")
	B.box(h, d.x, 6, d.z + 38, 70, 34, 2, cream, Mat.Metal, "FacadeMetal")
	B.box(h, d.x, 40, d.z, 74, 2, 82, rgb(120, 104, 88), Mat.Metal, "FacadeMetal")
	B.box(h, d.x + 34, 30, d.z, 2, 10, 78, cream, Mat.Metal, "FacadeMetal")
	B.sign(h, CFrame.new(d.x + 35.4, 35, d.z) * B.dirs.E, 60, 8, "DUSTBOWL HANGAR", { color = rgb(255, 170, 60), back = rgb(28, 24, 22), far = 900 })
	for _, z in { -20, 20 } do
		local l = B.neon(h, CFrame.new(d.x, 39.4, d.z + z), V3(30, 0.5, 2), rgb(255, 236, 200))
		B.light(l, 54, 1.8, rgb(255, 230, 190), true)
	end
	Props.put(h, "Plane", CFrame.new(1370, 6.2, 1112) * CFrame.Angles(0, rad(-70), 0))
	-- control tower
	B.box(h, 1340, 6, 900, 16, 44, 16, rgb(224, 220, 210), Mat.Concrete)
	B.box(h, 1340, 50, 900, 24, 10, 24, rgb(70, 120, 140), Mat.Glass, nil, { Transparency = 0.25 })
	B.box(h, 1340, 60, 900, 27, 2, 27, rgb(60, 62, 68), Mat.Concrete)
	-- drag strip start tree
	local s = B.model(f, "DragTree")
	B.box(s, 1440, 6.1, 668, 1.4, 11, 1.4, rgb(36, 38, 42), Mat.Metal)
	for i, col in { rgb(255, 176, 40), rgb(255, 176, 40), rgb(255, 176, 40), rgb(60, 255, 110) } do
		for _, x in { -1, 1 } do
			local bulb = B.neon(s, CFrame.new(1440 + x, 16.4 - i * 1.7, 667.2), V3(1.1, 1.1, 0.4), col, "DragBulb")
			bulb:SetAttribute("Order", i)
		end
	end
	for _, z in { 700, 1340 } do
		for i = 0, 10 do
			for r = 0, 1 do
				B.part(s, CFrame.new(1398 + i * 8 + (r * 4), 6.17, z + r * 4), V3(4, 0.06, 4), rgb(240, 240, 238), Mat.SmoothPlastic, nil, B.ghost)
			end
		end
	end
	B.sign(s, CFrame.new(1440, 34, 694) * B.dirs.N, 70, 9, "DUSTBOWL QUARTER MILE", { color = rgb(255, 196, 60), back = rgb(24, 24, 28), far = 900 })
	for _, x in { 1392, 1488 } do
		B.box(s, x, 6, 694, 2, 30, 2, rgb(60, 62, 68), Mat.Metal)
	end
	B.box(s, 1440, 34, 695, 98, 1.4, 1.4, rgb(60, 62, 68), Mat.Metal)
	-- respray, charging plaza and fuel by the turn-off
	local r = table.clone(Map.Resprays[3])
	r.curb = 0.2
	pad(f, r.x, r.z, 100, 92, r.y + 0.6)
	City.respray(f, r)
	local cg = B.model(f, "Charge")
	local cx, cz = 1130, 214
	local cy = ground(cx, cz) + 1.2
	pad(cg, cx, cz, 110, 80, cy + 0.4)
	B.box(cg, cx, cy + 16, cz + 20, 96, 1.6, 24, rgb(240, 242, 244), Mat.SmoothPlastic)
	B.neon(cg, CFrame.new(cx, cy + 15.8, cz + 7.8), V3(96, 0.5, 0.3), rgb(90, 220, 255))
	for k = -3, 3 do
		Props.put(cg, "Charger", CFrame.new(cx + k * 14, cy + 0.4, cz + 30))
		if k % 3 == 0 then
			B.box(cg, cx + k * 14, cy, cz + 31.4, 1.4, 16, 1.4, rgb(206, 208, 212), Mat.Metal)
		end
	end
	local cl = B.neon(cg, CFrame.new(cx, cy + 15.7, cz + 20), V3(60, 0.3, 2), rgb(230, 250, 255))
	B.light(cl, 48, 2, rgb(210, 240, 255))
	B.sign(cg, CFrame.new(cx, cy + 22, cz + 9), 56, 8, "OHMIC CHARGE", { color = rgb(120, 230, 255), clear = true, far = 900, glow = 3 })
	B.parked(cg, "Hush", CFrame.new(cx - 14, cy + 0.56, cz + 16) * B.dirs.S, rgb(232, 236, 240))
	B.spot("hot", CFrame.new(cx + 14, cy + 0.56, cz + 16) * B.dirs.S, 3, "Ohmic Charge")
	B.spot("call", CFrame.new(cx, cy + 0.5, cz - 20), 2, "Dustbowl")
	-- turbines
	for _, p in { { 1096, 640 }, { 1100, 780 }, { 1240, 1130 }, { 1130, 1080 }, { 1190, 640 } } do
		local y = ground(p[1], p[2])
		Props.put(f, "Turbine", CFrame.new(p[1], y - 1, p[2]))
		local bl = Props.put(f, "TurbineBlades", CFrame.new(p[1], y + 97, p[2] - 4.4))
		bl:SetAttribute("Hub", CFrame.new(p[1], y + 97, p[2] - 4.4))
		CollectionService:AddTag(bl, "Turbine")
	end
	B.spot("crate", CFrame.new(1440, 6.2, 1200), 3)
	B.spot("hot", CFrame.new(1376, 6.3, 956) * B.dirs.E, 4, "Dustbowl Airstrip")
end

-- The army base from 2018: huts, towers, wire and the armoured truck
function County.fort()
	local f = fresh("Fort18")
	local x0, x1, z0, z1, y = 1396, 1634, 96, 372, 5.2
	pad(f, (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0, y, rgb(168, 158, 138), Mat.Concrete)
	local stone = rgb(150, 140, 122)
	B.box(f, (x0 + x1) / 2, y, z0, x1 - x0, 12, 3, stone, Mat.Concrete)
	B.box(f, (x0 + x1) / 2, y, z1, x1 - x0, 12, 3, stone, Mat.Concrete)
	B.box(f, x1, y, (z0 + z1) / 2, 3, 12, z1 - z0, stone, Mat.Concrete)
	B.box(f, x0, y, (z0 + 278) / 2, 3, 12, 278 - z0, stone, Mat.Concrete)
	B.box(f, x0, y, (322 + z1) / 2, 3, 12, z1 - 322, stone, Mat.Concrete)
	for x = x0 + 6, x1 - 6, 12 do
		for _, z in { z0, z1 } do
			Props.put(f, "Fence", CFrame.new(x, y + 12, z), 1).Size *= V3(1, 0.4, 1)
		end
	end
	for _, p in { { x0 + 10, z0 + 10 }, { x1 - 10, z0 + 10 }, { x0 + 10, z1 - 10 }, { x1 - 10, z1 - 10 } } do
		Props.put(f, "Watchtower", CFrame.new(p[1], y, p[2]))
	end
	for k = 0, 2 do
		local q = Props.put(f, "Quonset", CFrame.new(1450 + k * 44, y, 150))
		q.CanCollide = true
	end
	B.box(f, 1588, y, 300, 56, 22, 44, stone, Mat.Concrete, "FacadeOffice")
	B.sign(f, CFrame.new(1559.4, y + 17, 300) * B.dirs.W, 36, 6, "COMMAND", { color = rgb(255, 230, 160), back = rgb(58, 62, 48) })
	Props.put(f, "Dish", CFrame.new(1588, y + 22, 300), 2.2)
	B.parked(f, "Bulwark", CFrame.new(1470, y + 0.1, 232) * CFrame.Angles(0, rad(20), 0), rgb(110, 114, 84))
	B.parked(f, "Bulwark", CFrame.new(1500, y + 0.1, 232) * CFrame.Angles(0, rad(20), 0), rgb(176, 156, 118))
	for k = 0, 5 do
		Props.put(f, "Crate", CFrame.new(1540 + (k % 3) * 4.6, y + math.floor(k / 3) * 4, 214))
	end
	for k = 0, 2 do
		Props.put(f, "Barrier", CFrame.new(x0 - 14, y - 0.4, 277 + k * 23) * CFrame.Angles(0, rad(90), 0), 1, { CanCollide = k ~= 1, Transparency = k == 1 and 1 or 0 })
	end
	B.sign(f, CFrame.new(x0 - 2, y + 17, 300) * B.dirs.W, 48, 8, "FORT 18", { color = rgb(255, 214, 120), back = rgb(58, 62, 48), far = 900 })
	for _, z in { 276, 324 } do
		B.box(f, x0, y, z, 5, 22, 5, stone, Mat.Concrete)
	end
	B.box(f, x0, y + 13, 300, 3, 8.4, 52, rgb(58, 62, 48), Mat.Metal)
	for _, p in { { 1440, 200 }, { 1540, 200 }, { 1440, 340 }, { 1540, 340 } } do
		B.lamp(f, "modern", CFrame.new(p[1], y, p[2]))
	end
	B.spot("hot", CFrame.new(1530, y + 0.1, 262) * CFrame.Angles(0, rad(90), 0), 5, "Inside Fort 18")
	B.spot("crate", CFrame.new(1450, y, 330), 3)
end

-- ----------------------------------------------------------- Redline Park

function County.redline()
	local f = fresh("RedlinePark")
	local cx, cz = 600, 330
	pad(f, cx, cz, 440, 300, 0.5)
	-- the way in, tilted a little so it meets both the road and the lot level
	pad(f, 700, 106, 44, 150, 0).CFrame = CFrame.new(700, -0.95, 106) * CFrame.Angles(-math.rad(0.24), 0, 0)
	local red, white = rgb(222, 48, 40), rgb(238, 238, 236)
	-- kerbs
	for k = 0, 54 do
		for _, z in { cz - 150, cz + 150 } do
			if not (z < cz and math.abs(cx - 216 + k * 8 - 700) < 26) then
				B.box(f, cx - 216 + k * 8, 0.4, z, 8, 0.7, 2, k % 2 == 0 and red or white, Mat.SmoothPlastic)
			end
		end
	end
	local function ramp(x, z, yaw, w, len, h, col)
		local p = Instance.new("WedgePart")
		p.Anchored = true
		p.Size = V3(w, h, len)
		p.CFrame = CFrame.new(x, 0.5 + h / 2, z) * CFrame.Angles(0, rad(yaw), 0)
		p.Color = col
		p.Material = Mat.Metal
		p.MaterialVariant = "PaintSatin"
		p.Name = "Ramp"
		p.Parent = f
		for _, s in { -1, 1 } do
			local ang = math.atan2(h, len)
			B.neon(f, p.CFrame * CFrame.new(s * (w / 2 - 0.6), 0.2, 0) * CFrame.Angles(-ang, 0, 0), V3(0.5, 0.3, math.sqrt(h * h + len * len) - 1), rgb(255, 196, 60))
		end
	end
	-- the big gap over a row of parcel vans
	ramp(470, 420, 90, 34, 64, 17, red)
	ramp(640, 420, -90, 34, 64, 17, red)
	for k = 0, 4 do
		B.parked(f, "Parcel", CFrame.new(524 + k * 15, 0.5, 420), k % 2 == 0 and white or red)
	end
	ramp(520, 220, 0, 26, 36, 8, rgb(60, 130, 230))
	ramp(560, 220, 180, 26, 36, 8, rgb(60, 130, 230))
	ramp(780, 300, 180, 30, 44, 11, rgb(250, 180, 40))
	-- bowl made of banked panels for drifting. It opens towards the landing of the big jump
	for k = 0, 23 do
		local a = k / 24 * math.pi * 2
		local c = CFrame.new(764, 0.5, 420) * CFrame.Angles(0, a, 0)
		if k < 3 or k > 9 then
			B.part(f, c * CFrame.new(0, 3.2, -45) * CFrame.Angles(rad(28), 0, 0), V3(13.6, 1.2, 15), k % 2 == 0 and red or white, Mat.SmoothPlastic, "PaintSatin")
		end
	end
	local ring = B.part(f, CFrame.new(764, 0.56, 420) * CFrame.Angles(0, 0, math.pi / 2), V3(0.1, 28, 28), rgb(240, 240, 238), Mat.SmoothPlastic, nil, B.ghost)
	ring.Shape = Enum.PartType.Cylinder
	local inner = B.part(f, CFrame.new(764, 0.6, 420) * CFrame.Angles(0, 0, math.pi / 2), V3(0.1, 25, 25), rgb(52, 54, 60), Mat.Asphalt, "RoadPlain", B.ghost)
	inner.Shape = Enum.PartType.Cylinder
	for k = 0, 9 do
		Props.put(f, "Cone", CFrame.new(420 + k * 12, 0.5, 300 + math.sin(k * 1.2) * 12))
	end
	B.sign(f, CFrame.new(700, 27, 176), 74, 11, "REDLINE PARK", { color = rgb(255, 70, 60), back = rgb(20, 20, 24), far = 1000, glow = 3 })
	for _, x in { 664, 736 } do
		B.box(f, x, 0.4, 176.6, 2.4, 33, 2.4, rgb(50, 52, 58), Mat.Metal)
	end
	for _, p in { { 390, 190 }, { 390, 470 }, { 810, 190 }, { 810, 470 }, { 600, 190 }, { 600, 470 } } do
		B.lamp(f, "twin", CFrame.new(p[1], 0.4, p[2]))
	end
	B.spot("hot", CFrame.new(420, 0.6, 210) * CFrame.Angles(0, rad(90), 0), 2, "Redline Park")
	B.spot("crate", CFrame.new(720, 0.6, 400), 2)
end

-- --------------------------------------------------------------- mountain

function County.mountain()
	local f = fresh("Switchback")
	local tx, tz = 1284, -1206
	local t = Props.put(f, "LookoutTower", CFrame.new(tx, 261.4, tz))
	t.CanCollide = true
	pad(f, 1296, -1201, 60, 46, 261.5)
	B.part(f, CFrame.new(1296, 250.8, -1201), V3(60, 18, 46), rgb(92, 90, 90), Mat.Concrete) -- retaining wall under it
	local l = B.neon(f, CFrame.new(tx, 317, tz), V3(5, 3, 5), rgb(255, 214, 140), "NightNeon")
	B.light(l, 60, 2.4, rgb(255, 206, 130))
	B.sign(f, CFrame.new(1284, 271, -1222) * CFrame.Angles(0, rad(150), 0), 26, 5, "LOOKOUT 18", { color = rgb(255, 230, 170), back = rgb(72, 52, 38) })
	B.spot("hot", CFrame.new(1246, 261.8, -1196) * CFrame.Angles(0, rad(40), 0), 4, "Lookout Tower")
	B.spot("crate", CFrame.new(1262, 261.8, -1184), 3)
	B.spot("call", CFrame.new(1238, 261.8, -1186), 3, "Lookout Tower")
end

-- ---------------------------------------------------------- deep desert

local function crossSign(parent, cf, size)
	B.part(parent, cf, V3(size, size, 0.4), rgb(244, 246, 246), Mat.SmoothPlastic, nil, { CanCollide = false })
	B.part(parent, cf * CFrame.new(0, 0, -0.26), V3(size * 0.7, size * 0.24, 0.2), rgb(214, 44, 40), Mat.Neon, nil, B.ghost)
	B.part(parent, cf * CFrame.new(0, 0, -0.26), V3(size * 0.24, size * 0.7, 0.2), rgb(214, 44, 40), Mat.Neon, nil, B.ghost)
end

-- Field clinic: containers, a big tent and a landing circle
function County.clinic()
	local f = fresh("DesertClinic")
	local p = Map.Places.Clinic
	local x, z, y = p.x, p.z, p.y
	pad(f, x, z, 124, 92, y, rgb(196, 184, 160), Mat.Concrete)
	y += 0.4
	local white = rgb(240, 242, 242)
	for k, bx in { x - 44, x - 18 } do
		B.box(f, bx, y, z - 32, 24, 10, 14, white, Mat.Metal, "FacadeMetal")
		B.box(f, bx, y + 10, z - 32, 25, 0.6, 15, rgb(120, 126, 132), Mat.Metal)
		B.box(f, bx + 5, y, z - 24.8, 4, 7.6, 0.4, rgb(70, 78, 88), Mat.SmoothPlastic)
		B.box(f, bx - 5, y + 4, z - 24.8, 7, 3.4, 0.3, rgb(120, 190, 220), Mat.Glass, nil, { Transparency = 0.35 })
		crossSign(f, CFrame.new(bx + (k == 1 and -10 or 10), y + 7.6, z - 24.7) * B.dirs.S, 3.4)
	end
	local tent = Props.put(f, "Quonset", CFrame.new(x + 34, y, z - 12), 0.9, { Color = rgb(236, 226, 204) })
	tent.CanCollide = true
	crossSign(f, CFrame.new(x + 34, y + 15, z + 16.6) * B.dirs.S, 6)
	B.sign(f, CFrame.new(x - 31, y + 15, z - 27) * B.dirs.S, 44, 6, "DUSTBOWL CLINIC", { color = rgb(255, 255, 255), back = rgb(196, 44, 38), far = 1000, glow = 2.4 })
	for _, sx in { -50, -12 } do
		B.box(f, x + sx, y + 9, z - 27.6, 1, 6, 1, rgb(80, 84, 90), Mat.Metal)
	end
	-- landing circle
	local ring = B.part(f, CFrame.new(x - 34, y + 0.06, z + 20) * CFrame.Angles(0, 0, math.pi / 2), V3(0.12, 34, 34), rgb(240, 240, 238), Mat.SmoothPlastic, nil, B.ghost)
	ring.Shape = Enum.PartType.Cylinder
	local inner = B.part(f, CFrame.new(x - 34, y + 0.1, z + 20) * CFrame.Angles(0, 0, math.pi / 2), V3(0.12, 30, 30), rgb(170, 62, 48), Mat.SmoothPlastic, nil, B.ghost)
	inner.Shape = Enum.PartType.Cylinder
	for _, s in { { -5, 0, 2.4, 14 }, { 5, 0, 2.4, 14 }, { 0, 0, 10, 2.4 } } do
		B.part(f, CFrame.new(x - 34 + s[1], y + 0.18, z + 20 + s[2]), V3(s[3], 0.08, s[4]), rgb(244, 244, 242), Mat.SmoothPlastic, nil, B.ghost)
	end
	Props.put(f, "Generator", CFrame.new(x + 54, y, z + 26))
	Props.put(f, "Tank", CFrame.new(x + 50, y, z - 36), 0.45)
	for k = 0, 3 do
		Props.put(f, "Crate", CFrame.new(x + 12 + (k % 2) * 4.4, y + math.floor(k / 2) * 4, z - 38))
	end
	B.bays(f, CFrame.new(x + 14, y, z + 28), 3, 16, 26)
	for k = 0, 2 do
		B.spot("rescue", CFrame.new(x - 2 + k * 16, y + 0.1, z + 28) * B.dirs.S, 1, "Clinic bay " .. (k + 1))
	end
	local drop = B.part(f, CFrame.new(x + 14, y + 0.12, z + 4), V3(26, 0.2, 14), rgb(255, 90, 70), Mat.Neon, nil, { CanCollide = false, Transparency = 0.6, Name = "ClinicPad" })
	drop.CanQuery = false
	B.spot("hospital", CFrame.new(x + 14, y, z + 4), 1, "Dustbowl Clinic")
	for _, q in { { -58, 40 }, { 58, 40 }, { 0, -40 } } do
		B.lamp(f, "modern", CFrame.new(x + q[1], y - 0.2, z + q[2]))
	end
end

-- Ghost town with one street
function County.dryCreek()
	local f = fresh("DryCreek")
	local p = Map.Places.DryCreek
	local x, z, y = p.x, p.z, p.y
	pad(f, x, z, 156, 120, y, rgb(176, 148, 110), Mat.Ground)
	y += 0.4
	local names = { { "SALOON", "BANK", "BARBER", "JAIL" }, { "HOTEL", "GENERAL STORE", "UNDERTAKER", "ASSAY" } }
	local tints = { rgb(255, 255, 255), rgb(226, 206, 186), rgb(206, 220, 214), rgb(236, 200, 170) }
	for s, list in names do
		local face = s == 1 and B.dirs.S or B.dirs.N
		for k, name in list do
			if not (s == 2 and k == 3) then
				local cf = CFrame.new(x - 54 + (k - 1) * 34, y, z + (s == 1 and -26 or 26)) * face
				Props.put(f, "WestFront", cf, 1, { Color = tints[(k + s) % 4 + 1], CanCollide = true })
				B.part(f, cf * CFrame.new(0, 6.5, 11), V3(23, 13, 20), rgb(122, 92, 66), Mat.WoodPlanks)
				B.part(f, cf * CFrame.new(0, 13.3, 11), V3(24, 0.6, 22), rgb(92, 70, 54), Mat.WoodPlanks)
				B.sign(f, cf * CFrame.new(0, 14.4, -0.7), 18, 3.6, name, { color = rgb(255, 226, 170), clear = true, glow = 1.2, far = 500 })
			end
		end
	end
	Props.put(f, "WaterTower", CFrame.new(x + 66, y, z - 34), 1.2)
	Props.put(f, "Bones", CFrame.new(x - 66, y, z + 44) * CFrame.Angles(0, rad(60), 0), 0.8)
	for k = 0, 3 do
		Props.put(f, "Barrier", CFrame.new(x - 74, y, z - 12 + k * 8) * B.dirs.E)
	end
	for _, q in { { -36, -14 }, { 32, 14 }, { 66, 8 } } do
		B.lamp(f, "classic", CFrame.new(x + q[1], y, z + q[2]))
	end
	B.spot("hot", CFrame.new(x + 16, y + 0.1, z + 38) * B.dirs.N, 4, "Dry Creek")
	B.spot("crate", CFrame.new(x, y, z), 3)
	B.spot("call", CFrame.new(x + 40, y, z), 2, "Dry Creek")
end

function County.saltLake()
	local f = fresh("SaltLake")
	local p = Map.Places.SaltLake
	local function ramp(x, z, yaw, w, len, h, col)
		local q = Instance.new("WedgePart")
		q.Anchored = true
		q.Size = V3(w, h, len)
		q.CFrame = CFrame.new(x, ground(x, z) - 0.6 + h / 2, z) * CFrame.Angles(0, rad(yaw), 0)
		q.Color = col
		q.Material = Mat.Metal
		q.MaterialVariant = "PaintSatin"
		q.Name = "Ramp"
		q.Parent = f
	end
	ramp(p.x - 60, p.z, 90, 30, 56, 14, rgb(226, 90, 46))
	ramp(p.x + 60, p.z, -90, 30, 56, 14, rgb(226, 90, 46))
	ramp(p.x, p.z - 70, 0, 24, 40, 9, rgb(60, 130, 210))
	ramp(p.x, p.z + 76, 180, 24, 40, 9, rgb(60, 130, 210))
	Props.put(f, "Bones", CFrame.new(p.x + 130, ground(p.x + 130, p.z - 60) - 0.4, p.z - 60) * CFrame.Angles(0, rad(-40), 0), 1.6)
	local ad = CFrame.new(p.x - 176, ground(p.x - 176, p.z - 60) - 0.6, p.z - 60) * CFrame.Angles(0, rad(-70), 0)
	Props.put(f, "Billboard", ad)
	B.sign(f, ad * CFrame.new(0, 34, -0.5), 50, 19, "SALT LAKE\nNO SPEED LIMIT", { color = rgb(255, 214, 90), back = rgb(34, 36, 44), ppi = 14, far = 1300, glow = 1.4 })
	B.spot("crate", CFrame.new(p.x + 20, 2.4, p.z + 20), 3)
end

function County.oilField()
	local f = fresh("OilField")
	local p = Map.Places.OilField
	local y = p.y - 1
	for k, q in { { -84, -20 }, { -28, 24 }, { 30, -22 }, { 84, 22 } } do
		local x, z = p.x + q[1], p.z + q[2]
		local cf = CFrame.new(x, y, z) * CFrame.Angles(0, rad(k * 25), 0)
		B.part(f, cf * CFrame.new(0, -1, 0), V3(16, 2.6, 26), rgb(160, 154, 142), Mat.Concrete)
		local at = cf * CFrame.new(0, 0.3, 0)
		local base = Props.put(f, "PumpJack", at)
		base.CanCollide = true
		local beam = Props.put(f, "PumpBeam", at * CFrame.new(0, 12, 0))
		beam:SetAttribute("Hub", at * CFrame.new(0, 12, 0))
		CollectionService:AddTag(beam, "PumpBeam")
		B.spot("repair", cf * CFrame.new(5.4, 0.4, 4), 2, "Pump " .. k)
	end
	for _, q in { { -56, -44 }, { -34, -44 } } do
		Props.put(f, "Tank", CFrame.new(p.x + q[1], y, p.z + q[2]), 0.6).CanCollide = true
	end
	B.sign(f, CFrame.new(p.x, y + 14, p.z + 58) * B.dirs.S, 40, 7, "RATTLESNAKE OIL", { color = rgb(255, 190, 60), back = rgb(40, 34, 30), far = 900 })
	for _, s in { -16, 16 } do
		B.box(f, p.x + s, y - 1, p.z + 57.4, 1.2, 16, 1.2, rgb(70, 72, 78), Mat.Metal)
	end
	B.lamp(f, "twin", CFrame.new(p.x, y - 0.4, p.z - 6))
	B.spot("call", CFrame.new(p.x + 56, y, p.z + 48), 2, "Rattlesnake Oil")
	B.spot("hot", CFrame.new(p.x - 58, y + 0.2, p.z + 46) * B.dirs.E, 3, "Rattlesnake Oil")
	-- radio mast on the way up
	local mx, mz = 2760, 470
	local my = ground(mx, mz)
	Props.put(f, "RadioMast", CFrame.new(mx, my - 0.6, mz)).CanCollide = true
	B.light(B.neon(f, CFrame.new(mx, my + 82, mz), V3(1.6, 1.6, 1.6), rgb(255, 40, 30), "Blink"), 40, 3, rgb(255, 40, 30))
	B.spot("repair", CFrame.new(mx + 7, my + 0.4, mz + 4), 3, "Radio mast")
end

function County.solarFarm()
	local f = fresh("SolarFarm")
	local p = Map.Places.SolarFarm
	local y = p.y - 1.4
	for r = 0, 5 do
		for c = 0, 8 do
			if c ~= 4 then
				Props.put(f, "SolarPanel", CFrame.new(p.x - 60 + c * 15, y, p.z - 52 + r * 19)).CanCollide = true
			end
		end
	end
	B.box(f, p.x, y, p.z + 62, 16, 9, 9, rgb(236, 238, 240), Mat.Metal, "FacadeMetal")
	B.sign(f, CFrame.new(p.x, y + 11.5, p.z + 62) * B.dirs.S, 26, 4, "OHMIC SOLAR", { color = rgb(120, 230, 255), clear = true, far = 700, glow = 3 })
	B.spot("repair", CFrame.new(p.x, y + 0.6, p.z + 52), 2, "Solar control box")
	B.spot("repair", CFrame.new(p.x, y + 0.6, p.z - 20), 2, "Solar row 2")
	B.lamp(f, "modern", CFrame.new(p.x + 12, y, p.z + 56))
end

function County.boneyard()
	local f = fresh("Boneyard")
	local d = Map.DropOffs[4]
	pad(f, d.x, d.z, 224, 104, d.y, rgb(186, 172, 146), Mat.Concrete)
	local y = d.y + 0.4
	for k, q in { { -84, -22, 30 }, { -52, 24, 200 }, { 58, -26, -20 }, { 86, 26, 160 } } do
		local plane = Props.put(f, "Plane", CFrame.new(d.x + q[1], y - (k % 2) * 1.6, d.z + q[2]) * CFrame.Angles(0, rad(q[3]), k % 2 == 0 and rad(6) or 0), 1.15, { Color = k % 2 == 0 and rgb(206, 196, 176) or rgb(232, 232, 226) })
		plane.CanCollide = true
	end
	B.part(f, CFrame.new(d.x, y + 0.1, d.z), V3(30, 0.2, 30), rgb(255, 190, 40), Mat.Neon, nil, { CanCollide = false, CanQuery = false, Transparency = 0.7 })
	B.sign(f, CFrame.new(d.x, y + 18, d.z - 50) * B.dirs.N, 48, 7, "PLANE BONEYARD", { color = rgb(120, 255, 90), back = rgb(28, 30, 26), far = 900 })
	for _, s in { -20, 20 } do
		B.box(f, d.x + s, y, d.z - 49.4, 1.4, 18, 1.4, rgb(70, 72, 78), Mat.Metal)
	end
	for k = 0, 2 do
		Props.put(f, "Wrecks", CFrame.new(d.x - 20 + k * 22, y, d.z + 42))
	end
	B.lamp(f, "twin", CFrame.new(d.x + 26, y - 0.2, d.z - 30))
	B.lamp(f, "twin", CFrame.new(d.x - 26, y - 0.2, d.z + 26))
	B.spot("hot", CFrame.new(d.x + 30, y + 0.1, d.z + 14) * B.dirs.E, 4, "Plane Boneyard")
end

function County.lastStop()
	local f = fresh("LastStop")
	local x, z, y = 2460, 1304, 8
	pad(f, 2486, z, 168, 96, y)
	local r = table.clone(Map.Resprays[5])
	r.curb = 0.4
	City.respray(f, r)
	y += 0.4
	B.box(f, x, y + 15, z - 4, 50, 2.4, 30, rgb(236, 238, 240), Mat.SmoothPlastic)
	B.neon(f, CFrame.new(x, y + 16.2, z - 19.2), V3(50, 0.8, 0.4), rgb(255, 150, 40))
	for _, s in { -16, 16 } do
		B.box(f, x + s, y, z - 4, 1.8, 15, 1.8, rgb(210, 212, 214), Mat.Metal)
		Props.put(f, "Pump", CFrame.new(x + s, y, z - 11))
		Props.put(f, "Pump", CFrame.new(x + s, y, z + 3))
	end
	local l = B.neon(f, CFrame.new(x, y + 14.8, z - 4), V3(30, 0.3, 10), rgb(255, 250, 240))
	B.light(l, 44, 2, rgb(255, 246, 232), true)
	B.sign(f, CFrame.new(x, y + 21, z - 19), 44, 7, "LAST GAS 18", { color = rgb(255, 214, 90), back = rgb(120, 40, 30), far = 1200, glow = 2.6 })
	B.building(f, x - 34, z + 26, 36, 24, 1, "stucco", { faces = { "N" }, y = y, roof = false })
	B.spot("call", CFrame.new(x + 30, y, z - 34), 2, "Last Stop")
	B.spot("crate", CFrame.new(x + 26, y, z + 36), 2)
end

function County.dunes()
	local f = fresh("DeepDesert")
	local rng = Random.new(404)
	local chunk, n = {}, 0
	for _ = 1, 2600 do
		if n >= 330 then
			break
		end
		local x, z = rng:NextNumber(1500, 3000), rng:NextNumber(-120, 1470)
		local clear = Terrain.roadGap(x, z) > 14
		for _, p in Terrain.pads do
			if math.abs(x - p[1]) < p[3] + 8 and math.abs(z - p[2]) < p[4] + 8 then
				clear = false
			end
		end
		local y = ground(x, z)
		local slope = math.max(math.abs(ground(x + 5, z) - y), math.abs(ground(x, z + 5) - y)) / 5
		if clear and slope < 0.5 then
			local key = math.floor(x / 400) .. "_" .. math.floor(z / 400)
			chunk[key] = chunk[key] or B.model(f, key)
			local kind = rng:NextNumber()
			Props.put(chunk[key], kind < 0.62 and "Cactus" or kind < 0.98 and "RockRed" or "Bones", CFrame.new(x, y - 0.8, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rng:NextNumber(0.7, 1.5))
			n += 1
		end
	end
	-- places far from any road, for people who got lost, and open ground for air drops
	local wild, open = 0, 0
	for _ = 1, 3000 do
		local x, z = rng:NextNumber(1720, 2900), rng:NextNumber(40, 1400)
		local gap = Terrain.roadGap(x, z)
		local y = ground(x, z)
		local flat = 0
		for _, q in { { 8, 0 }, { -8, 0 }, { 0, 8 }, { 0, -8 } } do
			flat = math.max(flat, math.abs(ground(x + q[1], z + q[2]) - y))
		end
		local near = false
		for _, s in B.spots do
			if (s.kind == "wild" or s.kind == "supply") and math.abs(s.x - x) + math.abs(s.z - z) < 170 then
				near = true
			end
		end
		if not near and y < 60 and flat < 2 and gap > 46 and gap < 190 then
			if wild < 12 and wild <= open then
				wild += 1
				B.spot("wild", CFrame.new(x, y, z), 2, Roads.area(V3(x, y, z)))
			elseif open < 12 then
				open += 1
				B.spot("supply", CFrame.new(x, y, z), 2, Roads.area(V3(x, y, z)))
			end
		end
	end
	return n .. " plants, " .. wild .. " wild, " .. open .. " supply"
end

-- ------------------------------------------------- people only, no cars

-- Rooms you walk into. A solid block that only cars feel: x0, x1, z0, z1, floor.
-- Your garage, the paint shops and the drop-offs are not here, because driving in is the point there.
local walkIn = {
	{ "Police HQ", -957, -803, -437, -363, 0.7 }, { "Rescue 18", -953, -807, 47, 104, 0.7 }, { "Mercy Hospital", -157, -87, -413, -307, 0.7 }, { "The Loadout", -9, 37, -109, -49, 0.7 },
	{ "County Auto Mall", -229, -87, 283, 343, 0.7 }, { "Gallery", -713, -571, -197, -138, 0.7 }, { "Atelier", -1133, -1046, 215, 285, 0.7 }, { "Town Hall", -433, -367, 43, 76, 0.7 },
}
function County.noCars()
	local f = fresh("NoCars")
	for _, r in walkIn do
		local p = B.part(f, CFrame.new((r[2] + r[3]) / 2, r[6] + 8, (r[4] + r[5]) / 2), V3(r[3] - r[2], 14, r[5] - r[4]), rgb(255, 255, 255), Mat.SmoothPlastic, nil, { Transparency = 1, CanQuery = false, CanTouch = false, CastShadow = false, Name = r[1] })
		p.CollisionGroup = "NoCars"
	end
	return #walkIn
end

-- ------------------------------------------------------ edge of the map

-- Puts every tree, rock and cactus back on the ground, and takes away those that no longer belong there
function County.settle()
	local only = RaycastParams.new()
	only.FilterType = Enum.RaycastFilterType.Include
	only.FilterDescendantsInstances = { workspace.Terrain }
	only.IgnoreWater = true
	local moved, gone = 0, 0
	for _, name in { "Trees", "DeepDesert" } do
		for _, m in workspace.Map[name]:GetChildren() do
			for _, p in m:GetChildren() do
				if p:IsA("MeshPart") then
					local scale = p.Size.Y / Props.size(p.Name).Y
					local base = p.Position.Y - p:GetAttribute("Offset").Y * scale
					local hit = workspace:Raycast(V3(p.Position.X, 460, p.Position.Z), V3(0, -520, 0), only)
					local sandy = hit and (hit.Material == Mat.Sand or hit.Material == Mat.Sandstone or hit.Material == Mat.Salt)
					local green = p.Name:match("^Tree") or p.Name == "Pine"
					if not hit or hit.Position.Y < -7 or (green and sandy) or (p.Name == "Cactus" and not sandy and hit.Material ~= Mat.Ground) then
						p:Destroy()
						gone += 1
					elseif math.abs(base + 0.8 - hit.Position.Y) > 0.6 then
						p.Position += V3(0, hit.Position.Y - 0.8 - base, 0)
						moved += 1
					end
				end
			end
		end
	end
	return moved .. " moved, " .. gone .. " removed"
end

-- Trees and rocks stop a car. A tree is only solid where its trunk is, a rock has its real shape, so with some speed
-- you can drive up on the flat ones.
function County.solid()
	local f = fresh("Trunks")
	local wide = { TreeA = 2, TreeB = 2.3, TreeRed = 2, Pine = 1.7, Palm = 1.6 }
	local ways = RaycastParams.new()
	ways.FilterType = Enum.RaycastFilterType.Include
	ways.FilterDescendantsInstances = { workspace.Map.RoadCollision, workspace.Map.Driveways }
	local function blocks(at: Vector3): boolean
		for _, o in { V3(0, 0, 0), V3(1.5, 0, 0), V3(-1.5, 0, 0), V3(0, 0, 1.5), V3(0, 0, -1.5) } do
			if workspace:Raycast(at + o + V3(0, 4, 0), V3(0, -9, 0), ways) then
				return true
			end
		end
		return false
	end
	-- big things with their own shape. The second word: does the camera and the traffic see them as a wall?
	local shaped = {
		RockA = "Hull", RockRed = "Hull", Bones = "Hull", Tank = "Hull", ContainerRed = "Box", ContainerBlue = "Box", ContainerTeal = "Box", ContainerSand = "Box", Dumpster = "Box",
		Wrecks = "PreciseConvexDecomposition", Plane = "PreciseConvexDecomposition", Watchtower = "PreciseConvexDecomposition", Generator = "Box", AcUnit = "Box",
		Billboard = "PreciseConvexDecomposition", Turbine = "PreciseConvexDecomposition", Lifeguard = "PreciseConvexDecomposition", WaterTower = "PreciseConvexDecomposition", FerrisBase = "PreciseConvexDecomposition",
	}
	local seen = { RockA = true, RockRed = true, Bones = true, Tank = true, ContainerRed = true, ContainerBlue = true, ContainerTeal = true, ContainerSand = true, Dumpster = true, Wrecks = true }
	local trunks, rocks, gone = 0, 0, 0
	local bare = {}
	for _, p in workspace.Map:GetDescendants() do
		if p:IsA("MeshPart") then
			if wide[p.Name] and p.Anchored then
				local s = p.Size.Y / Props.size(p.Name).Y
				local w = wide[p.Name] * s
				local cf = p.CFrame * CFrame.new(-(p:GetAttribute("Offset") * s)) * CFrame.new(0, 5 * s, 0)
				if blocks((cf * CFrame.new(0, -5 * s, 0)).Position) then
					table.insert(bare, cf.Position)
					p:Destroy() -- it stood on a road or in a driveway
					gone += 1
				else
					B.part(f, cf, V3(w, 12 * s, w), rgb(90, 70, 50), Mat.Wood, nil, { Transparency = 1, CanQuery = false, CastShadow = false, Name = "Trunk", CustomPhysicalProperties = PhysicalProperties.new(1, 0.2, 0.1, 1, 1) })
					trunks += 1
				end
			elseif shaped[p.Name] then
				p.CollisionFidelity = (Enum.CollisionFidelity :: any)[shaped[p.Name]]
				p.CanCollide, p.CanQuery = true, seen[p.Name] == true
				rocks += 1
			end
		end
	end
	-- and the earth around such a tree goes with it
	for _, d in workspace.Map:GetDescendants() do
		if d:IsA("BasePart") and d.Material == Mat.Ground and (d.Size - V3(5, 0.12, 5)).Magnitude < 0.05 then
			for _, at in bare do
				if math.abs(at.X - d.Position.X) < 5 and math.abs(at.Z - d.Position.Z) < 5 then
					d:Destroy()
					break
				end
			end
		end
	end
	return trunks .. " trunks, " .. rocks .. " rocks and big things, " .. gone .. " trees taken off the road"
end

-- Walls nobody can see around everything you can reach, with a fence and signs where the mountains go on
County.edge = { { -1572, -1486 }, { 1486, -1486 }, { 1486, -360 }, { 1700, -236 }, { 3052, -236 }, { 3052, 1492 }, { -1572, 1492 } }
function County.border()
	local f = fresh("Border")
	local pts = County.edge
	for i, a in pts do
		local b = pts[i % #pts + 1]
		local pa, pb = V3(a[1], 180, a[2]), V3(b[1], 180, b[2])
		local len = (pb - pa).Magnitude
		local n = math.ceil(len / 1900)
		for k = 1, n do
			local p, q = pa:Lerp(pb, (k - 1) / n), pa:Lerp(pb, k / n)
			local w = B.part(f, CFrame.lookAt((p + q) / 2, q), V3(10, 900, (q - p).Magnitude + 10), rgb(255, 255, 255), Mat.SmoothPlastic, nil, { Transparency = 1, CanQuery = false, CastShadow = false, Name = "EdgeWall" })
			w.CustomPhysicalProperties = PhysicalProperties.new(1, 0.02, 0.1, 100, 1)
			CollectionService:AddTag(w, "EdgeWall")
		end
	end
	-- the closed mountains
	local posts = 0
	for i = 2, 4 do
		local a, b = pts[i], pts[i + 1]
		local d = V3(b[1] - a[1], 0, b[2] - a[2])
		local len, dir = d.Magnitude, d.Unit
		for s = 6, len - 6, 12 do
			local x, z = a[1] + dir.X * s, a[2] + dir.Z * s
			local inward = dir:Cross(V3(0, 1, 0)) * -7
			x += inward.X
			z += inward.Z
			local y0, y1 = ground(x - dir.X * 6, z - dir.Z * 6), ground(x + dir.X * 6, z + dir.Z * 6)
			local y = math.min(y0, y1)
			local cf = CFrame.lookAt(V3(x, y - 0.5, z), V3(x, y - 0.5, z) + dir) * CFrame.Angles(0, rad(90), 0)
			Props.put(f, "Fence", cf)
			posts += 1
			if posts % 9 == 5 then
				B.sign(f, cf * CFrame.new(0, 8, 0.6) * B.dirs.S, 11, 4.4, "AREA CLOSED\nOPENS IN A LATER UPDATE", { color = rgb(24, 24, 28), back = rgb(250, 190, 40), lit = false, far = 300 })
				B.sign(f, cf * CFrame.new(0, 8, -0.6), 11, 4.4, "AREA CLOSED\nOPENS IN A LATER UPDATE", { color = rgb(24, 24, 28), back = rgb(250, 190, 40), lit = false, far = 300 })
			end
		end
	end
	return posts
end

-- --------------------------------------------------- highway, signs, trees

local ads = {
	{ "HARLAN VANDAL", "Loud on purpose.", rgb(28, 30, 36), rgb(255, 92, 40) },
	{ "OHMIC HUSH", "Say nothing. Go fast.", rgb(16, 40, 56), rgb(120, 230, 255) },
	{ "KESSLER TAKT", "Right on time.", rgb(232, 234, 236), rgb(24, 70, 58) },
	{ "OXLEY GRIT", "Mud is a colour.", rgb(70, 84, 48), rgb(255, 214, 90) },
	{ "HOSHI KITSUNE", "Sideways since day one.", rgb(240, 96, 30), rgb(255, 255, 255) },
	{ "SERAFINO", "Arrive late. Leave early.", rgb(150, 14, 18), rgb(255, 236, 220) },
	{ "QUICK DIP", "New paint. No questions.", rgb(255, 72, 120), rgb(255, 255, 255) },
	{ "TORQUE LAB", "More is more.", rgb(30, 32, 38), rgb(255, 160, 60) },
}

function County.highway()
	local f = fresh("Highway")
	local at, adAt = 0, 0
	for _, e in Map.Edges do
		if e.kind == "highway" then
			local pts = Map.path(e, 12)
			for i = 2, #pts - 1 do
				at += 1
				local p = pts[i]
				local d = (pts[i + 1] - pts[i - 1]).Unit
				local cf = CFrame.lookAt(p, p + V3(d.X, 0, d.Z))
				if at % 12 == 0 then
					B.lamp(f, "twin", cf * CFrame.new(0, 0.2, 0))
				end
				if at % 64 == 30 then
					adAt = adAt % #ads + 1
					local ad = ads[adAt]
					local spot = cf * CFrame.new(78, 0, 0)
					local gx, gz = spot.X, spot.Z
					-- a billboard never stands on a side road
					for step = 0, 12 do
						if Terrain.roadGap(gx, gz) > 26 then
							break
						end
						spot *= CFrame.new(step % 2 == 0 and 14 or 0, 0, step % 2 == 0 and 0 or -14)
						gx, gz = spot.X, spot.Z
					end
					if Terrain.waterDepth(gx, gz) < -20 then
						local y = ground(gx, gz) - 1
						local bcf = CFrame.lookAt(V3(gx, y, gz), V3(p.X, y, p.Z) - V3(d.X, 0, d.Z) * 120)
						local m = B.model(f, "Billboard")
						Props.put(m, "Billboard", bcf)
						local s = B.sign(m, bcf * CFrame.new(0, 34, -0.5), 50, 19, "", { back = ad[3], ppi = 14, far = 1300, glow = 1.4 })
						local g = s.SurfaceGui
						local a = g.TextLabel
						a.Text = ad[1]
						a.TextColor3 = ad[4]
						a.Size = UDim2.fromScale(0.9, 0.5)
						a.Position = UDim2.fromScale(0.5, 0.38)
						local b = a:Clone()
						b.Text = ad[2]
						b.Size = UDim2.fromScale(0.8, 0.2)
						b.Position = UDim2.fromScale(0.5, 0.78)
						b.Parent = g
					end
				end
			end
		end
	end
	-- overhead signs before the main turn-offs
	local green = rgb(0, 104, 66)
	for _, s in {
		{ -1192, -150, 180, "Eighteen Blvd\nDOWNTOWN" },
		{ -1196, 150, 0, "Eighteen Blvd\nDOWNTOWN" },
		{ -400, 1011, 90, "Bridge Ave\nRUSTPORT" },
		{ -400, -1280, -90, "Bridge Ave\nMAPLE HEIGHTS" },
		{ 975, 150, 0, "Sunset Link\nGARAGE ROW" },
		{ 1002, 210, 180, "Dustbowl Rd\nAIRSTRIP" },
	} do
		local m = B.model(f, "Gantry")
		local cf = CFrame.new(s[1], 0, s[2]) * CFrame.Angles(0, rad(s[3]), 0)
		Props.put(m, "Gantry", cf)
		for _, side in { 0, math.pi } do
			B.sign(m, cf * CFrame.Angles(0, side, 0) * CFrame.new(20, 24.6, -0.9), 34, 9, s[4], { back = green, color = rgb(255, 255, 255), glow = 1.3, far = 900, ppi = 16 })
		end
	end
end

function County.trees()
	local f = fresh("Trees")
	local rng = Random.new(2018)
	local n = 0
	local keep = { { -1010, 220, -500, 500 }, { 220, 660, -124, 124 }, { 372, 828, 90, 490 }, { -790, -30, -1010, -490 }, { -1160, -1010, -470, 470 }, { -706, 476, 740, 1100 }, { 1380, 1640, 80, 390 }, { -990, -780, -840, -570 }, { 1270, 1500, 880, 1130 }, { 1060, 1190, 160, 480 }, { -720, -560, -1190, -1040 } }
	local function blocked(x, z)
		for _, k in keep do
			if x > k[1] and x < k[2] and z > k[3] and z < k[4] then
				return true
			end
		end
		return Terrain.roadGap(x, z) < 12 or Terrain.waterDepth(x, z) > -70
	end
	local chunk = {}
	for _ = 1, 5200 do
		if n >= 640 then
			break
		end
		local x, z = rng:NextNumber(-1240, 1620), rng:NextNumber(-1540, 1420)
		if not blocked(x, z) then
			local y = ground(x, z)
			local slope = math.max(math.abs(ground(x + 5, z) - y), math.abs(ground(x, z + 5) - y)) / 5
			local cluster = math.noise(x / 130, z / 130, 7.7)
			local desert = x > 1030 and z > -80
			local kind, s
			if desert then
				if rng:NextNumber() < 0.3 and slope < 0.5 then
					kind = rng:NextNumber() < 0.62 and "Cactus" or "RockRed"
					s = rng:NextNumber(0.7, 1.3)
				end
			elseif slope < 0.95 and cluster > -0.12 then
				if y > 26 or z < -1300 then
					kind, s = "Pine", rng:NextNumber(0.9, 1.7)
				else
					local r = rng:NextNumber()
					kind = r < 0.4 and "TreeA" or r < 0.75 and "TreeB" or r < 0.9 and "TreeRed" or "RockA"
					s = rng:NextNumber(0.9, 1.5)
				end
			end
			if kind then
				local key = math.floor(x / 400) .. "_" .. math.floor(z / 400)
				chunk[key] = chunk[key] or B.model(f, key)
				Props.put(chunk[key], kind, CFrame.new(x, y - 0.8, z) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), s)
				n += 1
			end
		end
	end
	return n
end

return County
