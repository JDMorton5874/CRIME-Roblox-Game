--[[
	MeshKit: small mesh modelling library used in Edit mode only.
	A mesh is a plain table of points and triangles. Nothing here ships in the live game.
	Faces are counter-clockwise when seen from outside.
]]
local AssetService = game:GetService("AssetService")

local Kit = {}

export type Mesh = { name: string, v: { Vector3 }, t: { any } }

function Kit.new(name: string): Mesh
	return { name = name, v = {}, t = {} }
end

function Kit.vert(m: Mesh, p: Vector3): number
	table.insert(m.v, p)
	return #m.v
end

-- g is a smoothing group: faces in different groups never blend together
function Kit.tri(m: Mesh, a: number, b: number, c: number, g: number?, ua: Vector2?, ub: Vector2?, uc: Vector2?)
	local pa, pb, pc = m.v[a], m.v[b], m.v[c]
	if (pb - pa):Cross(pc - pa).Magnitude < 1e-7 then
		return
	end
	-- m.c is the paint currently in use, stored as a vertex colour
	table.insert(m.t, { a, b, c, g or 1, ua, ub, uc, (m :: any).c })
end

function Kit.quad(m: Mesh, a: number, b: number, c: number, d: number, g: number?, ua: Vector2?, ub: Vector2?, uc: Vector2?, ud: Vector2?)
	Kit.tri(m, a, b, c, g, ua, ub, uc)
	Kit.tri(m, a, c, d, g, ua, uc, ud)
end

-- rows[i][j] is a grid of points. flip turns the surface inside out.
-- skip(i, j) returning true leaves that square out.
function Kit.grid(m: Mesh, rows: { { Vector3 } }, g: number?, flip: boolean?, uv: ((number, number) -> Vector2)?, skip: ((number, number) -> boolean)?)
	local idx = {}
	for i, row in rows do
		idx[i] = {}
		for j, p in row do
			idx[i][j] = Kit.vert(m, p)
		end
	end
	for i = 1, #rows - 1 do
		for j = 1, #rows[i] - 1 do
			if skip and skip(i, j) then
				continue
			end
			local a, b, c, d = idx[i][j], idx[i][j + 1], idx[i + 1][j + 1], idx[i + 1][j]
			local ua, ub, uc, ud
			if uv then
				ua, ub, uc, ud = uv(i, j), uv(i, j + 1), uv(i + 1, j + 1), uv(i + 1, j)
			end
			if flip then
				Kit.quad(m, d, c, b, a, g, ud, uc, ub, ua)
			else
				Kit.quad(m, a, b, c, d, g, ua, ub, uc, ud)
			end
		end
	end
	return idx
end

function Kit.append(m: Mesh, src: Mesh, cf: CFrame?, scale: Vector3?)
	local base = #m.v
	for _, p in src.v do
		local q = scale and p * scale or p
		table.insert(m.v, cf and cf * q or q)
	end
	local flip = scale and (scale.X * scale.Y * scale.Z) < 0
	for _, t in src.t do
		local n = t[9] -- fixed normals travel along
		if n then
			local s = scale and Vector3.new(math.sign(scale.X), math.sign(scale.Y), math.sign(scale.Z)) or Vector3.one
			local turned = {}
			for k = 1, 3 do
				turned[k] = cf and cf:VectorToWorldSpace(n[k] * s) or n[k] * s
			end
			n = flip and { turned[1], turned[3], turned[2] } or turned
		end
		if flip then
			table.insert(m.t, { t[1] + base, t[3] + base, t[2] + base, t[4], t[5], t[7], t[6], t[8] or (m :: any).c, n })
		else
			table.insert(m.t, { t[1] + base, t[2] + base, t[3] + base, t[4], t[5], t[6], t[7], t[8] or (m :: any).c, n })
		end
	end
	return m
end

-- Copies the right half to the left
function Kit.mirrorX(m: Mesh)
	local half: Mesh = { name = m.name, v = table.clone(m.v), t = table.clone(m.t) }
	return Kit.append(m, half, nil, Vector3.new(-1, 1, 1))
end

