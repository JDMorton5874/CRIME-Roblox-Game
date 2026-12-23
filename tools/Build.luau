--[[
	Build: shared pieces for putting up buildings. Every wall uses the painted facade materials,
	whose windows light up at night, and sizes stay on a 12 stud grid so no window is cut in half.
]]
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Props = require(script.Parent.Props)

local V3 = Vector3.new
local rgb = Color3.fromRGB
local Mat = Enum.Material
local B = {}

B.CURB = 0.55
B.spots = {}

function B.model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

function B.part(parent, cf, size, color, mat, variant, o)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color or rgb(200, 200, 200)
	p.Material = mat or Mat.SmoothPlastic
	if variant then
		p.MaterialVariant = variant
	end
	p.CanTouch = false
	if size.X < 1.2 or size.Y < 1.2 or size.Z < 1.2 then
		p.CastShadow = false
	end
	for k, v in o or {} do
		(p :: any)[k] = v
	end
	p.Parent = parent
	return p
end

-- axis-aligned box from its base centre
function B.box(parent, x, y, z, sx, sy, sz, color, mat, variant, o)
	return B.part(parent, CFrame.new(x, y + sy / 2, z), V3(sx, sy, sz), color, mat, variant, o)
end

local ghost = { CanCollide = false, CanQuery = false, CastShadow = false }
B.ghost = ghost

function B.neon(parent, cf, size, color, tag)
	local p = B.part(parent, cf, size, color, Mat.Neon, nil, ghost)
	if tag then
		CollectionService:AddTag(p, tag)
	end
	return p
end

function B.light(part, range, brightness, color, spot)
	local l = Instance.new(spot and "SpotLight" or "PointLight")
	l.Range = range
	l.Brightness = brightness
	l.Color = color
	l.Shadows = false
	l.Enabled = false
	if spot then
		l.Angle = 130
		l.Face = Enum.NormalId.Bottom
	end
	l.Parent = part
	CollectionService:AddTag(l, "NightLight")
	return l
end

B.dirs = {
	N = CFrame.new(),
	S = CFrame.Angles(0, math.pi, 0),
	E = CFrame.Angles(0, -math.pi / 2, 0),
	W = CFrame.Angles(0, math.pi / 2, 0),
}

-- Lit sign. cf looks the way the sign faces.
function B.sign(parent, cf, w, h, text, o)
	local opt = o or {}
	local p = B.part(parent, cf, V3(w, h, opt.depth or 0.5), opt.back or rgb(24, 26, 30), Mat.SmoothPlastic, nil, { CanCollide = false, CastShadow = false })
	if opt.clear then
		p.Transparency = 1
	end
	local g = Instance.new("SurfaceGui")
	g.Face = Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = opt.ppi or 24
	g.LightInfluence = opt.lit == false and 1 or 0
	g.Brightness = opt.glow or 2.2
	g.MaxDistance = opt.far or 420
	g.Parent = p
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.fromScale(0.94, opt.fill or 0.8)
	t.Position = UDim2.fromScale(0.5, 0.5)
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Text = text
	t.TextScaled = true
	t.FontFace = opt.font or Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
	t.TextColor3 = opt.color or rgb(255, 255, 255)
	t.Parent = g
	return p
end

