--[[
	CarSpecs: the shape of every car. All designs are original.
	Profiles are {z, y} or {z, x} points from nose (-z) to tail (+z), in studs.
]]
local Kit = require(script.Parent.MeshKit)
local CK = require(script.Parent.CarKit)
local Lamp = require(script.Parent.LampKit)
local V2, V3 = Vector2.new, Vector3.new

local Specs = {}

-- ------------------------------------------------------- shared details

local function doors(car, z1, z2, y1, y2, rows)
	local b = y1
	CK.line(car, "Trim", "side", { V2(z1, y2), V2(z1 + 0.1, b + 0.5), V2(z1 + 0.5, b), V2(z2 - 0.5, b), V2(z2 - 0.05, b + 0.7), V2(z2, y2) }, 0.055)
	CK.quadPanel(car, "Trim", "side", V2(z2 - 1.25, y2 - 0.42), V2(z2 - 0.45, y2 - 0.42), V2(z2 - 0.45, y2 - 0.56), V2(z2 - 1.25, y2 - 0.56), 0.06, 2, 1, 41, 0.06)
end

local function mirrors(car, z, y, x, layer)
	local m = CK.layer(car, layer or "Body")
	Kit.sphere(m, CFrame.new(x + 0.42, y + 0.18, z) * CFrame.Angles(0, math.rad(-10), 0), V3(0.4, 0.24, 0.2), 6, 10, 60)
	Kit.box(CK.layer(car, "Trim"), CFrame.new(x + 0.05, y - 0.02, z + 0.05) * CFrame.Angles(0, 0, math.rad(18)), V3(0.5, 0.1, 0.18), 0.03, 61)
end

local function exhaust(car, x, y, r, n)
	local m = CK.layer(car, "Metal")
	for i = 0, (n or 1) - 1 do
		local xx = x + i * r * 2.4
		local z = CK.surfaceZ(car, "rear", xx, y)
		Kit.lathe(m, CFrame.new(xx, y, z) * CFrame.Angles(math.pi / 2, 0, 0), { { r * 0.72, -0.3 }, { r * 0.8, 0.2 }, { r, 0.2 }, { r, -0.5 } }, 14, 62)
		Kit.cylinder(CK.layer(car, "Trim"), CFrame.new(xx, y, z + 0.08) * CFrame.Angles(math.pi / 2, 0, 0), r * 0.76, 0.1, 14, 0, nil, 63)
	end
end