function Kit.box(m: Mesh, cf: CFrame, size: Vector3, bevel: number?, g: number?)
	local h = size / 2
	local b = math.min(bevel or 0, h.X * 0.95, h.Y * 0.95, h.Z * 0.95)
	local gg = g or 1
	if b <= 0 then
		local c = {}
		for _, s in { { -1, -1, -1 }, { 1, -1, -1 }, { 1, 1, -1 }, { -1, 1, -1 }, { -1, -1, 1 }, { 1, -1, 1 }, { 1, 1, 1 }, { -1, 1, 1 } } do
			table.insert(c, Kit.vert(m, cf * Vector3.new(h.X * s[1], h.Y * s[2], h.Z * s[3])))
		end
		Kit.quad(m, c[1], c[4], c[3], c[2], gg)
		Kit.quad(m, c[5], c[6], c[7], c[8], gg)
		Kit.quad(m, c[1], c[5], c[8], c[4], gg)
		Kit.quad(m, c[2], c[3], c[7], c[6], gg)
		Kit.quad(m, c[4], c[8], c[7], c[3], gg)
		Kit.quad(m, c[1], c[2], c[6], c[5], gg)
		return m
	end
	-- rounded box: every corner has three points, one per axis
	local P = {}
	for sx = -1, 1, 2 do
		for sy = -1, 1, 2 do
			for sz = -1, 1, 2 do
				local k = sx .. sy .. sz
				P[k .. "x"] = Kit.vert(m, cf * Vector3.new(sx * h.X, sy * (h.Y - b), sz * (h.Z - b)))
				P[k .. "y"] = Kit.vert(m, cf * Vector3.new(sx * (h.X - b), sy * h.Y, sz * (h.Z - b)))
				P[k .. "z"] = Kit.vert(m, cf * Vector3.new(sx * (h.X - b), sy * (h.Y - b), sz * h.Z))
			end
		end
	end
	local function q(a, bb, c, d, flip)
		if flip then
			Kit.quad(m, P[d], P[c], P[bb], P[a], gg)
		else
			Kit.quad(m, P[a], P[bb], P[c], P[d], gg)
		end
	end
	q("1-1-1x", "11-1x", "111x", "1-11x")
	q("-1-1-1x", "-1-11x", "-111x", "-11-1x")
	q("-11-1y", "-111y", "111y", "11-1y")
	q("-1-1-1y", "1-1-1y", "1-11y", "-1-11y")
	q("-1-11z", "1-11z", "111z", "-111z")
	q("-1-1-1z", "-11-1z", "11-1z", "1-1-1z")
	for sx = -1, 1, 2 do
		for sy = -1, 1, 2 do
			local k1, k2 = sx .. sy .. -1, sx .. sy .. 1
			q(k1 .. "x", k1 .. "y", k2 .. "y", k2 .. "x", sx * sy < 0)
		end
		for sz = -1, 1, 2 do
			local k1, k2 = sx .. -1 .. sz, sx .. 1 .. sz
			q(k1 .. "x", k2 .. "x", k2 .. "z", k1 .. "z", sx * sz < 0)
		end
	end
	for sy = -1, 1, 2 do
		for sz = -1, 1, 2 do
			local k1, k2 = -1 .. sy .. sz, 1 .. sy .. sz
			q(k1 .. "y", k1 .. "z", k2 .. "z", k2 .. "y", sy * sz < 0)
		end
	end
	for sx = -1, 1, 2 do
		for sy = -1, 1, 2 do
			for sz = -1, 1, 2 do
				local k = sx .. sy .. sz
				if sx * sy * sz > 0 then
					Kit.tri(m, P[k .. "x"], P[k .. "y"], P[k .. "z"], gg)
				else
					Kit.tri(m, P[k .. "x"], P[k .. "z"], P[k .. "y"], gg)
				end
			end
		end
	end
	return m
end

