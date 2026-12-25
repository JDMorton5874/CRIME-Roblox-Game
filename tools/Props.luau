--[[
	Props: street furniture, trees and machinery. Each prop is one mesh with its colours baked in,
	so a street full of them stays cheap. Props.get(name) returns a copy standing at the origin.
]]
local Kit = require(script.Parent.MeshKit)
local Prefab = require(script.Parent.Prefab)

local V2, V3 = Vector2.new, Vector3.new
local rgb = Color3.fromRGB
local Props = {}
local make = {}

local function box(m, x, y, z, sx, sy, sz, color, bevel, rot)
	m.c = color
	Kit.box(m, CFrame.new(x, y, z) * (rot or CFrame.identity), V3(sx, sy, sz), bevel or 0, 1)
end
local function cyl(m, x, y, z, r, h, color, seg, r2, rot, bevel)
	m.c = color
	Kit.cylinder(m, CFrame.new(x, y, z) * (rot or CFrame.identity), r, h, seg or 12, bevel or 0, r2, 2)
end

local steel, dark = rgb(92, 96, 104), rgb(44, 46, 52)

function make.LampModern(m)
	cyl(m, 0, 0.6, 0, 0.55, 1.2, dark, 10)
	cyl(m, 0, 11, 0, 0.26, 22, dark, 8, 0.17)
	m.c = dark
	Kit.tube(m, { V3(0, 21, 0), V3(0, 22.4, -0.6), V3(0, 23, -2.4), V3(0, 23.1, -5.5) }, 0.15, 6, 3)
	box(m, 0, 23.05, -6.4, 0.9, 0.24, 2.6, dark, 0.08)
end

function make.LampTwin(m)
	cyl(m, 0, 0.8, 0, 0.7, 1.6, steel, 10)
	cyl(m, 0, 15, 0, 0.32, 30, steel, 8, 0.2)
	m.c = steel
	for _, s in { -1, 1 } do
		Kit.tube(m, { V3(0, 29, 0), V3(s * 1.4, 31, 0), V3(s * 8, 31.8, 0) }, 0.17, 6, 3)
		box(m, s * 9.2, 31.7, 0, 3, 0.28, 1, steel, 0.08)
	end
end

function make.LampClassic(m)
	cyl(m, 0, 0.7, 0, 0.5, 1.4, dark, 8, 0.34)
	cyl(m, 0, 6, 0, 0.2, 10, dark, 8, 0.15)
	cyl(m, 0, 11.2, 0, 0.5, 0.3, dark, 8)
	cyl(m, 0, 13.4, 0, 0.75, 0.5, dark, 8, 0.1)
end

function make.TrafficPole(m)
	cyl(m, 0, 0.7, 0, 0.6, 1.4, dark, 10)
	cyl(m, 0, 10, 0, 0.3, 20, dark, 8, 0.24)
	m.c = dark
	Kit.tube(m, { V3(0, 19, 0), V3(-3, 19.8, 0), V3(-19, 20.2, 0) }, 0.2, 6, 3)
	for _, x in { -10, -18 } do
		box(m, x, 18.4, 0, 1.5, 4, 1.1, rgb(30, 32, 34), 0.12)
	end
	box(m, 0.1, 11, -0.7, 1.4, 3.8, 1, rgb(30, 32, 34), 0.12)
end

local function blob(m, cf, r, seed, color, detail)
	local tmp = Kit.new("b")
	Kit.sphere(tmp, CFrame.identity, V3(1, 1, 1), detail or 7, (detail or 7) + 4, 4)
	for i, p in tmp.v do
		local n = math.noise(p.X * 1.6 + seed, p.Y * 1.6, p.Z * 1.6 + seed * 2)
		tmp.v[i] = p * (1 + n * 0.42)
	end
	m.c = color
	Kit.append(m, tmp, cf, r)
end