local shopNames = {
	"DONUT DISTURB", "WOK AND ROLL", "SECOND GEAR COFFEE", "PAWN STOP", "LOST SOCK LAUNDRY", "THE LAST SLICE", "FADE COUNTY BARBERS", "NOODLE DEPOT", "RETRO REWIND",
	"BURGER SHIFT", "KICKS CORNER", "GAME OVER ARCADE", "CORNER 18 MARKET", "SPARE PARTS CAFE", "TACO THROTTLE", "PIXEL PHONES", "FLAT TIRE BOOKS", "SUNRISE DINER", "COUNTY COMICS", "SMOOTHIE OPERATOR",
}
local signColors = { rgb(255, 92, 72), rgb(255, 184, 56), rgb(74, 214, 255), rgb(128, 255, 156), rgb(255, 120, 210), rgb(255, 244, 214), rgb(172, 140, 255) }
local shopAt = 0
function B.shopName()
	shopAt = shopAt % #shopNames + 1
	return shopNames[shopAt], signColors[(shopAt * 3) % #signColors + 1]
end

local styles = {
	glass = { mat = "FacadeGlass", color = rgb(255, 255, 255), trim = rgb(40, 48, 56), ledge = 0 },
	bronze = { mat = "FacadeBronze", color = rgb(255, 255, 255), trim = rgb(62, 48, 38), ledge = 0 },
	office = { mat = "FacadeOffice", color = rgb(244, 240, 232), trim = rgb(168, 164, 156), ledge = 4 },
	brick = { mat = "FacadeBrick", color = rgb(188, 104, 84), trim = rgb(214, 204, 188), ledge = 0, pilaster = true },
	brickDark = { mat = "FacadeBrick", color = rgb(132, 88, 80), trim = rgb(196, 186, 172), ledge = 0, pilaster = true },
	stucco = { mat = "FacadeStucco", color = rgb(246, 214, 178), trim = rgb(248, 242, 230), ledge = 3 },
	stuccoPink = { mat = "FacadeStucco", color = rgb(246, 188, 178), trim = rgb(252, 244, 236), ledge = 3 },
	stuccoMint = { mat = "FacadeStucco", color = rgb(186, 226, 208), trim = rgb(248, 246, 236), ledge = 3 },
	deco = { mat = "FacadeDeco", color = rgb(255, 250, 240), trim = rgb(188, 156, 98), ledge = 5 },
}
B.styles = styles

-- One building standing on the pavement. faces lists the sides that get shop fronts.
function B.building(parent, x, z, w, d, floors, styleName, o)
	local opt = o or {}
	local st = styles[styleName]
	local m = B.model(parent, "Building")
	local y = opt.y or B.CURB
	local rng = Random.new(math.floor(x * 13 + z * 7))
	if opt.shop ~= false then
		B.box(m, x, y, z, w - 1.6, 12, d - 1.6, rgb(255, 255, 255), Mat.Concrete, "ShopGlass")
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				B.box(m, x + sx * (w / 2 - 1), y, z + sz * (d / 2 - 1), 2.2, 12, 2.2, st.trim, Mat.Concrete)
			end
		end
		B.box(m, x, y + 10.6, z, w + 0.5, 2.6, d + 0.5, st.trim, Mat.Concrete)
		for _, f in opt.faces or { "N", "S", "E", "W" } do
			local long = (f == "N" or f == "S") and w or d
			local deep = (f == "N" or f == "S") and d or w
			local n = math.max(1, math.floor(long / 42))
			for k = 1, n do
				local along = (k - 0.5) / n * long - long / 2
				local cf = CFrame.new(x, y, z) * B.dirs[f] * CFrame.new(along, 0, -deep / 2)
				local name, col = B.shopName()
				B.sign(m, cf * CFrame.new(0, 11.9, -0.55), math.min(long / n - 5, 26), 2.7, name, { color = col, clear = true })
				if rng:NextNumber() < 0.65 then
					local aw = B.part(m, cf * CFrame.new(0, 9.3, -2.2) * CFrame.Angles(math.rad(-20), 0, 0), V3(long / n - 6, 0.3, 4.8), col:Lerp(rgb(40, 40, 44), 0.35), Mat.Fabric)
					aw.CanCollide = false
				end
			end
		end
		y += 13
	end
	local h = floors * 12
	B.box(m, x, y, z, w, h, d, opt.color or st.color, Mat.Concrete, st.mat)
	if st.pilaster then
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				B.box(m, x + sx * w / 2, y, z + sz * d / 2, 2.4, h + 1.5, 2.4, st.trim, Mat.Concrete)
			end
		end
	end
	if st.ledge > 0 then
		for f = st.ledge, floors - 1, st.ledge do
			B.box(m, x, y + f * 12 - 0.6, z, w + 1.6, 1.2, d + 1.6, st.trim, Mat.Concrete)
		end
	end
	local ry = y + h
	B.box(m, x, ry, z, w + 1.8, 1.6, d + 1.8, st.trim, Mat.Concrete)
	B.box(m, x, ry + 1.6, z, w - 2, 0.3, d - 2, rgb(70, 70, 74), Mat.Slate)
	for _, s in { -1, 1 } do
		B.box(m, x + s * (w / 2 + 0.2), ry + 1.6, z, 1.2, 2.6, d + 1.8, st.trim, Mat.Concrete)
		B.box(m, x, ry + 1.6, z + s * (d / 2 + 0.2), w + 1.8, 2.6, 1.2, st.trim, Mat.Concrete)
	end
	if opt.roof ~= false then
		local cf = CFrame.new(x, ry + 1.8, z)
		Props.put(m, "AcUnit", cf * CFrame.new(-w * 0.2, 0, d * 0.18) * CFrame.Angles(0, rng:NextInteger(0, 1) * math.pi / 2, 0))
		if w > 60 then
			Props.put(m, "AcUnit", cf * CFrame.new(w * 0.22, 0, d * 0.22))
		end
		if st.pilaster and rng:NextNumber() < 0.75 then
			Props.put(m, "WaterTower", cf * CFrame.new(w * 0.2, 0, -d * 0.2))
		elseif rng:NextNumber() < 0.5 then
			Props.put(m, "Dish", cf * CFrame.new(w * 0.24, 0, -d * 0.24) * CFrame.Angles(0, rng:NextNumber(0, 6), 0))
		end
		B.box(m, x - w * 0.18, ry + 1.8, z - d * 0.2, 11, 9, 9, st.trim, Mat.Concrete)
	end
	return m, ry
end

-- Tall tower with steps, lit edges and a crown
function B.tower(parent, x, z, w, d, floors, styleName, o)
	local opt = o or {}
	local m = B.model(parent, "Tower")
	local st = styles[styleName]
	local y = opt.y or B.CURB
	local tiers = opt.tiers or { { 1, 0.55 }, { 0.82, 0.28 }, { 0.62, 0.17 } }
	local glow = opt.glow or rgb(110, 210, 255)
	local tw, td = w, d
	for i, t in tiers do
		tw = math.round(w * t[1] / 12) * 12
		td = math.round(d * t[1] / 12) * 12
		local h = math.round(floors * t[2]) * 12
		B.box(m, x, y, z, tw, h, td, opt.color or st.color, Mat.Concrete, st.mat)
		B.box(m, x, y + h, z, tw + 2, 2, td + 2, st.trim, Mat.Concrete)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				B.box(m, x + sx * tw / 2, y, z + sz * td / 2, 1.8, h + 2, 1.8, st.trim, Mat.Concrete)
			end
		end
		B.neon(m, CFrame.new(x, y + h + 0.6, z), V3(tw + 2.5, 0.5, td + 2.5), glow, "NightNeon")
		y += h + 2
		if i < #tiers then
			for _, sx in { -1, 1 } do
				Props.put(m, "Planter", CFrame.new(x + sx * tw * 0.44, y, z) * CFrame.Angles(0, math.pi / 2, 0), 1.2)
			end
		end
	end
	if opt.crown == "spire" then
		B.box(m, x, y, z, tw * 0.6, 14, td * 0.6, st.trim, Mat.Metal)
		for i = 0, 4 do
			B.box(m, x, y + 14 + i * 12, z, 5 - i, 12, 5 - i, rgb(208, 210, 214), Mat.Metal)
		end
		B.light(B.neon(m, CFrame.new(x, y + 76, z), V3(2, 2, 2), rgb(255, 40, 30), "Blink"), 40, 3, rgb(255, 40, 30))
	elseif opt.crown == "sign" then
		B.box(m, x, y, z, tw * 0.8, 10, td * 0.8, st.trim, Mat.Metal)
		for _, f in { "N", "S", "E", "W" } do
			local deep = (f == "N" or f == "S") and td or tw
			B.sign(m, CFrame.new(x, y + 5, z) * B.dirs[f] * CFrame.new(0, 0, -deep * 0.4 - 0.4), tw * 0.74, 8, opt.text, { color = glow, clear = true, far = 2400, glow = 3, ppi = 10 })
		end
	else
		Props.put(m, "AcUnit", CFrame.new(x - tw * 0.2, y, z))
		Props.put(m, "AcUnit", CFrame.new(x + tw * 0.2, y, z + 3))
		B.box(m, x, y, z - td * 0.2, 14, 12, 10, st.trim, Mat.Concrete)
	end
	return m, y
end

-- Street lamp with a working light. cf is at the base and the arm points along its look direction.
function B.lamp(parent, kind, cf)
	local m = B.model(parent, "Lamp")
	local warm = rgb(255, 214, 160)
	if kind == "twin" then
		Props.put(m, "LampTwin", cf)
		for _, s in { -1, 1 } do
			local l = B.neon(m, cf * CFrame.new(s * 9.2, 31.5, 0), V3(2.6, 0.12, 0.8), rgb(255, 226, 186), "LampGlass")
			B.light(l, 60, 1.7, warm, true)
		end
	elseif kind == "classic" then
		Props.put(m, "LampClassic", cf)
		local l = B.neon(m, cf * CFrame.new(0, 12.2, 0), V3(0.9, 1.7, 0.9), rgb(255, 220, 170), "LampGlass")
		B.light(l, 34, 1.5, warm)
	else
		Props.put(m, "LampModern", cf)
		local l = B.neon(m, cf * CFrame.new(0, 22.88, -6.4), V3(0.7, 0.12, 2.3), rgb(255, 226, 186), "LampGlass")
		B.light(l, 48, 1.7, warm, true)
	end
	return m
end

-- Parked car: looks only, one simple box to bump into
local parkedPaint = { rgb(188, 34, 30), rgb(28, 62, 122), rgb(226, 228, 230), rgb(34, 36, 40), rgb(120, 126, 132), rgb(38, 92, 70), rgb(214, 152, 44), rgb(92, 46, 104), rgb(164, 176, 186) }
local lampOff = { LightF = rgb(206, 212, 220), LightD = rgb(214, 220, 228), LightR = rgb(110, 16, 14), LightW = rgb(198, 200, 204), BlinkL = rgb(150, 92, 20), BlinkR = rgb(150, 92, 20), LightA = rgb(150, 92, 20) }
local paintAt = 0
function B.parked(parent, id, cf, color)
	local src = ReplicatedStorage.Assets.Cars[id]
	local m = B.model(parent, "Parked")
	paintAt = paintAt % #parkedPaint + 1
	local root = src.PrimaryPart
	local base = cf * CFrame.new(0, src:GetAttribute("RootY"), 0)
	local function copy(p)
		local c = p:Clone()
		for _, x in c:GetDescendants() do
			if not x:IsA("BasePart") then
				x:Destroy()
			end
		end
		c.Anchored = true
		c.CFrame = base * root.CFrame:ToObjectSpace(p.CFrame)
		c.Parent = m
		return c
	end
	for _, p in src.Visual:GetChildren() do
		if p.Name ~= "Livery" and p.Name ~= "Cabin" and p.Name ~= "Plate" then
			local c = copy(p)
			if p.Name == "Body" then
				c.Color = color or parkedPaint[paintAt]
			elseif lampOff[p.Name] then
				c.Material = Mat.SmoothPlastic
				c.Color = lampOff[p.Name]
			elseif p.Name == "Glass" then
				c.Transparency = 0.08
			end
		end
	end
	for _, w in src.Wheels:GetChildren() do
		local t = copy(w)
		for _, r in t:GetChildren() do
			if r:IsA("BasePart") then
				r.Anchored = true
				r.CFrame = base * root.CFrame:ToObjectSpace(w.Rim.CFrame)
			end
		end
	end
	B.part(m, base, root.Size, rgb(0, 0, 0), Mat.SmoothPlastic, nil, { Transparency = 1, Name = "Box" })
	return m
end

-- A place where a hot car, a call or a crate can appear
function B.spot(kind, cf, tier, name)
	local _, yaw = cf:ToOrientation()
	table.insert(B.spots, { kind = kind, x = math.round(cf.X * 10) / 10, y = math.round(cf.Y * 10) / 10, z = math.round(cf.Z * 10) / 10, yaw = math.round(math.deg(yaw)), tier = tier, name = name })
end

-- White bay lines for a car park. cf is the middle of the row, bays run along X.
function B.bays(parent, cf, n, w, len)
	for i = 0, n do
		B.part(parent, cf * CFrame.new((i - n / 2) * w, 0.04, 0), V3(0.4, 0.08, len), rgb(224, 224, 218), Mat.SmoothPlastic, nil, ghost)
	end
end

return B
