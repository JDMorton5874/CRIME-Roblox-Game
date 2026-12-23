--[[
	CarKit: turns a car description (side profile, plan shape, cabin, details) into meshes.
	The front of a car faces -Z, y = 0 is the road, and only the right half is modelled then mirrored.
]]
local Kit = require(script.Parent.MeshKit)

local CarKit = {}
local V2, V3 = Vector2.new, Vector3.new

-- Smooth curve through {x, y} points that never overshoots them
function CarKit.curve(pts: { { number } }): (number) -> number
	local n = #pts
	local d, slope = {}, {}
	for i = 1, n - 1 do
		d[i] = (pts[i + 1][2] - pts[i][2]) / (pts[i + 1][1] - pts[i][1])
	end
	for i = 1, n do
		if i == 1 then
			slope[i] = d[1] or 0
		elseif i == n then
			slope[i] = d[n - 1] or 0
		elseif d[i - 1] * d[i] <= 0 then
			slope[i] = 0
		else
			slope[i] = 2 * d[i - 1] * d[i] / (d[i - 1] + d[i])
		end
	end
	return function(x)
		if x <= pts[1][1] then
			return pts[1][2]
		elseif x >= pts[n][1] then
			return pts[n][2]
		end
		local i = 1
		while x > pts[i + 1][1] do
			i += 1
		end
		local h = pts[i + 1][1] - pts[i][1]
		local t = (x - pts[i][1]) / h
		local t2, t3 = t * t, t * t * t
		return (2 * t3 - 3 * t2 + 1) * pts[i][2] + (t3 - 2 * t2 + t) * h * slope[i] + (-2 * t3 + 3 * t2) * pts[i + 1][2] + (t3 - t2) * h * slope[i + 1]
	end
end

local function smooth(a, b, x)
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function mix(a, b, t)
	return a + (b - a) * t
end

-- ------------------------------------------------------------------ body

