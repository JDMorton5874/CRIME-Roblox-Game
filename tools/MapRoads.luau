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
local function skin(kind)
	return Content.fromUri(Tex.saved("Road_" .. kind .. "_color", 3))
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

local function trimmed(e, step)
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
	cutFrom(pts, junctionCut(e, e.a) + sideCut(e, e.a, step))
	local rev = {}
	for i = #pts, 1, -1 do
		table.insert(rev, pts[i])
	end
	cutFrom(rev, junctionCut(e, e.b) + sideCut(e, e.b, step))
	local out = {}
	for i = #rev, 1, -1 do
		table.insert(out, rev[i])
	end
	return out
end
R.trimmed = trimmed

-- ghosts holds the first point of the road before and after, so two pieces share the same edge line
local ghosts = {}
local function sideOf(pts, i)
	local g = ghosts[pts]
	local d = (pts[i + 1] or g and g[2] or pts[i]) - (pts[i - 1] or g and g[1] or pts[i])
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
		if straight(pts) and not ghosts[pts][1] and not ghosts[pts][2] then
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
		-- plain tarmac over the main road's edge line where this road joins it
		for _, id in { e.a, e.b } do
			local a, b = through(e, id)
			if a then
				local tip = id == e.a and pts[1] or pts[#pts]
				local inner = id == e.a and pts[2] or pts[#pts - 1]
				local pa, best = Map.path(a, 4), nil
				for _, o in { a, b } do
					local path = Map.path(o, 4)
					for k = 1, #path - 1 do
						local d = (V3(path[k].X, 0, path[k].Z) - V3(tip.X, 0, tip.Z)).Magnitude
						if not best or d < best[1] then
							best = { d, path[k], (path[k + 1] - path[k]) }
						end
					end
				end
				local along = V3(best[3].X, 0, best[3].Z).Unit
				local across = along:Cross(V3(0, 1, 0))
				if across:Dot(V3(inner.X - best[2].X, 0, inner.Z - best[2].Z)) < 0 then
					across = -across
				end
				local mainHalf = Map.RoadTypes[a.kind].width / 2
				local mine = (V3(inner.X - tip.X, 0, inner.Z - tip.Z)).Unit
				local sin = math.max(0.35, math.abs(mine:Dot(across)))
				local reach = (mainHalf - V3(tip.X - best[2].X, 0, tip.Z - best[2].Z):Dot(across)) / sin
				local at = tip + mine * reach
				local cf = CFrame.lookAt(V3(at.X, 0, at.Z), V3(at.X, 0, at.Z) + across) + V3(0, Map.Nodes[id][3] or 0, 0)
				local patch = Instance.new("Part")
				patch.Name = "Mouth"
				patch.Anchored = true
				patch.CanCollide, patch.CanQuery, patch.CanTouch, patch.CastShadow = false, false, false, false
				patch.Material = Enum.Material.Asphalt
				patch.MaterialVariant = "RoadPlain"
				patch.Color = Color3.new(1, 1, 1)
				patch.Size = V3(hw * 2 / sin - 1, 0.1, 9)
				patch.CFrame = cf * CFrame.new(0, 0.12, 0.8)
				patch.Parent = p
			end
		end
		made += 1
	end
	return made
end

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

local grip = PhysicalProperties.new(1, 0.7, 0.05, 1, 1)

local function triangle(f, a, b, c, look)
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

-- Earth banks beside sloping roads, from the edge of the tarmac down to the land, so a car can drive back up anywhere
function R.banks()
	local f = R.folder("Banks")
	f:ClearAllChildren()
	local only = RaycastParams.new()
	only.FilterType = Enum.RaycastFilterType.Include
	only.FilterDescendantsInstances = { workspace.Terrain }
	only.IgnoreWater = true
	local n = 0
	for _, e in Map.Edges do
		if slopes(e) then
			local line = Map.path(e, 16)
			ghosts[line] = { continuing(e, e.a), continuing(e, e.b) }
			local hw = Map.RoadTypes[e.kind].width / 2
			for _, sg in { -1, 1 } do
				local last = nil
				for i, p in line do
					local s = sideOf(line, i) * sg
					local edge = p + s * (hw - 0.2) + V3(0, R.lift[e.kind] - 0.05, 0)
					local far = p + s * (hw + 26)
					local hit = workspace:Raycast(V3(far.X, far.Y + 60, far.Z), V3(0, -160, 0), only)
					local here = nil
					if hit and Terrain.waterDepth(far.X, far.Z) < -16 and Terrain.roadGap(far.X, far.Z) > 9 and hit.Position.Y < edge.Y - 0.3 and hit.Position.Y > edge.Y - 26 then
						here = { edge, V3(far.X, hit.Position.Y - 0.4, far.Z), hit.Material }
					end
					if here and last then
						local mat = here[3] == Enum.Material.Water and Enum.Material.Grass or here[3]
						local look = { Transparency = 0, Name = "Bank", Material = mat, Color = workspace.Terrain:GetMaterialColor(mat) }
						triangle(f, last[1], last[2], here[1], look)
						triangle(f, last[2], here[2], here[1], look)
						n += 1
					end
					last = here
				end
			end
			task.wait()
		end
	end
	return n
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
