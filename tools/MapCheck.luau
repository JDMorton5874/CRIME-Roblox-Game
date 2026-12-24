--[[
	MapCheck: looks for places where a player could end up where nobody should be.
	The county is cut into 4 stud columns. In every column all the free spaces between solid things are found, and from
	the open air the check walks into every space a person fits through (5 studs high, 7 studs of jump).
	What it reports: reachable spaces below the ground or a road, reachable columns without any floor.
]]
local Check = {}
local V3 = Vector3.new
local STEP = 4
local TALL, JUMP = 5, 7.4

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.RespectCanCollide = true
params.IgnoreWater = true

-- free spaces of one column, from the top: { floor, ceiling, what is above, what is below }
local function column(x, z, top)
	local out = {}
	local y, ceil, over = top, math.huge, nil
	for _ = 1, 9 do
		local hit = workspace:Raycast(V3(x, y, z), V3(0, -70 - y, 0), params)
		if not hit then
			table.insert(out, { -math.huge, ceil, over, nil })
			break
		end
		local floor = hit.Position.Y
		if ceil - floor >= TALL then
			table.insert(out, { floor, ceil, over, hit.Instance })
		end
		if hit.Instance == workspace.Terrain then
			break -- solid all the way down
		end
		-- the next space starts under this part: go below it, then look up for its underside
		local below = workspace:Raycast(V3(x, floor - 0.02, z), V3(0, -70 - floor, 0), params)
		if not below then
			table.insert(out, { -math.huge, floor, hit.Instance, nil })
			break
		end
		local up = workspace:Raycast(V3(x, below.Position.Y + 0.02, z), V3(0, floor - below.Position.Y, 0), params)
		ceil, over = up and up.Position.Y or floor, up and up.Instance or hit.Instance
		y = floor - 0.02
	end
	return out
end

-- nothing in between: knee and chest height
local function free(x, z, a, dx, dz, b)
	local low = math.max(a[1], b[1])
	for _, h in { 1.6, 4 } do
		if workspace:Raycast(V3(x, low + h, z), V3(dx * STEP, 0, dz * STEP), params) or workspace:Raycast(V3(x + dx * STEP, low + h, z + dz * STEP), V3(-dx * STEP, 0, -dz * STEP), params) then
			return false
		end
	end
	return true
end

function Check.area(x0, x1, z0, z1, found)
	params.FilterDescendantsInstances = { workspace.Map, workspace.Terrain }
	local nx, nz = math.floor((x1 - x0) / STEP), math.floor((z1 - z0) / STEP)
	local cols = {}
	for i = 0, nx do
		cols[i] = {}
		for j = 0, nz do
			cols[i][j] = column(x0 + i * STEP + 0.37, z0 + j * STEP + 0.61, 470)
		end
	end
	local queue, seen = {}, {}
	local function visit(i, j, k, from)
		local id = (i * 1024 + j) * 16 + k
		if not seen[id] then
			seen[id] = from or true
			table.insert(queue, { i, j, k })
		end
	end
	for i = 0, nx do
		for j = 0, nz do
			local s = cols[i][j][1]
			if s and s[2] == math.huge then
				visit(i, j, 1)
			end
		end
	end
	local at = 1
	while queue[at] do
		local i, j, k = table.unpack(queue[at])
		at += 1
		local a = cols[i][j][k]
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local c = cols[i + d[1]] and cols[i + d[1]][j + d[2]]
			for n, b in c or {} do
				if b[1] - a[1] <= JUMP and math.min(a[2], b[2]) - math.max(a[1], b[1]) >= TALL then
					if k == 1 and n == 1 and a[2] == math.huge and b[2] == math.huge or free(x0 + i * STEP + 0.37, z0 + j * STEP + 0.61, a, d[1], d[2], b) then
						visit(i + d[1], j + d[2], n, a)
					end
				end
			end
		end
		if k > 1 or a[1] == -math.huge then
			local over = a[3]
			local x, z = x0 + i * STEP, z0 + j * STEP
			if a[1] == -math.huge then
				table.insert(found, { "no floor", x, a[2] == math.huge and 0 or a[2], z, over })
			elseif over and (over == workspace.Terrain or over.Name == "RoadBox" or over.Name:find("Bank") or over.Name:find("Mouth") or over.Name:find("Road") or over.Name == "LotRamp" or over.Name == "Gutter" or over.Name == "Promenade") then
				table.insert(found, { "under " .. (over == workspace.Terrain and "ground" or over.Name), x, a[1], z, over, a[2] })
			elseif a[2] - a[1] < 6.5 and a[4] ~= workspace.Terrain then
				table.insert(found, { "low", x, a[1], z, over, a[2] })
			end
		end
	end
	-- and back again: from every road, and from the rim of this piece of map, walk the other way
	local home, line = {}, {}
	local function back(i, j, k)
		local id = (i * 1024 + j) * 16 + k
		if seen[id] and not home[id] then
			home[id] = true
			table.insert(line, { i, j, k })
		end
	end
	for i = 0, nx do
		for j = 0, nz do
			for k, s in cols[i][j] do
				if i == 0 or j == 0 or i == nx or j == nz or s[4] and s[4].Name:find("Road") then
					back(i, j, k)
				end
			end
		end
	end
	at = 1
	while line[at] do
		local i, j, k = table.unpack(line[at])
		at += 1
		local a = cols[i][j][k]
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local c = cols[i + d[1]] and cols[i + d[1]][j + d[2]]
			for n, b in c or {} do
				if a[1] - b[1] <= JUMP and math.min(a[2], b[2]) - math.max(a[1], b[1]) >= TALL then
					if free(x0 + i * STEP + 0.37, z0 + j * STEP + 0.61, a, d[1], d[2], b) then
						back(i + d[1], j + d[2], n)
					end
				end
			end
		end
	end
	for id in seen do
		if not home[id] then
			local k = id % 16
			local cell = (id - k) / 16
			local i, j = cell // 1024, cell % 1024
			local a = cols[i][j][k]
			table.insert(found, { "no way out", x0 + i * STEP, a[1], z0 + j * STEP, a[4], a[2] })
		end
	end
	return #queue
end

-- groups findings that touch each other
function Check.groups(found, reach)
	local groups = {}
	for _, f in found do
		local mine
		for _, g in groups do
			if g.kind == f[1] and math.abs(g.x - f[2]) < reach + g.r and math.abs(g.z - f[4]) < reach + g.r and math.abs(g.y - f[3]) < 14 then
				mine = g
				break
			end
		end
		if mine then
			mine.n += 1
			mine.r = math.max(mine.r, math.abs(mine.x - f[2]), math.abs(mine.z - f[4]))
		else
			table.insert(groups, { kind = f[1], x = f[2], y = f[3], z = f[4], r = 0, n = 1, over = f[5], top = f[6] })
		end
	end
	table.sort(groups, function(a, b)
		return a.n > b.n
	end)
	return groups
end

return Check
