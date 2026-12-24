--[[
	MapTerrain: shapes the land around the roads in MapData and writes it as terrain voxels.
	Heights are kept in _G.CountyHeights so the other builders can stand things on the ground.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local mapSource = ReplicatedStorage.Shared.MapData:Clone()
mapSource.Parent = script
local Map = require(mapSource)

local T = {}
local STEP = 4
local X0, X1, Z0, Z1 = -1600, 3104, -1600, 1536
local NX, NZ = (X1 - X0) / STEP, (Z1 - Z0) / STEP

local function smooth(a, b, x)
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Level areas for buildings: centre, half sizes, height
T.pads = {
	{ 600, 330, 300, 215, 0 },
	{ 1330, 1010, 100, 120, 6 },
	{ 1510, 230, 130, 150, 5 },
	{ 1296, -1201, 32, 26, 262 },
	{ -640, -1115, 70, 62, 0 },
	{ 1120, 420, 52, 48, 1 },
	{ 440, 0, 260, 122, 0 },
	{ 1560, 1010, 80, 420, 6 },
	-- deep desert: clinic, ghost town, salt lake, oil field, solar farm, plane boneyard, last stop
	{ 1826, 284, 66, 50, 11 },
	{ 1806, 1140, 82, 64, 6 },
	{ 2290, 935, 200, 135, 3 },
	{ 2500, 25, 120, 64, 27 },
	{ 2640, 800, 84, 72, 18 },
	{ 2080, 1312, 116, 56, 6 },
	{ 2486, 1304, 86, 52, 8 },
}

-- Places covered with slabs: x0, x1, z0, z1
T.built = { { -980, 180, -460, 460 }, { 226, 654, -118, 118 }, { -1142, -1026, -456, 456 }, { -690, 460, 1055, 1086 } }

-- True when something is built over this spot: looks up from below
local above = RaycastParams.new()
above.FilterType = Enum.RaycastFilterType.Include
above.RespectCanCollide = true
local function covered(x, z)
	for ox = -1, 1, 2 do
		for oz = -1, 1, 2 do
			local hit = workspace:Raycast(Vector3.new(x + ox * 1.5, -30, z + oz * 1.5), Vector3.new(0, 33, 0), above)
			if hit then
				return true
			end
		end
	end
	return false
end

-- 1 where Palm Beach is, 0 where the highway runs right along the water
function T.beach(z)
	return smooth(-560, -430, z) * smooth(536, 436, z)
end

-- x of the waterline on the west side
function T.coast(z)
	local wobble = math.noise(z / 190, 3.7) * 26
	local b = T.beach(z)
	return (-1268 + wobble) * (1 - b) + (-1424 + wobble * 0.7 + math.noise(z / 74, 9.4) * 16) * b
end

-- How far into the water a point is. Negative on land.
function T.waterDepth(x, z)
	local west = T.coast(z) - x
	local ch = Map.Water.channel
	local channel = math.min(z - ch.z0, ch.z1 - z, ch.x1 - x)
	local southWest = math.min(-700 - x, z - 700)
	local south = math.min(z - 1086, 1010 + math.noise(z / 120, 9.1) * 30 - x)
	return math.max(west, channel, southWest, south), west > math.max(channel, southWest, south)
end

function T.heights()
	local solid = {}
	for _, f in workspace.Map:GetChildren() do
		if not table.find({ "RoadCollision", "Banks", "Mouths", "Roads", "Border", "Trees", "DeepDesert", "Rails" }, f.Name) then
			table.insert(solid, f)
		end
	end
	above.FilterDescendantsInstances = solid
	local samples, bridges = {}, {}
	local near64 = {} -- every road point, bridges too, in 64 stud squares
	for _, e in Map.Edges do
		local hw = Map.RoadTypes[e.kind].width / 2
		local line = Map.path(e, 12)
		-- a road stops with a straight cut: without this the digging under it would go on past its end
		local function cut(at, from)
			local d = (at - from) * Vector3.new(1, 0, 1)
			d = d.Unit
			return { at.X, at.Z, d.X, d.Z }
		end
		local first, last = cut(line[1], line[2]), cut(line[#line], line[#line - 1])
		for i, p in line do
			local depth = T.waterDepth(p.X, p.Z)
			local rec = { p.X, p.Z, p.Y, hw }
			rec[5] = e.kind == "mountain"
			rec[6] = (i - 1) * 12 < hw + 14 and first or nil
			rec[7] = (#line - i) * 12 < hw + 14 and last or nil
			local nk = math.floor(p.X / 64) * 4096 + math.floor(p.Z / 64)
			near64[nk] = near64[nk] or {}
			table.insert(near64[nk], rec)
			if depth > -10 then
				table.insert(bridges, rec)
			else
				table.insert(samples, rec)
			end
		end
	end
	-- the lookout car park counts as mountain road too
	do
		local k = math.floor(1296 / 64) * 4096 + math.floor(-1192 / 64)
		near64[k] = near64[k] or {}
		table.insert(near64[k], { 1296, -1201, 261.6, 42, true })
	end
	-- car parks: slabs with the tag Lot. The land comes up to their edge, so nothing has to cover a gap
	local lots = {}
	for _, s in CollectionService:GetTagged("Lot") do
		table.insert(lots, { s.Position.X, s.Position.Z, s.Size.X / 2, s.Size.Z / 2, s.Position.Y + s.Size.Y / 2 })
	end
	-- buckets for fast nearest-road lookups
	local cell = 64
	local bucket = {}
	for _, s in samples do
		local k = math.floor(s[1] / cell) * 4096 + math.floor(s[2] / cell)
		bucket[k] = bucket[k] or {}
		table.insert(bucket[k], s)
	end

	-- broad shape: height of the nearby roads, blended by distance, on a 32 stud grid
	local CS = 32
	local cx, cz = (X1 - X0) / CS, (Z1 - Z0) / CS
	local coarse = {}
	for i = 0, cx do
		coarse[i] = {}
		local x = X0 + i * CS
		for j = 0, cz do
			local z = Z0 + j * CS
			local sw, sy = 0, 0
			for k = 1, #samples, 2 do
				local s = samples[k]
				local dx, dz = s[1] - x, s[2] - z
				local d2 = dx * dx + dz * dz + 900
				local w = 1 / (d2 * d2)
				sw += w
				sy += w * s[3]
			end
			coarse[i][j] = sy / sw
		end
		if i % 6 == 0 then
			task.wait()
		end
	end

	local H, D = {}, {}
	for i = 0, NX do
		local x = X0 + i * STEP
		local col, dcol = table.create(NZ + 1, 0), table.create(NZ + 1, 0)
		for j = 0, NZ do
			local z = Z0 + j * STEP
			local gx, gz = (x - X0) / CS, (z - Z0) / CS
			local ix, iz = math.min(math.floor(gx), cx - 1), math.min(math.floor(gz), cz - 1)
			local fx, fz = gx - ix, gz - iz
			local a = coarse[ix][iz] * (1 - fx) + coarse[ix + 1][iz] * fx
			local b = coarse[ix][iz + 1] * (1 - fx) + coarse[ix + 1][iz + 1] * fx
			local base = a * (1 - fz) + b * fz

			-- nearest road
			local best, near = 260, nil
			local low = math.huge -- lowest road that covers this spot, so ramps do not bury a street below
			local bx, bz = math.floor(x / cell), math.floor(z / cell)
			for r = 0, 2 do
				for ox = -r, r do
					for oz = -r, r do
						if math.max(math.abs(ox), math.abs(oz)) == r then
							local list = bucket[(bx + ox) * 4096 + bz + oz]
							if list then
								for _, s in list do
									local dx, dz = s[1] - x, s[2] - z
									local d = math.sqrt(dx * dx + dz * dz) - s[4]
									for q = 6, 7 do
										local c = s[q]
										if c then
											d = math.max(d, (x - c[1]) * c[3] + (z - c[2]) * c[4])
										end
									end
									if d < best then
										best, near = d, s
									end
									if d < 5 and s[3] < low then
										low = s[3]
									end
								end
							end
						end
					end
				end
				if r > 0 and near and best < (r - 0.2) * cell then
					break
				end
			end

			local mount = smooth(180, 620, x) * smooth(-120, -460, z)
			local north = smooth(-1310, -1450, z)
			local desert = smooth(1020, 1120, x) * smooth(-120, 60, z)
			local east = smooth(2960, 3080, x)
			local deep = smooth(1660, 1800, x)
			local edgeN = deep * smooth(-70, -230, z)
			local south = smooth(1430, 1520, z) * smooth(1040, 1120, x)
			local far = smooth(20, 170, best)
			local n1 = math.noise(x / 210, z / 210, 1.3)
			local n2 = math.noise(x / 74, z / 74, 5.1)
			local n3 = math.noise(x / 27, z / 27, 8.8)
			local ridge = 1 - math.abs(math.noise(x / 165, z / 165, 2.2)) * 2
			local h = base
			h += far * mount * (34 + 74 * ridge * ridge + 26 * n2 + 7 * n3)
			h += north * (54 + 60 * n1 + 22 * n2 + 5 * n3) * smooth(0, 90, best)
			h += far * desert * (5 + 9 * n1 + 4 * n2)
			-- flat-topped mesas on the desert edge
			local mesa = math.max(east * (0.75 + n1), south * (0.8 + n1), edgeN * (0.85 + n1))
			h += (1 - mount) * smooth(0.35, 0.62, mesa) * (74 + 16 * n1) * smooth(0, 60, best)
			h += far * (1 - mount) * (1 - desert) * (1.4 * n2 + 1.2)
			if deep > 0 then
				-- long dunes, and here and there a butte standing on its own
				local wave = 1 - math.abs(math.noise(x / 88 + z / 260, z / 150, 6.6)) * 2
				h += far * desert * deep * 11 * wave * wave
				local butte = smooth(0.26, 0.36, math.noise(x / 190, z / 190, 12.7))
				h += butte * desert * deep * (1 - mount) * (58 + 26 * n1) * smooth(34, 90, best)
			end

			if near then
				local reach = 22 + 34 * mount
				local t = smooth(7, 7 + reach, best)
				h = (math.min(near[3], low) - 0.28) * (1 - t) + h * t -- level with the edge of the road
				-- a trench under the tarmac keeps rough far-away terrain from poking through the road
				h -= 5 * smooth(-2.5, -9, best)
			end
			for _, p in T.pads do
				local out = math.max(math.abs(x - p[1]) - p[3], math.abs(z - p[2]) - p[4])
				if out < 40 then
					local t = smooth(4, 40, out)
					local pinned = near and smooth(4, 26, best) or 1
					h = h * (1 - (1 - t) * pinned) + (p[5] - 1.2) * (1 - t) * pinned
				end
			end

			local depth, beach = T.waterDepth(x, z)
			if beach then
				if depth > -64 then
					local t = smooth(-64, 10, depth)
					if best > 4 or depth > -20 then
						h = h * (1 - t) + -10.5 * t
					end
					if depth > 0 then
						h = -10.5 - math.min(depth * 0.22, 26)
					end
					if near and best > -1 and best < 40 then
						h = math.max(h, math.min(near[3], low) - 0.3 - math.max(0, best - 5) * 0.36)
					end
				end
				local wide = T.beach(z)
				if wide > 0 and best > -1 and x < -1200 then
					-- Palm Beach: almost level with the road, it only dips where the waves come in
					local p
					if depth < -58 then
						p = -0.15 - 3.2 * math.clamp((depth + 172) / 114, 0, 1) ^ 1.3
					elseif depth < 0 then
						p = -3.35 - 5.2 * (depth + 58) / 58
					else
						p = -8.55 - math.min(depth * 0.2, 28)
					end
					p += (n2 * 0.5 + n3 * 0.25) * smooth(-165, -120, depth) * smooth(10, -20, depth)
					h = h * (1 - wide) + p * wide
				end
			elseif depth > -3 then
				h = -26 - math.min(math.max(depth, 0) * 0.1, 8)
			end
			-- Far away Roblox draws terrain with blocks up to 32 studs wide, so the ground around a slope
			-- has to stay under the lowest piece of road in that range, not only under the road itself
			local cap = math.huge
			local span = mount > 0 and 2 or 1
			for ox = -span, span do
				for oz = -span, span do
					local list = near64[(math.floor(x / 64) + ox) * 4096 + math.floor(z / 64) + oz]
					if list then
						for _, s in list do
							local dx, dz = s[1] - x, s[2] - z
							local d = math.sqrt(dx * dx + dz * dz) - s[4]
							if s[5] and d < 110 then
								-- steep ground is drawn very roughly from afar, so mountain roads stand well clear of it
								cap = math.min(cap, s[3] - 6 + math.max(0, d - 48) * 1.2)
							elseif d < 64 then
								cap = math.min(cap, s[3] - 0.28 + math.max(0, d - 26) * 1.1)
							end
						end
					end
				end
			end
			-- no grass may grow through the floors of built-up areas
			for _, b in T.built do
				if x > b[1] - 6 and x < b[2] + 6 and z > b[3] - 6 and z < b[4] + 6 and best > 0 and covered(x, z) then
					cap = math.min(cap, -3.4)
				end
			end
			h = math.min(h, cap)
			for _, l in lots do
				local ox, oz = math.abs(x - l[1]) - l[3], math.abs(z - l[2]) - l[4]
				if ox < 44 and oz < 44 then
					local out = math.max(ox, oz)
					if ox > 0 and oz > 0 then
						out = math.sqrt(ox * ox + oz * oz)
					end
					local edge = l[5] - 0.35
					-- land next to a road stays below it, much more so in the mountains where slopes are drawn roughly
					local steep = near and near[5]
					local street = near and math.min(near[3], low) - (steep and 7 or 0.35) or -99
					local limit = near and street + math.max(0, best - (steep and 6 or 4)) * (steep and 0.9 or 0.5) - 5 * smooth(-1, -8, best) or math.huge
					if out < -3 then
						h = math.min(math.max(edge - 0.35 * (-3 - out), edge - 1.4), limit)
					elseif depth < -12 then
						local t = smooth(4, 42, out)
						h = best < 0 and math.min(h, limit) or math.min(h * t + edge * (1 - t), math.max(limit, h))
					end
				end
			end
			col[j + 1] = h
			dcol[j + 1] = best
		end
		H[i], D[i] = col, dcol
		if i % 12 == 0 then
			task.wait()
		end
	end
	_G.CountyHeights = { H = H, D = D, X0 = X0, Z0 = Z0, STEP = STEP, NX = NX, NZ = NZ, bridges = bridges }
	return _G.CountyHeights
end

-- Ground height at any point, from the saved grid
function T.at(x, z)
	local g = _G.CountyHeights
	local gx = math.clamp((x - g.X0) / g.STEP, 0, g.NX - 0.001)
	local gz = math.clamp((z - g.Z0) / g.STEP, 0, g.NZ - 0.001)
	local i, j = math.floor(gx), math.floor(gz)
	local fx, fz = gx - i, gz - j
	local a = g.H[i][j + 1] * (1 - fx) + g.H[i + 1][j + 1] * fx
	local b = g.H[i][j + 2] * (1 - fx) + g.H[i + 1][j + 2] * fx
	return a * (1 - fz) + b * fz
end

function T.roadGap(x, z)
	local g = _G.CountyHeights
	local i = math.clamp(math.round((x - g.X0) / g.STEP), 0, g.NX)
	local j = math.clamp(math.round((z - g.Z0) / g.STEP), 0, g.NZ)
	return g.D[i][j + 1]
end

local M = Enum.Material
local function surface(x, z, h, slope, depthWater, beach)
	local n = math.noise(x / 46, z / 46, 4.4)
	if beach and depthWater > -84 or x < -1216 and T.beach(z) > 0.02 then
		return M.Sand
	end
	if h < -7 then
		return M.Sand
	end
	local desert = x > 1010 + n * 30 and (z > -90 + n * 60 or x > 1660 and h < 120 and z > -420)
	if desert then
		if ((x - 2290) / 196) ^ 2 + ((z - 935) / 132) ^ 2 < 1 and h < 4 then
			return M.Salt
		end
		if slope > 0.95 then
			return M.Sandstone
		end
		return M.Sand
	end
	if slope > 1.15 then
		return n > 0.1 and M.Slate or M.Rock
	elseif slope > 0.8 then
		return n > 0 and M.Rock or M.Ground
	end
	if h > 222 + n * 26 then
		return M.Snow
	end
	if h > 60 then
		return n > 0.18 and M.Ground or M.LeafyGrass
	end
	return n > 0.34 and M.LeafyGrass or M.Grass
end

-- Takes away everything in these columns, for places where the land gets lower than it was
function T.clear(i0, i1)
	for x = X0 + i0 * STEP, X0 + i1 * STEP - 1, 128 do
		workspace.Terrain:FillRegion(Region3.new(Vector3.new(x, -64, Z0), Vector3.new(math.min(x + 128, X0 + i1 * STEP), 420, Z1)), 4, M.Air)
		task.wait()
	end
end

-- Writes columns i0..i1. Call in slices so Studio stays responsive.
function T.write(i0, i1)
	local g = _G.CountyHeights
	local terrain = workspace.Terrain
	local CH = 32
	local cells = 0
	for ci = i0, math.min(i1, NX - 1), CH do
		for cj = 0, NZ - 1, CH do
			local w, d = math.min(CH, NX - ci), math.min(CH, NZ - cj)
			local lo, hi = math.huge, -math.huge
			for i = ci, ci + w do
				local c = g.H[math.min(i, NX)]
				for j = cj, cj + d do
					local h = c[math.min(j, NZ) + 1]
					lo, hi = math.min(lo, h), math.max(hi, h)
				end
			end
			local yb = math.floor((lo - 16) / 4) * 4
			local yt = math.ceil((hi + 5) / 4) * 4
			local ny = (yt - yb) / 4
			local mats, occ = table.create(w), table.create(w)
			for a = 1, w do
				mats[a], occ[a] = table.create(ny), table.create(ny)
				for y = 1, ny do
					mats[a][y], occ[a][y] = table.create(d, M.Air), table.create(d, 0)
				end
			end
			for a = 1, w do
				local i = ci + a - 1
				local x = X0 + i * STEP + 2
				local c, c2 = g.H[i], g.H[i + 1]
				for b = 1, d do
					local j = cj + b - 1
					local z = Z0 + j * STEP + 2
					local h00, h10, h01, h11 = c[j + 1], c2[j + 1], c[j + 2], c2[j + 2]
					local h = (h00 + h10 + h01 + h11) / 4
					local sx, sz = (h10 + h11 - h00 - h01) / 8, (h01 + h11 - h00 - h10) / 8
					local slope = math.sqrt(sx * sx + sz * sz)
					local depth, beach = T.waterDepth(x, z)
					local top = surface(x, z, h, slope, depth, beach)
					local deep = (x > 1010 and (z > -90 or x > 1660 and z > -420)) and M.Sandstone or (h > 40 and M.Rock or M.Ground)
					for y = 1, ny do
						local base = yb + (y - 1) * 4
						local f = (h - 2 - base) / 4 -- the drawn surface sits 2 studs above the filled part of a cell
						if f > 0 then
							occ[a][y][b] = math.min(f, 1)
							mats[a][y][b] = f > 2.6 and deep or top
						end
					end
				end
			end
			local region = Region3.new(Vector3.new(X0 + ci * STEP, yb, Z0 + cj * STEP), Vector3.new(X0 + (ci + w) * STEP, yt, Z0 + (cj + d) * STEP))
			terrain:WriteVoxels(region, 4, mats, occ)
			cells += w * d * ny
		end
		task.wait()
	end
	return cells
end

-- Real water carries on 500 studs past the wall, so nobody ever sees where it stops. It only needs to be thin there.
function T.farWater()
	local terrain = workspace.Terrain
	local function sheet(x0, x1, z0, z1)
		for x = x0, x1 - 1, 500 do
			for z = z0, z1 - 1, 500 do
				local a, b = Vector3.new(x, -16, z), Vector3.new(math.min(x + 500, x1), -8, math.min(z + 500, z1))
				terrain:FillBlock(CFrame.new((a + b) / 2), b - a, M.Water)
			end
			task.wait()
		end
	end
	sheet(-2100, -1600, -1600, 2040)
	sheet(-1600, 1100, 1536, 2040)
end

function T.water()
	local terrain = workspace.Terrain
	-- fills every empty cell below y = -8 with water, in strips
	local function fill(x0, x1, z0, z1)
		for x = x0, x1 - 1, 256 do
			for z = z0, z1 - 1, 256 do
				terrain:ReplaceMaterial(Region3.new(Vector3.new(x, -48, z), Vector3.new(math.min(x + 256, x1), -8, math.min(z + 256, z1))), 4, M.Air, M.Water)
			end
			task.wait()
		end
	end
	fill(-1600, -1152, -1600, 1536)
	T.farWater()
	fill(-1152, 512, 544, 768)
	fill(-1152, -640, 768, 1536)
	fill(-640, 1088, 1072, 1536)
	terrain.WaterColor = Color3.fromRGB(22, 74, 92)
	terrain.WaterReflectance = 0.9
	terrain.WaterTransparency = 0.35
	terrain.WaterWaveSize = 0.16
	terrain.WaterWaveSpeed = 9
	terrain:SetMaterialColor(M.Grass, Color3.fromRGB(92, 116, 66))
	terrain:SetMaterialColor(M.LeafyGrass, Color3.fromRGB(80, 104, 58))
	terrain:SetMaterialColor(M.Sand, Color3.fromRGB(214, 184, 138))
	terrain:SetMaterialColor(M.Salt, Color3.fromRGB(232, 228, 218))
	terrain:SetMaterialColor(M.Sandstone, Color3.fromRGB(176, 108, 74))
	terrain:SetMaterialColor(M.Rock, Color3.fromRGB(106, 102, 100))
	terrain:SetMaterialColor(M.Slate, Color3.fromRGB(88, 88, 92))
	terrain:SetMaterialColor(M.Ground, Color3.fromRGB(116, 98, 74))
end

return T
