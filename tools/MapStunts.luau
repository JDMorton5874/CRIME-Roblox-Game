--[[
	MapStunts: builds the stunt ramps from StuntJumps. Run it again after moving one.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local V3 = Vector3.new
local rgb = Color3.fromRGB
local Mat = Enum.Material
local Stunts = {}

function Stunts.build()
	local source = ReplicatedStorage.Shared.StuntJumps:Clone()
	local Jumps = require(source)
	local old = workspace.Map:FindFirstChild("Stunts")
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Stunts"
	local w, len, h = Jumps.width, Jumps.length, Jumps.height
	local ang = math.atan2(h, len)
	local slope = math.sqrt(h * h + len * len)
	for _, j in Jumps.list do
		local m = Instance.new("Model")
		m.Name = j.id
		local function part(cf, size, color, mat, variant, solid)
			local p = Instance.new("Part")
			p.Anchored = true
			p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
			p.CFrame, p.Size, p.Color, p.Material = cf, size, color, mat
			if variant then
				p.MaterialVariant = variant
			end
			p.CanCollide, p.CanQuery, p.CanTouch = solid == true, solid == true, false
			p.Parent = m
			return p
		end
		local wedge = Instance.new("WedgePart")
		wedge.Name = "Ramp"
		wedge.Anchored = true
		wedge.Size = V3(w, h + 1, len + 3.4)
		-- the thin end sits a little in the ground, so the wheels never meet an edge
		wedge.CFrame = j.base * CFrame.new(0, (h - 1) / 2, -(len - 3.4) / 2) * CFrame.Angles(0, math.pi, 0)
		wedge.Color = rgb(44, 47, 54)
		wedge.Material = Mat.Metal
		wedge.MaterialVariant = "PaintSatin"
		wedge.Parent = m
		m.PrimaryPart = wedge
		-- planks on the slope, a hazard edge, arrows that point into the sky
		local top = j.base * CFrame.new(0, h / 2, -len / 2) * CFrame.Angles(ang, 0, 0)
		for k = 0, 11 do
			part(top * CFrame.new(0, 0.06, slope / 2 - (k + 0.5) * slope / 12), V3(w - 3, 0.12, slope / 12 - 0.35), k % 2 == 0 and rgb(178, 122, 72) or rgb(164, 110, 64), Mat.WoodPlanks)
		end
		for _, s in { -1, 1 } do
			part(top * CFrame.new(s * (w / 2 - 0.75), 0.12, 0), V3(1.1, 0.3, slope), rgb(255, 176, 32), Mat.Neon)
			for _, k in { -0.3, 0, 0.3 } do
				part(top * CFrame.new(s * 3.1, 0.16, k * slope) * CFrame.Angles(0, s * math.rad(48), 0), V3(1.1, 0.12, 9), rgb(255, 246, 226), Mat.SmoothPlastic)
			end
			-- legs under the high end
			part(j.base * CFrame.new(s * (w / 2 + 0.6), h / 2, -len + 1.4), V3(1.2, h + 1.6, 1.2), rgb(255, 176, 32), Mat.Metal, "PaintSatin")
			local flag = part(j.base * CFrame.new(s * (w / 2 + 0.6), h + 5, -len + 1.4), V3(0.35, 9, 0.35), rgb(210, 214, 220), Mat.Metal)
			flag.CastShadow = false
			part(flag.CFrame * CFrame.new(s * 2.1, 2.9, 0), V3(3.9, 2.4, 0.15), rgb(255, 92, 40), Mat.Fabric).CastShadow = false
		end
		m.Parent = folder
	end
	folder.Parent = workspace.Map
	source:Destroy()
	return #folder:GetChildren()
end

return Stunts
