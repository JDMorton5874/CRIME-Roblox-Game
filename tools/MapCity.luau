--[[
	MapCity: the 20 downtown blocks, Old Town (the 2018 map's lot, rebuilt) and Garage Row.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local mapSource = ReplicatedStorage.Shared.MapData:Clone()
mapSource.Parent = script
local Map = require(mapSource)
local Kit = require(script.Parent.MeshKit)
local Prefab = require(script.Parent.Prefab)
local Props = require(script.Parent.Props)
local B = require(script.Parent.Build)
local R = require(script.Parent.MapRoads)
local In = require(script.Parent.MapInteriors)

local V2, V3 = Vector2.new, Vector3.new
local rgb = Color3.fromRGB
local Mat = Enum.Material
local CURB = B.CURB
local City = {}

local cols = { -1000, -760, -520, -280, -40, 200 }
local rows = { -480, -240, 0, 240, 480 }
local function wNS(i)
	return (i == 3 or i == 4) and 52 or 40
end
local function wEW(j)
	return j == 3 and 52 or 40
end

local function cell(i, j)
	local x0, x1 = cols[i] + wNS(i) / 2, cols[i + 1] - wNS(i + 1) / 2
	local z0, z1 = rows[j] + wEW(j) / 2, rows[j + 1] - wEW(j + 1) / 2
	return { x0 = x0, x1 = x1, z0 = z0, z1 = z1, x = (x0 + x1) / 2, z = (z0 + z1) / 2, w = x1 - x0, d = z1 - z0 }
end

-- Raised pavement with rounded corners
local slabMesh
local function slab(parent, c, color)
	if not slabMesh then
		local m = Kit.new("Slab")
		local pts = {}
		for _, q in { { 92, 92, 0 }, { -92, 92, 90 }, { -92, -92, 180 }, { 92, -92, 270 } } do
			for k = 0, 5 do
				local a = math.rad(q[3] + k * 18)
				table.insert(pts, V2(q[1] + math.cos(a) * 8, q[2] + math.sin(a) * 8))
			end
		end
		Kit.prism(m, CFrame.Angles(-math.pi / 2, 0, 0), pts, 3, 1)
		slabMesh = Prefab.mesh(m, "City slab", { smooth = 30, collision = Enum.CollisionFidelity.Box, props = { Anchored = true, Material = Mat.Concrete, MaterialVariant = "Pavement", CanCollide = true, CanQuery = true, CastShadow = false } })
	end
	local s = slabMesh:Clone()
	s.Size = V3(c.w, 3, c.d)
	s.CFrame = CFrame.new(c.x, CURB - 1.5, c.z)
	s.Color = color or rgb(226, 224, 220)
	s.Parent = parent
	return s
end

-- Lamps and trees along all four edges of a block
local function furniture(parent, c, o)
	local opt = o or {}
	local inset = 3.4
	local function edge(f, long, deep)
		local base = CFrame.new(c.x, CURB, c.z) * B.dirs[f] * CFrame.new(0, 0, -deep / 2 + inset)
		for k = -1, 1, 2 do
			B.lamp(parent, opt.lamp or "modern", base * CFrame.new(k * long * 0.3, 0, 0))
		end
		if opt.trees ~= false then
			for _, t in { -0.42, 0, 0.42 } do
				local kind = opt.palm and "Palm" or ((k == 1) and "TreeB" or "TreeA")
				local at = base * CFrame.new(t * long * 0.96, 0, 1.4)
				B.part(parent, at * CFrame.new(0, 0.05, 0), V3(5, 0.12, 5), rgb(74, 60, 46), Mat.Ground, nil, B.ghost)
				Props.put(parent, kind, at * CFrame.Angles(0, t * 9, 0), opt.palm and 1 or 0.86)
			end
		end
	end
	edge("N", c.w, c.d)
	edge("S", c.w, c.d)
	edge("E", c.d, c.w)
	edge("W", c.d, c.w)
	Props.put(parent, "Hydrant", CFrame.new(c.x0 + 26, CURB, c.z0 + 2.6))
	Props.put(parent, "Bin", CFrame.new(c.x1 - 28, CURB, c.z1 - 3))
	Props.put(parent, "Bench", CFrame.new(c.x0 + 60, CURB, c.z1 - 5) * CFrame.Angles(0, math.pi, 0))
end

local function lot(parent, x, z, w, d)
	return B.box(parent, x, CURB - 0.4, z, w, 0.52, d, rgb(255, 255, 255), Mat.Asphalt, "RoadPlain")
end

local carIds = { "Regent", "Pocket", "Takt", "Grit", "Warden", "Parcel", "Kitsune" }
local carAt = 0
local function anyCar()
	carAt = carAt % #carIds + 1
	return carIds[carAt]
end

-- ------------------------------------------------------------ block types

local function quad(m, c, styles4, floors4)
	slab(m, c)
	local w, d = 72, 72
	lot(m, c.x, c.z, c.w - 30, 26)
	lot(m, c.x, c.z, 26, c.d - 30)
	for k, s in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		local x = c.x + s[1] * (c.w / 2 - 14 - w / 2)
		local z = c.z + s[2] * (c.d / 2 - 14 - d / 2)
		B.building(m, x, z, w, d, floors4[k], styles4[k], { faces = { s[2] < 0 and "N" or "S", s[1] < 0 and "W" or "E" } })
	end
	Props.put(m, "Dumpster", CFrame.new(c.x - 8, CURB + 0.1, c.z - 30) * CFrame.Angles(0, math.pi / 2, 0))
	Props.put(m, "Crate", CFrame.new(c.x + 9, CURB + 0.1, c.z + 28))
	B.spot("hot", CFrame.new(c.x, CURB, c.z + 6) * CFrame.Angles(0, math.pi / 2, 0), 2, "Downtown alley")
	B.spot("call", CFrame.new(c.x + 30, CURB, c.z), 1, "Downtown")
	furniture(m, c)
end

local function shopRow(m, c, a, b)
	slab(m, c)
	lot(m, c.x, c.z, c.w - 28, 62)
	for k = 0, 3 do
		local x = c.x0 + 14 + 18 + k * ((c.w - 28 - 36) / 3)
		B.building(m, x, c.z0 + 14 + 24, 36, 48, a[k + 1][2], a[k + 1][1], { faces = { "N" } })
		B.building(m, x, c.z1 - 14 - 24, 36, 48, b[k + 1][2], b[k + 1][1], { faces = { "S" } })
	end
	B.bays(m, CFrame.new(c.x, CURB + 0.12, c.z - 18), 10, 13, 20)
	for _, k in { -4, -1, 1, 3 } do
		B.parked(m, anyCar(), CFrame.new(c.x + k * 13 + 6.5, CURB + 0.12, c.z - 18))
	end
	B.spot("hot", CFrame.new(c.x + 6.5 - 39, CURB + 0.12, c.z - 18), 1, "Shop car park")
	B.spot("crate", CFrame.new(c.x, CURB, c.z + 16), 1)
	B.spot("call", CFrame.new(c.x + 40, CURB, c.z + 14), 1, "Shop car park")
	furniture(m, c)
end

local function towerBlock(m, c, style, floors, o)
	slab(m, c)
	local pw, pd = 132, 108
	-- podium with shops, tower on top
	B.building(m, c.x, c.z - 10, pw, pd, 1, o.podium or "office", { roof = false })
	B.tower(m, c.x, c.z - 10, o.w or 72, o.d or 60, floors, style, { y = CURB + 13 + 12 + 1.8, crown = o.crown, glow = o.glow, text = o.text, tiers = o.tiers })
	for _, x in { -44, 44 } do
		Props.put(m, "Planter", CFrame.new(c.x + x, CURB, c.z1 - 22), 1.3)
	end
	B.spot("crate", CFrame.new(c.x, CURB, c.z1 - 18), 2)
	furniture(m, c)
end

-- --------------------------------------------------------- special places

local function policeHQ(m, c)
	slab(m, c)
	In.police(m, c.x, CURB, c.z0 + 50)
	-- the yard, where cruisers are handed out
	lot(m, c.x, c.z + 50, c.w - 26, 78)
	B.bays(m, CFrame.new(c.x, CURB + 0.12, c.z + 30), 10, 16, 22)
	for k = 0, 9 do
		local cf = CFrame.new(c.x + (k - 4.5) * 16, CURB + 0.12, c.z + 30) * CFrame.Angles(0, math.pi, 0)
		B.spot("police", cf, 1, "Bay " .. (k + 1))
	end
	for k = -5, 5 do
		if math.abs(k) > 1 then
			Props.put(m, "Barrier", CFrame.new(c.x + k * 12, CURB, c.z1 - 12))
		end
	end
	furniture(m, c, { trees = false })
end

local function rescue(m, c)
	slab(m, c)
	In.rescue(m, c.x, CURB, c.z0 + 46)
	lot(m, c.x, c.z + 40, c.w - 26, 92)
	B.bays(m, CFrame.new(c.x, CURB + 0.12, c.z + 34), 7, 22, 36)
	for k = 0, 6 do
		B.spot("rescue", CFrame.new(c.x + (k - 3) * 22, CURB + 0.12, c.z + 34) * CFrame.Angles(0, math.pi, 0), 1, "Bay " .. (k + 1))
	end
	furniture(m, c, { trees = false })
end

local function hospital(m, c)
	slab(m, c)
	In.hospital(m, c.x, CURB, c.z - 24)
	lot(m, c.x, c.z + 58, c.w - 28, 46)
	B.spot("hospital", CFrame.new(c.x + 34, CURB + 0.12, c.z + 50) * CFrame.Angles(0, math.pi / 2, 0), 1, "Mercy Hospital")
	furniture(m, c)
end

local function bank(m, c)
	slab(m, c)
	local stone = rgb(222, 214, 198)
	for s = 0, 3 do
		B.box(m, c.x, CURB + s * 1.1, c.z, 134 - s * 5, 1.1, 118 - s * 5, stone, Mat.Marble)
	end
	local y = CURB + 4.4
	B.box(m, c.x, y, c.z - 4, 96, 36, 72, stone, Mat.Concrete, "FacadeDeco")
	for k = 0, 7 do
		for _, z in { c.z + 42, c.z - 48 } do
			local col = B.part(m, CFrame.new(c.x - 45.5 + k * 13, y + 16, z) * CFrame.Angles(0, 0, math.pi / 2), V3(32, 4.4, 4.4), stone, Mat.Marble)
			col.Shape = Enum.PartType.Cylinder
			B.box(m, c.x - 45.5 + k * 13, y, z, 6, 1.4, 6, stone, Mat.Marble)
			B.box(m, c.x - 45.5 + k * 13, y + 31, z, 6, 1.6, 6, stone, Mat.Marble)
		end
	end
	B.box(m, c.x, y + 32.6, c.z - 3, 104, 7, 100, stone, Mat.Concrete)
	local roof = Kit.new("BankRoof")
	Kit.prism(roof, CFrame.identity, { V2(-54, 0), V2(54, 0), V2(0, 16) }, 102, 1)
	local rp = Prefab.mesh(roof, "Bank roof", { smooth = 20, props = { Anchored = true, Color = stone, Material = Mat.Concrete } })
	rp.CFrame = CFrame.new(c.x, y + 39.6 + 8, c.z - 3)
	rp.Parent = m
	local dome = B.part(m, CFrame.new(c.x, y + 50, c.z - 3), V3(44, 44, 44), rgb(86, 142, 124), Mat.Metal)
	dome.Shape = Enum.PartType.Ball
	B.sign(m, CFrame.new(c.x, y + 36.1, c.z + 47.4) * B.dirs.S, 84, 5, "FIRST COUNTY BANK", { color = rgb(255, 222, 150), clear = true, far = 900 })
	B.sign(m, CFrame.new(c.x, y + 36.1, c.z - 53.4), 84, 5, "FIRST COUNTY BANK", { color = rgb(255, 222, 150), clear = true, far = 900 })
	B.box(m, c.x, y, c.z + 32.4, 12, 16, 0.8, rgb(120, 84, 48), Mat.Wood)
	B.spot("hot", CFrame.new(c.x - 74, CURB, c.z + 40), 3, "Bank side street")
	B.spot("crate", CFrame.new(c.x, CURB + 4.4, c.z + 52), 3)
	furniture(m, c, { palm = true })
end

-- Car meet plaza: stage, glowing 18, food trucks, show stands
local function plaza(m, c)
	slab(m, c, rgb(206, 198, 188))
	for r = 0, 2 do
		local ring = B.part(m, CFrame.new(c.x, CURB + 0.03 + r * 0.02, c.z) * CFrame.Angles(0, 0, math.pi / 2), V3(0.1, 120 - r * 40, 120 - r * 40), r % 2 == 0 and rgb(92, 88, 92) or rgb(176, 164, 150), Mat.Concrete, "Pavement", { CanCollide = false })
		ring.Shape = Enum.PartType.Cylinder
	end
	-- the 18
	B.box(m, c.x, CURB, c.z, 22, 3, 12, rgb(44, 46, 52), Mat.Marble)
	local amber = rgb(255, 176, 32)
	local function bar(x, y, w, h)
		B.neon(m, CFrame.new(c.x + x, CURB + 3 + y, c.z), V3(w, h, 2), amber)
	end
	bar(-6, 9, 2, 18)
	bar(-7.4, 16.4, 2.6, 2)
	for _, y in { 1, 9, 17 } do
		bar(4, y, 9, 2)
	end
	for _, x in { -0.5, 8.5 } do
		bar(x, 9, 2, 18)
	end
	B.light(B.neon(m, CFrame.new(c.x + 4, CURB + 12, c.z), V3(1, 1, 1), amber), 48, 2.4, amber)
	-- stage
	local sz = c.z0 + 34
	B.box(m, c.x, CURB, sz, 60, 4, 26, rgb(34, 36, 42), Mat.DiamondPlate)
	for _, x in { -30, 30 } do
		B.box(m, c.x + x, CURB, sz - 11, 2, 30, 2, rgb(70, 72, 78), Mat.Metal)
		B.box(m, c.x + x, CURB, sz + 11, 2, 30, 2, rgb(70, 72, 78), Mat.Metal)
		B.box(m, c.x + x * 0.86, CURB + 4, sz + 6, 7, 14, 6, rgb(18, 18, 22), Mat.SmoothPlastic)
	end
	B.box(m, c.x, CURB + 30, sz, 64, 2, 26, rgb(70, 72, 78), Mat.Metal)
	B.sign(m, CFrame.new(c.x, CURB + 19, sz - 11.6) * B.dirs.S, 54, 20, "EIGHTEEN\nPLAZA", { color = rgb(255, 120, 210), back = rgb(16, 12, 28), far = 900, glow = 2.6 })
	B.box(m, c.x, CURB + 4, sz + 2, 14, 4, 4, rgb(26, 26, 32), Mat.SmoothPlastic)
	B.neon(m, CFrame.new(c.x, CURB + 6, sz + 4.2), V3(13, 0.5, 0.2), rgb(74, 214, 255))
	local hues = { rgb(255, 60, 90), rgb(60, 160, 255), rgb(170, 90, 255), rgb(60, 255, 170) }
	for k = 0, 3 do
		local l = B.neon(m, CFrame.new(c.x - 24 + k * 16, CURB + 28.6, sz + 8), V3(2.4, 1.4, 2.4), hues[k + 1], "StageLight")
		B.light(l, 44, 3, hues[k + 1], true)
	end
	-- show stands
	for k, id in { "Falce", "Vandal", "Raiju", "Slab" } do
		local a = math.rad(45 + (k - 1) * 90)
		local x, z = c.x + math.cos(a) * 62, c.z + 6 + math.sin(a) * 58
		local d = B.part(m, CFrame.new(x, CURB + 0.6, z) * CFrame.Angles(0, 0, math.pi / 2), V3(1.2, 27, 27), rgb(38, 40, 46), Mat.SmoothPlastic, "PaintGloss")
		d.Shape = Enum.PartType.Cylinder
		local rim = B.part(m, CFrame.new(x, CURB + 0.34, z) * CFrame.Angles(0, 0, math.pi / 2), V3(0.4, 28, 28), hues[k], Mat.Neon, nil, B.ghost)
		rim.Shape = Enum.PartType.Cylinder
		local car = B.parked(m, id, CFrame.new(x, CURB + 1.2, z) * CFrame.Angles(0, a + 0.8, 0), ({ rgb(250, 196, 20), rgb(24, 26, 32), rgb(24, 74, 210), rgb(156, 164, 170) })[k])
		car.Name = "ShowCar"
	end
	Props.put(m, "Vending", CFrame.new(c.x0 + 20, CURB, c.z + 30) * B.dirs.E)
	Props.put(m, "Vending", CFrame.new(c.x0 + 20, CURB, c.z + 35) * B.dirs.E)
	B.parked(m, "Parcel", CFrame.new(c.x1 - 24, CURB, c.z + 40), rgb(255, 140, 60))
	B.sign(m, CFrame.new(c.x1 - 29, CURB + 9, c.z + 42) * B.dirs.W, 12, 2.4, "TACO THROTTLE", { color = rgb(255, 240, 200), back = rgb(160, 40, 30) })
	B.spot("crate", CFrame.new(c.x, CURB, c.z + 60), 2)
	furniture(m, c, { palm = true, lamp = "classic" })
end

-- The 2018 map's corner: car park with a taped-off scene, the party house and the coffee shop
local function oldTown(m, c)
	slab(m, c)
	lot(m, c.x + 18, c.z + 24, c.w - 62, c.d - 74)
	B.bays(m, CFrame.new(c.x + 18, CURB + 0.12, c.z + 64), 8, 15, 22)
	B.bays(m, CFrame.new(c.x + 18, CURB + 0.12, c.z - 12), 8, 15, 22)
	B.parked(m, "Regent", CFrame.new(c.x - 34.5, CURB + 0.12, c.z + 64), rgb(236, 238, 240))
	B.parked(m, "Warden", CFrame.new(c.x + 70.5, CURB + 0.12, c.z + 64), rgb(28, 30, 36))
	B.parked(m, "Pocket", CFrame.new(c.x + 55.5, CURB + 0.12, c.z - 12), rgb(236, 180, 40))
	-- tape and markers
	local tx, tz = c.x + 40, c.z + 28
	local posts = { V3(-14, 0, -9), V3(14, 0, -9), V3(14, 0, 9), V3(-14, 0, 9) }
	for k, p in posts do
		Props.put(m, "Cone", CFrame.new(tx + p.X, CURB + 0.1, tz + p.Z), 1.2)
		local q = posts[k % 4 + 1]
		local a, b = V3(tx + p.X, CURB + 2.5, tz + p.Z), V3(tx + q.X, CURB + 2.5, tz + q.Z)
		B.part(m, CFrame.lookAt((a + b) / 2, b), V3(0.06, 0.5, (b - a).Magnitude), rgb(250, 204, 20), Mat.SmoothPlastic, nil, B.ghost)
	end
	for k, p in { V3(-4, 0, -2), V3(2, 0, 3), V3(6, 0, -3) } do
		B.sign(m, CFrame.new(tx + p.X, CURB + 0.9, tz + p.Z) * B.dirs.S, 1.2, 1.4, tostring(k), { color = rgb(20, 20, 20), back = rgb(250, 204, 20), lit = false })
	end
	-- party house, now an arcade: white walls and a big magenta window like the original
	local hx, hz = c.x0 + 52, c.z0 + 42
	B.box(m, hx, CURB, hz, 76, 24, 56, rgb(238, 238, 236), Mat.Concrete)
	B.box(m, hx - 20, CURB + 24, hz, 36, 8, 56, rgb(40, 42, 48), Mat.Concrete)
	B.box(m, hx, CURB + 24, hz, 78, 1.4, 58, rgb(60, 62, 68), Mat.Concrete)
	local mag = rgb(255, 60, 220)
	B.box(m, hx + 14, CURB + 3, hz + 28.4, 34, 16, 1, rgb(24, 20, 30), Mat.SmoothPlastic)
	local win = B.part(m, CFrame.new(hx + 14, CURB + 11, hz + 29.1), V3(31, 13, 0.4), rgb(255, 120, 235), Mat.Neon, nil, B.ghost)
	B.light(win, 46, 3, mag)
	B.sign(m, CFrame.new(hx, CURB + 28.6, hz + 28.6) * B.dirs.S, 58, 7, "GAME OVER ARCADE", { color = rgb(120, 255, 240), clear = true, far = 700, glow = 3 })
	B.box(m, hx - 24, CURB, hz + 28.6, 12, 13, 0.6, rgb(255, 255, 255), Mat.Concrete, "ShopGlass")
	-- coffee shop
	local kx, kz = c.x1 - 40, c.z0 + 36
	B.building(m, kx, kz, 48, 36, 1, "brick", { faces = { "N", "E" }, roof = false })
	B.box(m, kx, CURB, kz + 18.6, 36, 11, 0.6, rgb(255, 255, 255), Mat.Concrete, "ShopGlass")
	B.sign(m, CFrame.new(kx, CURB + 19, kz + 18.8) * B.dirs.S, 40, 5, "SECOND GEAR COFFEE", { color = rgb(255, 214, 150), clear = true })
	for k = 0, 2 do
		Props.put(m, "Vending", CFrame.new(kx - 30 - k * 4.2, CURB, kz + 12) * B.dirs.S)
	end
	B.spot("starter", CFrame.new(c.x + 10.5, CURB + 0.12, c.z - 12), 1, "Old Town Lot")
	B.spot("hot", CFrame.new(c.x - 4.5, CURB + 0.12, c.z + 64), 1, "Old Town Lot")
	furniture(m, c, { lamp = "classic" })
end

local function showroom(m, c, name, o)
	slab(m, c)
	local w, d = o.w or 146, o.d or 62
	local z = c.z0 + 18 + d / 2
	local frame = o.frame or rgb(236, 238, 240)
	B.box(m, c.x, CURB, z, w, 1, d, rgb(214, 214, 212), Mat.Marble)
	B.box(m, c.x, CURB + 22, z, w + 6, 4, d + 6, frame, Mat.SmoothPlastic)
	B.box(m, c.x, CURB + 1, z - d / 2 + 1, w, 21, 2, frame, Mat.Concrete)
	for k = 0, 6 do
		local x = c.x - w / 2 + 1 + k * (w - 2) / 6
		B.box(m, x, CURB + 1, z + d / 2 - 1, 1.2, 21, 1.2, frame, Mat.SmoothPlastic)
	end
	for _, s in { -1, 1 } do
		B.box(m, c.x + s * (w / 2 - 0.5), CURB + 1, z, 0.5, 21, d - 3, rgb(150, 190, 206), Mat.Glass, nil, { Transparency = 0.7 })
	end
	for k = 0, 5 do
		if k ~= 2 and k ~= 3 then
			B.box(m, c.x - w / 2 + (k + 0.5) * w / 6, CURB + 1, z + d / 2 - 1, w / 6 - 1.4, 21, 0.4, rgb(150, 190, 206), Mat.Glass, nil, { Transparency = 0.7 })
		end
	end
	B.sign(m, CFrame.new(c.x, CURB + 30.4, z + d / 2 + 1) * B.dirs.S, w * 0.72, 8, name, { color = o.neon, clear = true, far = 1100, glow = 3 })
	B.neon(m, CFrame.new(c.x, CURB + 21.6, z + d / 2 + 2.9), V3(w + 5, 0.5, 0.3), o.neon)
	for k = -1, 1 do
		local l = B.neon(m, CFrame.new(c.x + k * w * 0.32, CURB + 21.7, z), V3(16, 0.4, 3), rgb(255, 250, 240))
		B.light(l, 46, 1.6, rgb(255, 246, 230), true)
	end
	for k, id in o.cars do
		local x = c.x - w / 2 + (k - 0.5) * w / #o.cars
		local disc = B.part(m, CFrame.new(x, CURB + 1.4, z) * CFrame.Angles(0, 0, math.pi / 2), V3(0.8, 24, 24), rgb(44, 46, 52), Mat.SmoothPlastic, "PaintGloss")
		disc.Shape = Enum.PartType.Cylinder
		B.parked(m, id, CFrame.new(x, CURB + 1.8, z) * CFrame.Angles(0, math.rad(200), 0), o.paint and o.paint[k])
	end
	lot(m, c.x, c.z1 - 48, c.w - 28, 70)
	B.bays(m, CFrame.new(c.x, CURB + 0.12, c.z1 - 32), 10, 14, 20)
	for k, id in o.lot or {} do
		B.parked(m, id, CFrame.new(c.x - 70 + (k - 0.5) * 14 * (o.gap or 1), CURB + 0.12, c.z1 - 32))
	end
	local door = B.part(m, CFrame.new(c.x, CURB + 1.1, z + d / 2 + 8), V3(26, 0.3, 12), o.neon, Mat.Neon, nil, { CanCollide = false, Transparency = 0.55, Name = "DealerPad" })
	door:SetAttribute("Dealer", o.id)
	CollectionService:AddTag(door, "DealerPad")
	furniture(m, c, { trees = o.trees })
end

local function torqueLab(m, c)
	slab(m, c)
	local z = c.z0 + 50
	B.box(m, c.x, CURB, z, 144, 26, 64, rgb(52, 58, 66), Mat.Metal, "FacadeMetal")
	B.box(m, c.x, CURB + 26, z, 148, 3, 68, rgb(255, 128, 32), Mat.SmoothPlastic)
	for k = -1, 1 do
		B.box(m, c.x + k * 44, CURB, z + 32.2, 26, 18, 0.8, rgb(18, 20, 24), Mat.SmoothPlastic)
		B.neon(m, CFrame.new(c.x + k * 44, CURB + 18.6, z + 32.6), V3(27, 0.6, 0.4), rgb(255, 128, 32))
		for _, s in { -13.6, 13.6 } do
			B.neon(m, CFrame.new(c.x + k * 44 + s, CURB + 9, z + 32.6), V3(0.5, 18.4, 0.4), rgb(255, 128, 32))
		end
		local pad = B.part(m, CFrame.new(c.x + k * 44, CURB + 0.2, z + 48), V3(22, 0.3, 24), rgb(255, 128, 32), Mat.Neon, nil, { CanCollide = false, Transparency = 0.6, Name = "TunePad" })
		CollectionService:AddTag(pad, "TunePad")
	end
	B.sign(m, CFrame.new(c.x, CURB + 34, z + 30) * B.dirs.S, 96, 11, "TORQUE LAB", { color = rgb(255, 160, 60), clear = true, far = 1200, glow = 3 })
	lot(m, c.x, c.z + 44, c.w - 28, 88)
	B.parked(m, "Raiju", CFrame.new(c.x - 66, CURB + 0.12, c.z + 60) * CFrame.Angles(0, 0.5, 0), rgb(60, 220, 120))
	B.parked(m, "Kitsune", CFrame.new(c.x + 66, CURB + 0.12, c.z + 60) * CFrame.Angles(0, -0.5, 0), rgb(240, 240, 236))
	for k = 0, 3 do
		Props.put(m, "Crate", CFrame.new(c.x + 78, CURB, z + 40 + k * 4.6))
	end
	furniture(m, c, { trees = false })
end

-- Drive-through respray tunnel. Drive in one end, come out clean at the other.
function City.respray(parent, r)
	local m = B.model(parent, "Respray")
	local cf = CFrame.new(r.x, r.y + (r.curb or CURB), r.z) * CFrame.Angles(0, math.rad(r.yaw), 0)
	local function p(x, y, z, sx, sy, sz, col, mat, var, o)
		return B.part(m, cf * CFrame.new(x, y, z), V3(sx, sy, sz), col, mat, var, o)
	end
	local hues = { rgb(255, 72, 96), rgb(255, 176, 40), rgb(60, 220, 140), rgb(60, 160, 255), rgb(180, 100, 255) }
	for _, s in { -1, 1 } do
		p(s * 14, 9, 0, 3, 18, 52, rgb(236, 236, 234), Mat.Concrete)
		for k = 0, 4 do
			p(s * 15.6, 9, -20.8 + k * 10.4, 0.4, 18, 10.4, hues[k + 1], Mat.SmoothPlastic, "PaintGloss", B.ghost)
			B.neon(m, cf * CFrame.new(s * 12.3, 12, -20 + k * 10), V3(0.4, 0.8, 7), hues[k + 1])
		end
	end
	p(0, 19, 0, 34, 2.4, 54, rgb(46, 48, 54), Mat.Concrete)
	p(0, 0.06, 0, 25, 0.3, 54, rgb(255, 255, 255), Mat.Asphalt, "RoadPlain")
	for _, e in { -1, 1 } do
		local face = cf * CFrame.new(0, 24, e * 26) * (e < 0 and CFrame.identity or CFrame.Angles(0, math.pi, 0))
		B.sign(m, face, 32, 7, "QUICK DIP", { color = rgb(255, 255, 255), back = rgb(255, 72, 120), far = 800, glow = 2.6 })
	end
	local zone = p(0, 7, 0, 22, 13, 30, rgb(255, 255, 255), Mat.SmoothPlastic, nil, { Transparency = 1, CanCollide = false, CanQuery = false, Name = "RespraySpot" })
	zone:SetAttribute("ShopName", r.name)
	CollectionService:AddTag(zone, "RespraySpot")
	local l = B.neon(m, cf * CFrame.new(0, 17.6, 0), V3(8, 0.4, 20), rgb(255, 250, 244))
	B.light(l, 40, 1.4, rgb(255, 250, 244))
	return m
end

-- -------------------------------------------------------------- the plan

local plan = {
	["1,1"] = policeHQ,
	["2,1"] = function(m, c)
		shopRow(m, c, { { "brick", 3 }, { "stucco", 2 }, { "brickDark", 4 }, { "stuccoMint", 2 } }, { { "stuccoPink", 2 }, { "brick", 3 }, { "stucco", 3 }, { "brickDark", 2 } })
	end,
	["3,1"] = function(m, c)
		towerBlock(m, c, "deco", 24, { crown = "spire", glow = rgb(255, 190, 90), podium = "office" })
	end,
	["4,1"] = hospital,
	["5,1"] = function(m, c)
		quad(m, c, { "brick", "brickDark", "stucco", "brick" }, { 5, 7, 4, 6 })
	end,
	["1,2"] = function(m, c)
		quad(m, c, { "stuccoMint", "office", "brick", "stuccoPink" }, { 4, 8, 6, 5 })
	end,
	["2,2"] = function(m, c)
		showroom(m, c, "KESSLER  +  OHMIC", { id = "Gallery", neon = rgb(120, 220, 255), frame = rgb(30, 32, 38), cars = { "Takt", "Tangent", "Hush", "Slab" }, paint = { rgb(24, 26, 32), rgb(206, 210, 214), rgb(240, 242, 244), rgb(120, 132, 140) }, lot = { "Takt", "Slab", "Hush" }, gap = 3 })
	end,
	["3,2"] = bank,
	["4,2"] = function(m, c)
		towerBlock(m, c, "glass", 28, { crown = "sign", text = "OHMIC", glow = rgb(90, 220, 255), podium = "office" })
	end,
	["5,2"] = function(m, c)
		slab(m, c)
		lot(m, c.x, c.z, 60, c.d - 6)
		City.respray(m, Map.Resprays[1])
		B.building(m, c.x - 66, c.z - 44, 48, 72, 3, "brickDark", { faces = { "N", "W" } })
		In.loadout(m, c.x - 66, CURB, c.z + 44)
		B.building(m, c.x + 66, c.z - 44, 48, 72, 4, "brick", { faces = { "N", "E" } })
		B.building(m, c.x + 66, c.z + 44, 48, 72, 3, "stuccoPink", { faces = { "S", "E" } })
		furniture(m, c, { trees = false })
	end,
	["1,3"] = rescue,
	["2,3"] = oldTown,
	["3,3"] = plaza,
	["4,3"] = function(m, c)
		towerBlock(m, c, "bronze", 34, { crown = "spire", glow = rgb(255, 150, 60), podium = "deco", w = 84, d = 72 })
	end,
	["5,3"] = function(m, c)
		quad(m, c, { "office", "brick", "glass", "brickDark" }, { 9, 6, 11, 7 })
	end,
	["1,4"] = function(m, c)
		slab(m, c)
		lot(m, c.x, c.z, 60, c.d - 6)
		City.respray(m, Map.Resprays[2])
		B.building(m, c.x - 66, c.z, 48, 144, 3, "stucco", { faces = { "N", "S", "W" } })
		B.building(m, c.x + 66, c.z, 48, 144, 4, "stuccoMint", { faces = { "N", "S", "E" } })
		furniture(m, c, { palm = true })
	end,
	["2,4"] = function(m, c)
		quad(m, c, { "brickDark", "stuccoPink", "brick", "office" }, { 6, 5, 8, 7 })
	end,
	["3,4"] = function(m, c)
		towerBlock(m, c, "glass", 22, { crown = "sign", text = "HOSHI", glow = rgb(255, 80, 96), podium = "deco" })
	end,
	["4,4"] = function(m, c)
		showroom(m, c, "COUNTY AUTO MALL", { id = "AutoMall", neon = rgb(255, 196, 60), cars = { "Kitsune", "Vandal", "Warden", "Pocket" }, paint = { rgb(240, 96, 30), rgb(30, 32, 38), rgb(54, 84, 62), rgb(250, 206, 50) }, lot = { "Regent", "Grit", "Pocket", "Warden", "Kitsune" }, gap = 2 })
	end,
	["5,4"] = torqueLab,
}

function City.blocks(from, to)
	local f = R.folder("Downtown")
	local n = 0
	for k = from, to do
		local i, j = (k - 1) % 5 + 1, math.floor((k - 1) / 5) + 1
		local key = i .. "," .. j
		local old = f:FindFirstChild("Block " .. key)
		if old then
			old:Destroy()
		end
		local m = B.model(f, "Block " .. key)
		plan[key](m, cell(i, j))
		n += 1
		task.wait()
	end
	return n
end

-- Traffic lights where the avenues cross. The client works the bulbs.
function City.signals()
	local f = R.folder("Signals")
	f:ClearAllChildren()
	local n = 0
	for i = 1, 6 do
		for j = 1, 5 do
			if i == 3 or i == 4 or j == 3 then
				local hx, hz = wNS(i) / 2, wEW(j) / 2
				for q, s in { { 1, 1, 0 }, { -1, -1, 180 }, { 1, -1, 90 }, { -1, 1, 270 } } do
					local m = B.model(f, "Signal")
					-- the arm reaches over the lanes that drive towards it
					local cf = CFrame.new(cols[i] + s[1] * (hx + 3), CURB, rows[j] + s[2] * (hz + 3)) * CFrame.Angles(0, math.rad(s[3]), 0)
					Props.put(m, "TrafficPole", cf)
					local axis = (s[3] == 0 or s[3] == 180) and "NS" or "EW"
					for _, x in { -10, -18 } do
						for b, col in { rgb(255, 50, 40), rgb(255, 180, 40), rgb(60, 255, 120) } do
							local bulb = B.part(m, cf * CFrame.new(x, 19.7 - (b - 1) * 1.25, 0.56), V3(0.95, 0.95, 0.2), col, Mat.Neon, nil, B.ghost)
							bulb:SetAttribute("Axis", axis)
							bulb:SetAttribute("Bulb", b)
							CollectionService:AddTag(bulb, "SignalBulb")
						end
					end
					n += 1
				end
			end
		end
	end
	return n
end

-- Garage Row: twelve open-fronted garages with eight bays each
function City.garages()
	local f = R.folder("GarageRow")
	f:ClearAllChildren()
	local g = Map.GarageRow
	for _, s in { -1, 1 } do
		local walk = { x0 = 226, x1 = 654, z0 = s < 0 and -118 or 26, z1 = s < 0 and -26 or 118 }
		B.box(f, (walk.x0 + walk.x1) / 2, CURB - 3, (walk.z0 + walk.z1) / 2, walk.x1 - walk.x0, 3, walk.z1 - walk.z0, rgb(214, 212, 208), Mat.Concrete, "Pavement", { CastShadow = false })
	end
	local hues = { rgb(255, 84, 72), rgb(255, 170, 40), rgb(92, 230, 140), rgb(70, 190, 255), rgb(170, 120, 255), rgb(255, 110, 200) }
	for n = 1, 12 do
		local cf = Map.garage(n) + V3(0, CURB, 0)
		local m = B.model(f, "Garage" .. n)
		m:SetAttribute("Garage", n)
		local hue = hues[(n - 1) % 6 + 1]
		local W, D, H = g.width, g.depth, 20
		local function p(x, y, z, sx, sy, sz, col, mat, var, o)
			return B.part(m, cf * CFrame.new(x, y, z), V3(sx, sy, sz), col, mat, var, o)
		end
		local brick = n % 3 == 0 and rgb(148, 92, 80) or n % 3 == 1 and rgb(112, 116, 126) or rgb(176, 160, 138)
		p(0, 0.06, D / 2, W - 2, 0.3, D, rgb(70, 72, 78), Mat.Concrete, nil).Name = "Floor"
		p(0, 0.24, D / 2, 0.5, 0.06, D - 4, hue, Mat.Neon, nil, B.ghost)
		p(-W / 2, H / 2, D / 2, 2, H, D, brick, Mat.Concrete, "FacadeBrick")
		p(W / 2, H / 2, D / 2, 2, H, D, brick, Mat.Concrete, "FacadeBrick")
		p(0, H / 2, D, W + 2, H, 2, brick, Mat.Concrete, "FacadeBrick")
		p(0, H + 1, D / 2, W + 5, 2, D + 4, rgb(54, 56, 62), Mat.Concrete)
		-- front frame with room for the door and the name
		for _, s in { -1, 1 } do
			p(s * (W / 2 - 3), H / 2, 0, 6, H, 3, brick, Mat.Concrete, "FacadeBrick")
			B.neon(m, cf * CFrame.new(s * (W / 2 - 6.3), 7.6, -1.7), V3(0.4, 15.2, 0.3), hue)
		end
		p(0, H - 2.4, 0, W, 4.8, 3, brick, Mat.Concrete)
		B.neon(m, cf * CFrame.new(0, 15.2, -1.7), V3(W - 12.4, 0.4, 0.3), hue)
		local sign = B.sign(m, cf * CFrame.new(0, H - 1.9, -1.9), W - 14, 4.4, "GARAGE " .. n, { color = Color3.new(1, 1, 1), back = rgb(20, 22, 26), far = 420 })
		sign.Name = "NameSign"
		B.sign(m, cf * CFrame.new(W / 2 - 3, 9, -1.8), 3.6, 3.6, tostring(n), { color = hue, clear = true })
		local door = p(0, 7.5, 0.2, W - 12.4, 15, 0.7, rgb(196, 200, 204), Mat.Metal, "FacadeMetal")
		door.Name = "Door"
		door.Transparency = 1
		door.CanCollide = false
		door.CanQuery = false
		-- bays: four a side, noses to the middle
		for k = 1, 8 do
			local left = k % 2 == 1
			local row = math.ceil(k / 2)
			local z = 9 + (row - 1) * 15.4
			local bay = p(left and -W / 2 + 12.6 or W / 2 - 12.6, 0.28, z, 20, 0.12, 11.4, rgb(52, 54, 60), Mat.SmoothPlastic, nil, { CanCollide = false })
			bay.Name = "Bay" .. k
			bay.CFrame *= CFrame.identity
			p(left and -W / 2 + 12.6 or W / 2 - 12.6, 0.3, z - 6, 20, 0.12, 0.3, rgb(226, 226, 220), Mat.SmoothPlastic, nil, B.ghost)
		end
		p(0, 5, D - 1.6, 26, 7, 1, rgb(28, 32, 40), Mat.SmoothPlastic)
		local board = B.sign(m, cf * CFrame.new(0, 5, D - 2.3), 24, 6, "", { color = hue, back = rgb(14, 16, 20), glow = 1.6 })
		board.Name = "Board"
		for k = 0, 1 do
			local l = B.neon(m, cf * CFrame.new(0, H - 0.4, 16 + k * 32), V3(3, 0.4, 14), rgb(255, 250, 240))
			B.light(l, 40, 1.6, rgb(255, 246, 232))
		end
		local zone = p(0, 7, D / 2, W - 4, 14, D - 4, rgb(255, 255, 255), Mat.SmoothPlastic, nil, { Transparency = 1, CanCollide = false, CanQuery = false })
		zone.Name = "Zone"
	end
	for k = 0, 6 do
		for _, s in { -1, 1 } do
			local x = 236 + k * 66
			B.lamp(f, "modern", CFrame.new(x, CURB, s * 30) * (s > 0 and CFrame.identity or CFrame.Angles(0, math.pi, 0)))
		end
	end
	B.sign(f, CFrame.new(218, 34, 0) * B.dirs.W, 62, 9, "GARAGE ROW", { color = rgb(255, 196, 60), clear = true, far = 900, glow = 3 })
	for _, s in { -1, 1 } do
		B.box(f, 218, CURB, s * 32, 3, 30, 3, rgb(44, 46, 52), Mat.Metal)
	end
	B.box(f, 218, 28.8, 0, 2.4, 2, 66, rgb(44, 46, 52), Mat.Metal)
	return 12
end

return City