local function splitter(car, y, depth, width, thick)
	-- y is only a hint: the lip always sits right under the nose
	local m = CK.layer(car, "Trim")
	local rows = {}
	local t = car.bot(-car.HL) + 0.13 + (y or 0)
	for i = 0, 12 do
		local x = width * i / 12
		local p = car.bend(V3(x, t + 0.05, -car.HL))
		rows[i + 1] = { V3(x, t, p.Z + 1.6), V3(x, t, p.Z - depth), V3(x, t - thick, p.Z - depth), V3(x, t - thick, p.Z + 1.6) }
	end
	Kit.grid(m, rows, 64, false)
	local e = rows[#rows]
	Kit.quad(m, Kit.vert(m, e[1]), Kit.vert(m, e[4]), Kit.vert(m, e[3]), Kit.vert(m, e[2]), 65)
end

local function skirt(car, z1, z2, y, out, thick)
	local m = CK.layer(car, "Trim")
	local rows = {}
	for i = 0, 8 do
		local z = z1 + (z2 - z1) * i / 8
		local x = car.half(z)
		rows[i + 1] = { V3(x - 0.5, y + thick, z), V3(x + out, y + thick * 0.8, z), V3(x + out, y, z), V3(x - 0.5, y, z) }
	end
	Kit.grid(m, rows, 65, true)
	Kit.box(m, CFrame.new(car.half(z1) - 0.15, y + thick / 2, z1), V3(out + 0.5, thick, 0.06), 0, 66)
	Kit.box(m, CFrame.new(car.half(z2) - 0.15, y + thick / 2, z2), V3(out + 0.5, thick, 0.06), 0, 66)
end

local function diffuser(car, y1, y2, width, fins)
	CK.quadPanel(car, "Trim", "rear", V2(0, y2), V2(width, y2), V2(width - 0.25, y1), V2(0, y1), 0.05, 6, 2, 67)
	for i = 1, fins do
		local x = width * (i - 0.5) / fins
		local z = CK.surfaceZ(car, "rear", x, (y1 + y2) / 2)
		Kit.box(CK.layer(car, "Trim"), CFrame.new(x, (y1 + y2) / 2 - 0.05, z - 0.1), V3(0.09, y2 - y1, 0.6), 0.02, 68)
	end
end

local function wing(car, z, y, w, chord, stand, layer)
	local m = CK.layer(car, layer or "Trim")
	local rows = {}
	for i = 0, 6 do
		local x = w * i / 6
		local dy = 0.1 * (1 - (i / 6) ^ 2)
		rows[i + 1] = {}
		for _, q in { { -0.5, 0 }, { -0.2, 0.09 }, { 0.2, 0.1 }, { 0.5, 0.16 }, { 0.5, 0.1 }, { 0.1, -0.02 }, { -0.3, -0.05 }, { -0.5, 0 } } do
			table.insert(rows[i + 1], V3(x, y + q[2] * 1.4 + dy, z + q[1] * chord))
		end
	end
	Kit.grid(m, rows, 69, false)
	Kit.box(m, CFrame.new(w, y + 0.02, z), V3(0.09, 0.62, chord * 1.15), 0.03, 70)
	if stand > 0 then
		Kit.box(m, CFrame.new(w * 0.52, y - stand / 2, z - 0.1) * CFrame.Angles(math.rad(-12), 0, 0), V3(0.12, stand + 0.2, chord * 0.55), 0.03, 71)
	end
end

local function plate(car, y)
	car.plateY = y
	CK.quadPanel(car, "Metal", "rear", V2(0, y + 0.3), V2(0.85, y + 0.3), V2(0.85, y - 0.3), V2(0, y - 0.3), 0.07, 2, 1, 72, 0.08)
end

-- ------------------------------------------------------------ Hoshi Kitsune

Specs.Kitsune = {
	id = "Kitsune",
	L = 18,
	wheel = { r = 1.42, w = 1.15, zf = -5.55, zr = 5.3, style = "split" },
	top = { { -9, 2.2 }, { -8.3, 2.62 }, { -6, 3.02 }, { -3.4, 3.26 }, { 0, 3.3 }, { 4.2, 3.5 }, { 7.2, 3.62 }, { 8.5, 3.6 }, { 9, 3.42 } },
	sh = { { -9, 2.08 }, { -8.2, 2.55 }, { -5.5, 3.22 }, { -3, 3.12 }, { 0, 3.12 }, { 3, 3.3 }, { 5.4, 3.58 }, { 8, 3.46 }, { 9, 3.25 } },
	bot = { { -9, 0.72 }, { -7.6, 0.6 }, { -3, 0.62 }, { 3, 0.66 }, { 7.4, 0.75 }, { 9, 1.12 } },
	half = { { -9, 3.4 }, { -7.5, 3.8 }, { -5.5, 3.92 }, { -2, 3.76 }, { 1, 3.78 }, { 5.3, 4.05 }, { 8, 3.86 }, { 9, 3.55 } },
	bowF = 1.25,
	bowR = 0.75,
	leanF = { { 0.7, -0.12 }, { 1.3, 0.05 }, { 2.2, 0.3 }, { 2.7, 0.7 } },
	leanR = { { 1, 0.5 }, { 2, 0.12 }, { 3.2, 0 }, { 3.6, -0.15 } },
	flare = 0.16,
	cabin = { z0 = -3.6, z3 = 6.3, wr = 2.42, roof = { { -3.6, 3.2 }, { -2.2, 4.16 }, { -0.7, 4.84 }, { 0.7, 4.98 }, { 2.2, 4.86 }, { 4.3, 4.32 }, { 6.3, 3.52 } } },
	details = function(car)
		CK.cabPanel(car, "Body", 0.29, 0.6, 0, 0.5, 0.03, 8, 5)
		CK.cabPanel(car, "Body", 0.005, 0.99, 0.5, 0.63, 0.035, 26, 2)
		CK.cabPanel(car, "Body", function(t)
			return 0.74 + 0.1 * t
		end, 0.99, 0.6, 1, 0.035, 8, 4)
		CK.cabPanel(car, "Trim", 0.5, 0.53, 0.62, 1, 0.03, 1, 4)
		CK.cabPanel(car, "Trim", 0.03, 0.97, 0.955, 1, 0.045, 26, 1)
		-- nose
		CK.quadPanel(car, "Trim", "front", V2(0, 1.42), V2(2.5, 1.34), V2(2.15, 0.86), V2(0, 0.82), 0.03, 8, 3, 30)
		CK.quadPanel(car, "Trim", "front", V2(0, 2.02), V2(1.5, 2.0), V2(1.35, 1.78), V2(0, 1.76), 0.03, 6, 1, 31)
		Lamp.unit(car, { view = "frontCorner", out = { V2(0.65, 2.4), V2(1.9, 2.57), V2(3.05, 2.53), V2(2.9, 2.28), V2(1.9, 1.94), V2(0.8, 1.95) }, proj = { { 1.3, 2.24, 0.16 }, { 1.9, 2.29, 0.16 } }, strips = { { { V2(0.9, 2.03), V2(1.9, 2.04), V2(2.7, 2.3) }, 0.035, "LightD" } }, amber = { V2(2.4, 2.43), V2(2.85, 2.45) } })
		splitter(car, 0, 0.3, 3.25, 0.13)
		-- tail
		CK.quadPanel(car, "Trim", "rear", V2(0, 3.02), V2(3.2, 3.0), V2(3.0, 2.42), V2(0, 2.38), 0.03, 12, 2, 34)
		Lamp.unit(car, { view = "rear", rear = true, out = { V2(0.95, 2.95), V2(3.05, 2.93), V2(2.95, 2.47), V2(1.0, 2.46) }, rings = { { 2.6, 2.7, 0.16 }, { 2.05, 2.7, 0.16 } }, leds = { { V2(2.6, 2.7), V2(2.05, 2.7), 2, 0.1, 0.1 } }, amber = { V2(1.5, 2.82), V2(1.72, 2.82) }, white = { V2(1.5, 2.58), V2(1.72, 2.58) } })
		plate(car, 1.75)
		diffuser(car, 0.95, 1.4, 2.6, 3)
		exhaust(car, 2.35, 1.15, 0.3)
		wing(car, 8.0, 4.35, 3.35, 1.25, 0.7, "Body")
		-- sides and shut lines
		doors(car, -2.7, 2.2, 1.05, 3.0)
		CK.line(car, "Trim", "top", { V2(0, -7.75), V2(2.2, -7.35), V2(2.95, -6.2), V2(3.05, -3.6) }, 0.055)
		CK.line(car, "Trim", "top", { V2(0, 6.55), V2(2.9, 6.5), V2(3.1, 8.2) }, 0.055)
		CK.quadPanel(car, "Trim", "top", V2(0.55, -6.3), V2(1.7, -6.0), V2(1.7, -5.2), V2(0.75, -5.4), 0.03, 4, 2, 35)
		skirt(car, -3.7, 3.45, 0.5, 0.16, 0.2)
		mirrors(car, -2.35, 3.42, 3.3)
		CK.interior(car, { x = 1.55, seatZ = 0.7, dashZ = -2.0 })
	end,
}

-- ------------------------------------------------------- brand light graphics

local function black(car, view, a, b, c, d, cols, g, off)
	CK.quadPanel(car, "Trim", view, a, b, c, d, off or 0.03, cols or 6, 2, g or 30)
end

-- Slim upright fins inside a grille
local function fins(car, layer, view, xs, y0, y1, w, off)
	for _, x in xs do
		CK.quadPanel(car, layer, view, V2(x - w / 2, y1), V2(x + w / 2, y1), V2(x + w / 2, y0), V2(x - w / 2, y0), off or 0.09, 1, 2, 89, 0.08)
	end
end

-- Two stripes from nose to tail
local function stripes(car, x0, x1, layer)
	CK.quadPanel(car, layer, "top", V2(x0, -car.HL + 0.25), V2(x1, -car.HL + 0.25), V2(x1, car.cabSpec.z0 + 0.7), V2(x0, car.cabSpec.z0 + 0.7), 0.012, 2, 10, 90)
	CK.quadPanel(car, layer, "top", V2(x0, car.cabSpec.z3 - 0.6), V2(x1, car.cabSpec.z3 - 0.6), V2(x1, car.HL - 0.25), V2(x0, car.HL - 0.25), 0.012, 2, 8, 90)
end

-- Paint on the roof, along the window tops and down the rear pillar, plus the black window frame
local function shell(car, o)
	CK.cabPanel(car, o.roof or "Body", o.r1, o.r2, 0, 0.52, 0.03, 8, 5)
	CK.cabPanel(car, "Body", 0.005, 0.995, 0.5, 0.63, 0.035, 26, 2)
	if o.pillar then
		local p = o.pillar
		CK.cabPanel(car, "Body", function(t)
			return p[1] + p[2] * t
		end, 0.995, 0.6, 1, 0.035, 8, 4)
	end
	for _, b in o.posts or {} do
		CK.cabPanel(car, "Trim", b, b + (o.postW or 0.03), 0.62, 1, 0.032, 1, 4)
	end
	CK.cabPanel(car, "Trim", 0.03, 0.97, 0.955, 1, 0.045, 26, 1)
end

-- ------------------------------------------------------------- Hoshi Pocket

Specs.Pocket = {
	id = "Pocket",
	L = 14.8,
	wheel = { r = 1.34, w = 1.0, zf = -4.7, zr = 4.65, style = "mesh" },
	top = { { -7.4, 2.5 }, { -6.8, 2.95 }, { -4.6, 3.3 }, { -3.2, 3.5 }, { 0, 3.5 }, { 5, 3.65 }, { 7, 3.65 }, { 7.4, 3.5 } },
	sh = { { -7.4, 2.4 }, { -6.7, 2.9 }, { -4.6, 3.4 }, { -2, 3.36 }, { 2, 3.42 }, { 4.7, 3.62 }, { 7, 3.55 }, { 7.4, 3.4 } },
	bot = { { -7.4, 0.85 }, { -6, 0.72 }, { -3, 0.7 }, { 3, 0.72 }, { 6, 0.82 }, { 7.4, 1.05 } },
	half = { { -7.4, 3.2 }, { -6, 3.6 }, { -4.6, 3.72 }, { -1.5, 3.62 }, { 2, 3.64 }, { 4.7, 3.78 }, { 6.6, 3.62 }, { 7.4, 3.35 } },
	bowF = 1.15,
	bowR = 0.6,
	leanF = { { 0.8, -0.05 }, { 1.6, 0.05 }, { 2.6, 0.45 } },
	leanR = { { 1, 0.1 }, { 2.4, -0.1 }, { 3.5, 0.1 } },
	flare = 0.16,
	cabin = { z0 = -3.5, z3 = 7.0, wr = 2.75, square = 0.3, bowR = 0.45, br = 0.78, roof = { { -3.5, 3.44 }, { -2.3, 4.5 }, { -1, 5.22 }, { 1.2, 5.42 }, { 4.2, 5.28 }, { 5.8, 4.85 }, { 7.0, 3.62 } } },
	details = function(car)
		shell(car, { r1 = 0.22, r2 = 0.83, pillar = { 0.84, 0.04 }, posts = { 0.44, 0.72 }, roof = "Accent" })
		black(car, "front", V2(0, 1.75), V2(2.3, 1.62), V2(2.0, 1.0), V2(0, 0.98), 8)
		Lamp.unit(car, { view = "frontCorner", out = { V2(0.95, 2.6), V2(1.9, 2.76), V2(2.95, 2.7), V2(2.88, 2.36), V2(2.3, 2.06), V2(1.6, 2.0), V2(1.0, 2.12) }, round = 0.2, proj = { { 1.5, 2.36, 0.18 }, { 2.15, 2.4, 0.15 } }, rings = { { 1.5, 2.36, 0.29, "LightD", 0.03 } }, amber = { V2(2.5, 2.54), V2(2.78, 2.56) } })
		splitter(car, 0, 0.2, 2.9, 0.12)
		Lamp.unit(car, { view = "rearCorner", rear = true, out = { V2(1.6, 3.32), V2(2.4, 3.34), V2(3.0, 3.28), V2(2.95, 2.75), V2(2.4, 2.58), V2(1.7, 2.58) }, round = 0.18, rings = { { 2.05, 2.98, 0.22 } }, leds = { { V2(2.05, 2.98), V2(2.05, 2.98), 1, 0.13, 0.13 } }, strips = { { { V2(2.75, 3.16), V2(2.75, 2.84) }, 0.05 } }, amber = { V2(2.45, 3.14), V2(2.45, 3.0) }, white = { V2(2.45, 2.86), V2(2.45, 2.72) } })
		plate(car, 2.0)
		diffuser(car, 1.0, 1.4, 2.1, 2)
		exhaust(car, 1.9, 1.2, 0.24)
		wing(car, 5.7, 5.45, 2.6, 1.0, 0.25, "Accent")
		doors(car, -2.5, 1.7, 1.15, 3.3)
		CK.line(car, "Trim", "top", { V2(0, -6.3), V2(2.0, -5.95), V2(2.7, -5), V2(2.85, -3.4) }, 0.055)
		skirt(car, -3.1, 3.05, 0.58, 0.12, 0.18)
		mirrors(car, -2.3, 3.75, 3.2, "Accent")
		CK.interior(car, { x = 1.45, seatZ = 0.4, dashZ = -2.0, rows = 2, rowGap = 3.1, y = 2.5 })
	end,
}

-- --------------------------------------------------------- Harlan Regent '18

Specs.Regent = {
	id = "Regent",
	L = 19.6,
	wheel = { r = 1.42, w = 1.05, zf = -5.95, zr = 5.55, style = "steel", rim = 0.66 },
	top = { { -9.8, 2.95 }, { -9.3, 3.15 }, { -6, 3.3 }, { -4, 3.42 }, { 0, 3.45 }, { 6, 3.5 }, { 9.2, 3.46 }, { 9.8, 3.25 } },
	sh = { { -9.8, 2.9 }, { -9.2, 3.1 }, { -6, 3.24 }, { -2, 3.28 }, { 3, 3.34 }, { 6, 3.4 }, { 9.2, 3.34 }, { 9.8, 3.15 } },
	bot = { { -9.8, 1.0 }, { -8, 0.82 }, { -3, 0.8 }, { 3, 0.82 }, { 8, 0.9 }, { 9.8, 1.1 } },
	half = { { -9.8, 3.68 }, { -8.6, 3.88 }, { -5.9, 3.95 }, { -1, 3.92 }, { 3, 3.94 }, { 6, 3.96 }, { 8.8, 3.88 }, { 9.8, 3.68 } },
	bowF = 0.5,
	bowR = 0.4,
	leanF = { { 1, -0.15 }, { 1.7, -0.1 }, { 2.2, 0.05 }, { 3, 0.12 } },
	flare = 0.05,
	edge = 0.18,
	bulge = 0.12,
	cabin = { z0 = -4.0, z3 = 6.3, wr = 2.85, square = 0.45, bowF = 0.6, bowR = 0.45, roof = { { -4.0, 3.36 }, { -2.5, 4.5 }, { -1.2, 5.12 }, { 1, 5.28 }, { 3.2, 5.16 }, { 4.8, 4.6 }, { 6.3, 3.44 } } },
	details = function(car)
		shell(car, { r1 = 0.26, r2 = 0.72, pillar = { 0.74, 0.07 }, posts = { 0.475 } })
		-- chrome-framed grille with vertical teeth
		CK.quadPanel(car, "Metal", "front", V2(0, 2.72), V2(1.72, 2.7), V2(1.6, 1.86), V2(0, 1.84), 0.03, 6, 2, 30, 0.08)
		black(car, "front", V2(0, 2.62), V2(1.62, 2.6), V2(1.5, 1.95), V2(0, 1.93), 6, 31, 0.055)
		for i = 0, 6 do
			local x = 0.12 + i * 0.22
			CK.quadPanel(car, "Metal", "front", V2(x - 0.03, 2.58), V2(x + 0.03, 2.58), V2(x + 0.03, 1.97), V2(x - 0.03, 1.97), 0.085, 1, 1, 35)
		end
		Lamp.unit(car, { view = "frontCorner", out = { V2(1.35, 2.72), V2(3.05, 2.72), V2(3.0, 2.08), V2(1.35, 2.05) }, bezel = "Metal", lip = 0.05, refl = { { 1.72, 2.39, 0.24 }, { 2.3, 2.4, 0.24 } }, amber = { V2(2.78, 2.6), V2(2.78, 2.22) }, amberR = 0.07 })
		CK.quadPanel(car, "Metal", "front", V2(0, 1.62), V2(3.5, 1.6), V2(3.5, 1.38), V2(0, 1.38), 0.1, 14, 1, 36, 0.16)
		black(car, "front", V2(0, 1.28), V2(2.2, 1.26), V2(2.0, 1.04), V2(0, 1.02), 6, 37)
		CK.quadPanel(car, "Trim", "rear", V2(0, 3.0), V2(3.55, 2.98), V2(3.45, 2.32), V2(0, 2.32), 0.03, 12, 2, 34)
		Lamp.unit(car, { view = "rear", rear = true, out = { V2(1.15, 2.95), V2(3.42, 2.93), V2(3.38, 2.38), V2(1.15, 2.38) }, bezel = "Metal", leds = { { V2(1.7, 2.67), V2(2.85, 2.67), 4, 0.27, 0.36 } }, amber = { V2(3.18, 2.8), V2(3.18, 2.52) }, white = { V2(1.36, 2.8), V2(1.36, 2.52) } })
		CK.quadPanel(car, "Metal", "rear", V2(0, 1.72), V2(3.5, 1.7), V2(3.5, 1.46), V2(0, 1.46), 0.1, 14, 1, 38, 0.16)
		plate(car, 2.66)
		exhaust(car, 2.3, 0.98, 0.17)
		doors(car, -2.9, 0.85, 1.2, 3.2)
		doors(car, 0.95, 3.85, 1.2, 3.25)
		CK.line(car, "Trim", "top", { V2(0, -8.9), V2(3.0, -8.75), V2(3.1, -4.0) }, 0.055)
		CK.line(car, "Trim", "top", { V2(0, 6.5), V2(3.0, 6.45), V2(3.1, 9.2) }, 0.055)
		CK.line(car, "Metal", "side", { V2(-3.6, 2.02), V2(3.6, 2.02) }, 0.07, 0.05)
		mirrors(car, -2.7, 3.7, 3.5)
		CK.interior(car, { x = 1.6, seatZ = 0.2, dashZ = -2.3, rows = 2, rowGap = 3.4, y = 2.4 })
	end,
}

-- -------------------------------------------------------------- Oxley Grit

Specs.Grit = {
	id = "Grit",
	L = 20.6,
	floor = 2.9,
	wheel = { r = 1.72, w = 1.25, zf = -6.5, zr = 5.9, style = "offroad", lift = 0.12, rim = 0.6, arch = 1.14 },
	top = { { -10.3, 3.75 }, { -9.8, 4.1 }, { -6, 4.25 }, { -4, 4.32 }, { 0, 4.35 }, { 10.3, 4.35 } },
	sh = { { -10.3, 3.65 }, { -9.7, 4.02 }, { -6, 4.22 }, { 0, 4.24 }, { 10.3, 4.28 } },
	bot = { { -10.3, 1.55 }, { -8.6, 1.3 }, { -3, 1.2 }, { 3, 1.2 }, { 8.6, 1.35 }, { 10.3, 1.5 } },
	half = { { -10.3, 3.85 }, { -9, 4.02 }, { -6, 4.1 }, { 0, 4.0 }, { 6, 4.1 }, { 10.3, 4.0 } },
	bowF = 0.42,
	bowR = 0.08,
	leanF = { { 1.4, -0.1 }, { 3.8, 0.1 } },
	flare = 0.22,
	edge = 0.16,
	bulge = 0.06,
	tuck = 0.15,
	bed = { z1 = 2.7, z2 = 9.7, y = 2.95 },
	cabin = { z0 = -4.2, z3 = 2.45, cutB = 2.2, wr = 3.1, square = 0.6, bowF = 0.5, bowR = 0.05, br = 0.9, roof = { { -4.2, 4.26 }, { -3.0, 5.35 }, { -2, 6.1 }, { -0.4, 6.3 }, { 1.2, 6.25 }, { 2.05, 5.75 }, { 2.45, 4.3 } } },
	details = function(car)
		shell(car, { r1 = 0.33, r2 = 0.86, pillar = { 0.84, 0.04 }, posts = {} })
		black(car, "front", V2(0, 3.5), V2(3.0, 3.48), V2(2.9, 2.2), V2(0, 2.18), 10, 31)
		CK.quadPanel(car, "Body", "front", V2(0, 2.98), V2(2.1, 2.98), V2(2.1, 2.72), V2(0, 2.72), 0.09, 6, 1, 36, 0.1)
		Lamp.unit(car, { view = "frontCorner", out = { V2(2.18, 3.52), V2(3.45, 3.52), V2(3.4, 2.18), V2(2.22, 2.18) }, depth = 0.42, proj = { { 2.72, 3.12, 0.2 }, { 2.72, 2.58, 0.2 } }, strips = { { { V2(2.98, 3.41), V2(2.33, 3.41), V2(2.33, 2.29), V2(2.98, 2.29) }, 0.05, "LightD" } }, amber = { V2(3.24, 3.38), V2(3.22, 2.34) } })
		CK.quadPanel(car, "Trim", "front", V2(0, 2.02), V2(3.9, 2.0), V2(3.8, 1.35), V2(0, 1.35), 0.16, 14, 2, 37, 0.3)
		CK.quadPanel(car, "Metal", "front", V2(0, 1.55), V2(1.6, 1.55), V2(1.4, 1.2), V2(0, 1.2), 0.22, 6, 1, 38, 0.1)
		for i = -1, 1 do
			Kit.box(CK.layer(car, "LightA"), CFrame.new(i == -1 and 0.001 or i == 0 and 1.0 or 2.0, i == 1 and 6.12 or 6.19, -1.75), V3(0.5, 0.12, 0.3), 0.04, 39)
		end
		black(car, "rear", V2(0, 3.95), V2(2.9, 3.95), V2(2.9, 2.0), V2(0, 2.0), 8, 34)
		CK.quadPanel(car, "Body", "rear", V2(0, 3.85), V2(2.8, 3.85), V2(2.8, 2.1), V2(0, 2.1), 0.07, 8, 3, 36, 0.05)
		Lamp.unit(car, { view = "rear", rear = true, out = { V2(3.06, 3.92), V2(3.86, 3.92), V2(3.82, 2.04), V2(3.06, 2.04) }, strips = { { { V2(3.22, 3.78), V2(3.7, 3.78), V2(3.68, 2.18), V2(3.22, 2.18) }, 0.065 } }, leds = { { V2(3.4, 3.42), V2(3.4, 3.42), 1, 0.3, 0.34 } }, amber = { V2(3.4, 3.1), V2(3.4, 2.86) }, white = { V2(3.4, 2.68), V2(3.4, 2.44) } })
		CK.quadPanel(car, "Metal", "rear", V2(0, 1.8), V2(3.8, 1.8), V2(3.7, 1.35), V2(0, 1.35), 0.2, 12, 1, 40, 0.3)
		plate(car, 2.6)
		exhaust(car, 3.1, 1.2, 0.2)
		doors(car, -3.0, 1.75, 1.6, 4.15)
		CK.line(car, "Trim", "top", { V2(0, -9.4), V2(3.1, -9.2), V2(3.3, -4.4) }, 0.055)
		skirt(car, -4.3, 3.7, 1.0, 0.35, 0.16)
		mirrors(car, -2.9, 4.75, 3.75, "Trim")
		-- roll bar
		Kit.tube(CK.layer(car, "Trim"), { V3(3.35, 4.3, 3.2), V3(3.3, 5.6, 3.1), V3(2.95, 5.95, 3.1), V3(0, 6.02, 3.1) }, 0.13, 8, 44)
		Kit.tube(CK.layer(car, "Trim"), { V3(3.35, 4.35, 6.4), V3(3.3, 5.5, 3.3) }, 0.1, 8, 44)
		CK.interior(car, { x = 1.7, seatZ = -0.5, dashZ = -2.9, y = 3.1 })
	end,
}

-- --------------------------------------------------------------- Kessler Takt

Specs.Takt = {
	id = "Takt",
	L = 18.8,
	wheel = { r = 1.46, w = 1.12, zf = -5.85, zr = 5.55, style = "split" },
	top = { { -9.4, 2.7 }, { -8.8, 3.02 }, { -6, 3.24 }, { -4, 3.42 }, { 0, 3.45 }, { 6, 3.68 }, { 8.8, 3.72 }, { 9.4, 3.5 } },
	sh = { { -9.4, 2.6 }, { -8.6, 3.0 }, { -5.8, 3.3 }, { -2, 3.26 }, { 2, 3.34 }, { 5.6, 3.56 }, { 8.8, 3.55 }, { 9.4, 3.36 } },
	bot = { { -9.4, 0.8 }, { -7.6, 0.68 }, { -3, 0.66 }, { 3, 0.68 }, { 7.6, 0.78 }, { 9.4, 1.02 } },
	half = { { -9.4, 3.55 }, { -8, 3.88 }, { -5.8, 3.98 }, { -1, 3.88 }, { 2, 3.9 }, { 5.6, 4.04 }, { 8.4, 3.9 }, { 9.4, 3.62 } },
	bowF = 0.95,
	bowR = 0.6,
	leanF = { { 0.8, 0 }, { 1.6, 0 }, { 2.4, 0.12 }, { 2.9, 0.5 } },
	flare = 0.12,
	cabin = { z0 = -4.2, z3 = 7.3, wr = 2.65, square = 0.2, roof = { { -4.2, 3.36 }, { -2.6, 4.45 }, { -1, 5.02 }, { 1, 5.16 }, { 3, 5.02 }, { 5.2, 4.45 }, { 7.3, 3.68 } } },
	details = function(car)
		shell(car, { r1 = 0.28, r2 = 0.65, pillar = { 0.8, 0.08 }, posts = { 0.47 } })
		-- Kessler face: one deep mouth with a group of three fins on each side
		black(car, "front", V2(0, 2.0), V2(2.2, 1.9), V2(2.9, 0.95), V2(0, 0.9), 10, 31)
		fins(car, "Metal", "front", { 1.35, 1.65, 1.95 }, 1.05, 1.78, 0.07)
		CK.quadPanel(car, "Trim", "front", V2(0, 2.5), V2(1.3, 2.52), V2(1.25, 2.4), V2(0, 2.38), 0.04, 5, 1, 36)
		Lamp.unit(car, { view = "frontCorner", out = { V2(1.22, 2.71), V2(2.0, 2.82), V2(3.25, 2.9), V2(3.1, 2.55), V2(2.7, 2.3), V2(1.2, 2.17) }, proj = { { 1.62, 2.41, 0.15 }, { 2.2, 2.47, 0.15 } }, strips = { { { V2(1.33, 2.63), V2(2.1, 2.73), V2(3.05, 2.8) }, 0.035, "LightD" }, { { V2(1.33, 2.27), V2(1.9, 2.28) }, 0.03, "LightD" } }, amber = { V2(2.62, 2.52), V2(2.96, 2.64) } })
		splitter(car, 0, 0.22, 3.3, 0.12)
		Lamp.unit(car, { view = "rearCorner", rear = true, out = { V2(0.92, 3.26), V2(2, 3.3), V2(3.18, 3.24), V2(3.05, 2.8), V2(2, 2.6), V2(1.0, 2.6) }, strips = { { { V2(1.06, 3.15), V2(3.02, 3.15) }, 0.05 }, { { V2(1.1, 2.98), V2(2.96, 3.0) }, 0.05 } }, amber = { V2(1.95, 2.8), V2(2.7, 2.86) }, white = { V2(1.2, 2.75), V2(1.65, 2.75) } })
		CK.quadPanel(car, "LightR", "rear", V2(0, 3.1), V2(1.1, 3.1), V2(1.1, 3.04), V2(0, 3.04), 0.05, 4, 1, 35)
		plate(car, 2.35)
		diffuser(car, 0.95, 1.42, 2.7, 3)
		exhaust(car, 1.95, 1.12, 0.24, 2)
		doors(car, -3.0, 0.9, 1.1, 3.2)
		doors(car, 1.0, 3.8, 1.1, 3.3)
		CK.line(car, "Trim", "top", { V2(0, -8.3), V2(2.5, -7.9), V2(3.0, -4.2) }, 0.055)
		CK.line(car, "Trim", "top", { V2(0, 7.5), V2(2.9, 7.4), V2(3.1, 8.7) }, 0.055)
		skirt(car, -3.9, 3.65, 0.52, 0.12, 0.18)
		mirrors(car, -2.85, 3.68, 3.42)
		CK.interior(car, { x = 1.55, seatZ = 0.1, dashZ = -2.4, rows = 2, rowGap = 3.4 })
	end,
}

-- ------------------------------------------------------------ Oxley Warden

Specs.Warden = {
	id = "Warden",
	L = 18.8,
	floor = 2.9,
	wheel = { r = 1.68, w = 1.2, zf = -5.95, zr = 5.6, style = "offroad", lift = 0.08, rim = 0.66, arch = 1.13 },
	top = { { -9.4, 3.65 }, { -8.9, 4.08 }, { -6, 4.25 }, { -4.2, 4.36 }, { 0, 4.4 }, { 8.6, 4.45 }, { 9.4, 4.35 } },
	sh = { { -9.4, 3.55 }, { -8.8, 4.0 }, { -6, 4.22 }, { 0, 4.26 }, { 8.6, 4.34 }, { 9.4, 4.24 } },
	bot = { { -9.4, 1.4 }, { -7.8, 1.18 }, { -3, 1.08 }, { 3, 1.08 }, { 7.8, 1.2 }, { 9.4, 1.4 } },
	half = { { -9.4, 3.8 }, { -8, 4.05 }, { -5.9, 4.15 }, { 0, 4.06 }, { 5.6, 4.15 }, { 8.6, 4.06 }, { 9.4, 3.85 } },
	bowF = 0.55,
	bowR = 0.35,
	leanF = { { 1.4, -0.08 }, { 3.8, 0.12 } },
	flare = 0.2,
	edge = 0.18,
	bulge = 0.08,
	tuck = 0.18,
	cabin = { z0 = -4.3, z3 = 9.05, wr = 3.25, square = 0.6, bowF = 0.55, bowR = 0.25, br = 0.86, roof = { { -4.3, 4.3 }, { -3, 5.45 }, { -1.9, 6.2 }, { 0.6, 6.46 }, { 6, 6.42 }, { 8.2, 6.15 }, { 9.05, 4.4 } } },
	details = function(car)
		shell(car, { r1 = 0.19, r2 = 0.92, pillar = { 0.93, 0.01 }, posts = { 0.38, 0.66 }, postW = 0.035 })
		black(car, "front", V2(0, 3.42), V2(2.2, 3.4), V2(2.1, 2.42), V2(0, 2.4), 8, 31)
		for i = 0, 2 do
			CK.quadPanel(car, "Body", "front", V2(0, 3.3 - i * 0.32), V2(2.0, 3.3 - i * 0.32), V2(2.0, 3.16 - i * 0.32), V2(0, 3.16 - i * 0.32), 0.08, 6, 1, 36)
		end
		Lamp.unit(car, { view = "frontCorner", out = { V2(1.88, 3.48), V2(3.38, 3.48), V2(3.3, 2.37), V2(1.96, 2.37) }, depth = 0.42, proj = { { 2.5, 3.14, 0.19 }, { 2.5, 2.68, 0.19 } }, strips = { { { V2(2.75, 3.38), V2(2.06, 3.38), V2(2.1, 2.47), V2(2.75, 2.47) }, 0.05, "LightD" } }, amber = { V2(3.1, 3.36), V2(3.05, 2.5) } })
		CK.quadPanel(car, "Trim", "front", V2(0, 2.18), V2(3.8, 2.14), V2(3.7, 1.4), V2(0, 1.38), 0.12, 14, 2, 37, 0.25)
		CK.quadPanel(car, "Metal", "front", V2(0, 1.6), V2(1.5, 1.6), V2(1.3, 1.25), V2(0, 1.25), 0.18, 6, 1, 38, 0.1)
		Lamp.unit(car, { view = "rear", rear = true, out = { V2(2.98, 4.06), V2(3.76, 4.04), V2(3.68, 2.34), V2(2.98, 2.34) }, strips = { { { V2(3.12, 3.92), V2(3.6, 3.9), V2(3.56, 2.48), V2(3.12, 2.48) }, 0.06 } }, leds = { { V2(3.3, 3.55), V2(3.3, 3.55), 1, 0.26, 0.34 } }, amber = { V2(3.3, 3.24), V2(3.3, 3.02) }, white = { V2(3.3, 2.84), V2(3.3, 2.64) } })
		CK.quadPanel(car, "Trim", "rear", V2(0, 2.0), V2(3.7, 2.0), V2(3.6, 1.45), V2(0, 1.45), 0.14, 12, 2, 40, 0.25)
		plate(car, 3.0)
		exhaust(car, 2.8, 1.2, 0.2)
		doors(car, -3.1, 0.75, 1.5, 4.18)
		doors(car, 0.85, 3.6, 1.5, 4.2)
		CK.line(car, "Trim", "top", { V2(0, -8.4), V2(3.0, -8.2), V2(3.3, -4.4) }, 0.055)
		skirt(car, -3.9, 3.55, 0.88, 0.36, 0.16)
		mirrors(car, -2.95, 4.75, 3.7, "Trim")
		for _, z in { -0.6, 2.4, 5.4 } do
			Kit.box(CK.layer(car, "Trim"), CFrame.new(1.3, 6.72, z), V3(2.6, 0.1, 0.25), 0.03, 45)
		end
		Kit.tube(CK.layer(car, "Trim"), { V3(2.55, 6.35, -1.6), V3(2.6, 6.68, -1.2), V3(2.6, 6.7, 6.4), V3(2.55, 6.3, 7.0) }, 0.1, 8, 46)
		CK.interior(car, { x = 1.7, seatZ = -0.2, dashZ = -2.9, rows = 2, rowGap = 3.6, y = 3.1 })
	end,
}

-- ------------------------------------------------------------ Harlan Vandal

local function vandal(widow)
	return {
		id = widow and "Widowmaker" or "Vandal",
		L = 19.4,
		wheel = { r = widow and 1.62 or 1.54, w = widow and 1.45 or 1.22, zf = -6.2, zr = 5.5, style = "five", rim = widow and 0.62 or 0.7, arch = 1.1 },
		top = { { -9.7, 2.8 }, { -9.2, 3.1 }, { -6.5, 3.36 }, { -3, 3.56 }, { 0, 3.56 }, { 6.5, 3.74 }, { 9, 3.7 }, { 9.7, 3.5 } },
		sh = { { -9.7, 2.8 }, { -9.1, 3.1 }, { -6.1, 3.44 }, { -3, 3.34 }, { 0, 3.3 }, { 3, 3.46 }, { 5.6, 3.88 }, { 8.4, 3.66 }, { 9.7, 3.4 } },
		bot = { { -9.7, 0.95 }, { -8, 0.74 }, { -3, 0.7 }, { 3, 0.74 }, { 7.8, 0.88 }, { 9.7, 1.1 } },
		half = { { -9.7, 3.72 }, { -8.2, 4.02 }, { -6.1, 4.08 }, { -2, 3.92 }, { 1, 3.94 }, { 5.5, 4.28 }, { 8.4, 4.12 }, { 9.7, 3.82 } },
		bowF = 0.55,
		bowR = 0.4,
		leanF = { { 0.9, 0.1 }, { 1.8, 0.05 }, { 2.4, -0.12 }, { 3.0, 0.02 } },
		leanR = { { 1, 0.35 }, { 2.4, 0.05 }, { 3.5, -0.05 } },
		flare = widow and 0.34 or 0.18,
		edge = 0.2,
		bulge = 0.12,
		cabin = { z0 = -2.5, z3 = 6.7, wr = 2.55, square = 0.15, bowF = 0.7, bowR = 0.6, roof = { { -2.5, 3.5 }, { -1.3, 4.36 }, { -0.1, 4.86 }, { 1.2, 5.0 }, { 2.8, 4.9 }, { 4.7, 4.4 }, { 6.7, 3.7 } } },
		details = function(car)
			shell(car, { r1 = 0.27, r2 = 0.58, pillar = { 0.66, 0.06 }, posts = { 0.485 } })
			black(car, "front", V2(0, 2.72), V2(3.45, 2.7), V2(3.3, 1.98), V2(0, 1.96), 14, 31)
			CK.quadPanel(car, "Metal", "front", V2(0, 2.4), V2(1.5, 2.4), V2(1.5, 2.3), V2(0, 2.3), 0.08, 5, 1, 35)
			Lamp.unit(car, { view = "frontCorner", out = { V2(1.6, 2.72), V2(3.28, 2.72), V2(3.2, 2.02), V2(1.68, 2.02) }, proj = { { 2.02, 2.32, 0.18 }, { 2.56, 2.32, 0.15 } }, strips = { { { V2(1.76, 2.62), V2(1.82, 2.12) }, 0.04, "LightD" }, { { V2(2.26, 2.62), V2(2.32, 2.12) }, 0.04, "LightD" }, { { V2(2.78, 2.62), V2(2.84, 2.12) }, 0.04, "LightD" } }, amber = { V2(3.06, 2.6), V2(3.03, 2.16) } })
			black(car, "front", V2(0, 1.62), V2(2.9, 1.6), V2(2.6, 1.12), V2(0, 1.1), 10, 37)
			splitter(car, 0, 0.34, 3.5, 0.15)
			CK.quadPanel(car, "Trim", "rear", V2(0, 3.18), V2(3.75, 3.14), V2(3.6, 2.42), V2(0, 2.42), 0.03, 14, 2, 34)
			Lamp.unit(car, { view = "rear", rear = true, out = { V2(0.95, 3.09), V2(3.6, 3.06), V2(3.5, 2.5), V2(0.95, 2.5) }, leds = { { V2(1.62, 2.8), V2(2.94, 2.8), 3, 0.24, 0.38 }, { V2(1.25, 2.8), V2(1.25, 2.8), 1, 0.24, 0.38 } }, amber = { V2(3.3, 2.95), V2(3.28, 2.64) }, amberR = 0.08, white = { V2(1.43, 2.9), V2(1.43, 2.7) } })
			plate(car, 1.85)
			diffuser(car, 1.05, 1.45, 2.4, 2)
			exhaust(car, 2.5, 1.18, 0.27, 2)
			doors(car, -1.7, 3.15, 1.15, 3.2)
			CK.line(car, "Trim", "top", { V2(0, -8.9), V2(3.1, -8.7), V2(3.25, -2.8) }, 0.055)
			CK.line(car, "Trim", "top", { V2(0, 6.95), V2(3.1, 6.9), V2(3.3, 9.0) }, 0.055)
			skirt(car, -4.2, 3.6, 0.55, 0.14, 0.2)
			mirrors(car, -1.35, 3.82, 3.42)
			if widow then
				-- blower through the bonnet, wheelie-bar stance and drag wing
				local metal, trim = CK.layer(car, "Metal"), CK.layer(car, "Trim")
				Kit.box(trim, CFrame.new(0.55, 3.62, -5.3), V3(1.3, 0.5, 2.5), 0.1, 50)
				Kit.box(metal, CFrame.new(0.45, 4.0, -5.2), V3(0.95, 0.55, 2.0), 0.14, 51)
				Kit.box(trim, CFrame.new(0.5, 4.5, -5.35), V3(1.05, 0.5, 1.5), 0.12, 52)
				for i = 0, 2 do
					Kit.cylinder(CK.layer(car, "LightA"), CFrame.new(0.5, 4.5, -5.75 + i * 0.4) * CFrame.Angles(0, 0, 0), 0.13, 0.56, 12, 0.02, nil, 53)
				end
				Kit.lathe(metal, CFrame.new(0.42, 3.95, -6.3) * CFrame.Angles(math.pi / 2, 0, 0), { { 0.02, 0.1 }, { 0.34, 0.1 }, { 0.34, -0.1 }, { 0.02, -0.1 } }, 16, 54)
				wing(car, 9.0, 5.1, 3.6, 1.8, 1.4, "Accent")
				stripes(car, 0.25, 1.35, "Accent")
			else
				-- bonnet scoop
				Kit.box(CK.layer(car, "Body"), CFrame.new(0.5, 3.6, -5.4) * CFrame.Angles(math.rad(-3), 0, 0), V3(1.6, 0.42, 2.6), 0.18, 50)
				Kit.box(CK.layer(car, "Trim"), CFrame.new(0.45, 3.66, -6.72), V3(1.2, 0.2, 0.1), 0.02, 51)
				wing(car, 9.1, 4.0, 3.5, 0.9, 0.2, "Body")
			end
			CK.interior(car, { x = 1.6, seatZ = 1.6, dashZ = -1.0 })
		end,
	}
end
Specs.Vandal = vandal(false)
Specs.Widowmaker = vandal(true)

-- -------------------------------------------------------------- Ohmic Slab

Specs.Slab = {
	id = "Slab",
	L = 20,
	floor = 2.9,
	wheel = { r = 1.7, w = 1.25, zf = -6.3, zr = 6.1, style = "aero", lift = 0.05, rim = 0.74, arch = 1.1 },
	top = { { -10, 4.1 }, { -9.7, 4.35 }, { -6, 4.45 }, { 10, 4.45 } },
	sh = { { -10, 4.05 }, { -9.7, 4.32 }, { -6, 4.4 }, { 10, 4.4 } },
	bot = { { -10, 1.35 }, { -8.8, 1.1 }, { -3, 1.0 }, { 3, 1.0 }, { 8.8, 1.1 }, { 10, 1.4 } },
	half = { { -10, 4.0 }, { -9, 4.2 }, { 0, 4.22 }, { 9, 4.2 }, { 10, 4.0 } },
	bowF = 0.35,
	bowR = 0.2,
	leanF = { { 1.4, 0.45 }, { 2.6, 0 }, { 4.2, 0.3 } },
	flare = 0.02,
	edge = 0.12,
	bulge = 0.02,
	tuck = 0.42,
	bed = { z1 = 3.4, z2 = 9.2, y = 3.3 },
	cabin = { z0 = -6.6, z3 = 3.2, cutB = 2.8, wr = 3.5, square = 0.75, bowF = 0.35, bowR = 0.05, br = 0.92, roof = { { -6.6, 4.4 }, { -5.2, 5.5 }, { -4.1, 6.2 }, { -2, 6.42 }, { 1.6, 6.4 }, { 2.7, 6.0 }, { 3.2, 4.44 } } },
	details = function(car)
		shell(car, { r1 = 0.24, r2 = 0.92, pillar = { 0.88, 0.05 }, posts = { 0.52 }, roof = "Trim" })
		black(car, "front", V2(0, 3.95), V2(3.75, 3.95), V2(3.7, 2.55), V2(0, 2.55), 14, 31)
		Lamp.unit(car, { view = "front", out = { V2(0.1, 3.86), V2(3.68, 3.86), V2(3.66, 3.4), V2(0.1, 3.4) }, round = 0.08, depth = 0.5, leds = { { V2(1.7, 3.56), V2(3.3, 3.56), 6, 0.2, 0.17 } }, strips = { { { V2(0.12, 3.76), V2(3.55, 3.76) }, 0.045, "LightD" } }, amber = { V2(3.54, 3.66), V2(3.54, 3.48) } })
		black(car, "front", V2(0, 1.95), V2(3.4, 1.95), V2(3.1, 1.5), V2(0, 1.5), 12, 37)
		black(car, "rear", V2(0, 4.0), V2(3.75, 4.0), V2(3.7, 3.1), V2(0, 3.1), 14, 34)
		Lamp.unit(car, { view = "rear", rear = true, out = { V2(0.1, 3.92), V2(3.68, 3.92), V2(3.66, 3.4), V2(0.1, 3.4) }, round = 0.08, leds = { { V2(0.26, 3.72), V2(3.5, 3.72), 12, 0.18, 0.15 } }, amber = { V2(2.9, 3.5), V2(3.5, 3.5) }, white = { V2(1.9, 3.5), V2(2.5, 3.5) } })
		plate(car, 2.3)
		black(car, "rear", V2(0, 1.85), V2(3.5, 1.85), V2(3.2, 1.45), V2(0, 1.45), 12, 40)
		doors(car, -4.35, -0.6, 1.5, 4.3)
		doors(car, -0.5, 3.0, 1.5, 4.3)
		CK.line(car, "LightA", "side", { V2(-9.2, 3.6), V2(-8.6, 3.6) }, 0.12, 0.05)
		skirt(car, -4.3, 4.1, 0.85, 0.2, 0.22)
		mirrors(car, -5.0, 4.8, 3.95, "Trim")
		CK.interior(car, { x = 1.8, seatZ = -2.4, dashZ = -5.1, rows = 2, rowGap = 3.6, y = 3.1 })
	end,
}

-- ------------------------------------------------------------- Hoshi Raiju

Specs.Raiju = {
	id = "Raiju",
	L = 19,
	wheel = { r = 1.54, w = 1.25, zf = -5.85, zr = 5.55, style = "mesh", arch = 1.1 },
	top = { { -9.5, 2.4 }, { -8.8, 2.8 }, { -6.2, 3.14 }, { -3.6, 3.42 }, { 0, 3.45 }, { 5, 3.68 }, { 8.4, 3.76 }, { 9.5, 3.55 } },
	sh = { { -9.5, 2.3 }, { -8.6, 2.78 }, { -5.8, 3.46 }, { -3, 3.26 }, { 0, 3.24 }, { 3, 3.42 }, { 5.6, 3.86 }, { 8.4, 3.62 }, { 9.5, 3.4 } },
	bot = { { -9.5, 0.74 }, { -7.8, 0.6 }, { -3, 0.6 }, { 3, 0.64 }, { 7.6, 0.74 }, { 9.5, 1.05 } },
	half = { { -9.5, 3.62 }, { -8, 4.0 }, { -5.8, 4.14 }, { -2, 3.86 }, { 1, 3.86 }, { 5.6, 4.32 }, { 8.4, 4.12 }, { 9.5, 3.75 } },
	bowF = 1.0,
	bowR = 0.55,
	leanF = { { 0.7, -0.15 }, { 1.4, 0 }, { 2.2, 0.15 }, { 2.7, 0.6 } },
	leanR = { { 1, 0.45 }, { 2.2, 0.05 }, { 3.5, 0 } },
	flare = 0.24,
	cabin = { z0 = -3.7, z3 = 7.4, wr = 2.5, square = 0.1, roof = { { -3.7, 3.36 }, { -2.2, 4.4 }, { -0.7, 5.0 }, { 0.9, 5.14 }, { 2.6, 4.98 }, { 5, 4.38 }, { 7.4, 3.72 } } },
	details = function(car)
		shell(car, { r1 = 0.27, r2 = 0.6, pillar = { 0.66, 0.14 }, posts = { 0.5 }, roof = "Accent" })
		black(car, "front", V2(0, 2.1), V2(1.9, 2.02), V2(2.3, 0.9), V2(0, 0.86), 8, 31)
		CK.quadPanel(car, "Body", "front", V2(0, 1.62), V2(2.05, 1.58), V2(2.1, 1.42), V2(0, 1.44), 0.07, 6, 1, 36, 0.06)
		CK.quadPanel(car, "Trim", "frontCorner", V2(2.35, 1.75), V2(3.2, 1.85), V2(3.05, 1.0), V2(2.45, 0.95), 0.03, 4, 3, 37)
		Lamp.unit(car, { view = "frontCorner", out = { V2(1.15, 2.65), V2(2, 2.84), V2(3.4, 2.96), V2(3.25, 2.55), V2(2.75, 2.18), V2(2, 2.06), V2(1.2, 2.1) }, proj = { { 1.58, 2.42, 0.16 }, { 2.12, 2.48, 0.16 }, { 2.62, 2.58, 0.13 } }, strips = { { { V2(1.3, 2.19), V2(2.0, 2.16), V2(2.7, 2.28), V2(3.1, 2.55) }, 0.035, "LightD" } }, amber = { V2(2.92, 2.78), V2(3.22, 2.83) } })
		splitter(car, 0, 0.42, 3.5, 0.14)
		CK.quadPanel(car, "Trim", "rear", V2(0, 3.2), V2(3.5, 3.18), V2(3.35, 2.5), V2(0, 2.48), 0.03, 12, 2, 34)
		Lamp.unit(car, { view = "rear", rear = true, out = { V2(1.1, 3.12), V2(3.38, 3.1), V2(3.26, 2.56), V2(1.15, 2.56) }, rings = { { 2.85, 2.84, 0.19 }, { 2.2, 2.84, 0.19 } }, leds = { { V2(2.85, 2.84), V2(2.2, 2.84), 2, 0.12, 0.12 } }, amber = { V2(1.45, 2.98), V2(1.75, 2.98) }, white = { V2(1.45, 2.72), V2(1.75, 2.72) } })
		plate(car, 1.95)
		diffuser(car, 0.92, 1.5, 3.0, 4)
		exhaust(car, 2.2, 1.2, 0.3, 2)
		wing(car, 8.4, 4.85, 3.7, 1.5, 1.05, "Accent")
		doors(car, -2.75, 2.35, 1.05, 3.15)
		CK.line(car, "Trim", "top", { V2(0, -8.3), V2(2.4, -7.9), V2(3.1, -6.6), V2(3.1, -3.8) }, 0.055)
		CK.quadPanel(car, "Trim", "top", V2(0.7, -6.9), V2(2.0, -6.6), V2(1.9, -5.4), V2(0.9, -5.6), 0.03, 4, 4, 35)
		CK.quadPanel(car, "Trim", "side", V2(-3.9, 2.7), V2(-3.2, 2.65), V2(-3.4, 1.7), V2(-3.95, 1.9), 0.04, 2, 3, 38)
		skirt(car, -3.95, 3.7, 0.45, 0.24, 0.2)
		mirrors(car, -2.4, 3.62, 3.4, "Accent")
		CK.interior(car, { x = 1.55, seatZ = 0.8, dashZ = -2.0 })
	end,
}

-- ---------------------------------------------------------- Kessler Tangent

Specs.Tangent = {
	id = "Tangent",
	L = 18.2,
	wheel = { r = 1.5, w = 1.2, zf = -5.6, zr = 5.2, style = "turbine", arch = 1.1 },
	top = { { -9.1, 2.05 }, { -8.3, 2.5 }, { -5.8, 2.94 }, { -3.4, 3.22 }, { 0, 3.3 }, { 4, 3.6 }, { 6.6, 3.5 }, { 8.3, 3.1 }, { 9.1, 2.65 } },
	sh = { { -9.1, 2.05 }, { -8.1, 2.62 }, { -5.6, 3.36 }, { -3, 3.14 }, { 0, 3.1 }, { 3, 3.32 }, { 5.3, 3.68 }, { 7.6, 3.3 }, { 9.1, 2.62 } },
	bot = { { -9.1, 0.74 }, { -7.6, 0.6 }, { -3, 0.6 }, { 3, 0.62 }, { 7.4, 0.72 }, { 9.1, 1.0 } },
	half = { { -9.1, 3.35 }, { -7.6, 3.85 }, { -5.6, 4.02 }, { -2, 3.76 }, { 1, 3.8 }, { 5.2, 4.3 }, { 7.6, 4.08 }, { 9.1, 3.55 } },
	bowF = 1.45,
	bowR = 1.0,
	leanF = { { 0.7, -0.1 }, { 1.6, 0.1 }, { 2.6, 0.5 } },
	leanR = { { 1, 0.4 }, { 1.9, 0 }, { 2.9, 0.4 } },
	flare = 0.2,
	cabin = { z0 = -3.6, z3 = 7.2, wr = 2.4, square = 0, bowF = 1.1, bowR = 0.9, roof = { { -3.6, 3.14 }, { -2.1, 4.16 }, { -0.6, 4.72 }, { 0.8, 4.82 }, { 2.4, 4.64 }, { 4.8, 4.0 }, { 7.2, 3.34 } } },
	details = function(car)
		shell(car, { r1 = 0.28, r2 = 0.62, pillar = { 0.62, 0.16 }, posts = { 0.5 } })
		CK.quadPanel(car, "Trim", "front", V2(0, 1.5), V2(2.2, 1.45), V2(2.0, 0.92), V2(0, 0.88), 0.03, 8, 2, 31)
		fins(car, "Metal", "front", { 1.2, 1.45, 1.7 }, 0.98, 1.38, 0.06)
		CK.quadPanel(car, "Trim", "frontCorner", V2(2.2, 1.5), V2(2.95, 1.62), V2(2.8, 0.95), V2(2.25, 0.9), 0.03, 4, 2, 37)
		Lamp.unit(car, { view = "frontCorner", out = { V2(1.4, 2.36), V2(2.1, 2.54), V2(2.8, 2.62), V2(3.25, 2.56), V2(3.1, 2.26), V2(2.75, 2.04), V2(2.1, 1.98), V2(1.5, 2.08) }, round = 0.25, proj = { { 2.1, 2.27, 0.17 } }, strips = { { { V2(1.66, 2.34), V2(1.78, 2.38) }, 0.045, "LightD" }, { { V2(2.5, 2.48), V2(2.64, 2.49) }, 0.045, "LightD" }, { { V2(2.5, 2.13), V2(2.64, 2.15) }, 0.045, "LightD" }, { { V2(1.66, 2.14), V2(1.78, 2.12) }, 0.045, "LightD" } }, amber = { V2(2.88, 2.38), V2(3.06, 2.44) } })
		splitter(car, 0, 0.26, 3.2, 0.12)
		CK.quadPanel(car, "Trim", "rear", V2(0, 2.48), V2(3.4, 2.44), V2(3.35, 2.02), V2(0, 2.02), 0.03, 14, 2, 34)
		Lamp.unit(car, { view = "rear", rear = true, out = { V2(0.95, 2.45), V2(3.3, 2.42), V2(3.25, 2.05), V2(0.95, 2.05) }, round = 0.1, strips = { { { V2(1.02, 2.35), V2(3.18, 2.33) }, 0.05 } }, amber = { V2(2.3, 2.16), V2(3.1, 2.16) }, white = { V2(1.2, 2.16), V2(1.7, 2.16) } })
		plate(car, 1.62)
		diffuser(car, 0.9, 1.28, 2.6, 3)
		exhaust(car, 0.35, 1.12, 0.28, 2)
		for i = 0, 4 do
			CK.quadPanel(car, "Trim", "top", V2(0, 7.25 + i * 0.2), V2(2.1, 7.22 + i * 0.2), V2(2.1, 7.32 + i * 0.2), V2(0, 7.35 + i * 0.2), 0.02, 5, 1, 39)
		end
		doors(car, -2.7, 2.3, 1.0, 3.0)
		CK.line(car, "Trim", "top", { V2(0, -7.9), V2(1.8, -7.4), V2(2.5, -6.2), V2(2.7, -3.7) }, 0.055)
		skirt(car, -3.8, 3.45, 0.46, 0.14, 0.18)
		mirrors(car, -2.4, 3.46, 3.32)
		CK.interior(car, { x = 1.5, seatZ = 0.7, dashZ = -2.0, y = 2.3 })
	end,
}

-- -------------------------------------------------------------- Ohmic Hush

Specs.Hush = {
	id = "Hush",
	L = 18.6,
	wheel = { r = 1.52, w = 1.15, zf = -6.1, zr = 5.9, style = "aero", arch = 1.08, rim = 0.78 },
	top = { { -9.3, 2.5 }, { -8.6, 2.85 }, { -6.5, 3.12 }, { -4, 3.36 }, { 0, 3.4 }, { 6, 3.62 }, { 8.6, 3.6 }, { 9.3, 3.35 } },
	sh = { { -9.3, 2.42 }, { -8.4, 2.82 }, { -6.1, 3.26 }, { -2, 3.2 }, { 2, 3.28 }, { 5.9, 3.56 }, { 8.6, 3.44 }, { 9.3, 3.22 } },
	bot = { { -9.3, 0.82 }, { -7.8, 0.66 }, { -3, 0.62 }, { 3, 0.64 }, { 7.8, 0.72 }, { 9.3, 1.0 } },
	half = { { -9.3, 3.45 }, { -8, 3.86 }, { -6, 4.0 }, { -1, 3.9 }, { 2, 3.92 }, { 5.9, 4.08 }, { 8.4, 3.9 }, { 9.3, 3.55 } },
	bowF = 1.25,
	bowR = 0.85,
	leanF = { { 0.8, 0.15 }, { 1.7, 0 }, { 2.6, 0.35 } },
	flare = 0.08,
	cabin = { z0 = -5.6, z3 = 7.9, wr = 2.65, square = 0.1, bowF = 1.3, bowR = 0.8, roof = { { -5.6, 3.16 }, { -3.8, 4.1 }, { -2, 4.74 }, { 0, 5.02 }, { 2, 4.96 }, { 5, 4.42 }, { 7.9, 3.66 } } },
	details = function(car)
		shell(car, { r1 = 0.4, r2 = 0.62, pillar = { 0.86, 0.06 }, posts = { 0.5 }, roof = "Glass" })
		black(car, "front", V2(0, 2.34), V2(2.2, 2.3), V2(2.2, 1.86), V2(0, 1.88), 10, 31)
		Lamp.unit(car, { view = "frontCorner", out = { V2(1.7, 2.48), V2(3.2, 2.62), V2(3.1, 2.06), V2(1.8, 1.92) }, leds = { { V2(1.98, 2.27), V2(2.82, 2.36), 4, 0.17, 0.12 }, { V2(1.98, 2.08), V2(2.82, 2.16), 4, 0.17, 0.12 } }, strips = { { { V2(1.82, 2.41), V2(3.08, 2.52) }, 0.035, "LightD" } }, amber = { V2(3.02, 2.4), V2(2.99, 2.18) } })
		Lamp.unit(car, { view = "front", out = { V2(0.08, 2.2), V2(1.3, 2.19), V2(1.3, 2.02), V2(0.08, 2.02) }, round = 0.06, depth = 0.2, strips = { { { V2(0.1, 2.11), V2(1.24, 2.105) }, 0.035, "LightD" } } })
		CK.quadPanel(car, "Trim", "front", V2(0, 1.2), V2(2.6, 1.24), V2(2.4, 0.94), V2(0, 0.92), 0.03, 10, 1, 37)
		CK.quadPanel(car, "Trim", "rear", V2(0, 3.05), V2(3.3, 3.02), V2(3.25, 2.42), V2(0, 2.42), 0.03, 12, 2, 34)
		Lamp.unit(car, { view = "rear", rear = true, out = { V2(0.08, 2.98), V2(3.2, 2.95), V2(3.14, 2.5), V2(0.08, 2.5) }, round = 0.1, leds = { { V2(0.24, 2.84), V2(3.0, 2.83), 12, 0.15, 0.1 } }, amber = { V2(2.4, 2.62), V2(3.0, 2.62) }, white = { V2(1.5, 2.62), V2(2.1, 2.62) } })
		plate(car, 1.9)
		diffuser(car, 0.95, 1.35, 2.8, 4)
		doors(car, -3.2, 0.95, 1.05, 3.12)
		doors(car, 1.05, 4.5, 1.05, 3.2)
		CK.line(car, "Trim", "top", { V2(0, -8.3), V2(2.3, -7.9), V2(2.9, -6.3) }, 0.055)
		skirt(car, -4.2, 4.0, 0.46, 0.1, 0.2)
		mirrors(car, -3.3, 3.62, 3.42, "Trim")
		CK.interior(car, { x = 1.55, seatZ = -0.2, dashZ = -3.3, rows = 2, rowGap = 3.4 })
	end,
}

-- ----------------------------------------------------- Serafino Falce, Notturna

Specs.Falce = {
	id = "Falce",
	L = 18.2,
	floor = 2.2,
	tubF = 4.1,
	wheel = { r = 1.5, w = 1.3, zf = -5.9, zr = 5.5, style = "five", arch = 1.09, rim = 0.76 },
	top = { { -9.1, 1.5 }, { -8, 1.95 }, { -6, 2.5 }, { -4.8, 2.8 }, { 0, 3.0 }, { 3.4, 3.5 }, { 6, 3.6 }, { 8.4, 3.5 }, { 9.1, 3.3 } },
	sh = { { -9.1, 1.5 }, { -8, 2.1 }, { -5.9, 3.24 }, { -3.8, 2.86 }, { 0, 2.94 }, { 3, 3.42 }, { 5.5, 3.72 }, { 8, 3.52 }, { 9.1, 3.25 } },
	bot = { { -9.1, 0.66 }, { -7.8, 0.52 }, { -3, 0.52 }, { 3, 0.56 }, { 7.6, 0.72 }, { 9.1, 1.1 } },
	half = { { -9.1, 3.35 }, { -8, 3.85 }, { -5.9, 4.12 }, { -2.4, 3.86 }, { 0, 3.96 }, { 3, 4.3 }, { 5.5, 4.45 }, { 8, 4.2 }, { 9.1, 3.8 } },
	bowF = 0.95,
	bowR = 0.5,
	reachF = 2.4,
	leanF = { { 0.6, -0.2 }, { 1.1, 0.1 }, { 1.5, 0.35 } },
	leanR = { { 1, 0.85 }, { 2.2, 0.3 }, { 3.4, -0.15 } },
	flare = 0.18,
	edge = 0.2,
	bulge = 0.05,
	tuck = 0.42,
	cabin = { z0 = -5.0, z3 = 5.4, cutB = 2.2, wr = 2.25, square = 0.15, bowF = 1.5, bowR = 0.3, roof = { { -5.0, 2.72 }, { -3.0, 3.72 }, { -1.2, 4.28 }, { 0.2, 4.4 }, { 1.6, 4.26 }, { 3.4, 3.9 }, { 5.4, 3.5 } } },
	details = function(car)
		shell(car, { r1 = 0.37, r2 = 0.64, pillar = { 0.62, 0.1 }, posts = {} })
		-- engine cover slats
		for i = 0, 4 do
			CK.cabPanel(car, "Trim", 0.67 + i * 0.062, 0.7 + i * 0.062, 0, 0.42, 0.05, 1, 4)
		end
		CK.quadPanel(car, "Trim", "frontCorner", V2(1.1, 1.35), V2(3.0, 1.62), V2(2.8, 0.78), V2(1.3, 0.74), 0.03, 8, 2, 31)
		CK.quadPanel(car, "Trim", "front", V2(0, 1.0), V2(0.9, 1.02), V2(1.0, 0.76), V2(0, 0.74), 0.03, 4, 1, 37)
		Lamp.unit(car, { view = "frontCorner", out = { V2(1.9, 1.86), V2(2.6, 2.29), V2(3.4, 2.6), V2(3.38, 2.0), V2(2.7, 1.72), V2(2.0, 1.6) }, proj = { { 2.38, 1.91, 0.12 }, { 2.76, 2.04, 0.12 }, { 3.1, 2.18, 0.1 } }, strips = { { { V2(2.02, 1.84), V2(2.6, 2.19), V2(3.28, 2.47) }, 0.032, "LightD" } }, amber = { V2(2.2, 1.7), V2(2.6, 1.78) }, amberR = 0.04 })
		splitter(car, -0.03, 0.34, 3.3, 0.1)
		CK.quadPanel(car, "Trim", "rear", V2(0, 3.1), V2(3.7, 3.06), V2(3.5, 2.2), V2(0, 2.2), 0.03, 14, 3, 34)
		Lamp.unit(car, { view = "rear", rear = true, out = { V2(1.5, 3.0), V2(3.5, 2.98), V2(3.36, 2.4), V2(1.5, 2.4) }, strips = { { { V2(1.95, 2.88), V2(3.3, 2.72), V2(1.95, 2.52) }, 0.055 } }, amber = { V2(1.95, 2.7), V2(2.6, 2.7) }, white = { V2(1.68, 2.84), V2(1.68, 2.56) } })
		plate(car, 1.82)
		diffuser(car, 0.82, 1.5, 3.2, 5)
		exhaust(car, 0.0001, 2.45, 0.34, 1)
		exhaust(car, 0.82, 2.45, 0.3, 1)
		-- side intake
		CK.panel(car, "Trim", "side", { V2(0.6, 2.35), V2(1.8, 2.72), V2(2.9, 2.9) }, { V2(1.2, 1.55), V2(2.1, 1.3), V2(3.0, 1.25) }, 0.03, 4, 38)
		CK.line(car, "Trim", "side", { V2(-3.7, 2.85), V2(-3.4, 1.2), V2(-3.0, 0.95), V2(0.2, 0.95), V2(0.9, 1.6), V2(0.5, 2.9) }, 0.055)
		CK.line(car, "Trim", "top", { V2(0, -7.6), V2(1.7, -7.0), V2(2.6, -5.2) }, 0.055)
		wing(car, 8.3, 4.1, 3.9, 1.1, 0.5, "Accent")
		skirt(car, -4.1, 3.7, 0.36, 0.22, 0.2)
		mirrors(car, -3.1, 3.2, 3.4, "Accent")
		CK.interior(car, { x = 1.4, seatZ = -0.3, dashZ = -2.9, y = 2.0 })
	end,
}

Specs.Notturna = {
	id = "Notturna",
	L = 18.8,
	floor = 2.1,
	tubF = 4.6,
	wheel = { r = 1.56, w = 1.35, zf = -6.2, zr = 5.7, style = "turbine", arch = 1.08, rim = 0.78 },
	top = { { -9.4, 1.4 }, { -8.3, 1.8 }, { -6.4, 2.3 }, { -5.2, 2.6 }, { 0, 2.9 }, { 3.4, 3.4 }, { 6, 3.44 }, { 8.6, 3.3 }, { 9.4, 3.05 } },
	sh = { { -9.4, 1.4 }, { -8.7, 2.15 }, { -7.6, 3.2 }, { -6.2, 3.56 }, { -4, 2.86 }, { 0, 2.84 }, { 3, 3.5 }, { 5.7, 3.86 }, { 8, 3.5 }, { 9.4, 3.05 } },
	bot = { { -9.4, 0.62 }, { -8, 0.48 }, { -3, 0.48 }, { 3, 0.52 }, { 7.8, 0.72 }, { 9.4, 1.15 } },
	half = { { -9.4, 3.4 }, { -8.4, 4.1 }, { -6.2, 4.34 }, { -2.8, 3.78 }, { 0, 3.8 }, { 3, 4.4 }, { 5.7, 4.62 }, { 8.2, 4.3 }, { 9.4, 3.8 } },
	bowF = 1.0,
	bowR = 0.35,
	reachF = 2.4,
	leanF = { { 0.55, -0.25 }, { 1.0, 0.1 }, { 1.4, 0.4 } },
	leanR = { { 1, 1.0 }, { 2.1, 0.35 }, { 3.2, -0.2 } },
	flare = 0.26,
	edge = 0.18,
	bulge = 0.02,
	tuck = 0.5,
	cabin = { z0 = -5.6, z3 = 6.8, cutB = 1.8, wr = 1.95, wb = { { -5.6, 3.4 }, { -1, 3.3 }, { 2, 2.9 }, { 6.8, 1.3 } }, square = 0, bowF = 1.7, bowR = 0.2, roof = { { -5.6, 2.52 }, { -3.4, 3.6 }, { -1.5, 4.16 }, { 0, 4.26 }, { 1.8, 4.1 }, { 4, 3.78 }, { 6.8, 3.42 } } },
	details = function(car)
		CK.cabPanel(car, "Accent", 0.37, 0.98, 0, 0.36, 0.03, 10, 4)
		CK.cabPanel(car, "Body", 0.005, 0.98, 0.42, 0.56, 0.035, 26, 2)
		CK.cabPanel(car, "Body", function(t)
			return 0.6 + 0.08 * t
		end, 0.98, 0.54, 1, 0.035, 8, 4)
		CK.cabPanel(car, "Trim", 0.03, 0.62, 0.95, 1, 0.045, 18, 1)
		-- shark fin
		Kit.prism(CK.layer(car, "Accent"), CFrame.new(0, 0, 0) * CFrame.Angles(0, math.pi / 2, 0), { V2(-1.4, 4.12), V2(-8.6, 3.3), V2(-8.9, 4.7), V2(-6.4, 4.55) }, 0.09, 55)
		CK.quadPanel(car, "Trim", "frontCorner", V2(0.9, 1.2), V2(3.1, 1.75), V2(2.9, 0.72), V2(1.0, 0.68), 0.03, 8, 3, 31)
		CK.quadPanel(car, "Accent", "front", V2(0, 1.12), V2(0.75, 1.14), V2(0.55, 0.72), V2(0, 0.7), 0.06, 3, 1, 37)
		Lamp.unit(car, { view = "frontCorner", out = { V2(1.9, 1.82), V2(2.7, 2.32), V2(3.4, 2.6), V2(3.45, 2.05), V2(2.8, 1.72), V2(2.0, 1.56) }, proj = { { 2.45, 1.9, 0.11 }, { 2.86, 2.06, 0.11 }, { 3.22, 2.24, 0.1 } }, strips = { { { V2(2.02, 1.8), V2(2.7, 2.22), V2(3.32, 2.47) }, 0.03, "LightD" } }, amber = { V2(2.25, 1.66), V2(2.7, 1.76) }, amberR = 0.04 })
		splitter(car, -0.03, 0.55, 3.6, 0.1)
		CK.quadPanel(car, "Trim", "rear", V2(0, 2.88), V2(3.75, 2.86), V2(3.5, 1.7), V2(0, 1.7), 0.03, 14, 4, 34)
		Lamp.unit(car, { view = "rear", rear = true, out = { V2(0.8, 2.8), V2(3.55, 2.78), V2(3.42, 2.42), V2(0.8, 2.42) }, round = 0.1, strips = { { { V2(0.95, 2.7), V2(3.4, 2.62), V2(2.3, 2.52) }, 0.045 } }, amber = { V2(1.5, 2.52), V2(2.1, 2.52) }, white = { V2(0.96, 2.52), V2(1.3, 2.52) } })
		exhaust(car, 0.0001, 2.05, 0.36, 1)
		plate(car, 1.42)
		diffuser(car, 0.75, 1.3, 3.4, 6)
		CK.panel(car, "Trim", "side", { V2(0.4, 2.4), V2(1.8, 2.9), V2(3.2, 3.05) }, { V2(1.0, 1.2), V2(2.1, 0.95), V2(3.4, 0.95) }, 0.03, 5, 38)
		CK.line(car, "Trim", "side", { V2(-3.9, 2.7), V2(-3.6, 1.1), V2(-3.2, 0.85), V2(-0.2, 0.85), V2(0.6, 1.4), V2(0.3, 2.75) }, 0.055)
		wing(car, 8.6, 4.55, 4.2, 1.5, 0.95, "Accent")
		skirt(car, -4.3, 3.8, 0.3, 0.3, 0.2)
		mirrors(car, -3.6, 3.15, 3.25, "Accent")
		CK.interior(car, { x = 1.3, seatZ = -0.8, dashZ = -3.3, y = 1.9 })
	end,
}

-- ----------------------------------------------- Fort 18 Bulwark, Oxley Parcel

Specs.Bulwark = {
	id = "Bulwark",
	L = 21,
	floor = 3.6,
	wheel = { r = 2.15, w = 1.6, zf = -6.4, zr = 6.0, style = "offroad", lift = 0.25, rim = 0.55, arch = 1.13 },
	top = { { -10.5, 4.6 }, { -10.1, 5.0 }, { -6, 5.3 }, { -4, 5.4 }, { 10.5, 5.4 } },
	sh = { { -10.5, 4.55 }, { -10, 4.95 }, { -6, 5.2 }, { 10.5, 5.3 } },
	bot = { { -10.5, 2.5 }, { -9, 1.9 }, { -3, 1.7 }, { 3, 1.7 }, { 9, 1.9 }, { 10.5, 2.4 } },
	half = { { -10.5, 4.2 }, { -9.4, 4.55 }, { 0, 4.6 }, { 9.6, 4.6 }, { 10.5, 4.4 } },
	bowF = 0.3,
	bowR = 0.05,
	leanF = { { 2.4, 0.7 }, { 3.5, 0 }, { 5, 0.5 } },
	leanR = { { 2.4, 0.4 }, { 3.6, 0 } },
	flare = 0.1,
	edge = 0.1,
	bulge = 0,
	tuck = 0.6,
	cabin = { z0 = -4.6, z3 = 9.6, wr = 3.6, square = 0.8, bowF = 0.2, bowR = 0.05, br = 0.94, roof = { { -4.6, 5.34 }, { -3.7, 6.5 }, { -3.0, 7.3 }, { -1, 7.5 }, { 8.4, 7.5 }, { 9.2, 7.1 }, { 9.6, 5.4 } } },
	details = function(car)
		CK.cabPanel(car, "Body", 0.11, 0.985, 0, 0.55, 0.04, 14, 5)
		CK.cabPanel(car, "Body", 0.005, 0.995, 0.5, 0.66, 0.045, 26, 2)
		CK.cabPanel(car, "Body", 0.33, 0.995, 0.6, 1, 0.045, 12, 4)
		CK.cabPanel(car, "Body", 0.005, 0.33, 0.9, 1, 0.045, 8, 1)
		CK.cabPanel(car, "Glass", 0.42, 0.55, 0.68, 0.86, 0.08, 3, 2)
		CK.cabPanel(car, "Glass", 0.66, 0.79, 0.68, 0.86, 0.08, 3, 2)
		black(car, "front", V2(0, 4.6), V2(2.4, 4.6), V2(2.2, 3.4), V2(0, 3.4), 8, 31)
		for i = 0, 5 do
			CK.quadPanel(car, "Body", "front", V2(0.1 + i * 0.4, 4.5), V2(0.3 + i * 0.4, 4.5), V2(0.28 + i * 0.4, 3.5), V2(0.1 + i * 0.4, 3.5), 0.09, 1, 2, 36)
		end
		Lamp.unit(car, { view = "front", out = { V2(2.7, 4.48), V2(3.78, 4.48), V2(3.74, 3.55), V2(2.7, 3.55) }, bezel = "Body", lip = 0.09, depth = 0.45, refl = { { 3.2, 4.08, 0.31 } }, amber = { V2(2.95, 3.66), V2(3.5, 3.66) } })
		Kit.tube(CK.layer(car, "Trim"), { V3(0, 3.1, -11.3), V3(3.2, 3.1, -11.2), V3(3.5, 3.4, -11.1), V3(3.5, 4.9, -10.9), V3(3.1, 5.2, -10.8), V3(0, 5.2, -10.9) }, 0.17, 8, 41)
		Kit.box(CK.layer(car, "Trim"), CFrame.new(1.6, 2.7, -10.6), V3(3.4, 0.7, 0.9), 0.1, 42)
		Lamp.unit(car, { view = "rear", rear = true, out = { V2(3.4, 4.95), V2(4.12, 4.95), V2(4.08, 3.65), V2(3.4, 3.65) }, leds = { { V2(3.75, 4.68), V2(3.75, 4.36), 2, 0.4, 0.22 } }, amber = { V2(3.6, 4.08), V2(3.9, 4.08) }, amberR = 0.08, white = { V2(3.6, 3.82), V2(3.9, 3.82) } })
		Kit.box(CK.layer(car, "Trim"), CFrame.new(1.8, 2.7, 10.2), V3(3.8, 0.6, 0.8), 0.1, 43)
		plate(car, 4.0)
		-- spare wheel, crates and light bar
		Kit.cylinder(CK.layer(car, "Trim"), CFrame.new(0, 5.6, 10.6) * CFrame.Angles(math.pi / 2, 0, 0), 1.6, 0.9, 20, 0.2, nil, 44)
		Kit.box(CK.layer(car, "Accent"), CFrame.new(1.5, 7.95, 5.2), V3(2.6, 0.8, 4), 0.12, 45)
		Kit.box(CK.layer(car, "LightF"), CFrame.new(1.4, 7.78, -2.4), V3(2.6, 0.26, 0.2), 0.05, 46)
		Kit.box(CK.layer(car, "Trim"), CFrame.new(1.4, 7.76, -2.28), V3(2.9, 0.4, 0.26), 0.05, 47)
		doors(car, -3.4, 0.6, 2.3, 5.1)
		skirt(car, -3.6, 3.2, 1.5, 0.5, 0.2)
		mirrors(car, -3.5, 6.0, 4.3, "Trim")
		CK.interior(car, { x = 1.8, seatZ = -0.9, dashZ = -3.3, y = 3.9 })
	end,
}

Specs.Parcel = {
	id = "Parcel",
	L = 20,
	floor = 3.2,
	wheel = { r = 1.45, w = 1.05, zf = -6.6, zr = 6.0, style = "steel", rim = 0.62 },
	top = { { -10, 3.6 }, { -9.6, 3.95 }, { -7.4, 4.2 }, { 0, 4.3 }, { 10, 4.3 } },
	sh = { { -10, 3.5 }, { -9.5, 3.9 }, { -7, 4.12 }, { 10, 4.2 } },
	bot = { { -10, 1.2 }, { -8.6, 1.0 }, { 8.6, 1.0 }, { 10, 1.2 } },
	half = { { -10, 3.75 }, { -9, 3.98 }, { 0, 4.05 }, { 9.4, 4.05 }, { 10, 3.92 } },
	bowF = 0.7,
	bowR = 0.08,
	leanF = { { 1.4, 0 }, { 3.6, 0.25 } },
	flare = 0.03,
	edge = 0.16,
	bulge = 0.04,
	tuck = 0.12,
	cabin = { z0 = -8.0, z3 = 9.85, cutB = -2, wr = 3.55, square = 0.75, bowF = 0.6, bowR = 0.05, br = 0.95, bf = 0.2, roof = { { -8.0, 4.14 }, { -6.6, 5.6 }, { -5.3, 6.9 }, { -3.5, 7.7 }, { 0, 7.85 }, { 9, 7.85 }, { 9.6, 7.6 }, { 9.85, 4.3 } } },
	details = function(car)
		CK.cabPanel(car, "Body", 0.2, 0.995, 0, 0.55, 0.04, 14, 5)
		CK.cabPanel(car, "Body", 0.005, 0.995, 0.5, 0.64, 0.045, 26, 2)
		CK.cabPanel(car, "Body", 0.36, 0.995, 0.6, 1, 0.045, 14, 4)
		CK.cabPanel(car, "Accent", 0.4, 0.94, 0.72, 0.8, 0.06, 14, 1)
		CK.cabPanel(car, "Trim", 0.03, 0.36, 0.95, 1, 0.05, 10, 1)
		black(car, "front", V2(0, 3.3), V2(2.2, 3.28), V2(2.1, 2.5), V2(0, 2.5), 8, 31)
		Lamp.unit(car, { view = "frontCorner", out = { V2(1.7, 3.34), V2(3.18, 3.34), V2(3.1, 2.42), V2(1.8, 2.42) }, refl = { { 2.3, 2.9, 0.3 } }, strips = { { { V2(1.84, 3.24), V2(1.9, 2.54) }, 0.04, "LightD" } }, amber = { V2(2.9, 3.2), V2(2.86, 2.58) }, amberR = 0.075 })
		CK.quadPanel(car, "Trim", "front", V2(0, 2.1), V2(3.7, 2.05), V2(3.6, 1.3), V2(0, 1.3), 0.1, 14, 2, 37, 0.2)
		Lamp.unit(car, { view = "rear", rear = true, out = { V2(3.2, 3.98), V2(3.78, 3.98), V2(3.73, 2.32), V2(3.2, 2.32) }, leds = { { V2(3.48, 3.72), V2(3.47, 3.3), 2, 0.34, 0.3 } }, amber = { V2(3.34, 2.96), V2(3.6, 2.96) }, amberR = 0.08, white = { V2(3.34, 2.62), V2(3.58, 2.62) } })
		CK.quadPanel(car, "Trim", "rear", V2(0, 1.9), V2(3.8, 1.9), V2(3.7, 1.3), V2(0, 1.3), 0.1, 12, 2, 40, 0.2)
		plate(car, 2.9)
		doors(car, -6.2, -2.4, 1.4, 4.1)
		mirrors(car, -5.9, 5.0, 3.9, "Trim")
		CK.interior(car, { x = 1.7, seatZ = -3.6, dashZ = -6.2, y = 3.4 })
	end,
}

-- ------------------------------------------------- working vehicles

-- Fire engine for the Rescue team
Specs.Engine = {
	id = "Engine",
	bar = V3(0, 9.75, -12.6),
	L = 32,
	floor = 3.6,
	wheel = { r = 2.0, w = 1.5, zf = -9.6, zr = 8.8, style = "steel", rim = 0.6, lift = 0.05 },
	top = { { -16, 4.3 }, { -15.7, 4.6 }, { -12, 4.7 }, { 16, 4.7 } },
	sh = { { -16, 4.2 }, { -15.6, 4.5 }, { 16, 4.6 } },
	bot = { { -16, 1.5 }, { -14.6, 1.3 }, { 14.6, 1.3 }, { 16, 1.5 } },
	half = { { -16, 4.4 }, { -15, 4.6 }, { 15.4, 4.6 }, { 16, 4.5 } },
	bowF = 0.45,
	bowR = 0.05,
	flare = 0.03,
	edge = 0.16,
	bulge = 0.03,
	tuck = 0.08,
	cabin = { z0 = -15.7, z3 = 15.8, cutB = -6, wr = 4.3, square = 0.9, bowF = 0.45, bowR = 0.03, br = 0.98, bf = 0.08, roof = { { -15.7, 4.6 }, { -15.3, 7.2 }, { -14.8, 9.0 }, { -13.8, 9.6 }, { 15.2, 9.6 }, { 15.6, 9.3 }, { 15.8, 4.7 } } },
	details = function(car)
		CK.cabPanel(car, "Accent", 0.045, 0.29, 0, 0.55, 0.05, 8, 5)
		CK.cabPanel(car, "Body", 0.285, 0.997, 0, 0.55, 0.05, 20, 5)
		CK.cabPanel(car, "Body", 0.285, 0.997, 0.5, 1, 0.055, 24, 4)
		CK.cabPanel(car, "Body", 0.972, 1, 0, 1, 0.06, 8, 8)
		for _, p in { { 0.04, 0.062 }, { 0.15, 0.172 }, { 0.262, 0.29 } } do
			CK.cabPanel(car, "Body", p[1], p[2], 0.5, 1, 0.055, 2, 4)
		end
		CK.cabPanel(car, "Body", 0.04, 0.29, 0.88, 1, 0.052, 10, 2)
		-- roller lockers
		for _, p in { { 0.33, 0.45 }, { 0.47, 0.59 }, { 0.61, 0.73 }, { 0.75, 0.87 } } do
			CK.cabPanel(car, "Metal", p[1], p[2], 0.62, 0.95, 0.09, 5, 3)
			for k = 0, 5 do
				CK.cabPanel(car, "Trim", p[1] + 0.004, p[2] - 0.004, 0.65 + k * 0.05, 0.656 + k * 0.05, 0.1, 5, 1)
			end
		end
		CK.quadPanel(car, "Accent", "side", V2(-6.8, 4.1), V2(6.2, 4.1), V2(6.2, 3.3), V2(-6.8, 3.3), 0.03, 20, 1, 45)
		CK.quadPanel(car, "Accent", "side", V2(11.4, 4.1), V2(15.6, 4.1), V2(15.6, 3.3), V2(11.4, 3.3), 0.03, 6, 1, 45)
		CK.quadPanel(car, "Metal", "side", V2(-6.8, 3.0), V2(6.2, 3.0), V2(6.2, 1.7), V2(-6.8, 1.7), 0.05, 16, 2, 46)
		black(car, "front", V2(0, 4.0), V2(2.5, 4.0), V2(2.5, 2.7), V2(0, 2.7), 8, 31)
		for k = 0, 3 do
			CK.quadPanel(car, "Metal", "front", V2(0, 3.86 - k * 0.32), V2(2.35, 3.86 - k * 0.32), V2(2.35, 3.74 - k * 0.32), V2(0, 3.74 - k * 0.32), 0.09, 8, 1, 36)
		end
		Lamp.unit(car, { view = "front", out = { V2(2.7, 4.0), V2(4.08, 4.0), V2(4.08, 2.7), V2(2.7, 2.7) }, bezel = "Metal", lip = 0.07, depth = 0.42, refl = { { 3.12, 3.66, 0.26 }, { 3.12, 3.05, 0.26 } }, strips = { { { V2(3.52, 3.86), V2(3.52, 2.84) }, 0.05, "LightD" } }, amber = { V2(3.82, 3.84), V2(3.82, 2.86) }, amberR = 0.09 })
		Kit.box(CK.layer(car, "Metal"), CFrame.new(2.35, 1.95, -16.5), V3(4.7, 1.1, 1.5), 0.2, 47)
		Lamp.unit(car, { view = "rear", rear = true, out = { V2(3.42, 4.26), V2(4.28, 4.26), V2(4.28, 2.24), V2(3.42, 2.24) }, bezel = "Metal", lip = 0.06, leds = { { V2(3.85, 3.96), V2(3.85, 3.48), 2, 0.56, 0.32 } }, amber = { V2(3.6, 3.04), V2(4.1, 3.04) }, amberR = 0.1, white = { V2(3.6, 2.58), V2(4.1, 2.58) } })
		CK.quadPanel(car, "Metal", "rear", V2(0, 1.95), V2(4.4, 1.95), V2(4.3, 1.4), V2(0, 1.4), 0.3, 12, 1, 40, 0.3)
		for k = 0, 3 do
			CK.quadPanel(car, k % 2 == 0 and "LightA" or "Trim", "rear", V2(0, 4.2 - k * 0.42), V2(3.2, 4.2 - k * 0.42), V2(3.2, 3.9 - k * 0.42), V2(0, 3.9 - k * 0.42), 0.05, 6, 1, 48)
		end
		plate(car, 2.3)
		-- ladder on the roof
		local metal = CK.layer(car, "Metal")
		for _, y in { 10.4, 11.2 } do
			Kit.tube(metal, { V3(1.5, y, -6), V3(1.5, y, 15.6) }, 0.14, 6, 49)
		end
		for k = 0, 12 do
			Kit.box(metal, CFrame.new(0.75, 10.4, -5.4 + k * 1.7), V3(1.5, 0.14, 0.2), 0, 49)
			Kit.box(metal, CFrame.new(1.5, 10.8, -5.4 + k * 1.7), V3(0.12, 0.8, 0.14), 0, 49)
		end
		Kit.box(CK.layer(car, "Trim"), CFrame.new(0.9, 10.0, 2), V3(1.8, 0.5, 3), 0.1, 50)
		Kit.box(CK.layer(car, "Trim"), CFrame.new(0.9, 10.0, 12.4), V3(1.8, 0.5, 2), 0.1, 50)
		doors(car, -14.4, -12.2, 1.7, 4.5)
		mirrors(car, -14.6, 6.4, 4.5, "Trim")
		CK.interior(car, { x = 2.1, seatZ = -11.6, dashZ = -14.3, y = 4.6 })
	end,
}

-- Ambulance: a tall box behind a van nose
Specs.Medic = {
	id = "Medic",
	bar = V3(0, 7.72, -4.6),
	L = 22,
	floor = 3.2,
	wheel = { r = 1.5, w = 1.1, zf = -7.4, zr = 6.6, style = "steel", rim = 0.62 },
	top = { { -11, 3.6 }, { -10.6, 3.95 }, { -8.4, 4.25 }, { 0, 4.35 }, { 11, 4.35 } },
	sh = { { -11, 3.5 }, { -10.5, 3.9 }, { -8, 4.15 }, { 11, 4.25 } },
	bot = { { -11, 1.2 }, { -9.6, 1.0 }, { 9.6, 1.0 }, { 11, 1.2 } },
	half = { { -11, 3.8 }, { -10, 4.05 }, { 0, 4.15 }, { 10.4, 4.15 }, { 11, 4.05 } },
	bowF = 0.7,
	bowR = 0.06,
	leanF = { { 1.4, 0 }, { 3.6, 0.25 } },
	flare = 0.03,
	edge = 0.16,
	bulge = 0.04,
	tuck = 0.12,
	cabin = { z0 = -9.0, z3 = 10.85, cutB = -3, wr = 3.9, square = 0.85, bowF = 0.55, bowR = 0.04, br = 0.97, bf = 0.2, roof = { { -9.0, 4.2 }, { -7.6, 5.7 }, { -6.4, 6.9 }, { -5.0, 7.5 }, { -3.7, 7.7 }, { -3.0, 9.1 }, { 10.2, 9.1 }, { 10.65, 8.8 }, { 10.85, 4.4 } } },
	details = function(car)
		CK.cabPanel(car, "Body", 0.2, 0.996, 0, 0.55, 0.045, 24, 5)
		CK.cabPanel(car, "Body", 0.005, 0.996, 0.5, 0.62, 0.05, 28, 2)
		CK.cabPanel(car, "Body", 0.29, 0.996, 0.58, 1, 0.05, 20, 4)
		CK.cabPanel(car, "Body", 0.965, 1, 0, 1, 0.055, 8, 8)
		CK.cabPanel(car, "Accent", 0.31, 0.985, 0.7, 0.8, 0.07, 16, 1)
		CK.cabPanel(car, "Trim", 0.03, 0.29, 0.955, 1, 0.05, 10, 1)
		CK.cabPanel(car, "Glass", 0.5, 0.64, 0.84, 0.96, 0.08, 5, 1)
		black(car, "front", V2(0, 3.3), V2(2.2, 3.28), V2(2.1, 2.5), V2(0, 2.5), 8, 31)
		Lamp.unit(car, { view = "frontCorner", out = { V2(1.7, 3.34), V2(3.18, 3.34), V2(3.1, 2.42), V2(1.8, 2.42) }, refl = { { 2.3, 2.9, 0.3 } }, strips = { { { V2(1.84, 3.24), V2(1.9, 2.54) }, 0.04, "LightD" } }, amber = { V2(2.9, 3.2), V2(2.86, 2.58) }, amberR = 0.075 })
		CK.quadPanel(car, "Trim", "front", V2(0, 2.1), V2(3.7, 2.05), V2(3.6, 1.3), V2(0, 1.3), 0.1, 14, 2, 37, 0.2)
		Lamp.unit(car, { view = "rear", rear = true, out = { V2(3.24, 3.98), V2(3.86, 3.98), V2(3.82, 2.32), V2(3.24, 2.32) }, leds = { { V2(3.54, 3.72), V2(3.53, 3.3), 2, 0.38, 0.3 } }, amber = { V2(3.38, 2.96), V2(3.68, 2.96) }, amberR = 0.08, white = { V2(3.38, 2.62), V2(3.66, 2.62) } })
		CK.quadPanel(car, "Accent", "rear", V2(0, 3.9), V2(3.0, 3.9), V2(3.0, 3.3), V2(0, 3.3), 0.04, 6, 1, 36)
		CK.quadPanel(car, "Metal", "rear", V2(0, 1.9), V2(3.9, 1.9), V2(3.8, 1.3), V2(0, 1.3), 0.2, 12, 1, 40, 0.3)
		plate(car, 2.7)
		doors(car, -7.0, -3.4, 1.4, 4.1)
		mirrors(car, -6.8, 5.0, 4.0, "Trim")
		CK.interior(car, { x = 1.7, seatZ = -4.5, dashZ = -7.0, y = 3.4 })
	end,
}

-- Tow truck: a work cab with a boom and a wheel lift
Specs.Hauler = {
	id = "Hauler",
	bar = V3(0, 7.05, -1.5),
	L = 23,
	floor = 3.1,
	wheel = { r = 1.75, w = 1.35, zf = -7.4, zr = 6.8, style = "steel", lift = 0.08, rim = 0.6, arch = 1.12 },
	top = { { -11.5, 3.9 }, { -11, 4.25 }, { -7, 4.5 }, { -5, 4.6 }, { 0, 4.6 }, { 3, 4.3 }, { 11.5, 4.3 } },
	sh = { { -11.5, 3.8 }, { -10.9, 4.15 }, { -7, 4.45 }, { 0, 4.5 }, { 3, 4.24 }, { 11.5, 4.24 } },
	bot = { { -11.5, 1.6 }, { -9.8, 1.35 }, { -3, 1.25 }, { 3, 1.25 }, { 9.6, 1.4 }, { 11.5, 1.6 } },
	half = { { -11.5, 4.0 }, { -10, 4.2 }, { 0, 4.2 }, { 11.5, 4.2 } },
	bowF = 0.4,
	bowR = 0.06,
	flare = 0.2,
	edge = 0.16,
	bulge = 0.05,
	tuck = 0.12,
	bed = { z1 = 1.8, z2 = 10.9, y = 3.4 },
	cabin = { z0 = -5.4, z3 = 1.5, cutB = 1.2, wr = 3.3, square = 0.7, bowF = 0.45, bowR = 0.05, br = 0.9, roof = { { -5.4, 4.54 }, { -4.3, 5.8 }, { -3.3, 6.7 }, { -1.6, 6.95 }, { 0.4, 6.9 }, { 1.15, 6.4 }, { 1.5, 4.6 } } },
	details = function(car)
		shell(car, { r1 = 0.33, r2 = 0.86, pillar = { 0.84, 0.04 }, posts = {} })
		black(car, "front", V2(0, 3.75), V2(2.8, 3.72), V2(2.7, 2.3), V2(0, 2.3), 10, 31)
		fins(car, "Metal", "front", { 0.3, 0.9, 1.5, 2.1 }, 2.45, 3.6, 0.16)
		Lamp.unit(car, { view = "frontCorner", out = { V2(2.2, 3.72), V2(3.58, 3.72), V2(3.5, 2.34), V2(2.25, 2.34) }, bezel = "Metal", lip = 0.05, depth = 0.42, refl = { { 2.68, 3.32, 0.27 }, { 2.7, 2.72, 0.27 } }, strips = { { { V2(3.06, 3.6), V2(3.04, 2.46) }, 0.04, "LightD" } }, amber = { V2(3.33, 3.58), V2(3.28, 2.5) }, amberR = 0.08 })
		CK.quadPanel(car, "Metal", "front", V2(0, 2.15), V2(4.0, 2.1), V2(3.9, 1.5), V2(0, 1.5), 0.24, 14, 1, 37, 0.4)
		for _, sz in { { -10.9, -9.7 }, { -5.1, 4.4 }, { 9.2, 11 } } do
			CK.quadPanel(car, "Accent", "side", V2(sz[1], 3.4), V2(sz[2], 3.4), V2(sz[2], 2.8), V2(sz[1], 2.8), 0.03, 8, 1, 45)
		end
		Lamp.unit(car, { view = "rear", rear = true, out = { V2(3.12, 3.92), V2(3.96, 3.92), V2(3.92, 2.14), V2(3.12, 2.14) }, leds = { { V2(3.54, 3.64), V2(3.53, 3.2), 2, 0.52, 0.3 } }, amber = { V2(3.3, 2.82), V2(3.78, 2.82) }, amberR = 0.09, white = { V2(3.3, 2.44), V2(3.76, 2.44) } })
		plate(car, 2.7)
		doors(car, -4.4, 0.9, 1.7, 4.4)
		mirrors(car, -4.1, 5.1, 3.95, "Trim")
		-- boom, winch and wheel lift
		local acc, metal, trim = CK.layer(car, "Accent"), CK.layer(car, "Metal"), CK.layer(car, "Trim")
		Kit.box(trim, CFrame.new(0.9, 4.4, 4.2), V3(1.8, 1.8, 2.6), 0.15, 50)
		Kit.cylinder(metal, CFrame.new(0.5, 5.5, 4.2) * CFrame.Angles(0, 0, math.pi / 2), 0.55, 1, 12, 0.08, nil, 51)
		Kit.box(acc, CFrame.lookAt(V3(0.5, 6.9, 7.8), V3(0.4, 9, 12)), V3(0.5, 0.7, 9.4), 0.08, 52)
		Kit.box(acc, CFrame.lookAt(V3(1.4, 5.6, 7.2), V3(0.7, 7, 8.6)), V3(0.4, 0.5, 4.6), 0.06, 52)
		Kit.tube(trim, { V3(0.02, 9.0, 12.1), V3(0.02, 5.2, 12.3) }, 0.06, 5, 53)
		Kit.sphere(metal, CFrame.new(0.02, 5.0, 12.3), V3(0.3, 0.4, 0.3), 5, 8, 54)
		Kit.box(trim, CFrame.new(0.4, 1.5, 12.1), V3(0.8, 0.5, 2.2), 0.06, 55)
		Kit.box(metal, CFrame.new(1.7, 1.45, 13.2), V3(3.4, 0.4, 0.5), 0.06, 56)
		Kit.box(metal, CFrame.new(3.1, 1.45, 13.9), V3(0.4, 0.35, 1.6), 0.06, 56)
		CK.interior(car, { x = 1.8, seatZ = -1.5, dashZ = -4.0, y = 3.4 })
	end,
}

-- Short desert 4x4: roof rack, bull bar, winch, spare wheel and a snorkel for the dust
Specs.Dune = {
	id = "Dune",
	L = 16.6,
	floor = 3.2,
	bar = V3(0, 7.34, 1.4),
	wheel = { r = 2.0, w = 1.45, zf = -5.1, zr = 4.9, style = "offroad", lift = 0.2, rim = 0.56, arch = 1.13 },
	top = { { -8.3, 3.95 }, { -7.9, 4.35 }, { -5, 4.55 }, { -3.2, 4.65 }, { 0, 4.7 }, { 8.3, 4.7 } },
	sh = { { -8.3, 3.85 }, { -7.8, 4.25 }, { -5, 4.5 }, { 0, 4.55 }, { 8.3, 4.6 } },
	bot = { { -8.3, 2.0 }, { -7, 1.7 }, { -3, 1.5 }, { 3, 1.5 }, { 7, 1.7 }, { 8.3, 2.0 } },
	half = { { -8.3, 3.7 }, { -7.4, 3.95 }, { -5.1, 4.02 }, { 0, 3.92 }, { 5, 4.02 }, { 8.3, 3.85 } },
	bowF = 0.35,
	bowR = 0.12,
	leanF = { { 1.8, 0.25 }, { 2.7, 0 }, { 4.3, 0.15 } },
	flare = 0.28,
	edge = 0.16,
	bulge = 0.05,
	tuck = 0.15,
	cabin = { z0 = -3.3, z3 = 8.05, wr = 3.2, square = 0.7, bowF = 0.35, bowR = 0.1, br = 0.92, roof = { { -3.3, 4.6 }, { -2.5, 5.7 }, { -1.7, 6.6 }, { 0, 6.85 }, { 7.2, 6.85 }, { 7.8, 6.5 }, { 8.05, 4.7 } } },
	details = function(car)
		shell(car, { r1 = 0.17, r2 = 0.95, pillar = { 0.9, 0.02 }, posts = { 0.4, 0.68 }, postW = 0.04 })
		local trim, metal, acc = CK.layer(car, "Trim"), CK.layer(car, "Metal"), CK.layer(car, "Accent")
		-- face: seven upright slots between two big round lamps
		black(car, "front", V2(0, 3.85), V2(1.75, 3.83), V2(1.7, 2.75), V2(0, 2.75), 6, 31)
		fins(car, "Body", "front", { 0.24, 0.72, 1.2 }, 2.8, 3.8, 0.22, 0.1)
		Lamp.unit(car, { view = "front", out = { V2(2.0, 3.8), V2(3.3, 3.78), V2(3.28, 2.75), V2(2.0, 2.75) }, round = 0.45, bezel = "Metal", lip = 0.07, depth = 0.45, refl = { { 2.62, 3.28, 0.36 } }, rings = { { 2.62, 3.28, 0.46, "LightD", 0.035 } } })
		Lamp.unit(car, { view = "frontCorner", out = { V2(3.5, 3.95), V2(4.02, 3.95), V2(4.0, 3.6), V2(3.5, 3.6) }, depth = 0.2, amber = { V2(3.62, 3.78), V2(3.9, 3.78) }, amberR = 0.09 })
		-- bumper, bull bar and winch
		CK.quadPanel(car, "Trim", "front", V2(0, 2.5), V2(3.7, 2.48), V2(3.5, 1.95), V2(0, 1.95), 0.3, 12, 2, 37, 0.5)
		Kit.tube(trim, { V3(0, 3.95, -9.05), V3(1.7, 3.95, -9.0), V3(2.0, 3.7, -8.98), V3(2.05, 2.3, -8.9) }, 0.13, 8, 41)
		Kit.tube(trim, { V3(1.0, 3.95, -9.02), V3(1.0, 2.3, -8.95) }, 0.1, 8, 41)
		Kit.cylinder(metal, CFrame.new(0.42, 2.72, -9.0) * CFrame.Angles(0, 0, math.pi / 2), 0.26, 0.84, 12, 0.05, nil, 42)
		Kit.box(CK.layer(car, "LightR"), CFrame.new(0.001, 2.2, -9.05), V3(0.3, 0.3, 0.1), 0.05, 42)
		-- tail: spare wheel, upright lamps, bumper
		Lamp.unit(car, { view = "rear", rear = true, out = { V2(3.02, 4.3), V2(3.66, 4.28), V2(3.62, 2.75), V2(3.02, 2.75) }, leds = { { V2(3.33, 4.04), V2(3.33, 3.66), 2, 0.4, 0.28 } }, amber = { V2(3.18, 3.36), V2(3.48, 3.36) }, amberR = 0.08, white = { V2(3.18, 3.02), V2(3.48, 3.02) } })
		CK.quadPanel(car, "Trim", "rear", V2(0, 2.5), V2(3.6, 2.48), V2(3.4, 1.95), V2(0, 1.95), 0.25, 12, 2, 40, 0.4)
		Kit.cylinder(trim, CFrame.new(0, 4.5, 8.85) * CFrame.Angles(math.pi / 2, 0, 0), 1.55, 0.95, 24, 0.22, nil, 44)
		Kit.cylinder(metal, CFrame.new(0, 4.5, 9.3) * CFrame.Angles(math.pi / 2, 0, 0), 0.8, 0.14, 16, 0.05, nil, 45)
		plate(car, 2.68)
		-- roof rack with four work lamps, a case and a rolled tent
		for _, z in { -0.9, 1.6, 4.1, 6.6 } do
			Kit.tube(trim, { V3(0, 7.18, z), V3(2.9, 7.18, z), V3(3.0, 6.7, z) }, 0.08, 6, 46)
		end
		Kit.tube(trim, { V3(2.95, 7.4, -0.95), V3(2.95, 7.4, 6.65), V3(0, 7.4, 6.65) }, 0.08, 6, 46)
		Kit.tube(trim, { V3(2.95, 7.4, -0.95), V3(0, 7.4, -0.95) }, 0.08, 6, 46)
		for _, x in { 0.75, 2.1 } do
			Kit.cylinder(trim, CFrame.new(x, 7.62, -1.1) * CFrame.Angles(math.pi / 2, 0, 0), 0.36, 0.34, 14, 0.05, nil, 47)
			Kit.cylinder(CK.layer(car, "LightF"), CFrame.new(x, 7.62, -1.3) * CFrame.Angles(math.pi / 2, 0, 0), 0.28, 0.08, 14, 0, nil, 48)
		end
		Kit.box(acc, CFrame.new(1.3, 7.6, 5.2), V3(2.6, 0.8, 2.2), 0.14, 49)
		-- jerry can, shovel and snorkel on the sides
		Kit.box(acc, CFrame.new(4.0, 5.6, 6.6), V3(0.5, 1.5, 1.1), 0.12, 50)
		Kit.tube(trim, { V3(4.0, 4.4, -4.4), V3(4.02, 5.2, -3.9), V3(3.7, 7.0, -2.2), V3(3.7, 7.4, -2.25) }, 0.15, 8, 51)
		Kit.box(trim, CFrame.new(3.7, 7.55, -2.35), V3(0.42, 0.4, 0.5), 0.08, 51)
		CK.quadPanel(car, "Accent", "side", V2(-2.4, 3.9), V2(2.4, 3.9), V2(2.0, 3.2), V2(-2.4, 3.2), 0.02, 12, 2, 52)
		doors(car, -2.4, 2.0, 1.9, 4.5)
		CK.line(car, "Trim", "top", { V2(0, -7.5), V2(3.0, -7.3), V2(3.2, -3.5) }, 0.055)
		skirt(car, -2.7, 2.5, 1.2, 0.5, 0.2)
		mirrors(car, -2.2, 5.2, 3.75, "Trim")
		exhaust(car, 2.7, 1.8, 0.18)
		CK.interior(car, { x = 1.65, seatZ = 0.3, dashZ = -2.0, y = 3.4 })
	end,
}

-- Bucket truck: lockers along the sides and an arm that lifts a person up to a stoplight
Specs.Lifter = {
	id = "Lifter",
	L = 23.4,
	floor = 3.1,
	bar = V3(0, 7.32, -1.4),
	-- where the arm turns, seen from the road under the middle of the truck
	boom = { pivot = V3(0, 7.1, 3.0), reach = 9.4 },
	wheel = { r = 1.75, w = 1.35, zf = -7.5, zr = 6.8, style = "steel", lift = 0.08, rim = 0.6, arch = 1.12 },
	top = { { -11.7, 3.9 }, { -11.2, 4.25 }, { -7, 4.5 }, { -5, 4.6 }, { 0, 4.6 }, { 2.4, 4.3 }, { 11.7, 4.3 } },
	sh = { { -11.7, 3.8 }, { -11.1, 4.15 }, { -7, 4.45 }, { 0, 4.5 }, { 2.4, 4.24 }, { 11.7, 4.24 } },
	bot = { { -11.7, 1.6 }, { -10, 1.35 }, { -3, 1.25 }, { 3, 1.25 }, { 9.8, 1.4 }, { 11.7, 1.6 } },
	half = { { -11.7, 4.0 }, { -10.2, 4.2 }, { 0, 4.2 }, { 11.7, 4.2 } },
	bowF = 0.4,
	bowR = 0.06,
	flare = 0.2,
	edge = 0.16,
	bulge = 0.05,
	tuck = 0.12,
	cabin = { z0 = -5.6, z3 = 1.4, cutB = 1.1, wr = 3.3, square = 0.7, bowF = 0.45, bowR = 0.05, br = 0.9, roof = { { -5.6, 4.54 }, { -4.5, 5.8 }, { -3.5, 6.7 }, { -1.8, 6.95 }, { 0.3, 6.9 }, { 1.05, 6.4 }, { 1.4, 4.6 } } },
	details = function(car)
		shell(car, { r1 = 0.33, r2 = 0.86, pillar = { 0.84, 0.04 }, posts = {} })
		black(car, "front", V2(0, 3.75), V2(2.2, 3.72), V2(2.1, 2.5), V2(0, 2.5), 10, 31)
		for k = 0, 2 do
			CK.quadPanel(car, "Body", "front", V2(0, 3.58 - k * 0.36), V2(2.0, 3.56 - k * 0.36), V2(2.0, 3.4 - k * 0.36), V2(0, 3.42 - k * 0.36), 0.09, 8, 1, 36, 0.05)
		end
		Lamp.unit(car, { view = "frontCorner", out = { V2(2.0, 3.72), V2(3.58, 3.72), V2(3.5, 2.5), V2(2.05, 2.5) }, depth = 0.42, proj = { { 2.45, 3.32, 0.21 }, { 2.45, 2.84, 0.21 } }, strips = { { { V2(2.85, 3.62), V2(2.13, 3.62), V2(2.13, 2.6), V2(2.85, 2.6) }, 0.045, "LightD" } }, amber = { V2(3.24, 3.58), V2(3.2, 2.64) }, amberR = 0.08 })
		CK.quadPanel(car, "Metal", "front", V2(0, 2.2), V2(4.0, 2.15), V2(3.9, 1.5), V2(0, 1.5), 0.24, 14, 1, 37, 0.4)
		-- lockers with shut lines and handles
		local body, trim, metal, acc = CK.layer(car, "Body"), CK.layer(car, "Trim"), CK.layer(car, "Metal"), CK.layer(car, "Accent")
		Kit.box(body, CFrame.new(3.35, 5.3, 7.2), V3(1.7, 2.2, 8.4), 0.12, 50)
		for k = 0, 3 do
			local z = 4.05 + k * 2.1
			Kit.box(trim, CFrame.new(4.21, 5.3, z - 0.95), V3(0.02, 1.9, 0.07), 0, 51)
			Kit.box(metal, CFrame.new(4.24, 5.35, z + 0.7), V3(0.08, 0.12, 0.42), 0.03, 52)
		end
		Kit.box(acc, CFrame.new(4.215, 4.62, 7.2), V3(0.03, 0.5, 8.0), 0, 53)
		CK.quadPanel(car, "Accent", "side", V2(-4.9, 3.4), V2(4.2, 3.4), V2(4.2, 2.8), V2(-4.9, 2.8), 0.03, 12, 1, 45)
		Lamp.unit(car, { view = "rear", rear = true, out = { V2(3.12, 3.92), V2(3.96, 3.92), V2(3.92, 2.14), V2(3.12, 2.14) }, leds = { { V2(3.54, 3.64), V2(3.53, 3.2), 2, 0.52, 0.3 } }, amber = { V2(3.3, 2.82), V2(3.78, 2.82) }, amberR = 0.09, white = { V2(3.3, 2.44), V2(3.76, 2.44) } })
		CK.quadPanel(car, "Metal", "rear", V2(0, 1.95), V2(4.1, 1.95), V2(4.0, 1.4), V2(0, 1.4), 0.3, 12, 1, 40, 0.3)
		for k = 0, 2 do
			CK.quadPanel(car, k % 2 == 0 and "LightA" or "Trim", "rear", V2(0, 3.9 - k * 0.4), V2(2.8, 3.9 - k * 0.4), V2(2.8, 3.62 - k * 0.4), V2(0, 3.62 - k * 0.4), 0.05, 6, 1, 48)
		end
		plate(car, 2.45)
		doors(car, -4.6, 0.8, 1.7, 4.4)
		mirrors(car, -4.3, 5.1, 3.95, "Trim")
		-- turret, then the arm itself in three pieces that move on their own
		Kit.cylinder(trim, CFrame.new(0, 4.6, 3.0), 1.3, 0.7, 18, 0.1, nil, 54)
		Kit.box(acc, CFrame.new(0.4, 5.9, 3.0), V3(0.8, 2.2, 1.5), 0.12, 55)
		local p = car.spec.boom.pivot
		local outer, inner, bucket = CK.layer(car, "Boom"), CK.layer(car, "Boom2"), CK.layer(car, "Bucket")
		for _, m in { outer, inner, bucket } do
			m.whole = true
		end
		Kit.box(outer, CFrame.new(p + V3(0, 0, 3.9)), V3(0.95, 1.0, 9.0), 0.12, 1)
		Kit.cylinder(outer, CFrame.new(p) * CFrame.Angles(0, 0, math.pi / 2), 0.62, 1.7, 16, 0.08, nil, 2)
		Kit.box(inner, CFrame.new(p + V3(0, 0, 4.6)), V3(0.66, 0.7, 9.2), 0.08, 1)
		local b = CFrame.new(p + V3(0, -0.9, 10.4))
		for _, s in { { 0, 0, -1.05, 2.3, 0.14 }, { 0, 0, 1.05, 2.3, 0.14 }, { -1.08, 0, 0, 0.14, 2.24 }, { 1.08, 0, 0, 0.14, 2.24 } } do
			Kit.box(bucket, b * CFrame.new(s[1], 0, s[3]), V3(s[4], 2.4, s[5]), 0.04, 1)
			Kit.box(bucket, b * CFrame.new(s[1], 1.24, s[3]), V3(s[4] + 0.16, 0.2, s[5] + 0.16), 0.06, 2)
		end
		Kit.box(bucket, b * CFrame.new(0, -1.15, 0), V3(2.2, 0.14, 2.2), 0.03, 1)
		CK.interior(car, { x = 1.8, seatZ = -1.6, dashZ = -4.2, y = 3.4 })
	end,
}

-- Supply truck with a canvas back, for air drops far away from any road
Specs.Nomad = {
	id = "Nomad",
	L = 24,
	floor = 3.9,
	bar = V3(0, 8.25, -3.6),
	wheel = { r = 2.3, w = 1.65, zf = -7.3, zr = 6.6, style = "offroad", lift = 0.25, rim = 0.52, arch = 1.12 },
	top = { { -12, 4.9 }, { -11.6, 5.3 }, { -8, 5.5 }, { -6.6, 5.55 }, { 0, 5.55 }, { 12, 5.2 } },
	sh = { { -12, 4.8 }, { -11.5, 5.2 }, { -8, 5.45 }, { 0, 5.45 }, { 12, 5.14 } },
	bot = { { -12, 2.5 }, { -10.4, 2.0 }, { -3, 1.8 }, { 3, 1.8 }, { 10, 2.0 }, { 12, 2.4 } },
	half = { { -12, 4.2 }, { -10.6, 4.5 }, { 0, 4.5 }, { 12, 4.5 } },
	bowF = 0.35,
	bowR = 0.05,
	leanF = { { 2.4, 0.4 }, { 3.4, 0 }, { 5.2, 0.2 } },
	flare = 0.16,
	edge = 0.14,
	bulge = 0.02,
	tuck = 0.2,
	bed = { z1 = 0.4, z2 = 11.4, y = 4.3 },
	cabin = { z0 = -7.2, z3 = -0.6, cutB = -0.9, wr = 3.6, square = 0.78, bowF = 0.35, bowR = 0.05, br = 0.9, roof = { { -7.2, 5.5 }, { -6.4, 6.6 }, { -5.6, 7.5 }, { -4.4, 7.8 }, { -1.6, 7.8 }, { -0.95, 7.2 }, { -0.6, 5.6 } } },
	details = function(car)
		shell(car, { r1 = 0.3, r2 = 0.88, pillar = { 0.86, 0.03 }, posts = {} })
		local trim, metal, acc = CK.layer(car, "Trim"), CK.layer(car, "Metal"), CK.layer(car, "Accent")
		black(car, "front", V2(0, 4.75), V2(2.4, 4.73), V2(2.3, 3.4), V2(0, 3.4), 10, 31)
		fins(car, "Body", "front", { 0.3, 0.86, 1.42, 1.98 }, 3.5, 4.66, 0.3, 0.1)
		Lamp.unit(car, { view = "front", out = { V2(2.66, 4.75), V2(4.0, 4.72), V2(3.96, 3.5), V2(2.66, 3.5) }, bezel = "Body", lip = 0.1, depth = 0.45, refl = { { 3.3, 4.22, 0.34 } }, amber = { V2(2.95, 3.66), V2(3.68, 3.66) }, amberR = 0.08 })
		CK.quadPanel(car, "Trim", "front", V2(0, 3.1), V2(4.2, 3.05), V2(4.0, 2.4), V2(0, 2.4), 0.35, 14, 2, 37, 0.6)
		Kit.tube(trim, { V3(0, 5.3, -12.9), V3(2.5, 5.3, -12.85), V3(2.8, 5.0, -12.8), V3(2.8, 2.9, -12.7) }, 0.15, 8, 41)
		-- canvas on hoops
		local arch = {}
		for i = 0, 12 do
			local z = 0.5 + i * 0.9
			arch[i + 1] = {}
			local fat = i % 3 == 0 and 0.08 or -0.03
			for k = 0, 8 do
				local a = k / 8 * math.pi / 2
				arch[i + 1][k + 1] = V3(math.sin(a) ^ 0.6 * (4.35 + fat), 6.6 + math.cos(a) ^ 0.7 * (3.1 + fat), z)
			end
			arch[i + 1][10] = V3(4.36 + fat, 5.3, z)
		end
		Kit.grid(acc, arch, 60, false)
		Kit.grid(acc, arch, 61, true)
		for _, z in { 0.55, 11.25 } do
			local face = {}
			for k = 1, 10 do
				local p = arch[1][k]
				face[k] = { V3(0, 5.3, z), V3(p.X, p.Y, z) }
			end
			Kit.grid(acc, face, 62, true)
			Kit.grid(acc, face, 63, false)
		end
		Kit.box(CK.layer(car, "Metal"), CFrame.new(4.4, 7.4, 6.0), V3(0.06, 1.7, 0.5), 0, 64)
		Kit.box(CK.layer(car, "Metal"), CFrame.new(4.4, 7.4, 6.0), V3(0.06, 0.5, 1.7), 0, 64)
		Lamp.unit(car, { view = "rear", rear = true, out = { V2(3.4, 4.85), V2(4.25, 4.85), V2(4.2, 3.3), V2(3.4, 3.3) }, leds = { { V2(3.82, 4.58), V2(3.82, 4.2), 2, 0.5, 0.26 } }, amber = { V2(3.6, 3.88), V2(4.05, 3.88) }, amberR = 0.09, white = { V2(3.6, 3.56), V2(4.02, 3.56) } })
		CK.quadPanel(car, "Trim", "rear", V2(0, 2.9), V2(4.2, 2.9), V2(4.0, 2.3), V2(0, 2.3), 0.2, 12, 1, 40, 0.3)
		Kit.cylinder(trim, CFrame.new(0, 8.55, -2.8) * CFrame.Angles(0, 0, 0), 1.5, 0.8, 20, 0.2, nil, 44)
		Kit.cylinder(metal, CFrame.new(3.9, 3.0, -0.6) * CFrame.Angles(math.pi / 2, 0, 0), 0.75, 3.4, 16, 0.12, nil, 45)
		plate(car, 3.9)
		doors(car, -4.6, -1.4, 2.4, 5.4)
		skirt(car, -4.2, -2.0, 1.7, 0.4, 0.2)
		mirrors(car, -5.9, 6.3, 4.25, "Trim")
		CK.interior(car, { x = 1.9, seatZ = -3.4, dashZ = -5.9, y = 4.2 })
	end,
}

-- how heavy each car is, in Roblox units
Specs.mass = { Kitsune = 1350, Pocket = 1100, Regent = 1700, Grit = 2100, Takt = 1600, Warden = 2300, Vandal = 1750, Widowmaker = 1800, Slab = 2700, Raiju = 1600, Tangent = 1450, Hush = 2000, Falce = 1400, Notturna = 1300, Bulwark = 4200, Parcel = 2400, Hauler = 3200, Engine = 6000, Medic = 3000, Dune = 2000, Lifter = 3600, Nomad = 4400 }

-- Police colours: white doors and roof over the base paint, plus a stripe
local patrol = {
	Regent = { z1 = -2.7, z2 = 3.95, y0 = 1.25, y1 = 3.12, roof = { 0.26, 0.72 }, bar = V3(0, 5.36, 1.0) },
	Warden = { z1 = -2.95, z2 = 3.6, y0 = 1.6, y1 = 4.05, roof = { 0.19, 0.92 }, bar = V3(0, 6.85, -0.7) },
	Takt = { z1 = -2.8, z2 = 3.8, y0 = 1.15, y1 = 3.12, roof = { 0.28, 0.65 }, bar = V3(0, 5.22, 0.7) },
	Vandal = { z1 = -1.6, z2 = 3.0, y0 = 1.2, y1 = 3.12, roof = { 0.27, 0.58 }, bar = V3(0, 5.06, 1.3) },
	Falce = { z1 = -3.2, z2 = 0.5, y0 = 1.0, y1 = 2.72, roof = { 0.37, 0.64 }, bar = V3(0, 4.46, 0.2) },
}
Specs.patrol = patrol

function Specs.model(id)
	local spec = Specs[id]
	local car = CK.body(spec)
	CK.cabin(car, spec.cabin)
	CK.views(car)
	spec.details(car)
	local p = patrol[id]
	if p then
		CK.quadPanel(car, "Livery", "side", V2(p.z1, p.y1), V2(p.z2, p.y1), V2(p.z2, p.y0), V2(p.z1, p.y0), 0.004, 12, 5, 95)
		CK.cabPanel(car, "Livery", p.roof[1] + 0.01, p.roof[2] - 0.01, 0, 0.5, 0.05, 8, 5)
	end
	return car
end

function Specs.make(id, cf, publish)
	local car = Specs.model(id)
	return CK.assemble(car, cf, publish), car
end

return Specs
