--[[
	MapGarages: the places where cars disappear, from the front to the workbench. Every building with a gate gets the same
	front: walls with closed shutters, and one way in between two black and yellow posts. Where that is comes from Bays,
	so the picture and the rules can never drift apart. Seen from the box: X is sideways, +Z is out to the street.
	Run MapGarages.build() for the buildings and MapGarages.wreckage() for the parts that fly off in a crash.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local B = require(script.Parent.Build)
local Props = require(script.Parent.Props)
local R = require(script.Parent.MapRoads)
local shared = ReplicatedStorage.Shared.Bays:Clone()
local Bays = require(shared)
shared:Destroy()

local V3 = Vector3.new
local rgb = Color3.fromRGB
local Mat = Enum.Material
local rad = math.rad
local MapGarages = {}

local function bay(id: string): any
	for _, b in Bays.list do
		if b.id == id then
			return b
		end
	end
	error("no bay " .. id)
end

-- work goes on day and night in here
local function burn(p: BasePart, range: number, bright: number, color: Color3, spot: boolean?): Light
	local l = B.light(p, range, bright, color, spot)
	l:RemoveTag("NightLight")
	l.Enabled = true
	return l
end
-- light from the ceiling, over the whole hall
local function ceiling(m, b, high: number, spots: { { number } })
	for _, q in spots do
		local p = B.part(m, b.at * CFrame.new(q[1], high, q[2]), V3(1, 0.2, 1), rgb(255, 255, 255), Mat.SmoothPlastic, nil, { Transparency = 1, CanCollide = false, CanQuery = false, CastShadow = false })
		burn(p, 46, 1.5, rgb(255, 240, 214))
	end
end

-- half: from the middle of the building to its side wall. top: how high the opening was, seen from the floor
local function front(m, b, half: number, top: number, wall: any, glow: Color3)
	local g = b.gate
	local cf = b.at * CFrame.new(0, 0, g.far)
	local side = half - g.wide / 2
	for _, s in { -1, 1 } do
		B.part(m, cf * CFrame.new(s * (g.wide / 2 + side / 2), top / 2, 0), V3(side, top, 2), wall.color, wall.mat, wall.variant)
		local post = Props.get("GatePost")
		post.Size = V3(post.Size.X, g.high, post.Size.Z)
		post.CanCollide = true
		post.CFrame = cf * CFrame.new(s * (g.wide / 2 + 0.8), g.high / 2, 1.3) * CFrame.Angles(0, s < 0 and math.pi or 0, 0)
		post.Parent = m
		if side > 15 then
			Props.put(m, "Shutter", cf * CFrame.new(s * (g.wide / 2 + side / 2 + 0.6), 0, 1.25))
			for k = 0, 1 do
				Props.put(m, "Bollard", cf * CFrame.new(s * (g.wide / 2 + 2.2), 0, 5 + k * 5.5), 1, { CanCollide = true })
			end
		end
		-- painted lines lead in from the street
		B.part(m, cf * CFrame.new(s * (g.wide / 2 - 3), 0.04, 13), V3(0.7, 0.08, 24), rgb(246, 188, 36), Mat.SmoothPlastic, nil, B.ghost)
	end
	B.part(m, cf * CFrame.new(0, (g.high + top) / 2 + 0.6, 0), V3(g.wide, top - g.high - 1.2, 2), wall.color, wall.mat, wall.variant)
	B.part(m, cf * CFrame.new(0, g.high + 0.6, 0.7), V3(g.wide + 3.2, 1.2, 2.8), rgb(246, 188, 36), Mat.SmoothPlastic)
	local tube = B.neon(m, cf * CFrame.new(0, g.high - 0.3, 1.2), V3(g.wide - 3, 0.35, 0.5), glow)
	burn(tube, 34, 1.6, glow)
end

local function put(m, b, name: string, x: number, z: number, turn: number?, solid: boolean?)
	return Props.put(m, name, b.at * CFrame.new(x, 0, z) * CFrame.Angles(0, rad(turn or 0), 0), 1, { CanCollide = solid ~= false, CanQuery = solid ~= false })
end
-- the lamp part of a work light really shines
local function lamp(m, b, x: number, z: number, turn: number)
	put(m, b, "WorkLight", x, z, turn, false)
	local cf = b.at * CFrame.new(x, 6.35, z) * CFrame.Angles(0, rad(turn), 0) * CFrame.new(0, 0, 0.55) * CFrame.Angles(rad(12), math.pi, 0)
	local p = B.neon(m, cf, V3(2.9, 0.8, 0.12), rgb(255, 240, 204))
	burn(p, 34, 1.7, rgb(255, 232, 190), true)
end

function MapGarages.build()
	local f = R.folder("Garages")
	f:ClearAllChildren()

	-- Chop Dock: four walls of tools and a car that will never be found again
	local b = bay("Dock")
	local m = B.model(f, "ChopDock")
	front(m, b, 37, 19.1, { color = rgb(120, 98, 84), mat = Mat.Metal, variant = "FacadeMetal" }, rgb(120, 255, 90))
	for _, s in { -1, 1 } do
		put(m, b, "Lift", s * 25.5, 6)
	end
	B.parked(m, "Falce", b.at * CFrame.new(-25.5, 4.85, 6), rgb(196, 30, 44))
	put(m, b, "EngineStand", 25.5, 8, 180)
	put(m, b, "FloorJack", 21, 19, 30)
	put(m, b, "Workbench", -12, -31.4)
	put(m, b, "ToolCabinet", -3.4, -31.8)
	put(m, b, "PartsShelf", 5.6, -31.8)
	put(m, b, "Barrel", 13, -31.4)
	put(m, b, "Barrel", 15.6, -30.6, 70)
	put(m, b, "TireRack", 35, -6, 90)
	put(m, b, "TireRack", -35, -14, 90)
	put(m, b, "TireStack", -31, 24, 20)
	lamp(m, b, -15.5, -20, -40)
	lamp(m, b, 16.5, -20, 40)
	ceiling(m, b, 26, { { -20, 14 }, { 20, 14 }, { -14, -18 }, { 14, -18 } })

	-- the barn: wood outside, and nobody asks what is inside
	b = bay("Barn")
	m = B.model(f, "OrchardBarn")
	front(m, b, 23, 16.2, { color = rgb(158, 48, 40), mat = Mat.WoodPlanks }, rgb(255, 190, 90))
	for _, s in { -1, 1 } do
		-- two big doors, open
		local leaf = b.at * CFrame.new(s * 18.4, 7.4, b.gate.far + 9) * CFrame.Angles(0, s * rad(78), 0)
		B.part(m, leaf, V3(14, 14.8, 0.6), rgb(158, 48, 40), Mat.WoodPlanks)
		for _, y in { -6.4, 0, 6.4 } do
			B.part(m, leaf * CFrame.new(0, y, 0), V3(14.1, 0.9, 0.9), rgb(244, 240, 232), Mat.WoodPlanks, nil, B.ghost)
		end
		B.part(m, leaf * CFrame.Angles(0, 0, rad(41)), V3(17.6, 0.8, 0.86), rgb(244, 240, 232), Mat.WoodPlanks, nil, B.ghost)
	end
	put(m, b, "Workbench", -20.6, 6, 90)
	put(m, b, "ToolCabinet", 20.8, 10, -90)
	put(m, b, "TireStack", -18.4, -19, 40)
	put(m, b, "Barrel", 20.6, -4)
	put(m, b, "Barrel", 20.2, -6.6, 50)
	put(m, b, "PartsShelf", 0, -23.4)
	put(m, b, "EngineStand", 16.4, -17, -140)
	lamp(m, b, -13, -20, -35)
	ceiling(m, b, 15, { { 0, 12 }, { 0, -12 } })

	-- the hangar: big doors that slide, and enough room for a plane that is not there today
	b = bay("Hangar")
	m = B.model(f, "Hangar")
	front(m, b, 37, 23.8, { color = rgb(206, 190, 160), mat = Mat.Metal, variant = "FacadeMetal" }, rgb(255, 170, 60))
	put(m, b, "Workbench", -10, -26.4)
	put(m, b, "ToolCabinet", -1.6, -26.8)
	put(m, b, "PartsShelf", 7.4, -26.8)
	put(m, b, "TireRack", 20, -26.6)
	put(m, b, "Lift", 25.5, 6)
	B.parked(m, "Tangent", b.at * CFrame.new(25.5, 4.85, 6), rgb(232, 236, 240))
	put(m, b, "EngineStand", -25, 4, 200)
	put(m, b, "TireStack", -30, -20)
	for k, q in { { -34, 14 }, { -34, 17 }, { -31.4, 15.4 } } do
		put(m, b, "Barrel", q[1], q[2], k * 40)
	end
	lamp(m, b, -15, -19, -40)
	lamp(m, b, 15, -19, 40)
	ceiling(m, b, 30, { { -20, 14 }, { 20, 14 }, { -14, -16 }, { 14, -16 } })

	-- the boneyard has no roof, just light
	b = bay("Boneyard")
	m = B.model(f, "Boneyard")
	lamp(m, b, -13, -16, -35)
	lamp(m, b, 13, -16, 35)
	put(m, b, "TireStack", 17, -12, 60)
	put(m, b, "Barrel", -16.4, -12)
	put(m, b, "Barrel", -17.6, -9.6, 30)
	return #f:GetDescendants()
end

-- What a car loses in a crash. White is where the paint of the car goes
function MapGarages.wreckage()
	local assets = ReplicatedStorage.Assets
	local old = assets:FindFirstChild("Wreck")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "Wreck"
	for _, name in { "Bumper", "Hood", "Door", "Fender", "Muffler", "Wheel", "Mirror", "Grille", "ShardA", "ShardB", "ShardC" } do
		local p = Props.get(name)
		p.Anchored, p.Massless, p.CanCollide = false, false, true
		p.CastShadow = p.Size.Magnitude > 3
		p.Parent = f
	end
	f.Parent = assets
	return #f:GetChildren()
end

return MapGarages
