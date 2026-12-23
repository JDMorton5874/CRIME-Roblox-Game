--[[
	MapRoads: road surfaces, junctions, bridges, guard rails and their collision.
	Surfaces are meshes that nobody collides with. Invisible boxes underneath carry the cars.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local mapSource = ReplicatedStorage.Shared.MapData:Clone()
mapSource.Parent = script
local Map = require(mapSource)
local Kit = require(script.Parent.MeshKit)
local Prefab = require(script.Parent.Prefab)
local Tex = require(script.Parent.TexKit)
local Terrain = require(script.Parent.MapTerrain)

local V2, V3 = Vector2.new, Vector3.new
local R = {}

-- Bigger roads sit a hair higher so they cover the ends of smaller ones
R.lift = { highway = 0.14, avenue = 0.11, street = 0.08, mountain = 0.1, desert = 0.07, runway = 0.12 }

function R.root()
	local map = workspace:FindFirstChild("Map") or Instance.new("Folder")
	map.Name = "Map"
	map.Parent = workspace
	return map
end

function R.folder(name)
	local root = R.root()
	local f = root:FindFirstChild(name) or Instance.new("Folder")
	f.Name = name
	f.Parent = root
	return f
end

-- A plain texture keeps the lane lines. SurfaceAppearances would each need their own upload.
local function skin(kind, bare)
	return Content.fromUri(Tex.saved("Road_" .. kind .. (bare and "_bare" or "") .. "_color", 3))
end

local function junctionCut(e, id)
	-- how much of this road's end is taken up by a square junction
	if not R.isSquare(id) then
		return 0
	end
	local here = Map.Nodes[id]
	local other = Map.Nodes[e.a == id and e.b or e.a]
	local alongX = math.abs(other[1] - here[1]) > math.abs(other[2] - here[2])
	local cut = 0
	for _, o in Map.EdgesAt[id] do
		if o ~= e then
			local oo = Map.Nodes[o.a == id and o.b or o.a]
			local oAlongX = math.abs(oo[1] - here[1]) > math.abs(oo[2] - here[2])
			if oAlongX ~= alongX then
				cut = math.max(cut, Map.RoadTypes[o.kind].width / 2)
			end
		end
	end
	return cut
end

-- Grid style junctions get a flat square; the others just let the bigger road win
function R.isSquare(id)
	return id:match("^C%d%d$") ~= nil or id:match("^S%d$") ~= nil or id:match("^D%d$") ~= nil
end

-- The road that runs straight through a node, when this one only joins it from the side
local function through(e, id)
	if R.isSquare(id) then
		return nil
	end
	local list = Map.EdgesAt[id]
	for _, a in list do
		for _, b in list do
			if a ~= b and a.name == b.name and a.kind == b.kind and (e.name ~= a.name or e.kind ~= a.kind) then
				return a, b
			end
		end
	end
	return nil
end
R.through = through

-- How much of this road's end lies inside the main road it joins
local function sideCut(e, id, step)
	local a, b = through(e, id)
	if not a then
		return 0
	end
	local node = Map.Nodes[id]
	local c = V3(node[1], 0, node[2])
	local function dirOf(o)
		local p = Map.path(o, step)
		local q = o.a == id and p[math.min(4, #p)] or p[math.max(1, #p - 3)]
		return (V3(q.X, 0, q.Z) - c).Unit
	end
	local main = (dirOf(a) - dirOf(b)).Unit
	local mine = dirOf(e)
	local sin = math.max(0.35, math.abs(mine:Cross(main).Y))
	local cos = math.abs(mine:Dot(main))
	return math.max(4, (Map.RoadTypes[a.kind].width / 2 - 1.5 - Map.RoadTypes[e.kind].width / 2 * cos) / sin)
end

local joint -- see side roads below
local ends = {} -- the direction a road must have at its first and last point
local function trimmed(e, step)
	local ja, jb = joint(e, e.a), joint(e, e.b)
	local pts = table.clone(Map.path(e, step))
	local function cutFrom(list, dist)
		local left = dist
		while left > 0 and #list > 2 do
			local d = (list[2] - list[1]).Magnitude
			if d > left then
				list[1] = list[1]:Lerp(list[2], left / d)
				left = 0
			else
				left -= d
				table.remove(list, 1)
			end
		end
		if left > 0 then
			list[1] = list[1]:Lerp(list[2], math.min(left / (list[2] - list[1]).Magnitude, 0.95))
		end
	end
	cutFrom(pts, junctionCut(e, e.a) + (ja and ja.dist or sideCut(e, e.a, step)))
	local rev = {}
	for i = #pts, 1, -1 do
		table.insert(rev, pts[i])
	end
	cutFrom(rev, junctionCut(e, e.b) + (jb and jb.dist or sideCut(e, e.b, step)))
	local out = {}
	for i = #rev, 1, -1 do
		table.insert(out, rev[i])
	end
	if ja then
		out[1] = ja.at
	end
	if jb then
		out[#out] = jb.at
	end
	ends[out] = { ja and ja.dir, jb and -jb.dir }
	return out
end
R.trimmed = trimmed

-- ghosts holds the first point of the road before and after, so two pieces share the same edge line
local ghosts = {}
local function sideOf(pts, i)
	local g = ghosts[pts]
	local d = (pts[i + 1] or g and g[2] or pts[i]) - (pts[i - 1] or g and g[1] or pts[i])
	local fix = ends[pts]
	if fix and (i == 1 and fix[1] or i == #pts and fix[2]) then
		d = i == 1 and fix[1] or fix[2]
	end
	return V3(-d.Z, 0, d.X).Unit, d.Unit
end

-- Sweeps a cross-section {offset across, height, u} along a path
local function continuing(e, id)
	for _, o in Map.EdgesAt[id] do
		if o ~= e and o.name == e.name and o.kind == e.kind and not R.isSquare(id) then
			local p = Map.path(o, 10)
			return o.a == id and p[2] or p[#p - 1]
		end
	end
	return nil
end
local function sweep(m, pts, section, g, tile, flip)
	-- a whole number of stripes per piece, so the dashes line up at the joints
	if tile then
		local len = 0
		for i = 2, #pts do
			len += (pts[i] - pts[i - 1]).Magnitude
		end
		tile = len / math.max(1, math.round(len / tile))
	end
	local rows, dist = {}, {}
	local total = 0
	for i, p in pts do
		if i > 1 then
			total += (p - pts[i - 1]).Magnitude
		end
		dist[i] = total
		local s = sideOf(pts, i)
		rows[i] = {}
		for j, c in section do
			rows[i][j] = p + s * c[1] + V3(0, c[2], 0)
		end
	end
	Kit.grid(m, rows, g, flip, tile and function(i, j)
		return V2(section[j][3], dist[i] / tile)
	end or nil)
end
R.sweep = sweep

local function straight(pts)
	local a, b = pts[1], pts[#pts]
	local d = (b - a).Unit
	for _, p in pts do
		if (p - a - d * (p - a):Dot(d)).Magnitude > 0.05 then
			return false
		end
	end
	return math.abs(a.Y - b.Y) < 0.01
end

function R.surfaces(from, to)
	local f = R.folder("Roads")
	local made = 0
	for i = from, math.min(to, #Map.Edges) do
		local e = Map.Edges[i]
		local old = f:FindFirstChild("Road" .. i)
		if old then
			old:Destroy()
		end
		local kind = Map.RoadTypes[e.kind]
		local hw = kind.width / 2
		local pts = trimmed(e, 10)
		local y = R.lift[e.kind]
		-- roads on a slope get deep side walls, because the ground next to them lies lower
		local lo, hi = math.huge, -math.huge
		for _, p in pts do
			lo, hi = math.min(lo, p.Y), math.max(hi, p.Y)
		end
		local wall = hi - lo > 2 and -15 or -2.4
		if e.name == "Rustport Bridge" or e.name == "Mill Causeway" then
			wall = -3
		end
		local section = { { -hw, wall, 0 }, { -hw, 0, 0.002 }, { 0, 0, 0.5 }, { hw, 0, 0.998 }, { hw, wall, 1 } }
		ghosts[pts] = { continuing(e, e.a), continuing(e, e.b) }
		local m = Kit.new("Road" .. i)
		local key, place
		if straight(pts) and not ghosts[pts][1] and not ghosts[pts][2] and not ends[pts][1] and not ends[pts][2] then
			-- same length, same mesh: model it at the origin and place it
			local a, b = pts[1], pts[#pts]
			local len = (b - a).Magnitude
			sweep(m, { V3(0, 0, len / 2), V3(0, 0, -len / 2) }, section, 1, 48, false)
			key = string.format("Road %s %d", e.kind, math.round(len * 10))
			place = CFrame.lookAt((a + b) / 2, b)
		else
			sweep(m, pts, section, 1, 48, false)
			key = "Road " .. i
			place = CFrame.identity
		end
		local p = Prefab.mesh(m, key, { smooth = 60, tag = "d", shadow = false, name = "Road" .. i, props = { Anchored = true, Material = Enum.Material.Asphalt, Color = Color3.new(1, 1, 1) } })
		p.CFrame = place * CFrame.new(p:GetAttribute("Offset")) + V3(0, y, 0)
		p.TextureContent = skin(e.kind)
		p.Parent = f
		made += 1
	end
	return made
end

local triangle
local function block(parent, name, cf, size, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	for k, v in props or {} do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end
R.block = block
R.triangle = function(...)
	return triangle(...)
end

local grip = PhysicalProperties.new(1, 0.7, 0.05, 1, 1)

function triangle(f, a, b, c, look)
	-- two wedges per triangle, laid so that their flat side is the road surface
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local thick = 2
	local sink = right * (right.Y > 0 and -thick / 2 or thick / 2)
	for _, w in { { CFrame.fromMatrix((a + b) / 2 + sink, right, up, back), math.abs(ab:Dot(back)) }, { CFrame.fromMatrix((a + c) / 2 + sink, -right, up, -back), math.abs(ac:Dot(back)) } } do
		if w[2] > 0.05 and height > 0.05 then
			local p = Instance.new("WedgePart")
			p.Name = "RoadTri"
			p.Anchored = true
			p.Size = V3(thick, height, w[2])
			p.CFrame = w[1]
			p.Transparency = 1
			p.CastShadow, p.CanTouch = false, false
			p.CustomPhysicalProperties = grip
			for k, v in look or {} do
				(p :: any)[k] = v
			end
			p.Parent = f
		end
	end
end
local function slopes(e): boolean
	local lo, hi = math.huge, -math.huge
	for _, p in Map.path(e, 10) do
		lo, hi = math.min(lo, p.Y), math.max(hi, p.Y)
	end
	return hi - lo > 0.05
end

-- Tells how high something may be at a spot without poking through a road
function R.capper()
	-- every road point in 64 stud squares, to stay below other roads
	local near = {}
	for _, e in Map.Edges do
		for _, p in Map.path(e, 12) do
			local k = math.floor(p.X / 64) * 4096 + math.floor(p.Z / 64)
			near[k] = near[k] or {}
			table.insert(near[k], { p, Map.RoadTypes[e.kind].width / 2 })
		end
	end
	local function under(x, z, y)
		local cx, cz = math.floor(x / 64), math.floor(z / 64)
		for ox = -1, 1 do
			for oz = -1, 1 do
				for _, q in near[(cx + ox) * 4096 + cz + oz] or {} do
					local d = math.sqrt((q[1].X - x) ^ 2 + (q[1].Z - z) ^ 2)
					if d < q[2] + 2.5 and q[1].Y - 0.5 < y then
						y = q[1].Y - 0.5
					end
				end
			end
		end
		return y
	end
	return under
end

-- Slopes beside the roads: one unbroken strip on each side that runs from the tarmac down into the land.
-- A gravel edge fades into the colour of the ground below, so there is no hard line and no patchwork.
local REACH = { 0, 1.6, 4, 8, 13, 19, 26, 34, 44 }
local gravel, dust = Color3.fromRGB(150, 144, 134), Color3.fromRGB(214, 184, 140)
-- a part shows the same colour darker than the terrain does
local boost = { [Enum.Material.Sand] = 1.12, [Enum.Material.Sandstone] = 1.2, [Enum.Material.Snow] = 1.1, [Enum.Material.Rock] = 1.35, [Enum.Material.Slate] = 1.35 }
local function bright(mat: Enum.Material, snowy: boolean?): Color3
	if mat == Enum.Material.Water or mat == Enum.Material.Air then
		mat = Enum.Material.Grass
	end
	local c, k = workspace.Terrain:GetMaterialColor(mat), boost[mat] or 1.75
	if snowy then
		-- the snow texture is white, the ground texture is only about half as bright
		if mat == Enum.Material.Snow then
			return Color3.fromRGB(228, 238, 255)
		end
		k *= 0.56
	end
	return Color3.new(math.min(c.R * k, 1), math.min(c.G * k, 1), math.min(c.B * k, 1))
end
R.bright = bright
function R.banks()
	local f = R.folder("Banks")
	f:ClearAllChildren()
	local under = R.capper()
	local only = RaycastParams.new()
	only.FilterType = Enum.RaycastFilterType.Include
	only.FilterDescendantsInstances = { workspace.Terrain }
	only.IgnoreWater = true
	local function land(x, z, y)
		local hit = workspace:Raycast(V3(x, y + 90, z), V3(0, -260, 0), only)
		return hit and hit.Position.Y or y - 40, hit and hit.Material or Enum.Material.Ground
	end

	-- every road that keeps going under one name is done in one go, so there are no joints in its slopes
	local used, chains = {}, {}
	local function step(e, id)
		for _, o in Map.EdgesAt[id] do
			if o ~= e and not used[o] and o.name == e.name and o.kind == e.kind and slopes(o) and not R.isSquare(id) then
				return o, o.a == id and o.b or o.a
			end
		end
		return nil
	end
	for _, e in Map.Edges do
		if slopes(e) and not used[e] then
			used[e] = true
			local list = { { e, true } }
			local at, id = step(e, e.b)
			local cur = e
			while at do
				used[at] = true
				table.insert(list, { at, at.b == id })
				cur = at
				at, id = step(cur, id)
			end
			at, id = step(e, e.a)
			while at do
				used[at] = true
				table.insert(list, 1, { at, at.a == id })
				cur = at
				at, id = step(cur, id)
			end
			local pts = {}
			for _, q in list do
				local p = Map.path(q[1], 12)
				for i = 1, #p do
					local v = q[2] and p[i] or p[#p + 1 - i]
					if #pts == 0 or (pts[#pts] - v).Magnitude > 0.5 then
						table.insert(pts, v)
					end
				end
			end
			table.insert(chains, { e = e, pts = pts, ring = #pts > 10 and (pts[1] - pts[#pts]).Magnitude < 1 })
		end
	end

	local jobs, n = {}, 0
	for ci, chain in chains do
		local e, line = chain.e, chain.pts
		if chain.ring then
			ghosts[line] = { line[#line - 1], line[2] }
		else
			ghosts[line] = nil
		end
		local hw = Map.RoadTypes[e.kind].width / 2
		local desert = e.kind == "desert"
		-- how tight the road bends at every point: + means the inside is on the right
		local bend = {}
		for i = 1, #line do
			local s0, s1 = sideOf(line, math.max(i - 1, 1)), sideOf(line, math.min(i + 1, #line))
			local d = (line[math.min(i + 1, #line)] - line[math.max(i - 1, 1)])
			bend[i] = (s1 - s0):Dot(d.Unit) / math.max(V3(d.X, 0, d.Z).Magnitude, 1)
		end
		for _, sg in { -1, 1 } do
			local rows, tints, spots, mats = {}, {}, {}, {}
			local part = 0
			local function flush()
				if #rows > 1 then
					-- one look for the whole run between two bridges: snow or no snow, 36 rows at a time
					local snowy = {}
					for from = 1, #rows, 36 do
						local count = 0
						for i = from, math.min(from + 35, #rows) do
							count += mats[i] == Enum.Material.Snow and 1 or 0
						end
						for i = from, math.min(from + 35, #rows) do
							snowy[i] = count > 9
						end
					end
					local soft = {}
					for i = 1, #tints do
						local sum, w = Vector3.zero, 0
						for k = math.max(1, i - 5), math.min(#tints, i + 5) do
							local g = 1 / (1 + math.abs(k - i))
							local c = bright(mats[k], false)
							sum += V3(c.R, c.G, c.B) * g
							w += g
						end
						soft[i] = Color3.new(sum.X / w, sum.Y / w, sum.Z / w)
					end
					local function color(i, j, snow)
						local r = REACH[j]
						local edge = desert and dust or snow and Color3.fromRGB(96, 94, 92) or gravel
						local far = soft[i]
						if snow then
							local sum, w = Vector3.zero, 0
							for k = math.max(1, i - 5), math.min(#mats, i + 5) do
								local g = 1 / (1 + math.abs(k - i))
								local q = bright(mats[k], true)
								sum += V3(q.R, q.G, q.B) * g
								w += g
							end
							far = Color3.new(sum.X / w, sum.Y / w, sum.Z / w)
						end
						local c = edge:Lerp(far, math.clamp((r - 0.8) / 7, 0, 1))
						local here = spots[i][j] and bright(spots[i][j], snow)
						if here then
							c = c:Lerp(here, 0.75)
						end
						local q = rows[i][j]
						local shade = 1 + math.noise(q.X / 9, q.Z / 9, 3.3) * 0.16
						return Color3.new(math.min(c.R * shade, 1), math.min(c.G * shade, 1), math.min(c.B * shade, 1))
					end
					for from = 1, #rows - 1, 36 do
						part += 1
						local snow = snowy[from]
						local to = math.min(#rows, from + 36)
						local m = Kit.new("Bank")
						for i = from, to - 1 do
							for j = 1, #REACH - 1 do
								local p = { rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j] }
								local c = { color(i, j, snow), color(i, j + 1, snow), color(i + 1, j + 1, snow), color(i + 1, j, snow) }
								for _, t in { { 1, 2, 3 }, { 1, 3, 4 } } do
									local q = sg > 0 and { t[1], t[2], t[3] } or { t[1], t[3], t[2] }
									if (p[q[2]] - p[q[1]]):Cross(p[q[3]] - p[q[1]]).Magnitude > 1e-2 then
										local ids = { Kit.vert(m, p[q[1]]), Kit.vert(m, p[q[2]]), Kit.vert(m, p[q[3]]) }
										table.insert(m.t, { ids[1], ids[2], ids[3], 1, nil, nil, nil, nil, nil, { c[q[1]], c[q[2]], c[q[3]] } })
									end
								end
							end
						end
						if #m.t > 0 then
							table.insert(jobs, { m, string.format("Slope %d %s %d", ci, sg < 0 and "L" or "R", part), desert and Enum.Material.Sand or snow and Enum.Material.Snow or Enum.Material.Ground })
						end
					end
					-- what cars drive on
					for i = 1, #rows - 1 do
						for j = 1, #REACH - 1, 2 do
							local j2 = math.min(j + 2, #REACH)
							for _, t in { { rows[i][j], rows[i][j2], rows[i + 1][j] }, { rows[i][j2], rows[i + 1][j2], rows[i + 1][j] } } do
								if (t[2] - t[1]):Cross(t[3] - t[1]).Magnitude > 1 then
									triangle(f, t[1], t[2], t[3], { Name = "BankTri" })
								end
							end
						end
					end
					n += #rows - 1
				end
				rows, tints, spots, mats = {}, {}, {}, {}
			end
			for i, p in line do
				local s = sideOf(line, i) * sg
				local top = p.Y + R.lift[e.kind] - 0.06
				if Terrain.waterDepth(p.X, p.Z) > -10 then
					flush()
				else
					-- on the inside of a bend the slope ends before its neighbours would cross it
					local most = REACH[#REACH]
					for k = math.max(1, i - 5), math.min(#line, i + 5) do
						local b = bend[k] * -sg
						if b > 1e-4 then
							most = math.min(most, math.max(2.5, 0.82 / b - hw + math.abs(k - i) * 1.5))
						end
					end
					local row, tint, spot = {}, nil, {}
					local lowest = p + s * (hw - 0.3 + most)
					local far = land(lowest.X, lowest.Z, top)
					local grade = most < REACH[#REACH] - 1 and math.max(0.6, (top - far + 1) / math.max(most - 1.6, 1)) or 0.6
					local foot = p + s * (hw - 0.3 + 4)
					local level = land(foot.X, foot.Z, top)
					local gentle = top - level < 1.5 and level < top + 0.3 -- land and road are nearly level: a soft shoulder will do
					local met, last = false, nil -- where the slope has reached the land, and its last point below it
					for j, r0 in REACH do
						local r = math.min(r0, most)
						local q = p + s * (hw - 0.3 + r)
						if j == 1 then
							row[j] = V3(q.X, top, q.Z)
						elseif last then
							row[j] = last
						else
							local ground, mat = land(q.X, q.Z, top)
							local y
							if met then
								y = math.min(ground, row[j - 1].Y) - 4
								last = true
							elseif gentle then
								y = j == 2 and top - (top - level) * 0.3 or math.min(ground, level) - 0.15
								met = j > 2
							else
								y = top - math.max(0, r - 1.6) * grade
								if y <= ground - 0.2 then
									met = true
									y = math.max(y, ground - 1.2)
								elseif j == #REACH then
									y = ground - 4
								end
							end
							y = r > 2 and under(q.X, q.Z, y) or y
							row[j] = V3(q.X, y, q.Z)
							if last then
								last = row[j]
							end
							if (met or j == #REACH) and mat then
								spot[j] = mat
								tint = tint or mat
							end
						end
					end
					table.insert(rows, row)
					table.insert(mats, tint or Enum.Material.Ground)
					table.insert(tints, true)
					table.insert(spots, spot)
				end
			end
			flush()
		end
		task.wait()
	end
	-- upload a few at a time
	local left, failed = #jobs, {}
	local at = 0
	for _ = 1, 5 do
		task.spawn(function()
			while at < #jobs do
				at += 1
				local j = jobs[at]
				local ok, p = pcall(Prefab.mesh, j[1], j[2], { smooth = 60, tag = "d", shadow = false, name = "Bank", props = { Anchored = true, Color = Color3.new(1, 1, 1), Material = j[3] } })
				if ok then
					p.CFrame = CFrame.new(p:GetAttribute("Offset"))
					p.Parent = f
				else
					table.insert(failed, j[2] .. ": " .. tostring(p))
				end
				left -= 1
			end
		end)
	end
	while left > 0 do
		task.wait(0.2)
	end
	return n .. " rows, " .. #jobs .. " meshes, failed " .. #failed .. " " .. (failed[1] or "")
end

-- Level roads are boxes. Slopes are triangles that share corners, so there is no lip between two pieces.
function R.collision()
	local f = R.folder("RoadCollision")
	f:ClearAllChildren()
	local n = 0
	for _, e in Map.Edges do
		local w = Map.RoadTypes[e.kind].width
		local pts = Map.path(e, 16)
		local y = R.lift[e.kind]
		if straight(pts) then
			pts = { pts[1], pts[#pts] }
		end
		if slopes(e) then
			local line = Map.path(e, 10)
			ghosts[line] = { continuing(e, e.a), continuing(e, e.b) }
			local rows = {}
			for i, p in line do
				local s = sideOf(line, i) * (w / 2)
				local q = p + V3(0, y, 0)
				rows[i] = { q - s, q, q + s }
			end
			for i = 1, #rows - 1 do
				for j = 1, 2 do
					triangle(f, rows[i][j], rows[i][j + 1], rows[i + 1][j])
					triangle(f, rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j])
				end
				n += 1
			end
			pts = {}
		end
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local d = (b - a)
			local before = i > 1 and (a - pts[i - 1]).Unit or d.Unit
			local after = i < #pts - 1 and (pts[i + 2] - b).Unit or d.Unit
			local bendAngle = math.max(math.acos(math.clamp(before:Dot(d.Unit), -1, 1)), math.acos(math.clamp(after:Dot(d.Unit), -1, 1)))
			local extra = 0.6 + w / 2 * math.tan(math.min(bendAngle, 0.8))
			local cf = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, y - 1.5, 0)
			block(f, "RoadBox", cf, V3(w, 3, d.Magnitude + extra), { Transparency = 1, CastShadow = false, CanTouch = false, CustomPhysicalProperties = grip })
			n += 1
		end
		task.wait()
	end
	return n
end

-- ---------------------------------------------------------- side roads

-- the white edge line of every kind of road: distance from the edge of the tarmac, width, colour in the picture
local function paint(r, g, b, fade)
	return Color3.fromRGB(r, g, b):Lerp(Color3.fromRGB(226, 226, 220), fade)
end
local edgeLine = {
	highway = { 3, 0.6, paint(52, 54, 60, 0.92) }, avenue = { 1.4, 0.4, paint(52, 54, 60, 0.92) }, street = { 6.4, 0.35, paint(52, 54, 60, 0.7) },
	mountain = { 2.5, 0.4, paint(60, 62, 68, 0.92) }, desert = { 3, 0.4, paint(86, 80, 74, 0.5) }, runway = { 2, 0.8, paint(70, 71, 76, 0.92) },
}

local function flat2(p)
	return V2(p.X, p.Z)
end
-- the same line moved sideways
local function offset(pts, d)
	local out = {}
	for i = 1, #pts do
		local g = (pts[math.min(i + 1, #pts)] - pts[math.max(i - 1, 1)])
		out[i] = pts[i] + V3(-g.Z, 0, g.X).Unit * d
	end
	return out
end
local function crossing(P, Q)
	for i = 1, #P - 1 do
		local a, r = flat2(P[i]), flat2(P[i + 1]) - flat2(P[i])
		for j = 1, #Q - 1 do
			local c, s = flat2(Q[j]), flat2(Q[j + 1]) - flat2(Q[j])
			local den = r:Cross(s)
			if math.abs(den) > 1e-6 then
				local t, u = (c - a):Cross(s) / den, (c - a):Cross(r) / den
				if t >= 0 and t <= 1 and u >= 0 and u <= 1 then
					return i + t, j + u
				end
			end
		end
	end
	return nil
end
local function atParam(pts, t)
	local i = math.clamp(math.floor(t), 1, #pts - 1)
	return pts[i]:Lerp(pts[i + 1], t - i)
end
local function walk(pts, t, dist)
	local dir = dist > 0 and 1 or -1
	local left = math.abs(dist)
	local here = atParam(pts, t)
	while left > 0 do
		local nextT = dir > 0 and math.floor(t + 1e-6) + 1 or math.ceil(t - 1e-6) - 1
		if nextT < 1 or nextT > #pts then
			return t
		end
		local there = atParam(pts, nextT)
		local d = (there - here).Magnitude
		if d >= left then
			return t + (nextT - t) * left / d
		end
		left -= d
		t, here = nextT, there
	end
	return t
end

local function between(pts, t0, t1, steps)
	local out = {}
	for i = 1, steps do
		out[i] = atParam(pts, t0 + (t1 - t0) * i / steps)
	end
	return out
end
local function curve(p0, x, p1, steps)
	local out = {}
	for i = 0, steps do
		local t = i / steps
		out[i + 1] = p0:Lerp(x, t):Lerp(x:Lerp(p1, t), t)
	end
	return out
end

-- Everything about the place where road e joins a bigger road at node id: the round corners, and the exact spot
-- where the side road's own tarmac starts. Nothing when it does not join from the side.
local ROUND = 20
local joints = {}
function joint(e, id)
	local key = e.index .. id
	if joints[key] ~= nil then
		return joints[key] or nil
	end
	joints[key] = false
	local ma, mb = through(e, id)
	if not ma or e.kind == "runway" then
		return nil
	end
	-- main road through the node, side road going away from it
	local function from(o)
		local p = Map.path(o, 4)
		if o.a == id then
			return p
		end
		local r = {}
		for i = #p, 1, -1 do
			table.insert(r, p[i])
		end
		return r
	end
	local pa, pb, side = from(ma), from(mb), from(e)
	local main = {}
	for i = math.min(#pa, 60), 2, -1 do
		table.insert(main, pa[i])
	end
	for i = 1, math.min(#pb, 60) do
		table.insert(main, pb[i])
	end
	side = table.move(side, 1, math.min(#side, 50), 1, {})
	local hm, hs = Map.RoadTypes[ma.kind].width / 2, Map.RoadTypes[e.kind].width / 2
	local mid = #main - math.min(#pb, 60) + 1
	local g = main[mid + 1] - main[mid - 1]
	local sign = V3(-g.Z, 0, g.X):Dot(side[math.min(8, #side)] - side[1]) > 0 and 1 or -1
	local im, is = edgeLine[ma.kind], edgeLine[e.kind]
	local j = { kind = ma.kind, main = main, side = side, hs = hs, corner = {} }
	j.edge, j.inner, j.line = offset(main, sign * hm), offset(main, sign * (hm - im[1] - im[2] / 2 - 0.2)), offset(main, sign * (hm - im[1]))
	local far = 0
	for k, s in { -1, 1 } do
		local border, stripe = offset(side, s * hs), offset(side, s * (hs - is[1]))
		local tm, ts = crossing(j.edge, border)
		local lm, ls = crossing(j.line, stripe)
		if not tm or not lm then
			warn("no junction for", id, e.name)
			return nil
		end
		j.corner[k] = { border = border, stripe = stripe, tm = tm, lm = lm, b = walk(border, ts, ROUND) }
		far = math.max(far, j.corner[k].b)
	end
	for k = 1, 2 do
		local c, o = j.corner[k], j.corner[3 - k]
		c.a = walk(j.edge, c.tm, (c.tm < o.tm and -1 or 1) * ROUND)
	end
	-- the side road starts with a straight cut across it, where the longer of the two corners ends
	j.far, j.at = far, atParam(side, far)
	-- the direction of the borders there, so that both pieces share the very same two corner points
	local l, r = atParam(j.corner[1].border, far), atParam(j.corner[2].border, far)
	local s = (r - l) * V3(1, 0, 1)
	j.dir = V3(s.Z, 0, -s.X).Unit
	j.dist = 0
	for i = 1, math.floor(far) - 1 do
		j.dist += (side[i + 1] - side[i]).Magnitude
	end
	j.dist += (j.at - side[math.floor(far)]).Magnitude
	joints[key] = j
	return j
end

-- One piece of tarmac for every place where a road joins a bigger one: round corners, no patch, and the white
-- line runs around the corner like on a real road
function R.mouths()
	local f = R.folder("Mouths")
	f:ClearAllChildren()
	local jobs, n = {}, 0
	for id in Map.Nodes do
		for order, e in Map.EdgesAt[id] do
			local j = joint(e, id)
			if not j then
				continue
			end
			local main, side, corner, hs = j.main, j.side, j.corner, j.hs
			local function heightOf(list, p)
				local best, y = math.huge, 0
				for i = 1, #list - 1 do
					local s, d = flat2(list[i]), flat2(list[i + 1]) - flat2(list[i])
					local t = math.clamp((flat2(p) - s):Dot(d) / math.max(d:Dot(d), 1e-6), 0, 1)
					local gap = (s + d * t - flat2(p)).Magnitude
					if gap < best then
						best, y = gap, list[i].Y + (list[i + 1].Y - list[i].Y) * t
					end
				end
				return y
			end
			-- height: just above the main road at one end, level with the side road at the other
			local high, low = R.lift[j.kind] + 0.05 + order * 0.006, R.lift[e.kind]
			local function level(p, t)
				local s = math.clamp(t, 0, 1)
				s = s * s * (3 - 2 * s)
				return (heightOf(main, p) + high) * (1 - s) + (heightOf(side, p) + low) * s
			end
			local N, M, K = 14, 4, 16
			local sides = {}
			for k = 1, 2 do
				local c = corner[k]
				local pts = curve(atParam(j.edge, c.a), atParam(j.edge, c.tm), atParam(c.border, c.b), N)
				table.insert(pts, 1, atParam(j.inner, c.a))
				for _, p in between(c.border, c.b, j.far, M) do
					table.insert(pts, p)
				end
				sides[k] = pts
			end
			local L, Rr = sides[1], sides[2]
			local rowsN = #L
			local rows = {}
			for v = 1, rowsN do
				rows[v] = {}
				local tv = (v - 1) / (rowsN - 1)
				for u = 0, K do
					local tu = u / K
					local bottom = atParam(j.inner, corner[1].a + (corner[2].a - corner[1].a) * tu)
					local top = L[rowsN]:Lerp(Rr[rowsN], tu)
					local p = bottom * (1 - tv) + top * tv + L[v] * (1 - tu) + Rr[v] * tu - (L[1] * (1 - tu) + Rr[1] * tu) * (1 - tv) - (L[rowsN] * (1 - tu) + Rr[rowsN] * tu) * tv
					rows[v][u + 1] = V3(p.X, level(p, (v - 2) / (rowsN - 3)), p.Z)
				end
			end
			-- texture: the side road's own picture without its paint, carried on past its end, so cracks and wheel
			-- tracks run through
			local along = e.a == id and j.dir or -j.dir
			local across = V3(-along.Z, 0, along.X)
			local function uv(p)
				local r = p - j.at
				return V2(0.5 + r:Dot(across) / (hs * 2), r:Dot(along) / 48)
			end
			local m = Kit.new("Mouth")
			for v = 1, rowsN - 1 do
				for u = 1, K do
					local q = { rows[v][u], rows[v][u + 1], rows[v + 1][u + 1], rows[v + 1][u] }
					for _, t in { { 1, 2, 3 }, { 1, 3, 4 } } do
						local p1, p2, p3 = q[t[1]], q[t[2]], q[t[3]]
						local y = (p2 - p1):Cross(p3 - p1).Y
						if y < 0 then
							p2, p3 = p3, p2
						end
						if math.abs(y) > 1e-3 then
							Kit.tri(m, Kit.vert(m, p1), Kit.vert(m, p2), Kit.vert(m, p3), 1, uv(p1), uv(p2), uv(p3))
						end
					end
				end
			end
			table.insert(jobs, { m, "Mouth " .. id .. " " .. e.index, e.kind })
			-- white lines around both corners, from the look of the one road to the look of the other
			local lines = Kit.new("Lines")
			local im, is = edgeLine[j.kind], edgeLine[e.kind]
			for k = 1, 2 do
				local c = corner[k]
				local pts = curve(atParam(j.line, c.a), atParam(j.line, c.lm), atParam(c.stripe, c.b), 18)
				if j.far - c.b > 0.05 then
					for _, p in between(c.stripe, c.b, j.far, M) do
						table.insert(pts, p)
					end
				end
				local strip, color = {}, {}
				for i, p in pts do
					local d = (pts[math.min(i + 1, #pts)] - pts[math.max(i - 1, 1)])
					local t = (i - 1) / (#pts - 1)
					local s = V3(-d.Z, 0, d.X).Unit * ((im[2] + (is[2] - im[2]) * t) / 2)
					local y = level(p, t) + 0.05
					strip[i] = { V3(p.X - s.X, y, p.Z - s.Z), V3(p.X + s.X, y, p.Z + s.Z) }
					color[i] = im[3]:Lerp(is[3], t)
				end
				for i = 1, #strip - 1 do
					local q = { strip[i][1], strip[i][2], strip[i + 1][2], strip[i + 1][1] }
					local col = { color[i], color[i], color[i + 1], color[i + 1] }
					for _, t in { { 1, 2, 3 }, { 1, 3, 4 } } do
						local x, y, z = t[1], t[2], t[3]
						if (q[y] - q[x]):Cross(q[z] - q[x]).Y < 0 then
							y, z = z, y
						end
						table.insert(lines.t, { Kit.vert(lines, q[x]), Kit.vert(lines, q[y]), Kit.vert(lines, q[z]), 1, nil, nil, nil, nil, nil, { col[x], col[y], col[z] } })
					end
				end
			end
			table.insert(jobs, { lines, "MouthLines " .. id .. " " .. e.index, nil })
			-- something to drive on in the corners
			for k = 1, 2 do
				local x = atParam(j.edge, corner[k].tm)
				x = V3(x.X, heightOf(main, x) + 0.1, x.Z)
				for v = 2, rowsN - 1 do
					local p, q = rows[v][k == 1 and 1 or K + 1], rows[v + 1][k == 1 and 1 or K + 1]
					if (p - x):Cross(q - x).Magnitude > 0.4 then
						triangle(f, x, p - V3(0, 0.06, 0), q - V3(0, 0.06, 0))
					end
				end
			end
			n += 1
		end
	end
	local at, left, fail = 0, #jobs, ""
	for _ = 1, 5 do
		task.spawn(function()
			while at < #jobs do
				at += 1
				local j = jobs[at]
				local ok, p = pcall(Prefab.mesh, j[1], j[2], { smooth = 60, tag = "e", shadow = false, name = j[3] and "Mouth" or "MouthLine", props = { Anchored = true, Color = Color3.new(1, 1, 1), Material = j[3] and Enum.Material.Asphalt or Enum.Material.SmoothPlastic } })
				if ok then
					p.CFrame = CFrame.new(p:GetAttribute("Offset"))
					if j[3] then
						p.TextureContent = skin(j[3], true)
					end
					p.Parent = f
				else
					fail = tostring(p)
				end
				left -= 1
			end
		end)
	end
	while left > 0 do
		task.wait(0.2)
	end
	return n .. " junctions " .. fail
end

function R.junctions()
	local f = R.folder("Junctions")
	f:ClearAllChildren()
	local zebra = Tex.saved("Zebra")
	local n = 0
	for id, node in Map.Nodes do
		if R.isSquare(id) then
			local wx, wz = 0, 0
			local arms = {}
			for _, e in Map.EdgesAt[id] do
				local o = Map.Nodes[e.a == id and e.b or e.a]
				local w = Map.RoadTypes[e.kind].width
				if math.abs(o[1] - node[1]) > math.abs(o[2] - node[2]) then
					wz = math.max(wz, w)
					table.insert(arms, { V3(math.sign(o[1] - node[1]), 0, 0), w })
				else
					wx = math.max(wx, w)
					table.insert(arms, { V3(0, 0, math.sign(o[2] - node[2])), w })
				end
			end
			if wx > 0 and wz > 0 then
				local c = V3(node[1], (node[3] or 0) + 0.13, node[2])
				block(f, "Junction", CFrame.new(c - V3(0, 1, 0)), V3(wx + 0.4, 2, wz + 0.4), { Material = Enum.Material.Asphalt, MaterialVariant = "RoadPlain", Color = Color3.new(1, 1, 1), CustomPhysicalProperties = grip, CastShadow = false })
				n += 1
				if not id:match("^S") and not id:match("^D") then
					for _, arm in arms do
						local half = arm[1].X ~= 0 and wx / 2 or wz / 2
						local cf = CFrame.lookAt(c + arm[1] * (half + 5.5), c + arm[1] * (half + 20))
						local z = block(f, "Zebra", cf, V3(arm[2] - 5, 0.05, 7), { Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
						local t = Instance.new("Texture")
						t.Face = Enum.NormalId.Top
						t.Texture = zebra
						t.StudsPerTileU = 16
						t.StudsPerTileV = 8
						t.Parent = z
						block(f, "StopLine", cf * CFrame.new(-arm[2] / 4, -0.02, -5.6), V3(arm[2] / 2 - 2, 0.05, 0.9), { Color = Color3.fromRGB(220, 220, 214), Material = Enum.Material.SmoothPlastic, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
					end
				end
			end
		end
	end
	return n
end

-- Narrow gaps between a road and the pavement next to it get a gutter, so no wheel can fall in
function R.gutters()
	local f = R.folder("Gutters")
	f:ClearAllChildren()
	local see = RaycastParams.new()
	see.FilterType = Enum.RaycastFilterType.Include
	see.FilterDescendantsInstances = { workspace.Map, workspace.Terrain }
	see.IgnoreWater, see.RespectCanCollide = true, true
	local n = 0
	for _, e in Map.Edges do
		local flat = not slopes(e)
		if not flat or e.kind == "mountain" or e.kind == "desert" then
			continue
		end
		local hw = Map.RoadTypes[e.kind].width / 2
		local pts = Map.path(e, 4)
		for _, sg in { -1, 1 } do
			-- where the hole starts and ends at this spot, as distances from the edge of the road
			local function hole(i)
				local p = pts[i]
				local s = sideOf(pts, i) * sg
				local from = nil
				for k = 0, 30 do
					local o = 0.15 + k * 0.25
					local q = p + s * (hw + o)
					local hit = workspace:Raycast(V3(q.X, p.Y + 1.5, q.Z), V3(0, -9, 0), see)
					local solid = hit ~= nil and hit.Position.Y > p.Y - 0.55
					if not from and not solid then
						from = o
					elseif from and solid then
						return hit.Instance ~= workspace.Terrain and from or nil, o
					end
				end
				return nil
			end
			local run: any = nil
			local function close()
				if run and run.last > run.first then
					local a, b = pts[run.first], pts[run.last]
					local d = (b - a).Unit
					local s = V3(-d.Z, 0, d.X) * sg
					local mid = (a + b) / 2 + s * (hw + (run.from + run.to) / 2)
					block(f, "Gutter", CFrame.lookAt(V3(mid.X, a.Y + R.lift[e.kind] - 0.55, mid.Z), V3(mid.X, a.Y + R.lift[e.kind] - 0.55, mid.Z) + d), V3(run.to - run.from + 0.9, 1, (b - a).Magnitude + 4), { Material = Enum.Material.Concrete, Color = Color3.fromRGB(146, 144, 140), CastShadow = false, CanTouch = false, CustomPhysicalProperties = grip })
					n += 1
				end
				run = nil
			end
			for i = 1, #pts do
				local from, to = hole(i)
				local dir = run and i > run.first + 1 and (pts[i] - pts[run.first]).Unit:Dot((pts[run.first + 1] - pts[run.first]).Unit) or 1
				if from and to - from < 7 then
					if run and math.abs(run.from - from) < 0.6 and math.abs(run.to - to) < 0.6 and dir > 0.9995 then
						run.last = i
						run.from, run.to = math.min(run.from, from), math.max(run.to, to)
					else
						close()
						run = { first = i, last = i, from = from, to = to }
					end
				else
					close()
				end
			end
			close()
		end
	end
	return n
end

-- Steel rail on posts. side is -1 (left) or 1 (right) of the travel direction.
local function rail(m, pts, off)
	sweep(m, pts, { { off - 0.12, 1.5 }, { off - 0.12, 1.75 }, { off + 0.1, 2.0 }, { off - 0.12, 2.25 }, { off - 0.12, 2.5 }, { off + 0.16, 2.5 }, { off + 0.16, 1.5 }, { off - 0.12, 1.5 } }, 1, nil, false)
	for i = 1, #pts, 1 do
		local s = sideOf(pts, i)
		Kit.box(m, CFrame.new(pts[i] + s * (off + 0.28) + V3(0, 1.0, 0)), V3(0.24, 3, 0.24), 0, 2)
	end
end

local railKinds = { mountain = true }
function R.rails(from, to)
	local f = R.folder("Rails")
	local made = 0
	for i = from, math.min(to, #Map.Edges) do
		local e = Map.Edges[i]
		for _, c in f:GetChildren() do
			if c:GetAttribute("Edge") == i then
				c:Destroy()
			end
		end
		local pts = Map.path(e, 12)
		local hw = Map.RoadTypes[e.kind].width / 2
		-- a run of rail wherever the road is a bridge or a mountain road, away from junctions
		local function wants(p)
			if railKinds[e.kind] then
				return true
			end
			return Terrain.waterDepth(p.X, p.Z) > -14
		end
		-- away from the water a rail is only there when the land next to the road really drops
		local function drop(line, k)
			local s = sideOf(line, k)
			for _, sg in { -1, 1 } do
				local q = line[k] + s * sg * (hw + 26)
				if Terrain.at(q.X, q.Z) < line[k].Y - 9 then
					return true
				end
			end
			return false
		end
		local runs, run = {}, nil
		for k, p in pts do
			local nearEnd = false
			for _, id in { e.a, e.b } do
				local nd = Map.Nodes[id]
				local busy = false
				for _, o in Map.EdgesAt[id] do
					if o.name ~= e.name or id == "M5" then
						busy = true
					end
				end
				if busy and (V3(nd[1], p.Y, nd[2]) - p).Magnitude < 78 then
					nearEnd = true
				end
			end
			if (wants(p) or drop(pts, k)) and not nearEnd then
				run = run or {}
				table.insert(run, p)
			elseif run then
				table.insert(runs, run)
				run = nil
			end
		end
		if run then
			table.insert(runs, run)
		end
		for ri, r in runs do
			if #r > 2 then
				local m = Kit.new("Rail")
				rail(m, r, hw + 0.4)
				local left = Kit.new("L")
				local rev = {}
				for k = #r, 1, -1 do
					table.insert(rev, r[k])
				end
				rail(left, rev, hw + 0.4)
				Kit.append(m, left)
				local p = Prefab.mesh(m, string.format("Rail %d %d", i, ri), { smooth = 30, props = { Anchored = true, Color = Color3.fromRGB(176, 180, 186), Material = Enum.Material.Metal } })
				p.CFrame = CFrame.new(p:GetAttribute("Offset"))
				p:SetAttribute("Edge", i)
				p.Parent = f
				for k = 1, #r - 1, 2 do
					local a, b = r[k], r[math.min(k + 2, #r)]
					local s = sideOf(r, k)
					for _, sg in { -1, 1 } do
						local pa, pb = a + s * sg * (hw + 1.1), b + sideOf(r, math.min(k + 2, #r)) * sg * (hw + 1.1)
						local wall = block(f, "RailWall", CFrame.lookAt((pa + pb) / 2, pb) + V3(0, 3, 0), V3(1.4, 7, (pb - pa).Magnitude + 0.6), { Transparency = 1, CastShadow = false, CanTouch = false, CustomPhysicalProperties = PhysicalProperties.new(1, 0.05, 0.1, 100, 1) })
						wall:SetAttribute("Edge", i)
					end
				end
				made += 1
			end
		end
	end
	return made
end

-- Decks, pillars and the suspension bridge
function R.bridges()
	local f = R.folder("Bridges")
	f:ClearAllChildren()
	local conc = { Material = Enum.Material.Concrete, Color = Color3.fromRGB(150, 150, 152) }
	for _, e in Map.Edges do
		local pts = Map.path(e, 12)
		local hw = Map.RoadTypes[e.kind].width / 2
		local since = 99
		for i = 2, #pts - 1 do
			local p = pts[i]
			local over = Terrain.waterDepth(p.X, p.Z) > -8
			if over then
				local s, d = sideOf(pts, i)
				local look = CFrame.lookAt(p, p + V3(d.X, d.Y, d.Z))
				block(f, "Deck", look * CFrame.new(0, -3.4, 0), V3(hw * 2 - 3, 3.4, 13), conc)
				since += 1
				if since >= 5 and e.name ~= "Rustport Bridge" then
					since = 0
					for _, sg in hw > 30 and { -0.6, 0, 0.6 } or { -0.5, 0.5 } do
						local top = p.Y - 5
						local h = top + 40
						local c = block(f, "Pillar", CFrame.new(p.X + s.X * sg * hw, top - h / 2, p.Z + s.Z * sg * hw) * CFrame.Angles(0, 0, math.pi / 2), V3(h, 7, 7), conc)
						c.Shape = Enum.PartType.Cylinder
					end
					block(f, "Cap", CFrame.lookAt(V3(p.X, p.Y - 6, p.Z), V3(p.X, p.Y - 6, p.Z) + V3(d.X, 0, d.Z)), V3(hw * 1.7, 3, 8), conc)
				end
			end
		end
	end
	-- the Rustport suspension bridge, painted signal orange-red
	local paint = { Material = Enum.Material.SmoothPlastic, MaterialVariant = "PaintSatin", Color = Color3.fromRGB(196, 62, 38) }
	local bx, hw = -520, 26
	local deckY = function(z)
		local path
		for _, e in Map.Edges do
			if e.name == "Rustport Bridge" then
				path = Map.path(e, 12)
			end
		end
		for i = 1, #path - 1 do
			if z >= path[i].Z and z <= path[i + 1].Z then
				return path[i]:Lerp(path[i + 1], (z - path[i].Z) / (path[i + 1].Z - path[i].Z)).Y
			end
		end
		return 0
	end
	local towers = { 588, 716 }
	for _, tz in towers do
		local dy = deckY(tz)
		for _, sg in { -1, 1 } do
			local x = bx + sg * (hw + 5)
			block(f, "Pier", CFrame.new(x, -14, tz), V3(14, 44, 18), conc)
			block(f, "Leg", CFrame.new(x, 8 + 62, tz), V3(6.5, 126, 9), paint)
			block(f, "LegTop", CFrame.new(x, 135, tz), V3(8, 5, 11), paint)
		end
		for _, y in { dy - 7, 62, 96, 126 } do
			block(f, "Cross", CFrame.new(bx, y, tz), V3((hw + 5) * 2, 5, 6), paint)
		end
		local beacon = block(f, "Beacon", CFrame.new(bx, 131, tz), V3(2.4, 2.4, 2.4), { Material = Enum.Material.Neon, Color = Color3.fromRGB(255, 40, 30) })
		beacon.Shape = Enum.PartType.Ball
	end
	local cable = Kit.new("Cables")
	for _, sg in { -1, 1 } do
		local x = bx + sg * (hw + 5)
		local path = {}
		local function sag(z0, y0, z1, y1, dip)
			for k = 0, 14 do
				local t = k / 14
				table.insert(path, V3(x, y0 + (y1 - y0) * t - dip * 4 * t * (1 - t), z0 + (z1 - z0) * t))
			end
		end
		sag(492, 2, 588, 137, 16)
		sag(588.5, 137, 715.5, 137, 74)
		sag(716, 137, 822, 2, 16)
		Kit.tube(cable, path, 0.8, 8, 1)
		for z = 510, 806, 11 do
			local cy
			for i = 1, #path - 1 do
				if z >= path[i].Z and z <= path[i + 1].Z and path[i + 1].Z > path[i].Z then
					cy = path[i]:Lerp(path[i + 1], (z - path[i].Z) / (path[i + 1].Z - path[i].Z)).Y
				end
			end
			local dy = deckY(z)
			if cy and cy > dy + 4 then
				Kit.tube(cable, { V3(x, dy - 1, z), V3(x, cy, z) }, 0.18, 5, 2)
			end
		end
	end
	local c = Prefab.mesh(cable, "Bridge cables", { smooth = 50, props = { Anchored = true, Color = paint.Color, Material = Enum.Material.SmoothPlastic, MaterialVariant = "PaintSatin" } })
	c.CFrame = CFrame.new(c:GetAttribute("Offset"))
	c.Parent = f
	return #f:GetChildren()
end

return R
