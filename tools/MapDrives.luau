--[[
	MapDrives: a real way in for every car park in the city. Drops the kerb, lays tarmac across the pavement,
	clears trees and bins out of the way and writes the list down for the GPS in Shared.MapDrives.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local R = require(script.Parent.MapRoads)
local B = require(script.Parent.Build)
local V3 = Vector3.new
local D = {}
local WIDE = 24

local sides = { { V3(1, 0, 0), V3(0, 0, 1) }, { V3(-1, 0, 0), V3(0, 0, 1) }, { V3(0, 0, 1), V3(1, 0, 0) }, { V3(0, 0, -1), V3(1, 0, 0) } }
local soft = { TreeA = 1, TreeB = 1, Palm = 1, Bin = 1, Bench = 1, Hydrant = 1, Planter = 2, Vending = 2, Dumpster = 2, Conex = 2, Crate = 1, Lamp = 3, Barrier = 2 }

function D.city()
	local f = R.folder("Driveways")
	f:ClearAllChildren()
	local rows, report = {}, {}
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Include
	for _, block in workspace.Map.Downtown:GetChildren() do
		local slab = block:FindFirstChild("Slab")
		local lots = {}
		for _, p in block:GetChildren() do
			local s = p:IsA("BasePart") and p.Size
			if s and p.MaterialVariant == "RoadPlain" and math.min(s.X, s.Z) > 25.5 and p.Position.Y + s.Y / 2 < 0.72 then
				table.insert(lots, p)
			end
		end
		over.FilterDescendantsInstances = { block }
		for _, lot in lots do
			local best = {}
			for _, s in sides do
				local out, along = s[1], s[2]
				local half = math.abs(out:Dot(lot.Size)) / 2
				local edge = lot.Position + out * half
				local far = slab.Position + out * math.abs(out:Dot(slab.Size)) / 2
				local gap = (far - edge):Dot(out)
				local room = math.abs(along:Dot(lot.Size)) / 2 - WIDE / 2
				local pick = nil
				if gap > 0 and gap < 74 then
					for o = -math.max(room, 0), math.max(room, 0), 4 do
						local c = edge + out * gap / 2 + along * o
						-- not right at a crossing
						local fromCorner = math.abs(along:Dot(slab.Size)) / 2 - math.abs((c - slab.Position):Dot(along))
						if fromCorner > 30 then
							local cost, clear, bad = gap * 0.08 + math.abs(o) * 0.03, {}, false
							local size = V3(math.abs(out.X) > 0.5 and gap + 4 or WIDE - 2, 9, math.abs(out.Z) > 0.5 and gap + 4 or WIDE - 2)
							for _, q in workspace:GetPartBoundsInBox(CFrame.new(c.X, 5.6, c.Z), size, over) do
								local top = q
								while top.Parent ~= block do
									top = top.Parent
								end
								if q ~= lot and top ~= slab and not (q.Position.Y + q.Size.Y / 2 < 1) then
									local w = soft[top.Name]
									if w then
										if not clear[top] then
											clear[top] = true
											cost += w
										end
									elseif q.Transparency < 1 or q.CanCollide then
										bad = true
										break
									end
								end
							end
							if not bad and (not pick or cost < pick.cost) then
								pick = { cost = cost, c = c, clear = clear, gap = gap, out = out, along = along, edge = edge + along * o, far = far + along * (c - far):Dot(along) }
							end
						end
					end
				end
				if pick then
					table.insert(best, pick)
				end
			end
			table.sort(best, function(a, b)
				return a.cost < b.cost
			end)
			for k = 1, math.min(3, #best) do
				local p = best[k]
				for o in p.clear do
					o:Destroy()
				end
				-- the flat tree grates under removed trees go too
				over.FilterDescendantsInstances = { block }
				for _, q in workspace:GetPartBoundsInBox(CFrame.new(p.c.X, 0.8, p.c.Z), V3(math.abs(p.out.X) > 0.5 and p.gap or WIDE, 1.2, math.abs(p.out.Z) > 0.5 and p.gap or WIDE), over) do
					if q.Parent == block and q ~= lot and q ~= slab and math.max(q.Size.X, q.Size.Z) < 8 then
						q:Destroy()
					end
				end
				local look = CFrame.lookAt(V3(p.c.X, 0, p.c.Z), V3(p.c.X, 0, p.c.Z) + p.out)
				B.part(f, look * CFrame.new(0, 0.62 - 0.1, 0), V3(WIDE, 0.2, p.gap + 1), Color3.new(1, 1, 1), Enum.Material.Asphalt, "RoadPlain", { CastShadow = false, Name = "Drive" })
				for _, sg in { -1, 1 } do
					B.part(f, look * CFrame.new(sg * (WIDE / 2 - 0.5), 0.63, 0), V3(0.5, 0.06, p.gap - 1), Color3.fromRGB(226, 226, 220), Enum.Material.SmoothPlastic, nil, { CastShadow = false, CanCollide = false, CanQuery = false, CanTouch = false, Name = "DriveLine" })
				end
				-- dropped kerb down to the road
				local w = Instance.new("WedgePart")
				w.Name = "DroppedKerb"
				w.Anchored = true
				w.Size = V3(WIDE + 3, 0.62, 5)
				w.CFrame = look * CFrame.new(0, 0.31, -(p.gap / 2 + 2.9))
				w.Material = Enum.Material.Concrete
				w.Color = Color3.fromRGB(150, 150, 150)
				w.CastShadow = false
				w.Parent = f
				local outer, inner = p.far + p.out * 7, p.edge - p.out * 10
				local lx, lz = lot.Position.X, lot.Position.Z
				table.insert(rows, string.format("\t{ %.1f, %.1f, %.1f, %.1f, %.1f, %.1f, %.1f, %.1f },", outer.X, outer.Z, inner.X, inner.Z, lx - lot.Size.X / 2, lx + lot.Size.X / 2, lz - lot.Size.Z / 2, lz + lot.Size.Z / 2))
			end
			table.insert(report, string.format("%s lot %.0f,%.0f: %d ways in", block.Name, lot.Position.X, lot.Position.Z, math.min(3, #best)))
		end
	end
	local m = ReplicatedStorage.Shared:FindFirstChild("MapDrives") or Instance.new("ModuleScript")
	m.Name = "MapDrives"
	m.Source = "-- Written by the map builder. Driveways: point on the road x z, point in the lot x z, lot x0 x1 z0 z1.\nreturn {\n" .. table.concat(rows, "\n") .. "\n}\n"
	m.Parent = ReplicatedStorage.Shared
	return table.concat(report, "\n")
end

return D