-- Spins a list of {radius, height} points around the local Y axis of cf
function Kit.lathe(m: Mesh, cf: CFrame, profile: { { number } }, seg: number, g: number?, uvAlong: boolean?)
	local rows = {}
	for i, p in profile do
		rows[i] = {}
		for s = 0, seg do
			local a = s / seg * math.pi * 2
			rows[i][s + 1] = cf * Vector3.new(math.cos(a) * p[1], p[2], math.sin(a) * p[1])
		end
	end
	local uv = uvAlong and function(i, j)
		return Vector2.new((j - 1) / seg, (i - 1) / (#profile - 1))
	end or nil
	Kit.grid(m, rows, g, true, uv)
	return m
end

function Kit.cylinder(m: Mesh, cf: CFrame, r: number, h: number, seg: number, bevel: number?, r2: number?, g: number?)
	local b = bevel or 0
	local top = r2 or r
	local prof = { { 0, -h / 2 }, { r - b, -h / 2 }, { r, -h / 2 + b }, { top, h / 2 - b }, { top - b, h / 2 }, { 0, h / 2 } }
	return Kit.lathe(m, cf, prof, seg, g)
end

-- Round tube through a list of points
function Kit.tube(m: Mesh, path: { Vector3 }, r: number, sides: number, g: number?, taper: ((number) -> number)?)
	local rows = {}
	local up = Vector3.new(0, 1, 0)
	for i, p in path do
		local dir = ((path[i + 1] or p) - (path[i - 1] or p)).Unit
		local ref = math.abs(dir:Dot(up)) > 0.95 and Vector3.new(1, 0, 0) or up
		local sx = dir:Cross(ref).Unit
		local sy = sx:Cross(dir).Unit
		local rr = r * (taper and taper((i - 1) / (#path - 1)) or 1)
		rows[i] = {}
		for s = 0, sides do
			local a = s / sides * math.pi * 2
			rows[i][s + 1] = p + sx * math.cos(a) * rr + sy * math.sin(a) * rr
		end
	end
	Kit.grid(m, rows, g, false)
	for e = 1, 2 do
		local row = e == 1 and rows[1] or rows[#rows]
		local c = Kit.vert(m, e == 1 and path[1] or path[#path])
		for s = 1, sides do
			local a, b = Kit.vert(m, row[s]), Kit.vert(m, row[s + 1])
			if e == 1 then
				Kit.tri(m, c, b, a, (g or 1) + 50)
			else
				Kit.tri(m, c, a, b, (g or 1) + 50)
			end
		end
	end
	return m
end

local function polyArea(p: { Vector2 }): number
	local a = 0
	for i, q in p do
		local n = p[i % #p + 1]
		a += q.X * n.Y - n.X * q.Y
	end
	return a / 2
end

-- Ear clipping. Returns triangles as index triples, counter-clockwise.
function Kit.triangulate(p: { Vector2 }): { { number } }
	local idx = {}
	for i = 1, #p do
		idx[i] = i
	end
	if polyArea(p) < 0 then
		local r = {}
		for i = #idx, 1, -1 do
			table.insert(r, idx[i])
		end
		idx = r
	end
	local function cross(a, b, c)
		return (b.X - a.X) * (c.Y - a.Y) - (b.Y - a.Y) * (c.X - a.X)
	end
	local out = {}
	local guard = 0
	while #idx > 3 and guard < 2000 do
		guard += 1
		local cut = false
		for i = 1, #idx do
			local ia, ib, ic = idx[(i - 2) % #idx + 1], idx[i], idx[i % #idx + 1]
			local a, b, c = p[ia], p[ib], p[ic]
			if cross(a, b, c) > 1e-9 then
				local clear = true
				for _, k in idx do
					if k ~= ia and k ~= ib and k ~= ic then
						local q = p[k]
						if cross(a, b, q) >= 0 and cross(b, c, q) >= 0 and cross(c, a, q) >= 0 then
							clear = false
							break
						end
					end
				end
				if clear then
					table.insert(out, { ia, ib, ic })
					table.remove(idx, i)
					cut = true
					break
				end
			end
		end
		if not cut then
			table.remove(idx, 1)
		end
	end
	if #idx == 3 then
		table.insert(out, { idx[1], idx[2], idx[3] })
	end
	return out
end

-- Flat outline in the local XY plane of cf, given thickness along Z
function Kit.prism(m: Mesh, cf: CFrame, outline: { Vector2 }, depth: number, g: number?)
	local pts = outline
	if polyArea(pts) < 0 then
		pts = {}
		for i = #outline, 1, -1 do
			table.insert(pts, outline[i])
		end
	end
	local tris = Kit.triangulate(pts)
	local gg = g or 1
	local f, b = {}, {}
	for i, p in pts do
		f[i] = Kit.vert(m, cf * Vector3.new(p.X, p.Y, depth / 2))
		b[i] = Kit.vert(m, cf * Vector3.new(p.X, p.Y, -depth / 2))
	end
	for _, t in tris do
		Kit.tri(m, f[t[1]], f[t[2]], f[t[3]], gg)
		Kit.tri(m, b[t[1]], b[t[3]], b[t[2]], gg)
	end
	for i = 1, #pts do
		local n = i % #pts + 1
		Kit.quad(m, f[i], b[i], b[n], f[n], gg + 1)
	end
	return m
end

function Kit.sphere(m: Mesh, cf: CFrame, r: Vector3, rings: number, seg: number, g: number?)
	local prof = {}
	for i = 0, rings do
		local a = -math.pi / 2 + i / rings * math.pi
		prof[i + 1] = { math.cos(a), math.sin(a) }
	end
	local tmp = Kit.new("s")
	Kit.lathe(tmp, CFrame.identity, prof, seg, g)
	return Kit.append(m, tmp, cf, r)
end

-- ---------------------------------------------------------------- building

local function weldKey(p: Vector3): string
	return string.format("%d,%d,%d", math.round(p.X * 500), math.round(p.Y * 500), math.round(p.Z * 500))
end

-- Works out the smooth shading now and keeps it, so later cuts do not leave marks
function Kit.freeze(m: Mesh, smoothAngle: number)
	local cosLimit = math.cos(math.rad(smoothAngle))
	local around, faceN, faceA = {}, {}, {}
	for ti, t in m.t do
		local n = (m.v[t[2]] - m.v[t[1]]):Cross(m.v[t[3]] - m.v[t[1]])
		faceA[ti], faceN[ti] = n.Magnitude, n.Unit
		for k = 1, 3 do
			local w = weldKey(m.v[t[k]])
			around[w] = around[w] or {}
			table.insert(around[w], ti)
		end
	end
	for ti, t in m.t do
		if not t[9] then
			local list = {}
			for k = 1, 3 do
				local p = m.v[t[k]]
				local sum = Vector3.zero
				for _, o in around[weldKey(p)] do
					if m.t[o][4] == t[4] and faceN[o]:Dot(faceN[ti]) > cosLimit then
						sum += faceN[o] * faceA[o]
					end
				end
				-- on the middle line the other half will be added later
				if math.abs(p.X) < 0.001 then
					sum = Vector3.new(0, sum.Y, sum.Z)
				end
				list[k] = sum.Magnitude > 1e-9 and sum.Unit or faceN[ti]
			end
			t[9] = list
		end
	end
end

-- Turns the table mesh into an EditableMesh centred on its own bounding box.
-- Returns the mesh, the centre that was removed, and the size.
function Kit.build(m: Mesh, smoothAngle: number?)
	local cosLimit = math.cos(math.rad(smoothAngle or 38))
	local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, t in m.t do
		for k = 1, 3 do
			lo = lo:Min(m.v[t[k]])
			hi = hi:Max(m.v[t[k]])
		end
	end
	local centre = (lo + hi) / 2

	local weld, welded = {}, {}
	local function weldOf(i)
		if welded[i] then
			return welded[i]
		end
		local k = weldKey(m.v[i])
		if not weld[k] then
			weld[k] = i
		end
		welded[i] = weld[k]
		return weld[k]
	end

	local faceN, faceA, around = {}, {}, {}
	for ti, t in m.t do
		local a, b, c = m.v[t[1]], m.v[t[2]], m.v[t[3]]
		local n = (b - a):Cross(c - a)
		faceA[ti] = n.Magnitude
		faceN[ti] = n.Unit
		for k = 1, 3 do
			local w = weldOf(t[k])
			around[w] = around[w] or {}
			table.insert(around[w], ti)
		end
	end

	local em = AssetService:CreateEditableMesh({ FixedSize = false })
	local vid, nid, uid, cid = {}, {}, {}, {}
	for ti, t in m.t do
		local ids, norms, uvs = {}, {}, nil
		for k = 1, 3 do
			local w = weldOf(t[k])
			if not vid[w] then
				vid[w] = em:AddVertex(m.v[w] - centre)
			end
			ids[k] = vid[w]
			local sum = Vector3.zero
			for _, o in around[w] do
				if m.t[o][4] == t[4] and faceN[o]:Dot(faceN[ti]) > cosLimit then
					sum += faceN[o] * faceA[o]
				end
			end
			local n = t[9] and t[9][k] or sum.Magnitude > 1e-9 and sum.Unit or faceN[ti]
			local nk = string.format("%d,%d,%d", math.round(n.X * 200), math.round(n.Y * 200), math.round(n.Z * 200))
			if not nid[nk] then
				nid[nk] = em:AddNormal(n)
			end
			norms[k] = nid[nk]
		end
		if ids[1] ~= ids[2] and ids[2] ~= ids[3] and ids[1] ~= ids[3] then
			local ok, f = pcall(em.AddTriangle, em, ids[1], ids[2], ids[3])
			if ok and f then
				em:SetFaceNormals(f, norms)
				local paint: Color3? = t[8]
				if paint then
					local ck = paint:ToHex()
					if not cid[ck] then
						cid[ck] = em:AddColor(paint, 1)
					end
					em:SetFaceColors(f, { cid[ck], cid[ck], cid[ck] })
				end
				if t[10] then
					-- a colour for every corner, so one ground fades into the next
					local list = {}
					for k = 1, 3 do
						local hex = t[10][k]:ToHex()
						if not cid[hex] then
							cid[hex] = em:AddColor(t[10][k], 1)
						end
						list[k] = cid[hex]
					end
					em:SetFaceColors(f, list)
				end
				if t[5] then
					uvs = {}
					for k = 1, 3 do
						local u: Vector2 = t[4 + k]
						local uk = string.format("%.4f,%.4f", u.X, u.Y)
						if not uid[uk] then
							uid[uk] = em:AddUV(u)
						end
						uvs[k] = uid[uk]
					end
					em:SetFaceUVs(f, uvs)
				end
			end
		end
	end
	return em, centre, hi - lo
end

-- Makes a MeshPart. publish = true uploads the mesh so it survives saving.
function Kit.part(m: Mesh, opts: any?): MeshPart
	local o = opts or {}
	local em, centre, size = Kit.build(m, o.smooth)
	local content
	if o.publish then
		content = AssetService:CreatePlatformContentAsync(em, Enum.AssetType.Mesh, { Name = o.assetName or m.name, Description = "CRIME game model" })
		content = Content.fromUri((content.Uri:gsub("&version=%d+", "")))
	else
		content = Content.fromObject(em)
	end
	local mp = AssetService:CreateMeshPartAsync(content, { CollisionFidelity = o.collision or Enum.CollisionFidelity.Box, RenderFidelity = o.render or Enum.RenderFidelity.Automatic })
	mp.Name = m.name
	mp.Size = size
	mp.CFrame = (o.cframe or CFrame.identity) * CFrame.new(centre)
	mp:SetAttribute("Offset", centre)
	mp:SetAttribute("Tris", #m.t)
	mp.Anchored = true
	mp.CanCollide = false
	mp.CanQuery = false
	mp.CanTouch = false
	mp.Massless = true
	for k, v in o.props or {} do
		(mp :: any)[k] = v
	end
	if o.publish then
		em:Destroy()
	end
	return mp
end

-- Shoots a ray at a built mesh. Points are in modelling space.
function Kit.caster(m: Mesh)
	local em, centre = Kit.build(m)
	return function(origin: Vector3, dir: Vector3): Vector3?
		local f, p = em:RaycastLocal(origin - centre, dir)
		if f and p then
			return p + centre
		end
		return nil
	end, em
end

return Kit