function CarKit.body(spec)
	local HL = spec.L / 2
	local top, sh, bot, half = CarKit.curve(spec.top), CarKit.curve(spec.sh), CarKit.curve(spec.bot), CarKit.curve(spec.half)
	local wh = spec.wheel
	local Ra = wh.r * (wh.arch or 1.11)
	local yc = wh.r + (wh.lift or 0)
	local bulge, tuck, flare = spec.bulge or 0.1, spec.tuck or 0.3, spec.flare or 0.12
	local sd = spec.edge or 0.24
	local W = 0
	for _, p in spec.half do
		W = math.max(W, p[2])
	end

	local st = {}
	local function add(z, arch)
		table.insert(st, { z = z, arch = arch })
	end
	local function inArch(z)
		for _, zw in { wh.zf, wh.zr } do
			if z > zw - Ra - 0.02 and z < zw + Ra + 0.02 then
				return true
			end
		end
		return false
	end
	local count = math.ceil(spec.L / 0.62)
	for i = 0, count do
		local z = -HL + 0.42 + (spec.L - 0.84) * i / count
		if not inArch(z) then
			add(z)
		end
	end
	for _, zw in { wh.zf, wh.zr } do
		add(zw - Ra - 0.001)
		add(zw + Ra + 0.001)
		for k = 0, 12 do
			add(zw - Ra * math.cos(math.rad(k * 15)), zw)
		end
	end
	table.sort(st, function(a, b)
		return a.z < b.z
	end)

	local bowF, bowR = spec.bowF or 1.0, spec.bowR or 0.7
	local leanF = spec.leanF and CarKit.curve(spec.leanF) or function()
		return 0
	end
	local leanR = spec.leanR and CarKit.curve(spec.leanR) or function()
		return 0
	end
	local reachF, reachR = spec.reachF or 3.4, spec.reachR or 3.0
	local function bend(p: Vector3): Vector3
		local kf = 1 - smooth(-HL, -HL + reachF, p.Z)
		local kr = smooth(HL - reachR, HL, p.Z)
		local r = math.min(math.abs(p.X) / W, 1.05)
		local z = p.Z + kf * (bowF * r ^ 2.3 + leanF(p.Y)) - kr * (bowR * r ^ 2.3 + leanR(p.Y))
		return V3(p.X, p.Y, z)
	end

	local function section(z, arch, shrink)
		local s = shrink or 0
		local T, S, B, w = top(z), sh(z), bot(z), half(z)
		local near = 0
		for _, zw in { wh.zf, wh.zr } do
			near = math.max(near, math.exp(-(((z - zw) / (Ra * 1.12)) ^ 4)))
		end
		local f = flare * near
		if arch then
			local q = Ra * Ra - (z - arch) ^ 2
			B = yc + math.sqrt(math.max(q, 0))
			B = math.min(B, S - sd - 0.1)
		end
		T -= s * 0.17
		S -= s * 0.17
		B += s * 0.1
		w -= s * 0.17
		local tk = tuck * (1 - near)
		local e = S - sd
		local function y(t)
			return mix(e, B, t)
		end
		local blg = bulge * (1 - near * 0.6) + f
		return {
			V3(0, T, z),
			V3(0.28 * w, mix(T, S, 0.05), z),
			V3(0.55 * w, mix(T, S, 0.22), z),
			V3(0.77 * w, mix(T, S, 0.52), z),
			V3(0.905 * w, mix(T, S, 0.84), z),
			V3(0.972 * w, S, z),
			V3(w + f * 0.5, e, z),
			V3(w + blg * 0.75, y(0.2), z),
			V3(w + blg, y(0.42), z),
			V3(w + blg * 0.7, y(0.66), z),
			V3(w + f - tk * 0.35, y(0.88), z),
			V3(w + f * 0.9 - tk, B, z),
		}
	end

	local rows = {}
	table.insert(rows, section(-HL, nil, 1))
	table.insert(rows, section(-HL + 0.14, nil, 0.36))
	for _, s in st do
		table.insert(rows, section(s.z, s.arch))
	end
	table.insert(rows, section(HL - 0.14, nil, 0.36))
	table.insert(rows, section(HL, nil, 1))

	local m = Kit.new("Body")
	local bent = {}
	for i, row in rows do
		bent[i] = {}
		for j, p in row do
			bent[i][j] = bend(p)
		end
	end
	-- the top is left open under the glass so you can see into the cabin
	local c = spec.cabin
	local cutA, cutB = c and (c.cutA or c.z0 + 0.9) or 1, c and (c.cutB or c.z3 - 0.9) or 0
	local bed = spec.bed
	Kit.grid(m, bent, 1, true, nil, function(i, j)
		local a, b = rows[i][1].Z, rows[i + 1][1].Z
		return j <= 4 and ((a > cutA and b < cutB) or (bed ~= nil and a >= bed.z1 and b <= bed.z2))
	end)

	-- close the nose and tail
	for e = 1, 2 do
		local src = e == 1 and rows[1] or rows[#rows]
		local cap = {}
		for i, p in src do
			cap[i] = {}
			for c = 0, 8 do
				cap[i][c + 1] = bend(V3(p.X * c / 8, p.Y, p.Z))
			end
		end
		Kit.grid(m, cap, 1, e == 2)
	end

	local car = {
		spec = spec,
		HL = HL,
		W = W,
		Ra = Ra,
		yc = yc,
		top = top,
		sh = sh,
		bot = bot,
		half = half,
		bend = bend,
		layers = { Body = m },
	}

	-- wheel wells and floor, always black
	local trim = CarKit.layer(car, "Trim")
	for _, zw in { wh.zf, wh.zr } do
		local well = {}
		for k = 0, 12 do
			local z = zw - Ra * math.cos(math.rad(k * 15))
			local sec = section(z, zw)
			local edge = bend(sec[#sec])
			table.insert(well, { edge, V3(edge.X - 1.5, edge.Y, edge.Z) })
		end
		table.insert(well, 1, { V3(well[1][1].X, bot(zw - Ra), well[1][1].Z), V3(well[1][2].X, bot(zw - Ra), well[1][2].Z) })
		table.insert(well, { V3(well[#well][1].X, bot(zw + Ra), well[#well][1].Z), V3(well[#well][2].X, bot(zw + Ra), well[#well][2].Z) })
		Kit.grid(trim, well, 3, true)
	end
	local inner = W - 1.45
	local floorTop = spec.floor or 2.5
	-- the tub is shorter in front on low-nosed cars so it stays inside the body
	local low = math.max(0.5, bot(0) - 0.05)
	local za, zb = -HL + (spec.tubF or 1.3), HL - (spec.tubR or 1.3)
	Kit.box(trim, CFrame.new(inner / 2, (low + floorTop) / 2, (za + zb) / 2), V3(inner, floorTop - low, zb - za), 0.1, 4)
	if bed then
		-- load bed: floor and walls
		local bw = half((bed.z1 + bed.z2) / 2) * 0.9
		local zc, zl = (bed.z1 + bed.z2) / 2, bed.z2 - bed.z1
		Kit.box(trim, CFrame.new(bw / 2, bed.y, zc), V3(bw, 0.2, zl), 0, 5)
		local wy = (bed.y + top(zc)) / 2
		local wh2 = top(zc) - bed.y
		Kit.box(trim, CFrame.new(bw + 0.05, wy, zc), V3(0.1, wh2, zl), 0, 6)
		Kit.box(trim, CFrame.new(bw / 2, wy, bed.z1), V3(bw, wh2, 0.1), 0, 6)
		Kit.box(trim, CFrame.new(bw / 2, wy, bed.z2), V3(bw, wh2, 0.1), 0, 6)
	end
	return car
end

function CarKit.layer(car, name)
	if not car.layers[name] then
		car.layers[name] = Kit.new(name)
	end
	return car.layers[name]
end

-- ----------------------------------------------------------------- cabin

-- c: z0 cowl, z3 tail of the glass, roof = {{z, y}}, wb half width at the belt, wr at the roof
function CarKit.cabin(car, c)
	local roof = CarKit.curve(c.roof)
	local belt = c.belt and CarKit.curve(c.belt) or function(z)
		return math.min(car.top(z), car.sh(z)) - 0.04
	end
	local wbF = type(c.wb) == "table" and CarKit.curve(c.wb) or function(z)
		return car.half(z) * (c.wb or 0.93)
	end
	local hmax = 0
	for _, p in c.roof do
		hmax = math.max(hmax, p[2] - belt(p[1]))
	end
	local z0, z3 = c.z0, c.z3
	local bowF, bowR = c.bowF or 0.9, c.bowR or 0.7
	local NU = 26
	local square = c.square or 0
	local xs = { 0, mix(0.35, 0.4, square), mix(0.68, 0.76, square), mix(0.88, 0.94, square), mix(0.975, 0.995, square) }
	local ys = { 0, mix(0.02, 0.005, square), mix(0.075, 0.03, square), mix(0.17, 0.085, square), mix(0.3, 0.2, square) }
	local function pt(u, j)
		local z = mix(z0, z3, u)
		local R, Bt = roof(z), belt(z)
		local h = math.max(R - Bt, 0)
		local wb = wbF(z)
		local wr = mix(wb, c.wr, h / hmax)
		local x, y
		if j <= 5 then
			x, y = xs[j] * wr, R - ys[j] * h
		else
			local t = (j - 5) / 3
			x = mix(xs[5] * wr, wb, t ^ 1.15)
			y = mix(R - ys[5] * h, Bt, t)
		end
		local r = math.min(math.abs(x) / wb, 1)
		local kf = 1 - smooth(0, c.bf or 0.42, u)
		local kr = smooth(c.br or 0.6, 1, u)
		return V3(x, y, z + kf * bowF * r ^ 2 - kr * bowR * r ^ 2)
	end
	local rows = {}
	for i = 0, NU do
		rows[i + 1] = {}
		for j = 1, 8 do
			rows[i + 1][j] = pt(i / NU, j)
		end
	end
	local glass = CarKit.layer(car, "Glass")
	Kit.grid(glass, rows, 1, true)

	-- surface lookup: u runs front to back, v from the roof centre (0) to the belt (1)
	local function surf(u, v)
		local function at(uu, vv)
			local j = math.clamp(vv, 0, 1) * 7 + 1
			local j0 = math.min(math.floor(j), 7)
			return pt(math.clamp(uu, 0, 1), j0):Lerp(pt(math.clamp(uu, 0, 1), j0 + 1), j - j0)
		end
		local p = at(u, v)
		local du = at(math.min(u + 0.01, 1), v) - at(math.max(u - 0.01, 0), v)
		local dv = at(u, math.min(v + 0.02, 1)) - at(u, math.max(v - 0.02, 0))
		local n = du:Cross(dv)
		n = n.Magnitude > 1e-6 and n.Unit or V3(0, 1, 0)
		if n.Y < -0.2 then
			n = -n
		end
		return p, n
	end
	car.cab = surf
	car.cabSpec = c
	return car
end

-- Panel lying on the cabin surface. u0 and u1 may be functions of v (0..1 inside the panel).
function CarKit.cabPanel(car, layer, u0, u1, v0, v1, off, nu, nv, g)
	local m = CarKit.layer(car, layer)
	local function val(f, t)
		return type(f) == "function" and f(t) or f
	end
	local rows = {}
	nu, nv = nu or 10, nv or 4
	for i = 0, nu do
		rows[i + 1] = {}
		for j = 0, nv do
			local tv = j / nv
			local tu = i / nu
			local v = mix(val(v0, tu), val(v1, tu), tv)
			local p, n = car.cab(mix(val(u0, tv), val(u1, tv), tu), v)
			rows[i + 1][j + 1] = p + n * off
		end
	end
	Kit.grid(m, rows, g or 20, true)
end

-- --------------------------------------------------- details on the body

-- A view looks at the car from one side. Points are given in that view and land on the paint.
function CarKit.views(car)
	local cast = Kit.caster(car.layers.Body)
	local HL, W = car.HL, car.W
	local axes = {}
	local function make(origin, u, v, dir, side)
		table.insert(axes, { origin = origin, u = u, v = v, dir = dir })
		return function(p: Vector2, off: number): Vector3?
			local o = origin + u * p.X + v * p.Y
			local hit = cast(o, dir * 40)
			if side then
				-- under the bumper the ray flies through the car: look a little higher and drop back down
				local up = 0
				while (not hit or hit.Z * side < 1) and up < 1.6 do
					up += 0.08
					hit = cast(o + v * up, dir * 40)
				end
				if hit and up > 0 then
					hit -= v * up
				end
			end
			return hit and hit - dir * off or nil
		end
	end
	local X, Y, Z = V3(1, 0, 0), V3(0, 1, 0), V3(0, 0, 1)
	local function yaw(deg, front)
		local a = math.rad(deg)
		local s = front and 1 or -1
		local dir = V3(-math.sin(a), 0, s * math.cos(a))
		local u = V3(math.cos(a), 0, s * math.sin(a))
		local centre = V3(0, 0, front and -HL or HL)
		return make(centre - dir * 14, u, Y, dir, front and -1 or 1)
	end
	local front = make(V3(0, 0, -HL - 6), X, Y, Z, -1)
	local rear = make(V3(0, 0, HL + 6), X, Y, -Z, 1)
	local side = make(V3(W + 6, 0, 0), Z, Y, -X)
	local top = make(V3(0, 12, 0), X, Z, -Y)
	local frontCorner = yaw(38, true)
	local rearCorner = yaw(38, false)
	car.view = { front = front, rear = rear, side = side, top = top, frontCorner = frontCorner, rearCorner = rearCorner }
	car.axes = { front = axes[1], rear = axes[2], side = axes[3], top = axes[4], frontCorner = axes[5], rearCorner = axes[6] }
	-- which way round the triangles go in each view
	car.flip = { front = true, rear = false, side = true, top = false, frontCorner = true, rearCorner = false }
	return car
end

-- Panel between an upper and a lower edge (same number of points), pressed onto the body
function CarKit.panel(car, layer, view, upper, lower, off, rows, g, skirt)
	local m = CarKit.layer(car, layer)
	local f = car.view[view]
	-- add points until the panel follows the curve of the body closely
	local up2, lo2, tall = {}, {}, 0
	for i = 1, #upper do
		tall = math.max(tall, (upper[i] - lower[i]).Magnitude)
		if i < #upper then
			local gap = math.max((upper[i + 1] - upper[i]).Magnitude, (lower[i + 1] - lower[i]).Magnitude)
			local steps = math.clamp(math.ceil(gap / 0.34), 1, 12)
			for s = 0, steps - 1 do
				table.insert(up2, upper[i]:Lerp(upper[i + 1], s / steps))
				table.insert(lo2, lower[i]:Lerp(lower[i + 1], s / steps))
			end
		end
	end
	table.insert(up2, upper[#upper])
	table.insert(lo2, lower[#lower])
	upper, lower = up2, lo2
	local n = math.max(rows or 1, math.min(math.ceil(tall / 0.34), 10))
	local grid = {}
	for i = 1, #upper do
		grid[i] = {}
		for r = 0, n do
			local q = upper[i]:Lerp(lower[i], r / n)
			-- the exact middle of the half model has no surface to land on, so look right next to it
			local middle = q.X < 0.004 and view ~= "side"
			local p = f(middle and V2(0.004, q.Y) or q, (off or 0.03) + 0.018)
			if middle and p then
				p = V3(0, p.Y, p.Z)
			end
			if not p then
				warn("panel misses the body", car.spec.id, layer, view, upper[i], lower[i])
				return false
			end
			grid[i][r + 1] = p
		end
	end
	local flip = car.flip[view]
	Kit.grid(m, grid, g or 30, flip)
	if skirt then
		-- thin edge so the panel looks solid
		local ring, inner = {}, {}
		for i = 1, #grid do
			table.insert(ring, grid[i][1])
		end
		for r = 2, n + 1 do
			table.insert(ring, grid[#grid][r])
		end
		for i = #grid - 1, 1, -1 do
			table.insert(ring, grid[i][n + 1])
		end
		for r = n, 1, -1 do
			table.insert(ring, grid[1][r])
		end
		local back = ({ front = V3(0, 0, 1), rear = V3(0, 0, -1), side = V3(-1, 0, 0), top = V3(0, -1, 0), frontCorner = V3(-0.6, 0, 0.8), rearCorner = V3(-0.6, 0, -0.8) })[view]
		for i, p in ring do
			inner[i] = p + back * skirt
		end
		local strip = {}
		for i = 1, #ring do
			strip[i] = { ring[i], inner[i] }
		end
		Kit.grid(m, strip, (g or 30) + 1, not flip)
	end
	return true
end

-- Quick four-sided panel with straight edges and extra points along its length
function CarKit.quadPanel(car, layer, view, a, b, c, d, off, cols, rows, g, skirt)
	local up, lo = {}, {}
	for i = 0, cols do
		table.insert(up, a:Lerp(b, i / cols))
		table.insert(lo, d:Lerp(c, i / cols))
	end
	return CarKit.panel(car, layer, view, up, lo, off, rows, g, skirt)
end

-- Thin line drawn on the body, used for doors, bonnets and shut lines
function CarKit.line(car, layer, view, pts, width, off, g)
	local dense = {}
	for i = 1, #pts - 1 do
		local steps = math.max(1, math.ceil((pts[i + 1] - pts[i]).Magnitude / 0.45))
		for s = 0, steps - 1 do
			table.insert(dense, pts[i]:Lerp(pts[i + 1], s / steps))
		end
	end
	table.insert(dense, pts[#pts])
	local up, lo = {}, {}
	for i, p in dense do
		local t = ((dense[i + 1] or p) - (dense[i - 1] or p)).Unit
		local n = V2(-t.Y, t.X) * width / 2
		up[i], lo[i] = p + n, p - n
	end
	return CarKit.panel(car, layer, view, up, lo, off or 0.015, 1, g or 40)
end

-- -------------------------------------------------------------- assembly

-- Seats, dash and steering wheel. The body floor hides everything below y = 2.5.
function CarKit.interior(car, o)
	local m = CarKit.layer(car, "Cabin")
	m.whole = true -- not mirrored
	local base = o.y or 2.35
	car.seat = { x = o.x, y = base - 1.75, z = o.seatZ - 0.35 }
	for _, sx in { -1, 1 } do
		for r = 1, o.rows or 1 do
			local z = o.seatZ + (r - 1) * (o.rowGap or 3.3)
			Kit.box(m, CFrame.new(sx * o.x, base + 0.62, z + 0.62) * CFrame.Angles(math.rad(12), 0, 0), V3(1.55, 1.9, 0.42), 0.16, 1)
			Kit.box(m, CFrame.new(sx * o.x, base + 1.72, z + 0.86) * CFrame.Angles(math.rad(8), 0, 0), V3(0.8, 0.5, 0.3), 0.12, 1)
		end
	end
	Kit.box(m, CFrame.new(0, base + 0.35, o.dashZ), V3(o.x * 2 + 2.2, 0.75, 1.0), 0.2, 2)
	local wheelCf = CFrame.new(-o.x, base + 0.72, o.dashZ + 0.95) * CFrame.Angles(math.rad(-68), 0, 0)
	local ring = {}
	for k = 0, 18 do
		local a = k / 18 * math.pi * 2
		ring[k + 1] = wheelCf * V3(math.cos(a) * 0.56, 0, math.sin(a) * 0.56)
	end
	Kit.tube(m, ring, 0.07, 6, 3)
	Kit.box(m, wheelCf, V3(1.0, 0.08, 0.16), 0.03, 3)
	Kit.box(m, wheelCf * CFrame.new(0, 0, 0.26), V3(0.16, 0.08, 0.5), 0.03, 3)
end

-- z of the body surface seen from behind (or in front) at x, y
function CarKit.surfaceZ(car, view, x, y)
	local p = car.view[view](V2(x, y), 0)
	return p and p.Z or (view == "rear" and car.HL or -car.HL)
end

CarKit.look = {
	Body = { Color = Color3.fromRGB(200, 34, 26), Material = Enum.Material.SmoothPlastic, MaterialVariant = "PaintGloss" },
	Accent = { Color = Color3.fromRGB(24, 26, 30), Material = Enum.Material.SmoothPlastic, MaterialVariant = "PaintGloss" },
	Glass = { Color = Color3.fromRGB(14, 18, 24), Material = Enum.Material.Glass, Transparency = 0.34, Reflectance = 0.05 },
	Trim = { Color = Color3.fromRGB(17, 18, 20), Material = Enum.Material.SmoothPlastic },
	Metal = { Color = Color3.fromRGB(206, 210, 216), Material = Enum.Material.SmoothPlastic, MaterialVariant = "PaintChrome" },
	Cabin = { Color = Color3.fromRGB(38, 40, 46), Material = Enum.Material.SmoothPlastic },
	LightF = { Color = Color3.fromRGB(236, 244, 255), Material = Enum.Material.Neon },
	LightR = { Color = Color3.fromRGB(255, 34, 28), Material = Enum.Material.Neon },
	LightA = { Color = Color3.fromRGB(255, 160, 30), Material = Enum.Material.Neon },
	LightD = { Color = Color3.fromRGB(236, 244, 255), Material = Enum.Material.Neon },
	LightW = { Color = Color3.fromRGB(206, 210, 214), Material = Enum.Material.SmoothPlastic },
	Blink = { Color = Color3.fromRGB(176, 104, 30), Material = Enum.Material.SmoothPlastic },
	Lens = { Color = Color3.fromRGB(222, 236, 248), Material = Enum.Material.SmoothPlastic, Transparency = 0.8, Reflectance = 0.12, CastShadow = false },
	Boom = { Color = Color3.fromRGB(240, 240, 238), Material = Enum.Material.SmoothPlastic, MaterialVariant = "PaintSatin" },
	Boom2 = { Color = Color3.fromRGB(150, 156, 164), Material = Enum.Material.Metal },
	Bucket = { Color = Color3.fromRGB(246, 190, 40), Material = Enum.Material.SmoothPlastic, MaterialVariant = "PaintSatin" },
	LensR = { Color = Color3.fromRGB(150, 10, 12), Material = Enum.Material.SmoothPlastic, Transparency = 0.5, Reflectance = 0.08, CastShadow = false },
	Tyre = { Color = Color3.fromRGB(20, 20, 22), Material = Enum.Material.SmoothPlastic },
	Rim = { Color = Color3.fromRGB(104, 108, 116), Material = Enum.Material.SmoothPlastic, MaterialVariant = "PaintMetallic" },
	Brake = { Color = Color3.fromRGB(92, 94, 98), Material = Enum.Material.Metal },
}

-- Blinkers are two separate parts, so each side can flash on its own
function CarKit.sides(car)
	local m = car.layers.Blink
	if m then
		car.layers.Blink = nil
		m.name, m.whole = "BlinkR", true
		local left = Kit.append(Kit.new("BlinkL"), m, nil, V3(-1, 1, 1))
		left.whole = true
		car.layers.BlinkR, car.layers.BlinkL = m, left
		CarKit.look.BlinkR, CarKit.look.BlinkL = CarKit.look.Blink, CarKit.look.Blink
	end
end

-- Builds the car as a Model. publish = true makes permanent mesh assets.
function CarKit.assemble(car, cf, publish)
	local model = Instance.new("Model")
	model.Name = car.spec.id
	CarKit.sides(car)
	local tris = 0
	for name, m in car.layers do
		if #m.t > 0 then
			if not m.whole then
				Kit.mirrorX(m)
			end
			local p = Kit.part(m, { cframe = cf, publish = publish, assetName = car.spec.id .. " " .. name, smooth = name == "Body" and 42 or 34, props = CarKit.look[name] })
			tris += #m.t
			p.Parent = model
		end
	end
	local wh = car.spec.wheel
	local tyre, rim, brake = CarKit.wheel(wh.style, wh.r, wh.w, wh.rim)
	local parts = {}
	for _, w in { tyre, rim, brake } do
		tris += #w.t * 4
		parts[w.name] = Kit.part(w, { publish = publish, assetName = car.spec.id .. " " .. w.name, props = CarKit.look[w.name] })
	end
	local x = wh.x or car.W - wh.w / 2 + (car.spec.flare or 0.12) * 0.5
	for _, w in { { "FL", -x, wh.zf, true }, { "FR", x, wh.zf }, { "RL", -x, wh.zr, true }, { "RR", x, wh.zr } } do
		local hub = cf * CFrame.new(w[2], car.yc, w[3]) * (w[4] and CFrame.Angles(0, math.pi, 0) or CFrame.identity)
		local g = Instance.new("Model")
		g.Name = "Wheel" .. w[1]
		for n, p in parts do
			local c = p:Clone()
			c.Name = n
			c.CFrame = hub * CFrame.new(p:GetAttribute("Offset"))
			c.Parent = g
		end
		g.Parent = model
	end
	model:SetAttribute("Tris", tris)
	return model
end

-- ---------------------------------------------------------------- wheels

CarKit.rims = {
	-- each entry draws spokes on the outer face of a unit-radius wheel
	five = { n = 5, w0 = 0.3, w1 = 0.2, depth = 0.1 },
	split = { n = 10, w0 = 0.11, w1 = 0.085, depth = 0.09, pair = true },
	mesh = { n = 14, w0 = 0.07, w1 = 0.06, depth = 0.07, lean = 0.28 },
	turbine = { n = 9, w0 = 0.16, w1 = 0.12, depth = 0.08, lean = 0.5 },
	aero = { n = 6, w0 = 0.46, w1 = 0.62, depth = 0.05 },
	steel = { disc = true },
	offroad = { n = 8, w0 = 0.2, w1 = 0.24, depth = 0.16 },
}

-- Returns tyre and rim meshes. The axle is the X axis and +X is the outside.
function CarKit.wheel(style, r, w, rimRatio)
	local axle = CFrame.Angles(0, 0, -math.pi / 2)
	local rr = r * (rimRatio or 0.72)
	local tyre = Kit.new("Tyre")
	local h = w / 2
	Kit.lathe(tyre, axle, {
		{ rr * 0.96, -h * 0.86 },
		{ rr * 1.04, -h * 0.97 },
		{ mix(rr, r, 0.55), -h * 1.04 },
		{ r * 0.965, -h * 0.9 },
		{ r, -h * 0.68 },
		{ r, h * 0.68 },
		{ r * 0.965, h * 0.9 },
		{ mix(rr, r, 0.55), h * 1.04 },
		{ rr * 1.04, h * 0.97 },
		{ rr * 0.96, h * 0.86 },
	}, 28, 1)
	local rim = Kit.new("Rim")
	local s = CarKit.rims[style]
	-- barrel and lip
	Kit.lathe(rim, axle, { { rr * 1.0, h * 0.9 }, { rr * 0.955, h * 0.95 }, { rr * 0.9, h * 0.82 }, { rr * 0.86, h * 0.3 }, { rr * 0.84, -h * 0.8 } }, 28, 2)
	local function polar(a, rad, x)
		return V3(x, math.cos(a) * rad, math.sin(a) * rad)
	end
	if s.disc then
		Kit.lathe(rim, axle, { { rr * 0.88, h * 0.55 }, { rr * 0.7, h * 0.72 }, { rr * 0.42, h * 0.5 }, { rr * 0.26, h * 0.74 }, { 0.001, h * 0.8 } }, 28, 3)
	else
		local face = h * 0.78
		for i = 0, s.n - 1 do
			local a = i / s.n * math.pi * 2
			if s.pair then
				a += (i % 2 == 0 and 1 or -1) * (math.pi / s.n) * 0.42
			end
			local lean = s.lean or 0
			local ring = {}
			for k = 0, 4 do
				local t = k / 4
				local rad = mix(rr * 0.16, rr * 0.93, t)
				local aa = a + lean * t
				local ww = mix(s.w0, s.w1, t) * rr / 2
				local da = math.min(ww / rad, math.pi / s.n * 0.97)
				local x = face - (1 - (2 * t - 1) ^ 2) * -0.02 - (1 - t) * h * 0.16
				ring[k + 1] = {
					polar(aa - da, rad, x - s.depth * r),
					polar(aa - da, rad, x - 0.03 * r),
					polar(aa - da * 0.7, rad, x),
					polar(aa + da * 0.7, rad, x),
					polar(aa + da, rad, x - 0.03 * r),
					polar(aa + da, rad, x - s.depth * r),
				}
			end
			Kit.grid(rim, ring, 5, true)
		end
		Kit.lathe(rim, axle, { { rr * 0.21, face - h * 0.3 }, { rr * 0.2, face - 0.02 }, { rr * 0.15, face + 0.05 }, { 0.001, face + 0.05 } }, 16, 6)
	end
	local brake = Kit.new("Brake")
	Kit.lathe(brake, axle, { { rr * 0.74, -h * 0.05 }, { rr * 0.74, h * 0.06 }, { 0.001, h * 0.06 } }, 20, 1)
	return tyre, rim, brake
end

return CarKit
