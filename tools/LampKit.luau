--[[
	LampKit: real car lights. A lamp cuts a hole in the bodywork, sinks a housing into it, puts reflectors,
	lenses, light bars and blinkers inside and closes it with a clear cover.
	All positions are {x, y} points in one of the views of CarKit.
]]
local Kit = require(script.Parent.MeshKit)

local V2, V3 = Vector2.new, Vector3.new
local Lamp = {}

local function layer(car, name)
	if not car.layers[name] then
		car.layers[name] = Kit.new(name)
	end
	return car.layers[name]
end

local function turn(a, b, c)
	return (b.X - a.X) * (c.Y - a.Y) - (b.Y - a.Y) * (c.X - a.X)
end

-- outline of a set of points, counter-clockwise
local function hull(list)
	local p = table.clone(list)
	table.sort(p, function(a, b)
		return a.X < b.X or (a.X == b.X and a.Y < b.Y)
	end)
	local function half(from, to, step)
		local h = {}
		for i = from, to, step do
			while #h >= 2 and turn(h[#h - 1], h[#h], p[i]) <= 1e-6 do
				table.remove(h)
			end
			table.insert(h, p[i])
		end
		table.remove(h)
		return h
	end
	local out = half(1, #p, 1)
	for _, q in half(#p, 1, -1) do
		table.insert(out, q)
	end
	return out
end

-- soft corners, then points close enough together to follow the curve of the body
local function soften(poly, r)
	local out = {}
	for i, v in poly do
		local a, b = poly[(i - 2) % #poly + 1] - v, poly[i % #poly + 1] - v
		local pa, pb = v + a.Unit * math.min(r, a.Magnitude * 0.45), v + b.Unit * math.min(r, b.Magnitude * 0.45)
		for s = 0, 3 do
			local t = s / 3
			table.insert(out, pa:Lerp(v, t):Lerp(v:Lerp(pb, t), t))
		end
	end
	local dense = {}
	for i, v in out do
		local n = out[i % #out + 1]
		local steps = math.max(1, math.ceil((n - v).Magnitude / 0.28))
		for s = 0, steps - 1 do
			table.insert(dense, v:Lerp(n, s / steps))
		end
	end
	return dense
end

-- Removes everything inside the outline from the painted surface
local function cut(car, view, poly)
	local ax, f = car.axes[view], car.view[view]
	local lo, hi = poly[1], poly[1]
	for _, p in poly do
		lo, hi = lo:Min(p), hi:Max(p)
	end
	for _, name in { "Body", "Trim", "Accent", "Metal" } do
		local m = car.layers[name]
		if not m then
			continue
		end
		Kit.freeze(m, name == "Body" and 42 or 34)
		local kept, fresh = {}, {}
		for _, t in m.t do
			local a, b, c = m.v[t[1]], m.v[t[2]], m.v[t[3]]
			local faces = (b - a):Cross(c - a):Dot(ax.dir) < 0
			local piece = {}
			for k, p in { a, b, c } do
				piece[k] = { p, V2((p - ax.origin):Dot(ax.u), (p - ax.origin):Dot(ax.v)), t[9][k] }
			end
			local tl, th = piece[1][2]:Min(piece[2][2]):Min(piece[3][2]), piece[1][2]:Max(piece[2][2]):Max(piece[3][2])
			if not faces or th.X < lo.X or th.Y < lo.Y or tl.X > hi.X or tl.Y > hi.Y then
				table.insert(kept, t)
				continue
			end
			local outside, made = {}, {}
			for i, e in poly do
				local n = poly[i % #poly + 1]
				local inn, out = {}, {}
				for k, p in piece do
					local q = piece[k % #piece + 1]
					local dp, dq = turn(e, n, p[2]), turn(e, n, q[2])
					table.insert(dp >= 0 and inn or out, p)
					if (dp >= 0) ~= (dq >= 0) then
						local s = dp / (dp - dq)
						local x = { p[1]:Lerp(q[1], s), p[2]:Lerp(q[2], s), p[3]:Lerp(q[3], s).Unit }
						table.insert(inn, x)
						table.insert(out, x)
						table.insert(made, x[1])
					end
				end
				if #out >= 3 then
					table.insert(outside, out)
				end
				piece = inn
				if #piece < 3 then
					break
				end
			end
			local gone = false
			if #piece >= 3 then
				local p3, p2 = Vector3.zero, Vector2.zero
				for _, p in piece do
					p3 += p[1] / #piece
					p2 += p[2] / #piece
				end
				local s = f(p2, 0)
				gone = s ~= nil and (s - p3).Magnitude < 0.45
			end
			if not gone then
				table.insert(kept, t)
			else
				table.move(made, 1, #made, #fresh + 1, fresh)
				for _, piece2 in outside do
					local ids = {}
					for k, p in piece2 do
						ids[k] = Kit.vert(m, p[1])
					end
					for k = 2, #ids - 1 do
						if (piece2[k][1] - piece2[1][1]):Cross(piece2[k + 1][1] - piece2[1][1]).Magnitude > 1e-5 then
							table.insert(kept, { ids[1], ids[k], ids[k + 1], t[4], nil, nil, nil, t[8], { piece2[1][3], piece2[k][3], piece2[k + 1][3] } })
						end
					end
				end
			end
		end
		m.t = kept
		-- triangles next to a cut get the new points too, so no light shines through the joints
		if #fresh > 0 then
			local list = {}
			for _, t in m.t do
				local on = {}
				for k = 1, 3 do
					local a, b = m.v[t[k]], m.v[t[k % 3 + 1]]
					local ab = b - a
					local len = ab.Magnitude
					for _, x in fresh do
						local s = (x - a):Dot(ab) / (len * len)
						if s * len > 0.0025 and (1 - s) * len > 0.0025 and (a + ab * s - x).Magnitude < 0.004 then
							table.insert(on, { k + s, x })
						end
					end
				end
				if #on == 0 then
					table.insert(list, t)
					continue
				end
				for k = 1, 3 do
					table.insert(on, { k, m.v[t[k]] })
				end
				table.sort(on, function(p, q)
					return p[1] < q[1]
				end)
				local n = t[9]
				local mid = Kit.vert(m, (m.v[t[1]] + m.v[t[2]] + m.v[t[3]]) / 3)
				local nm = (n[1] + n[2] + n[3]).Unit
				local function normal(at)
					local k = math.min(math.floor(at), 3)
					return n[k]:Lerp(n[k % 3 + 1], at - k).Unit
				end
				for i, p in on do
					local q = on[i % #on + 1]
					if (q[2] - p[2]).Magnitude > 0.002 then
						table.insert(list, { Kit.vert(m, p[2]), Kit.vert(m, q[2]), mid, t[4], nil, nil, nil, t[8], { normal(p[1]), normal(q[1]), nm } })
					end
				end
			end
			m.t = list
		end
	end
end

--[[
	o = {
		view, out = outline, depth, round, rear = true for a red cover,
		proj = { {x, y, r} }     projector lens in a chrome ring
		refl = { {x, y, r} }     round reflector bowl with a bulb
		rings = { {x, y, r, layer} }
		leds = { { from, to, count, w, h, layer } }
		strips = { { points, r, layer, depth 0..1 } }
		amber = points of the blinker, white = points of the reverse light
	}
	Layers: LightF main beam, LightD running light, LightR tail and brake, LightW reverse, Blink indicator.
]]
function Lamp.unit(car, o)
	local f, ax = car.view[o.view], car.axes[o.view]
	local dir = ax.dir
	local poly = soften(hull(o.out), o.round or 0.12)
	local mid = Vector2.zero
	for _, p in poly do
		mid += p / #poly
	end
	local rim, centre = {}, Vector3.zero
	for i, p in poly do
		local s = f(p, 0)
		if not s then
			warn("lamp misses the body", car.spec.id, o.view, p)
			return
		end
		rim[i] = s
		centre += s / #poly
	end
	cut(car, o.view, poly)
	local depth = o.depth or 0.36
	local main = o.rear and "LightR" or "LightF"
	local trim, chrome = layer(car, "Trim"), layer(car, "Metal")

	-- housing: side walls and a back plate, visible from both sides
	local function both(m, a, b, c)
		local ids = { Kit.vert(m, a), Kit.vert(m, b), Kit.vert(m, c) }
		Kit.tri(m, ids[1], ids[2], ids[3], 120)
		Kit.tri(m, ids[1], ids[3], ids[2], 121)
	end
	local back, bc = {}, centre + dir * depth
	for i, p in rim do
		back[i] = p:Lerp(centre, 0.08) + dir * depth
	end
	for i, p in rim do
		local n = i % #rim + 1
		both(trim, p, rim[n], back[n])
		both(trim, p, back[n], back[i])
		both(trim, back[i], back[n], bc)
	end
	local loop = table.clone(rim)
	table.insert(loop, rim[1])
	Kit.tube(layer(car, o.bezel or "Trim"), loop, o.lip or 0.035, 5, 122)

	local function at(p, k)
		return (f(p, 0) or centre) + dir * (depth * k)
	end
	local axis = (V3(0, 0, o.rear and 1 or -1) * 0.7 - dir * 0.3).Unit
	local function aim(pos)
		local right = axis:Cross(V3(0, 1, 0)).Unit
		return CFrame.fromMatrix(pos, right, axis)
	end

	for _, q in o.proj or {} do
		local r = q[3]
		local cf = aim(at(V2(q[1], q[2]), 0.66))
		Kit.lathe(chrome, cf, { { r * 1.3, -0.12 }, { r * 1.3, 0.07 }, { r * 1.16, 0.11 }, { r, 0.02 } }, 16, 123)
		Kit.lathe(trim, cf, { { r * 1.02, 0.03 }, { 0.001, 0.0 } }, 16, 124)
		Kit.sphere(layer(car, main), cf * CFrame.new(0, 0.015, 0), V3(r * 0.92, r * 0.5, r * 0.92), 6, 16, 1)
	end
	for _, q in o.refl or {} do
		local r = q[3]
		local cf = aim(at(V2(q[1], q[2]), 0.62))
		Kit.lathe(chrome, cf, { { r * 1.12, -0.06 }, { r * 1.12, 0.16 }, { r, 0.17 }, { r * 0.86, 0.05 }, { r * 0.55, -0.06 }, { 0.001, -0.1 } }, 18, 123)
		Kit.sphere(layer(car, main), cf * CFrame.new(0, 0.0, 0), V3(r * 0.42, r * 0.36, r * 0.42), 6, 14, 1)
		Kit.lathe(layer(car, main), cf, { { r * 0.8, 0.055 }, { r * 0.72, 0.035 } }, 18, 2)
	end
	for _, q in o.rings or {} do
		local cf = aim(at(V2(q[1], q[2]), 0.42))
		local pts = {}
		for k = 0, 20 do
			local a = k / 20 * math.pi * 2
			pts[k + 1] = cf * V3(math.cos(a) * q[3], 0, math.sin(a) * q[3])
		end
		Kit.tube(layer(car, q[4] or main), pts, q[5] or 0.045, 6, 3)
	end
	for _, q in o.leds or {} do
		local m = layer(car, q[6] or main)
		for k = 0, q[3] - 1 do
			local p = q[1]:Lerp(q[2], q[3] > 1 and k / (q[3] - 1) or 0.5)
			local pos = at(p, 0.55)
			Kit.box(chrome, CFrame.lookAt(pos - axis * 0.05, pos + axis), V3(q[4] + 0.07, q[5] + 0.07, 0.1), 0.02, 125)
			Kit.box(m, CFrame.lookAt(pos + axis * 0.02, pos + axis * 2), V3(q[4], q[5], 0.12), 0.035, 4)
		end
	end
	local function strip(pts, r, name, k)
		local line = {}
		for i = 1, #pts - 1 do
			local steps = math.max(1, math.ceil((pts[i + 1] - pts[i]).Magnitude / 0.2))
			for s = 0, steps - 1 do
				table.insert(line, at(pts[i]:Lerp(pts[i + 1], s / steps), k))
			end
		end
		table.insert(line, at(pts[#pts], k))
		Kit.tube(layer(car, name), line, r, 7, 5)
	end
	for _, q in o.strips or {} do
		strip(q[1], q[2] or 0.045, q[3] or main, q[4] or 0.38)
	end
	if o.amber then
		strip(o.amber, o.amberR or 0.055, "Blink", 0.45)
	end
	if o.white then
		strip(o.white, 0.055, "LightW", 0.45)
	end

	-- clear cover, slightly domed
	local rows = {}
	for k, t in { 0.02, 0.4, 0.75, 1 } do
		rows[k] = {}
		for i = 1, #poly + 1 do
			local p = poly[(i - 1) % #poly + 1]
			rows[k][i] = f(mid:Lerp(p, t), 0.012 + 0.05 * (1 - t * t)) or centre
		end
	end
	local test = (rows[1][2] - rows[2][1]):Cross(rows[2][2] - rows[2][1])
	Kit.grid(layer(car, o.rear and "LensR" or "Lens"), rows, 1, test:Dot(dir) < 0)
end

return Lamp