local function tree(m, seed, greens, h, spread)
	local rng = Random.new(seed)
	m.c = rgb(98, 76, 58)
	Kit.tube(m, { V3(0, -1, 0), V3(0.1, h * 0.25, 0), V3(-0.2, h * 0.5, 0.1), V3(0, h * 0.72, 0) }, 0.62, 7, 3, function(t)
		return 1 - 0.6 * t
	end)
	for k = 1, 3 do
		local a = k * 2.1 + seed
		Kit.tube(m, { V3(0, h * 0.42, 0), V3(math.cos(a) * spread * 0.35, h * 0.62, math.sin(a) * spread * 0.35) }, 0.24, 5, 3)
	end
	blob(m, CFrame.new(0, h * 0.86, 0), V3(spread * 0.72, spread * 0.62, spread * 0.72), seed, greens[1])
	for k = 1, 4 do
		local a = k * 1.57 + seed
		local r = spread * rng:NextNumber(0.42, 0.56)
		blob(m, CFrame.new(math.cos(a) * spread * 0.46, h * rng:NextNumber(0.62, 0.8), math.sin(a) * spread * 0.46), V3(r, r * 0.8, r), seed + k * 3, greens[k % #greens + 1], 6)
	end
end
function make.TreeA(m)
	tree(m, 3, { rgb(96, 128, 60), rgb(82, 112, 54), rgb(112, 142, 68) }, 17, 8)
end
function make.TreeB(m)
	tree(m, 8, { rgb(84, 116, 62), rgb(72, 102, 56), rgb(98, 130, 66) }, 21, 9)
end
function make.TreeRed(m)
	tree(m, 5, { rgb(178, 92, 48), rgb(158, 74, 42), rgb(196, 116, 56) }, 16, 8)
end

function make.Palm(m)
	local pts = {}
	for i = 0, 9 do
		local t = i / 9
		pts[i + 1] = V3(t * t * 2.6, -1 + 25 * t, 0)
	end
	m.c = rgb(146, 122, 94)
	Kit.tube(m, pts, 0.62, 8, 3, function(t)
		return 1 - 0.42 * t
	end)
	local top = pts[#pts]
	local rng = Random.new(4)
	for k = 1, 13 do
		local a = k / 13 * math.pi * 2 + rng:NextNumber(-0.15, 0.15)
		local lift = k % 2 == 0 and 2.4 or 0.6
		local len = rng:NextNumber(8.5, 10.5)
		local dir = V3(math.cos(a), 0, math.sin(a))
		local side = V3(-dir.Z, 0, dir.X)
		m.c = k % 3 == 0 and rgb(112, 140, 62) or rgb(86, 120, 56)
		local rows = {}
		for s = 0, 6 do
			local t = s / 6
			local c = top + dir * len * t + V3(0, lift * math.sin(t * 2.2) * 1.2 - 6.4 * t * t, 0)
			local w = 1.35 * math.sin(math.min(t * 1.15 + 0.12, 1) * math.pi) + 0.05
			rows[s + 1] = { c - side * w - V3(0, w * 0.55, 0), c, c + side * w - V3(0, w * 0.55, 0) }
		end
		Kit.grid(m, rows, 10 + k, false)
		Kit.grid(m, rows, 40 + k, true)
	end
	m.c = rgb(120, 84, 48)
	Kit.sphere(m, CFrame.new(top - V3(0, 0.6, 0)), V3(0.9, 0.8, 0.9), 5, 8, 5)
end

function make.Pine(m)
	cyl(m, 0, 2, 0, 0.7, 7, rgb(84, 62, 46), 7, 0.5)
	local c = { rgb(52, 84, 58), rgb(60, 94, 62), rgb(68, 104, 68), rgb(76, 112, 72) }
	for i = 0, 3 do
		local r = 7.2 - i * 1.6
		m.c = c[i + 1]
		Kit.lathe(m, CFrame.new(0, 5 + i * 5.2, 0) * CFrame.Angles(0, i, 0), { { 0.02, 0.6 }, { r, -0.8 }, { r * 0.86, -0.1 }, { r * 0.4, 3.6 }, { 0.02, 7.4 } }, 9, 4)
	end
end

function make.Cactus(m)
	m.c = rgb(94, 124, 78)
	Kit.tube(m, { V3(0, -1, 0), V3(0, 6, 0), V3(0, 11.4, 0), V3(0, 12, 0) }, 1, 9, 3, function(t)
		return t > 0.98 and 0.4 or 1
	end)
	Kit.tube(m, { V3(0, 5, 0), V3(2.4, 5.2, 0), V3(3, 6.2, 0), V3(3, 9.4, 0) }, 0.62, 8, 3)
	Kit.tube(m, { V3(0, 6.6, 0), V3(-2, 6.8, 0), V3(-2.5, 7.7, 0), V3(-2.5, 10, 0) }, 0.55, 8, 3)
end

local function rock(m, seed, r, color)
	blob(m, CFrame.new(0, r.Y * 0.35, 0), r, seed, color, 5)
end
function make.RockA(m)
	rock(m, 11, V3(4.4, 3.2, 3.6), rgb(118, 112, 106))
end
function make.RockRed(m)
	rock(m, 15, V3(5, 4.4, 4), rgb(170, 104, 72))
end

function make.Bush(m)
	blob(m, CFrame.new(0, 1, 0), V3(2, 1.5, 2), 3, rgb(86, 116, 60), 5)
	blob(m, CFrame.new(1.4, 0.8, 0.6), V3(1.3, 1.1, 1.3), 6, rgb(98, 128, 66), 5)
end

function make.Bench(m)
	for i = 0, 2 do
		box(m, 0, 1.5, -0.6 + i * 0.55, 6, 0.18, 0.44, rgb(150, 104, 66), 0.04)
	end
	for i = 0, 1 do
		box(m, 0, 2.3 + i * 0.6, 0.82 + i * 0.1, 6, 0.42, 0.16, rgb(150, 104, 66), 0.04, CFrame.Angles(math.rad(-12), 0, 0))
	end
	for _, x in { -2.5, 2.5 } do
		box(m, x, 0.75, 0, 0.22, 1.5, 1.7, dark)
		box(m, x, 2.2, 0.95, 0.2, 1.7, 0.2, dark, 0, CFrame.Angles(math.rad(-10), 0, 0))
	end
end

function make.Hydrant(m)
	local y = rgb(226, 168, 36)
	cyl(m, 0, 0.15, 0, 0.75, 0.3, y, 10)
	cyl(m, 0, 1.2, 0, 0.5, 2, y, 10)
	cyl(m, 0, 2.4, 0, 0.62, 0.3, y, 10)
	m.c = rgb(196, 60, 44)
	Kit.sphere(m, CFrame.new(0, 2.5, 0), V3(0.5, 0.5, 0.5), 5, 10, 5)
	cyl(m, 0, 1.6, 0, 0.26, 1.7, y, 8, nil, CFrame.Angles(0, 0, math.pi / 2))
end

function make.Bin(m)
	cyl(m, 0, 1.5, 0, 0.85, 3, rgb(58, 74, 68), 12, 0.95)
	cyl(m, 0, 3.1, 0, 1, 0.24, dark, 12)
end

function make.Cone(m)
	box(m, 0, 0.1, 0, 1.7, 0.2, 1.7, rgb(224, 96, 30))
	cyl(m, 0, 1.2, 0, 0.62, 2, rgb(236, 104, 34), 10, 0.14)
	cyl(m, 0, 1.35, 0, 0.42, 0.5, rgb(240, 240, 236), 10, 0.32)
end

function make.Barrier(m)
	m.c = rgb(186, 184, 178)
	Kit.prism(m, CFrame.identity * CFrame.Angles(0, math.pi / 2, 0), { V2(-1.2, 0), V2(1.2, 0), V2(1.2, 0.5), V2(0.5, 1.2), V2(0.35, 3.2), V2(-0.35, 3.2), V2(-0.5, 1.2), V2(-1.2, 0.5) }, 10, 1)
end

function make.Roadblock(m)
	for _, x in { -3, 3 } do
		box(m, x, 1.6, 0, 0.3, 3.2, 0.3, rgb(210, 210, 206))
		box(m, x, 0.15, 0, 0.4, 0.3, 2.6, rgb(210, 210, 206))
	end
	for r = 0, 1 do
		for i = 0, 5 do
			box(m, -3.3 + i * 1.32, 1.7 + r * 1.1, -0.2, 1.32, 0.7, 0.16, (i + r) % 2 == 0 and rgb(232, 110, 34) or rgb(240, 240, 236))
		end
	end
end

function make.Dumpster(m)
	box(m, 0, 2, 0, 7, 3.4, 4, rgb(48, 92, 72), 0.12)
	box(m, 0, 3.95, 0.1, 7.1, 0.4, 4.2, rgb(34, 38, 40), 0.1, CFrame.Angles(math.rad(4), 0, 0))
	for _, x in { -3, 3 } do
		for _, z in { -1.5, 1.5 } do
			cyl(m, x, 0.35, z, 0.35, 0.4, dark, 8, nil, CFrame.Angles(0, 0, math.pi / 2))
		end
	end
end

function make.AcUnit(m)
	box(m, 0, 2, 0, 8, 3.6, 6, rgb(186, 188, 188), 0.16)
	for _, x in { -2, 2 } do
		cyl(m, x, 3.95, 0, 1.6, 0.4, rgb(70, 74, 78), 12)
	end
	box(m, 0, 2, -3.02, 7, 2.6, 0.1, rgb(120, 124, 126))
end

function make.WaterTower(m)
	for _, x in { -3, 3 } do
		for _, z in { -3, 3 } do
			box(m, x, 5, z, 0.5, 10, 0.5, rgb(86, 66, 52))
		end
	end
	box(m, 0, 5.4, 0, 6.4, 0.4, 0.4, rgb(86, 66, 52))
	box(m, 0, 10, 0, 8.4, 0.5, 8.4, rgb(76, 60, 48))
	cyl(m, 0, 15, 0, 4.2, 9.6, rgb(128, 92, 64), 14, 4)
	cyl(m, 0, 21.3, 0, 4.5, 3, rgb(62, 58, 56), 14, 0.2)
end

function make.Dish(m)
	cyl(m, 0, 2, 0, 0.25, 4, steel, 7)
	m.c = rgb(220, 222, 224)
	local cf = CFrame.new(0, 5, 0) * CFrame.Angles(math.rad(50), 0, 0)
	Kit.lathe(m, cf, { { 0.05, 0 }, { 1.6, 0.3 }, { 2.8, 1.1 }, { 2.9, 1.1 }, { 1.7, 0.1 }, { 0.05, -0.2 } }, 14, 4)
end

function make.BusShelter(m)
	for _, x in { -6, 6 } do
		box(m, x, 4, 1.6, 0.3, 8, 0.3, dark)
		box(m, x, 4, -1.6, 0.3, 8, 0.3, dark)
	end
	box(m, 0, 8.2, -0.4, 13, 0.35, 5, rgb(232, 176, 40), 0.1)
	box(m, 0, 1.6, 1, 9, 0.22, 1.2, rgb(150, 104, 66), 0.05)
end

function make.Vending(m)
	box(m, 0, 3.6, 0, 3.8, 7.2, 3, rgb(188, 44, 42), 0.16)
	box(m, -0.35, 4.3, -1.52, 2.5, 4.6, 0.1, rgb(28, 32, 38))
	for r = 0, 3 do
		for c = 0, 3 do
			local cols = { rgb(240, 180, 50), rgb(80, 170, 220), rgb(110, 190, 100), rgb(230, 230, 230) }
			box(m, -1.2 + c * 0.56, 2.7 + r * 1.05, -1.6, 0.36, 0.7, 0.1, cols[(r + c) % 4 + 1])
		end
	end
	box(m, 1.35, 4.2, -1.54, 0.7, 2, 0.1, rgb(214, 214, 214))
	box(m, -0.2, 1.2, -1.54, 2.4, 0.8, 0.1, rgb(20, 20, 22))
end

function make.Planter(m)
	box(m, 0, 1, 0, 7, 2, 2.6, rgb(166, 162, 156), 0.14)
	box(m, 0, 1.95, 0, 6.4, 0.2, 2, rgb(74, 58, 44))
	for i = -2, 2 do
		blob(m, CFrame.new(i * 1.25, 2.6, 0), V3(0.9, 0.85, 0.9), i + 20, i % 2 == 0 and rgb(88, 122, 62) or rgb(196, 92, 118), 4)
	end
end

local function container(m, color)
	box(m, 0, 4.4, 0, 8.4, 8.4, 24, color, 0.1)
	local shade = color:Lerp(Color3.new(0, 0, 0), 0.22)
	for i = 0, 15 do
		for _, s in { -1, 1 } do
			box(m, s * 4.22, 4.4, -11 + i * 1.46, 0.12, 7.6, 0.6, shade)
		end
	end
	for _, x in { -2, 2 } do
		box(m, x, 4.4, -12.05, 0.14, 7.4, 0.14, rgb(200, 200, 200))
	end
end
function make.ContainerRed(m)
	container(m, rgb(178, 62, 46))
end
function make.ContainerBlue(m)
	container(m, rgb(46, 92, 138))
end
function make.ContainerTeal(m)
	container(m, rgb(56, 128, 118))
end
function make.ContainerSand(m)
	container(m, rgb(204, 164, 92))
end

function make.Crane(m)
	local y = rgb(232, 170, 38)
	for _, x in { -16, 16 } do
		for _, z in { -12, 12 } do
			box(m, x, 38, z, 3, 76, 3, y)
			box(m, x, 1.5, z, 5, 3, 6, dark, 0.2)
		end
		box(m, x, 24, 0, 2.4, 2.4, 24, y)
		box(m, x, 52, 0, 1.8, 1.8, 34, y, 0, CFrame.Angles(math.rad(45), 0, 0))
	end
	for _, z in { -12, 12 } do
		box(m, 0, 74, z, 34, 3.4, 3, y)
		box(m, 0, 24, z, 32, 2.4, 2.4, y)
	end
	for _, x in { -5, 5 } do
		box(m, x, 79, -24, 2, 3.4, 128, y)
	end
	for i = 0, 12 do
		box(m, 0, 79, -84 + i * 10, 10, 1.4, 1.2, y)
	end
	box(m, 0, 92, 2, 3, 26, 3, y)
	m.c = dark
	Kit.tube(m, { V3(-5, 81, -84), V3(0, 105, 2) }, 0.35, 5, 3)
	Kit.tube(m, { V3(5, 81, -84), V3(0, 105, 2) }, 0.35, 5, 3)
	Kit.tube(m, { V3(0, 105, 2), V3(0, 81, 38) }, 0.35, 5, 3)
	box(m, 0, 84, 26, 13, 7, 14, rgb(210, 212, 212), 0.3)
	box(m, 0, 75.5, -48, 8, 3.4, 8, dark, 0.2)
	for _, x in { -3, 3 } do
		box(m, x, 58, -48, 0.2, 34, 0.2, dark)
	end
	box(m, 0, 41, -48, 8.6, 1.2, 22, rgb(196, 60, 44), 0.1)
end

function make.Tank(m)
	cyl(m, 0, 17, 0, 19, 34, rgb(222, 222, 216), 30, nil, nil, 0.4)
	cyl(m, 0, 36, 0, 19, 4, rgb(204, 204, 200), 30, 3)
	cyl(m, 0, 25, 0, 19.15, 2.6, rgb(214, 92, 40), 30)
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2
		box(m, math.cos(a) * 18, 35.6, math.sin(a) * 18, 0.25, 3, 0.25, steel)
	end
	for i = 0, 16 do
		box(m, 19.4, 1.5 + i * 2, 0, 0.3, 0.2, 2, steel)
	end
end

function make.Turbine(m)
	cyl(m, 0, 48, 0, 3, 98, rgb(232, 234, 236), 14, 1.7)
	box(m, 0, 98, 2, 4.4, 4.4, 12, rgb(232, 234, 236), 0.8)
end
function make.TurbineBlades(m)
	m.c = rgb(236, 238, 240)
	Kit.sphere(m, CFrame.identity, V3(2.2, 2.2, 2.6), 6, 12, 2)
	for k = 0, 2 do
		local cf = CFrame.Angles(0, 0, k * math.pi * 2 / 3)
		local rows = {}
		for i = 0, 6 do
			local t = i / 6
			local w = (1 - t) * 2 + 0.4
			local tw = (1 - t) * 0.6
			rows[i + 1] = { cf * V3(-w, 1 + 45 * t, -tw), cf * V3(0, 1 + 45 * t, -0.4), cf * V3(w * 0.5, 1 + 45 * t, tw), cf * V3(0, 1 + 45 * t, 0.4), cf * V3(-w, 1 + 45 * t, -tw) }
		end
		Kit.grid(m, rows, 3 + k, false)
		Kit.grid(m, rows, 6 + k, true)
	end
end

function make.Fence(m)
	for _, x in { -6, 0, 6 } do
		cyl(m, x, 4, 0, 0.18, 8, steel, 6)
	end
	for _, y in { 0.6, 4, 7.6 } do
		box(m, 0, y, 0, 12, 0.14, 0.14, steel)
	end
	for i = 0, 15 do
		box(m, -5.6 + i * 0.75, 4, 0, 0.06, 7.2, 0.06, rgb(140, 144, 150))
	end
	for i = 0, 11 do
		box(m, -5.5 + i, 8.3, 0, 0.08, 1.1, 0.08, rgb(160, 164, 170), 0, CFrame.Angles(0, 0, i % 2 == 0 and 0.7 or -0.7))
	end
end

function make.PicketFence(m)
	for _, y in { 1, 2.4 } do
		box(m, 0, y, 0, 12, 0.3, 0.16, rgb(238, 236, 230))
	end
	for i = 0, 11 do
		box(m, -5.5 + i, 1.7, -0.14, 0.6, 3.2, 0.14, rgb(244, 242, 236))
	end
end

function make.Crate(m)
	box(m, 0, 2, 0, 4, 4, 4, rgb(168, 124, 78), 0.08)
	for _, s in { -1, 1 } do
		for _, y in { 0.35, 3.65 } do
			box(m, 0, y, s * 2.03, 4.1, 0.6, 0.16, rgb(136, 96, 58))
			box(m, s * 2.03, y, 0, 0.16, 0.6, 4.1, rgb(136, 96, 58))
		end
	end
end

-- Striped canopy, 14 studs wide, with its ropes meeting the crate below
function make.Parachute(m)
	local n, rings, r = 12, 5, 8
	local function at(j, k)
		local a, b = k / n * math.pi * 2, j / rings * math.rad(74)
		local bulge = k % 1 == 0 and 1 or 1
		return V3(math.sin(b) * math.cos(a) * r * bulge, math.cos(b) * r * 0.8, math.sin(b) * math.sin(a) * r * bulge)
	end
	for k = 0, n - 1 do
		m.c = k % 2 == 0 and rgb(255, 150, 40) or rgb(246, 244, 236)
		for j = 0, rings - 1 do
			local a, b, c, d = at(j, k), at(j + 1, k), at(j + 1, k + 1), at(j, k + 1)
			for side = 1, 2 do
				local va, vb, vc, vd = Kit.vert(m, a), Kit.vert(m, b), Kit.vert(m, c), Kit.vert(m, d)
				if side == 1 then
					Kit.tri(m, va, vc, vb, 2)
					if j > 0 then
						Kit.tri(m, va, vd, vc, 2)
					end
				else
					Kit.tri(m, va, vb, vc, 3)
					if j > 0 then
						Kit.tri(m, va, vc, vd, 3)
					end
				end
			end
		end
	end
	m.c = rgb(226, 220, 200)
	for k = 0, n - 1, 2 do
		local p = at(rings, k)
		local corner = V3(p.X > 0 and 1.8 or -1.8, -7, p.Z > 0 and 1.8 or -1.8)
		Kit.tube(m, { p, corner }, 0.07, 4, 4)
	end
end

function make.Helicopter(m)
	local navy, white = rgb(26, 38, 66), rgb(232, 234, 238)
	m.c = navy
	Kit.sphere(m, CFrame.new(0, 5.4, -3), V3(4, 3.8, 6.6), 10, 16, 2)
	m.c = rgb(20, 24, 30)
	Kit.sphere(m, CFrame.new(0, 5.8, -5.4), V3(3.4, 3, 4.9), 9, 16, 3)
	m.c = white
	Kit.tube(m, { V3(0, 6.6, 2), V3(0, 7.2, 10), V3(0, 7.8, 20) }, 1.7, 10, 2, function(t)
		return 1 - 0.68 * t
	end)
	box(m, 0, 9.6, 20.2, 0.4, 5.4, 3, navy, 0.1, CFrame.Angles(math.rad(-18), 0, 0))
	box(m, 0, 7.6, 17, 7, 0.3, 1.6, navy, 0.08)
	cyl(m, 0, 9.6, -1.6, 0.6, 2.4, dark, 10)
	box(m, 0, 9.2, 0, 3.4, 1.4, 5.6, navy, 0.5)
	for _, s in { -1, 1 } do
		m.c = dark
		Kit.tube(m, { V3(s * 3.6, 0.9, -9.4), V3(s * 3.6, 0.4, -8), V3(s * 3.6, 0.4, 4) }, 0.24, 6, 4)
		Kit.tube(m, { V3(s * 2, 2.6, -5), V3(s * 3.6, 0.5, -5) }, 0.18, 6, 4)
		Kit.tube(m, { V3(s * 2, 2.6, 1), V3(s * 3.6, 0.5, 1) }, 0.18, 6, 4)
	end
end
function make.Rotor(m)
	for k = 0, 3 do
		box(m, 0, 0, 0, 0.9, 0.12, 0.001, dark)
		m.c = dark
		Kit.box(m, CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(0, 0, -8.5), V3(1, 0.14, 17), 0, 1)
	end
	cyl(m, 0, 0.1, 0, 1, 0.7, steel, 10)
end

-- ------------------------------------------------------------- landmarks

function make.FerrisBase(m)
	local white = rgb(236, 238, 240)
	m.c = white
	for _, z in { -7, 7 } do
		Kit.tube(m, { V3(-20, 0, z), V3(0, 50, z * 0.7) }, 1.1, 8, 1)
		Kit.tube(m, { V3(20, 0, z), V3(0, 50, z * 0.7) }, 1.1, 8, 1)
	end
	cyl(m, 0, 50, 0, 2, 12, rgb(214, 60, 70), 14, nil, CFrame.Angles(math.pi / 2, 0, 0))
	box(m, 0, 1, 0, 46, 2, 20, rgb(70, 74, 84), 0.2)
end
function make.FerrisWheel(m)
	local white = rgb(236, 238, 240)
	m.c = white
	for _, z in { -4, 4 } do
		for _, r in { 40, 26 } do
			local pts = {}
			for k = 0, 32 do
				local a = k / 32 * math.pi * 2
				pts[k + 1] = V3(math.cos(a) * r, math.sin(a) * r, z)
			end
			Kit.tube(m, pts, 0.42, 5, 1)
		end
		for k = 0, 15 do
			local a = k / 16 * math.pi * 2
			Kit.tube(m, { V3(0, 0, z * 0.6), V3(math.cos(a) * 40, math.sin(a) * 40, z) }, 0.22, 4, 2)
		end
	end
end
function make.FerrisCabin(m)
	box(m, 0, -3.4, 0, 5, 3, 5, rgb(255, 255, 255), 0.6)
	for _, x in { -2, 2 } do
		for _, z in { -2, 2 } do
			box(m, x, -0.8, z, 0.2, 2.6, 0.2, dark)
		end
	end
	cyl(m, 0, 0.6, 0, 3.4, 1.4, rgb(255, 255, 255), 10, 0.3)
end

function make.Lighthouse(m)
	cyl(m, 0, 3, 0, 15, 6, rgb(176, 172, 164), 20)
	for k = 0, 4 do
		local r0, r1 = 10 - k * 0.8, 10 - (k + 1) * 0.8
		cyl(m, 0, 13 + k * 14, 0, r0, 14, k % 2 == 0 and rgb(240, 240, 236) or rgb(196, 48, 42), 20, r1)
	end
	cyl(m, 0, 77, 0, 8.6, 1.4, dark, 20)
	for k = 0, 11 do
		local a = k / 12 * math.pi * 2
		box(m, math.cos(a) * 8, 79, math.sin(a) * 8, 0.25, 3.4, 0.25, dark)
	end
	cyl(m, 0, 92, 0, 5.6, 5, rgb(196, 48, 42), 16, 0.4)
	for k = 0, 7 do
		local a = k / 8 * math.pi * 2
		box(m, math.cos(a) * 4.4, 83.5, math.sin(a) * 4.4, 0.4, 12, 0.4, dark)
	end
end

function make.Ship(m)
	local hull = rgb(36, 60, 92)
	local rows = {}
	m.c = hull
	for i = 0, 14 do
		local t = i / 14
		local z = -150 + 300 * t
		local w = 24 * math.min(1, math.sin(math.min(t * 3.4 + 0.02, 1.57)))
		if t > 0.9 then
			w = 24 - (t - 0.9) * 40
		end
		local top = 16 + 9 * math.max(0, 0.25 - t) * 4
		rows[i + 1] = { V3(-w, top, z), V3(-w * 0.96, 2, z), V3(-w * 0.8, -12, z + 3), V3(0, -14, z + 4), V3(w * 0.8, -12, z + 3), V3(w * 0.96, 2, z), V3(w, top, z) }
	end
	Kit.grid(m, rows, 1, false)
	local deck = {}
	for i, r in rows do
		deck[i] = { r[1] - V3(0, 1.5, 0), r[7] - V3(0, 1.5, 0) }
	end
	m.c = rgb(122, 74, 60)
	Kit.grid(m, deck, 2, false)
	local last = rows[#rows]
	m.c = hull
	for k = 1, 6 do
		local a, b, c = Kit.vert(m, V3(0, 5, 150)), Kit.vert(m, last[k]), Kit.vert(m, last[k + 1])
		Kit.tri(m, a, b, c, 3)
		Kit.tri(m, a, c, b, 4)
	end
	box(m, 0, 34, 122, 36, 40, 24, rgb(236, 238, 238), 0.6)
	box(m, 0, 56, 118, 46, 6, 14, rgb(236, 238, 238), 0.4)
	box(m, 0, 48, 109.6, 34, 5, 0.6, rgb(26, 40, 52))
	cyl(m, 0, 66, 130, 5, 18, rgb(204, 72, 40), 14)
	local colors = { rgb(178, 62, 46), rgb(46, 92, 138), rgb(56, 128, 118), rgb(204, 164, 92), rgb(150, 156, 160) }
	local rng = Random.new(18)
	for zi = 0, 7 do
		for xi = -2, 2 do
			for yi = 0, rng:NextInteger(1, 3) do
				box(m, xi * 8.8, 19 + yi * 8.6, -92 + zi * 25.4, 8.3, 8.3, 24, colors[rng:NextInteger(1, 5)])
			end
		end
	end
end

-- The observation tower from the 2018 map
function make.LookoutTower(m)
	local wood, pale = rgb(112, 78, 54), rgb(150, 110, 78)
	for _, x in { -9, 9 } do
		for _, z in { -9, 9 } do
			m.c = wood
			Kit.tube(m, { V3(x * 1.25, -4, z * 1.25), V3(x * 0.8, 48, z * 0.8) }, 0.85, 7, 1)
		end
	end
	for lv = 0, 3 do
		local y = 4 + lv * 12
		local s = 11.2 - lv * 1.1
		m.c = pale
		for _, q in { { V3(-s, y, -s), V3(s, y + 11, -s) }, { V3(s, y, -s), V3(-s, y + 11, -s) }, { V3(-s, y, s), V3(s, y + 11, s) }, { V3(s, y, s), V3(-s, y + 11, s) }, { V3(-s, y, -s), V3(-s, y + 11, s) }, { V3(s, y, -s), V3(s, y + 11, s) } } do
			Kit.tube(m, q, 0.34, 5, 2)
		end
	end
	box(m, 0, 48, 0, 26, 1.4, 26, pale, 0.1)
	for _, s in { -1, 1 } do
		box(m, s * 12.6, 51, 0, 0.5, 4.6, 26, wood)
		box(m, 0, 51, s * 12.6, 26, 4.6, 0.5, wood)
	end
	box(m, 0, 54.5, 0, 15, 12, 15, pale, 0.1)
	for _, s in { -1, 1 } do
		box(m, s * 7.6, 56, 0, 0.2, 5, 11, rgb(255, 214, 140))
		box(m, 0, 56, s * 7.6, 11, 5, 0.2, rgb(255, 214, 140))
	end
	cyl(m, 0, 64.4, 0, 15, 8, rgb(72, 58, 50), 4, 0.6, CFrame.Angles(0, math.pi / 4, 0))
	for k = 0, 22 do
		box(m, 12.4, 1 + k * 2, 0, 0.3, 0.24, 2.6, wood)
	end
end

function make.Quonset(m)
	local olive = rgb(98, 104, 76)
	local rows = {}
	m.c = olive
	for i = 0, 14 do
		local z = -28 + i * 4
		rows[i + 1] = {}
		for k = 0, 14 do
			local a = k / 14 * math.pi
			local r = 15 + (i % 2) * 0.35
			rows[i + 1][k + 1] = V3(-math.cos(a) * r, math.sin(a) * r * 0.9, z)
		end
	end
	Kit.grid(m, rows, 1, true)
	m.c = olive:Lerp(Color3.new(0, 0, 0), 0.25)
	for _, e in { 1, #rows } do
		local pts = {}
		for k, p in rows[e] do
			pts[k] = V2(p.X, p.Y)
		end
		Kit.prism(m, CFrame.new(0, 0, rows[e][1].Z), pts, 0.6, 3)
	end
	box(m, 0, 5, -28.6, 12, 10, 0.4, rgb(58, 62, 50))
end

function make.Watchtower(m)
	local olive = rgb(112, 116, 92)
	for _, x in { -4, 4 } do
		for _, z in { -4, 4 } do
			box(m, x, 13, z, 0.8, 26, 0.8, rgb(96, 82, 62))
		end
	end
	for _, y in { 7, 17 } do
		box(m, 0, y, -4, 8.6, 0.5, 0.4, rgb(96, 82, 62), 0, CFrame.Angles(0, 0, 0.6))
		box(m, 0, y, 4, 8.6, 0.5, 0.4, rgb(96, 82, 62), 0, CFrame.Angles(0, 0, -0.6))
	end
	box(m, 0, 26.4, 0, 12, 0.8, 12, olive)
	for _, s in { -1, 1 } do
		box(m, s * 5.8, 28.6, 0, 0.4, 4, 12, olive)
		box(m, 0, 28.6, s * 5.8, 12, 4, 0.4, olive)
		for _, z in { -5.6, 5.6 } do
			box(m, s * 5.6, 33, z, 0.4, 6, 0.4, olive)
		end
	end
	box(m, 0, 36.4, 0, 14, 0.6, 14, rgb(70, 74, 58), 0.1)
end

function make.Plane(m)
	local white, red = rgb(236, 238, 240), rgb(206, 52, 44)
	m.c = white
	Kit.sphere(m, CFrame.new(0, 5, 0), V3(2.6, 2.8, 14), 10, 14, 1)
	box(m, 0, 5.6, -2, 44, 0.6, 6, white, 0.25)
	box(m, 0, 5.62, -2, 44.2, 0.5, 1.4, red, 0.2)
	box(m, 0, 6, 12, 15, 0.4, 3.6, white, 0.15)
	box(m, 0, 9, 12.6, 0.5, 6.6, 4, red, 0.15, CFrame.Angles(math.rad(-16), 0, 0))
	m.c = rgb(28, 38, 48)
	Kit.sphere(m, CFrame.new(0, 6.6, -5), V3(1.9, 1.7, 4), 7, 12, 2)
	for _, x in { -9, 9 } do
		m.c = white
		Kit.sphere(m, CFrame.new(x, 5.2, -4.4), V3(1.4, 1.5, 4.6), 7, 12, 1)
		box(m, x, 5.2, -9, 9, 0.5, 0.16, dark)
		cyl(m, x, 1.4, -2, 1.3, 0.9, dark, 12, nil, CFrame.Angles(0, 0, math.pi / 2))
		box(m, x, 3, -2, 0.4, 3, 0.4, steel)
	end
	cyl(m, 0, 1, -10, 1, 0.8, dark, 12, nil, CFrame.Angles(0, 0, math.pi / 2))
	box(m, 0, 2.4, -10, 0.4, 2.6, 0.4, steel)
end

function make.Billboard(m)
	for _, x in { -12, 12 } do
		cyl(m, x, 12, 0, 0.9, 24, steel, 10)
	end
	box(m, 0, 34, 0.4, 52, 21, 1.4, dark, 0.2)
	box(m, 0, 23, -2, 50, 0.3, 3.6, steel)
	for k = -2, 2 do
		box(m, k * 10, 23.4, -4.4, 0.3, 0.3, 3, dark)
	end
end

function make.Gantry(m)
	for _, x in { -47, 47 } do
		cyl(m, x, 13, 0, 1, 26, steel, 10)
	end
	for _, y in { 23, 26 } do
		box(m, 0, y, 0, 94, 0.6, 0.6, steel)
	end
	for k = -11, 11 do
		box(m, k * 4.1, 24.5, 0, 0.3, 4.2, 0.3, steel, 0, CFrame.Angles(0, 0, k % 2 == 0 and 0.8 or -0.8))
	end
end

function make.Umbrella(m)
	cyl(m, 0, 4, 0, 0.16, 8, rgb(240, 238, 230), 6)
	for k = 0, 7 do
		m.c = k % 2 == 0 and rgb(236, 84, 70) or rgb(248, 244, 234)
		local a0, a1 = k / 8 * math.pi * 2, (k + 1) / 8 * math.pi * 2
		local t = Kit.vert(m, V3(0, 9, 0))
		local p, q = Kit.vert(m, V3(math.cos(a0) * 5, 7.2, math.sin(a0) * 5)), Kit.vert(m, V3(math.cos(a1) * 5, 7.2, math.sin(a1) * 5))
		Kit.tri(m, t, q, p, 2)
		Kit.tri(m, t, p, q, 3)
	end
	box(m, 3.4, 0.8, 1, 2.6, 0.4, 7, rgb(90, 180, 200), 0.1)
end

function make.Lifeguard(m)
	local white, red = rgb(240, 238, 230), rgb(214, 62, 50)
	for _, x in { -4, 4 } do
		for _, z in { -4, 4 } do
			box(m, x, 4, z, 0.6, 9, 0.6, white)
		end
	end
	box(m, 0, 8, 0, 12, 0.5, 12, white)
	box(m, 0, 12, 1, 9, 8, 8, red, 0.1)
	box(m, 0, 12.4, -3.1, 6, 4, 0.2, rgb(34, 46, 56))
	box(m, 0, 16.6, 0, 12, 0.7, 13, white, 0.1, CFrame.Angles(math.rad(-6), 0, 0))
	box(m, 0, 4, 9.6, 4, 0.4, 9, white, 0, CFrame.Angles(math.rad(48), 0, 0))
end

function make.Pump(m)
	box(m, 0, 0.3, 0, 5, 0.6, 3.4, rgb(190, 190, 186))
	box(m, 0, 4, 0, 3, 7, 2, rgb(236, 238, 240), 0.2)
	box(m, 0, 6, 0, 3.1, 1.6, 2.1, rgb(214, 62, 50))
	for _, s in { -1, 1 } do
		box(m, 0, 4.2, s * 1.04, 2, 1.4, 0.1, rgb(26, 34, 40))
		m.c = dark
		Kit.tube(m, { V3(1.6, 5, s * 0.6), V3(2.4, 3, s * 0.6), V3(1.8, 1.4, s * 0.6), V3(1.6, 3, s * 0.6) }, 0.12, 5, 3)
	end
end

function make.Charger(m)
	box(m, 0, 0.2, 0, 3, 0.4, 2, dark)
	box(m, 0, 4, 0, 1.8, 7.6, 1.2, rgb(238, 240, 242), 0.5)
	box(m, 0, 5, -0.64, 0.9, 2.4, 0.1, rgb(90, 220, 255))
	m.c = dark
	Kit.tube(m, { V3(0.9, 4.4, 0), V3(1.8, 2, 0), V3(1.2, 1, -0.4), V3(0.9, 3, -0.5) }, 0.13, 6, 3)
end

function make.Wrecks(m)
	local cols = { rgb(150, 70, 50), rgb(70, 90, 110), rgb(130, 126, 118), rgb(96, 110, 80), rgb(168, 140, 70) }
	local rng = Random.new(6)
	for lv = 0, 3 do
		for i = -1, 1 do
			local cf = CFrame.new(i * 9.4 + rng:NextNumber(-0.6, 0.6), 1.7 + lv * 3, rng:NextNumber(-1, 1)) * CFrame.Angles(rng:NextNumber(-0.06, 0.06), rng:NextNumber(-0.12, 0.12), rng:NextNumber(-0.07, 0.07))
			m.c = cols[rng:NextInteger(1, 5)]
			Kit.box(m, cf, V3(8, 1.8, 17), 0.5, 1)
			Kit.box(m, cf * CFrame.new(0, 1.2, 1), V3(6.4, 1, 8), 0.4, 1)
		end
	end
end

function make.GoalPost(m)
	local y = rgb(246, 206, 40)
	cyl(m, 0, 5, 0, 0.4, 10, y, 8)
	box(m, 0, 10, 0, 18, 0.6, 0.6, y)
	for _, x in { -9, 9 } do
		box(m, x, 19, 0, 0.5, 18, 0.5, y)
	end
end

-- Gable roof for houses: 1 x 1 x 1, ridge along X. Scaled when placed.
function make.Gable(m)
	m.c = rgb(255, 255, 255)
	Kit.prism(m, CFrame.Angles(0, math.pi / 2, 0), { V2(-5, 0), V2(5, 0), V2(0, 5) }, 10, 1)
end

for name, f in require(script.Parent.PropsIn)(box, cyl) do
	make[name] = f
end

-- --------------------------------------------------------- deep desert

-- The beam of the pump is its own piece, so it can rock
function make.PumpJack(m)
	local green, rust = rgb(66, 92, 84), rgb(150, 92, 60)
	box(m, 0, 0.5, 0, 6, 1, 18, rgb(150, 146, 138), 0.1)
	m.c = green
	for _, x in { -1.6, 1.6 } do
		for _, z in { -2.4, 2.4 } do
			Kit.tube(m, { V3(x, 1, z), V3(x * 0.25, 11, 0) }, 0.24, 6, 3)
		end
	end
	box(m, 0, 11.2, 0, 1.6, 0.8, 1.4, green, 0.1)
	box(m, 0, 2.6, 6.2, 2.8, 3.2, 3.4, rust, 0.12)
	cyl(m, 0, 2.2, -8, 0.5, 3.4, steel, 10)
	cyl(m, 0, 4.1, -8, 0.24, 1.2, dark, 8)
end
function make.PumpBeam(m)
	local green = rgb(214, 150, 46)
	box(m, 0, 0.5, -0.4, 0.9, 1.1, 15.4, green, 0.1)
	-- horse head
	m.c = green
	Kit.prism(m, CFrame.new(0, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), { Vector2.new(7.2, 1.6), Vector2.new(8.8, 1.2), Vector2.new(9.0, -0.6), Vector2.new(8.2, -2.6), Vector2.new(7.2, -1.6) }, 0.9, 5)
	for _, x in { -1.1, 1.1 } do
		box(m, x, -1.6, 7.2, 0.7, 3.4, 3.6, rgb(60, 64, 70), 0.14)
	end
	cyl(m, 0, -5.4, -8.6, 0.09, 8, steel, 6)
end

function make.SolarPanel(m)
	cyl(m, 0, 2.4, 0, 0.32, 5, steel, 8)
	local tilt = CFrame.new(0, 5, 0) * CFrame.Angles(math.rad(28), 0, 0)
	box(m, 0, 0, 0, 12, 0.3, 7, rgb(196, 200, 206), 0.05, tilt)
	for i = 0, 3 do
		for j = 0, 2 do
			box(m, 0, 0, 0, 2.7, 0.1, 2.05, rgb(24, 44, 92), 0, tilt * CFrame.new(-4.35 + i * 2.9, 0.2, -2.25 + j * 2.25))
		end
	end
end

function make.RadioMast(m)
	for k = 0, 11 do
		local y0, y1 = k * 6, k * 6 + 6
		local w0, w1 = 2.6 - k * 0.17, 2.6 - (k + 1) * 0.17
		m.c = k % 2 == 0 and rgb(206, 52, 44) or rgb(236, 236, 234)
		for q = 0, 2 do
			local a, b = q / 3 * math.pi * 2, (q + 1) / 3 * math.pi * 2
			local p0, p1 = V3(math.cos(a) * w0, y0, math.sin(a) * w0), V3(math.cos(a) * w1, y1, math.sin(a) * w1)
			Kit.tube(m, { p0, p1 }, 0.16, 5, 3)
			Kit.tube(m, { p0, V3(math.cos(b) * w1, y1, math.sin(b) * w1) }, 0.08, 4, 3)
		end
	end
	cyl(m, 0, 77, 0, 0.12, 10, rgb(236, 236, 234), 6)
	box(m, 5, 1.8, 0, 4, 3.6, 4, rgb(214, 214, 208), 0.1)
end

-- Wooden front of an old west shop, 24 wide
function make.WestFront(m)
	local wood, dark2 = rgb(150, 112, 78), rgb(96, 70, 50)
	box(m, 0, 8.5, 0, 24, 17, 0.8, wood)
	for k = 0, 7 do
		box(m, 0, 1.2 + k * 2.2, -0.44, 24, 0.14, 0.1, dark2)
	end
	box(m, 0, 17.4, 0, 25, 0.9, 1.4, dark2, 0.08)
	box(m, 0, 0.35, -4, 24, 0.7, 7.4, rgb(130, 100, 72), 0.05)
	box(m, 0, 9.6, -4.1, 25, 0.4, 8, dark2, 0, CFrame.Angles(math.rad(-6), 0, 0))
	for _, x in { -11.4, -4, 4, 11.4 } do
		box(m, x, 5, -7.4, 0.5, 9, 0.5, dark2, 0.05)
	end
	box(m, 0, 4, -0.5, 4.4, 6.6, 0.3, rgb(70, 50, 38))
	for _, x in { -7.4, 7.4 } do
		box(m, x, 5, -0.5, 4.4, 4, 0.3, rgb(60, 74, 84))
		box(m, x, 5, -0.7, 0.2, 4, 0.1, dark2)
		box(m, x, 5, -0.7, 4.4, 0.2, 0.1, dark2)
	end
end

-- Ribs and skull of something that was once very large
function make.Bones(m)
	m.c = rgb(232, 224, 204)
	for k = 0, 6 do
		local z, r = k * 2.6, 5 - math.abs(k - 2.4) * 0.7
		for _, s in { -1, 1 } do
			local pts = {}
			for q = 0, 6 do
				local a = q / 6 * math.rad(150)
				pts[q + 1] = V3(s * math.sin(a) * r, 4 + math.cos(a) * r * 0.9, z)
			end
			Kit.tube(m, pts, 0.3, 6, 3, function(t)
				return 1 - 0.7 * t
			end)
		end
	end
	Kit.tube(m, { V3(0, 8.2, -3), V3(0, 9, 5), V3(0, 7, 16), V3(0, 1, 27) }, 0.55, 7, 3, function(t)
		return 1 - 0.7 * t
	end)
	Kit.sphere(m, CFrame.new(0, 5.2, -7) * CFrame.Angles(math.rad(-14), 0, 0), V3(2.4, 1.9, 4), 7, 10, 4)
	for _, s in { -1, 1 } do
		Kit.tube(m, { V3(s * 1.4, 6.2, -6), V3(s * 3.4, 7.6, -7.6), V3(s * 3.8, 8.4, -11) }, 0.36, 6, 3, function(t)
			return 1 - 0.8 * t
		end)
		m.c = rgb(40, 34, 30)
		Kit.sphere(m, CFrame.new(s * 1.5, 5.9, -8.6), V3(0.7, 0.6, 0.7), 5, 7, 5)
		m.c = rgb(232, 224, 204)
	end
end

function make.Generator(m)
	box(m, 0, 2.2, 0, 4.6, 3.6, 7.6, rgb(226, 160, 40), 0.16)
	box(m, 0, 0.3, 0, 5, 0.6, 8.2, dark)
	for k = 0, 5 do
		box(m, 2.33, 2.4, -2.6 + k * 0.5, 0.06, 2.2, 0.24, dark)
	end
	cyl(m, 1.4, 4.8, 2.6, 0.24, 1.8, steel, 8)
	box(m, -2.34, 2.8, 1.6, 0.08, 1.4, 1.8, rgb(40, 44, 50))
end

function make.Atm(m)
	local shell, screen = rgb(34, 92, 150), rgb(120, 220, 255)
	box(m, 0, 3.6, 0, 3.2, 7.2, 2.2, shell, 0.14)
	box(m, 0, 6.6, -0.14, 3.4, 1.1, 2.2, rgb(240, 242, 244), 0.08)
	box(m, 0, 5, -1.12, 2.2, 1.4, 0.1, screen)
	box(m, 0, 3.7, -1.3, 2.6, 0.24, 0.7, rgb(60, 66, 74), 0.04)
	for i = 0, 2 do
		for j = 0, 2 do
			box(m, -0.7 + i * 0.34, 3.86, -1.5 + j * 0.2, 0.24, 0.05, 0.13, rgb(220, 224, 228))
		end
	end
	box(m, 0, 2.7, -1.12, 2, 0.16, 0.08, rgb(20, 22, 26))
	box(m, 0, 0.2, 0, 3.5, 0.4, 2.5, dark)
end

-- Lies on the road, 22 wide
function make.Spikes(m)
	box(m, 0, 0.08, 0, 22, 0.14, 1.6, rgb(34, 36, 40))
	m.c = rgb(206, 210, 216)
	for k = 0, 27 do
		for _, z in { -0.4, 0.4 } do
			Kit.cylinder(m, CFrame.new(-10.6 + k * 0.785 + (z > 0 and 0.39 or 0), 0.42, z), 0.12, 0.6, 5, 0, 0.01, 3)
		end
	end
	for _, x in { -10.8, 10.8 } do
		box(m, x, 0.18, 0, 0.5, 0.3, 1.9, rgb(250, 190, 40), 0.05)
	end
end

-- --------------------------------------------------------- from Blender

-- The workshop and the broken car parts are modelled in Blender (tools/blender/parts.py) and come as text
local ABC = {}
do
	local n = 0
	for c = 33, 126 do
		if c ~= 34 and c ~= 92 and c ~= 93 then
			ABC[c] = n
			n += 1
		end
	end
end
local function unpack(m, data: { string })
	local paints = {}
	for hex in data[1]:gmatch("%x+") do
		table.insert(paints, Color3.fromHex(hex))
	end
	local function num(s: string, i: number): number
		local a, b = s:byte(i, i + 1)
		return ABC[a] * 91 + ABC[b]
	end
	for i = 1, #data[2], 6 do
		Kit.vert(m, V3(num(data[2], i) - 4000, num(data[2], i + 2) - 4000, num(data[2], i + 4) - 4000) / 100)
	end
	for i = 1, #data[3], 7 do
		m.c = paints[ABC[data[3]:byte(i + 6)]]
		Kit.tri(m, num(data[3], i), num(data[3], i + 2), num(data[3], i + 4), 1)
	end
end
for _, box_ in { "BlendA", "BlendB" } do
	for name, data in require(script.Parent[box_]) do
		make[name] = function(m)
			unpack(m, data)
		end
	end
end

-- ---------------------------------------------------------------- access

-- these need more than a box around them. A lift is something you can stand under
local HULL, PRECISE = Enum.CollisionFidelity.Hull, Enum.CollisionFidelity.PreciseConvexDecomposition
local tight = { Hood = HULL, Door = HULL, Bumper = HULL, Fender = HULL, Wheel = HULL, TireStack = HULL, Lift = PRECISE }
local cache = {}
function Props.get(name): MeshPart
	if not cache[name] then
		local m = Kit.new(name)
		make[name](m)
		cache[name] = Prefab.mesh(m, "Prop " .. name, { smooth = 40, name = name, collision = tight[name], props = { Anchored = true, Color = Color3.new(1, 1, 1), Material = Enum.Material.SmoothPlastic } })
	end
	return cache[name]:Clone()
end

-- Places a prop with its base at cf. scale is optional.
function Props.put(parent, name, cf: CFrame, scale: number?, props: any?)
	local p = Props.get(name)
	local s = scale or 1
	p.Size *= s
	p.CFrame = cf * CFrame.new(p:GetAttribute("Offset") * s)
	for k, v in props or {} do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

function Props.size(name): Vector3
	return Props.get(name).Size
end

function Props.names()
	local t = {}
	for n in make do
		table.insert(t, n)
	end
	table.sort(t)
	return t
end

return Props
