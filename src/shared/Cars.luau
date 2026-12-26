--[[
	Cars: the catalogue. One entry here plus one model in Assets.Cars is all a new car needs.
	top is mph, zero is seconds from 0 to 60 mph, grip 1 is normal, slide is how happily the tail comes out (0 to 1).
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.Config)
local rgb = Color3.fromRGB

local Cars = {}
local list = {
	Pocket = { brand = "Hoshi", name = "Pocket", class = "D", top = 118, zero = 5.8, grip = 1.05, slide = 0.25, drive = "F", engine = "four", paint = rgb(250, 200, 40), shop = "AutoMall", blurb = "Small, cheap and way more fun than it should be." },
	Regent = { brand = "Harlan", name = "Regent '18", class = "D", top = 128, zero = 6.1, grip = 0.94, slide = 0.45, drive = "R", engine = "eight", paint = rgb(196, 30, 28), shop = "AutoMall", blurb = "The big old sedan from the 2018 county. Floats like a sofa." },
	Grit = { brand = "Oxley", name = "Grit", class = "D", top = 114, zero = 6.4, grip = 0.92, slide = 0.35, drive = "A", dirt = 1, engine = "eight", paint = rgb(70, 92, 60), shop = "AutoMall", blurb = "Takes the shortcut through the field and asks no questions." },
	Kitsune = { brand = "Hoshi", name = "Kitsune", class = "D", top = 136, zero = 5.2, grip = 1, slide = 0.95, drive = "R", engine = "four", paint = rgb(240, 96, 30), shop = "AutoMall", blurb = "Born sideways. The best first real car in the county." },
	Takt = { brand = "Kessler", name = "Takt", class = "C", top = 150, zero = 4.7, grip = 1.1, slide = 0.4, drive = "A", engine = "six", paint = rgb(30, 44, 70), shop = "Gallery", blurb = "Quiet, quick, never late." },
	Warden = { brand = "Oxley", name = "Warden", class = "C", top = 140, zero = 5, grip = 1, slide = 0.35, drive = "A", dirt = 1, engine = "eight", paint = rgb(36, 40, 44), shop = "AutoMall", blurb = "Goes over things other cars go around." },
	Dune = { brand = "Oxley", name = "Dune", class = "C", top = 134, zero = 5.1, grip = 1, slide = 0.45, drive = "A", dirt = 1, engine = "eight", paint = rgb(214, 172, 96), accent = rgb(44, 46, 50), shop = "AutoMall", blurb = "Roads are only a suggestion." },
	Vandal = { brand = "Harlan", name = "Vandal", class = "B", top = 172, zero = 3.9, grip = 0.98, slide = 0.8, drive = "R", engine = "eight", paint = rgb(24, 26, 32), shop = "AutoMall", blurb = "Loud on purpose." },
	Slab = { brand = "Ohmic", name = "Slab", class = "B", top = 158, zero = 3.3, grip = 1.02, slide = 0.3, drive = "A", dirt = 0.8, engine = "volt", paint = rgb(156, 164, 170), shop = "Gallery", blurb = "A folded sheet of metal that beats sports cars at the lights." },
	Raiju = { brand = "Hoshi", name = "Raiju", class = "B", top = 178, zero = 3.6, grip = 1.12, slide = 0.55, drive = "A", engine = "six", paint = rgb(24, 74, 210), shop = "AutoMall", blurb = "Four driven wheels and a very big wing." },
	Tangent = { brand = "Kessler", name = "Tangent", class = "A", top = 200, zero = 3, grip = 1.2, slide = 0.45, drive = "R", engine = "six", paint = rgb(206, 210, 214), shop = "Gallery", blurb = "Draws a perfect line through any corner." },
	Hush = { brand = "Ohmic", name = "Hush", class = "A", top = 192, zero = 2.5, grip = 1.12, slide = 0.35, drive = "A", engine = "volt", paint = rgb(240, 242, 244), shop = "Gallery", blurb = "Say nothing. Go fast. Cops hear you late." },
	Falce = { brand = "Serafino", name = "Falce", class = "A", top = 208, zero = 2.9, grip = 1.22, slide = 0.5, drive = "R", engine = "ten", paint = rgb(196, 18, 16), shop = "Atelier", blurb = "A red wedge with a voice." },
	Notturna = { brand = "Serafino", name = "Notturna", class = "S", top = 236, zero = 2.4, grip = 1.32, slide = 0.45, drive = "R", engine = "ten", paint = rgb(58, 24, 96), shop = "Atelier", blurb = "Only ever seen at night. Usually from behind." },
	Widowmaker = { brand = "Harlan", name = "Widowmaker", class = "S", top = 228, zero = 2.2, grip = 1.16, slide = 0.9, drive = "R", engine = "eight", paint = rgb(16, 16, 20), shop = "Atelier", blurb = "Everything the Vandal is, twice." },
	-- never for sale
	Bulwark = { brand = "Oxley", name = "Bulwark", class = "S", top = 152, zero = 4.2, grip = 1, slide = 0.2, drive = "A", dirt = 1, armor = 0.5, engine = "eight", paint = rgb(110, 114, 84), hidden = true, blurb = "Fort 18 wants it back." },
	Parcel = { brand = "Oxley", name = "Parcel", class = "D", top = 108, zero = 7, grip = 0.9, slide = 0.2, drive = "F", engine = "four", paint = rgb(240, 240, 238), hidden = true, blurb = "Delivers." },
	Engine = { brand = "Oxley", name = "Engine 18", class = "C", top = 128, zero = 5.8, grip = 1, slide = 0.15, drive = "A", armor = 0.5, engine = "diesel", paint = rgb(200, 30, 24), accent = rgb(246, 246, 242), hidden = true, blurb = "Fire engine." },
	Medic = { brand = "Oxley", name = "Medic 18", class = "C", top = 142, zero = 4.8, grip = 1.04, slide = 0.25, drive = "A", engine = "diesel", paint = rgb(244, 244, 242), accent = rgb(232, 74, 30), hidden = true, blurb = "Ambulance." },
	Lifter = { brand = "Oxley", name = "Lifter", class = "C", top = 126, zero = 5.4, grip = 0.98, slide = 0.2, drive = "A", dirt = 0.6, engine = "diesel", paint = rgb(244, 244, 240), accent = rgb(250, 180, 30), hidden = true, blurb = "Bucket truck." },
	Nomad = { brand = "Oxley", name = "Nomad", class = "C", top = 122, zero = 5.8, grip = 0.98, slide = 0.2, drive = "A", dirt = 1, armor = 0.25, engine = "diesel", paint = rgb(196, 168, 120), accent = rgb(226, 214, 186), hidden = true, blurb = "Desert supply truck." },
	Hauler = { brand = "Oxley", name = "Hauler", class = "C", top = 134, zero = 5, grip = 1, slide = 0.25, drive = "A", dirt = 0.6, engine = "diesel", paint = rgb(250, 180, 30), accent = rgb(26, 28, 32), hidden = true, blurb = "Tow truck." },
}

-- small price steps inside a class so the shop is not a wall of equal numbers
local factor = { Pocket = 0.9, Regent = 0.92, Grit = 0.96, Kitsune = 1, Takt = 1.04, Warden = 0.94, Dune = 0.9, Vandal = 0.94, Slab = 1, Raiju = 1.08, Tangent = 0.95, Hush = 1, Falce = 1.1, Notturna = 1.05, Widowmaker = 0.95 }

for id, c in list do
	c.id = id
	c.full = c.brand .. " " .. c.name
	local class = Config.Classes[c.class]
	c.price = math.round(class.price * (factor[id] or 1) / 100) * 100
	c.rent = class.rent
	c.order = class.order * 100 + math.round((factor[id] or 1) * 50)
end

Cars.list = list
Cars.starters = { "Pocket", "Regent", "Grit" }
Cars.brands = { "Harlan", "Hoshi", "Kessler", "Serafino", "Ohmic", "Oxley" }

function Cars.get(id: string)
	return list[id]
end

Cars.sorted = {}
for _, c in list do
	if not c.hidden then
		table.insert(Cars.sorted, c)
	end
end
table.sort(Cars.sorted, function(a, b)
	return a.order < b.order
end)

-- ------------------------------------------------------------- looks

Cars.finishes = {
	Gloss = { variant = "PaintGloss", order = 1 },
	Metallic = { variant = "PaintMetallic", order = 2 },
	Satin = { variant = "PaintSatin", order = 3 },
	Matte = { variant = "PaintMatte", order = 4 },
	Chrome = { variant = "PaintChrome", order = 5, rare = true, rent = 1.25 },
	Gold = { variant = "PaintChrome", order = 6, rare = true, tint = rgb(255, 196, 70), rent = 1.5 },
	Neon = { material = "Neon", order = 7, rare = true, rent = 1.5 },
	Holo = { material = "ForceField", variant = "", order = 8, rare = true, rent = 2, shift = true },
}
Cars.rareFinishes = { "Chrome", "Gold", "Neon", "Holo" }

Cars.palette = {
	rgb(196, 18, 16), rgb(240, 96, 30), rgb(250, 200, 40), rgb(140, 210, 50), rgb(30, 130, 76), rgb(24, 160, 160),
	rgb(60, 160, 255), rgb(24, 74, 210), rgb(58, 24, 96), rgb(150, 60, 200), rgb(255, 100, 180), rgb(120, 40, 50),
	rgb(244, 244, 242), rgb(190, 196, 202), rgb(120, 128, 136), rgb(62, 66, 72), rgb(20, 21, 25), rgb(196, 164, 110),
	rgb(110, 74, 48), rgb(70, 92, 60), rgb(26, 40, 74), rgb(110, 200, 190), rgb(230, 210, 180), rgb(255, 130, 110),
}
Cars.rimColors = { rgb(104, 108, 116), rgb(24, 25, 29), rgb(236, 238, 240), rgb(212, 162, 66), rgb(150, 86, 50), rgb(200, 30, 28), rgb(40, 110, 230), rgb(90, 220, 130) }
Cars.glowColors = { false, rgb(255, 50, 60), rgb(255, 150, 40), rgb(90, 255, 130), rgb(60, 200, 255), rgb(90, 90, 255), rgb(220, 80, 255), rgb(255, 255, 255) }

local function pick(c, name)
	if not c then
		return nil
	end
	return typeof(c) == "Color3" and c or Color3.fromHex(c)
end

function Cars.knobPrice(id: string): number
	return math.max(Config.KnobLeast, math.floor(list[id].price * Config.KnobCost))
end

-- The thick rubber of the off-road tires, laid over the wheels a car already has
function Cars.knobs(model: Model, on: boolean)
	local wheels = model:FindFirstChild("Wheels")
	local rubber = ReplicatedStorage.Assets:FindFirstChild("Knobs")
	if not wheels or not rubber then
		return
	end
	for _, w in wheels:GetChildren() do
		local have = w:FindFirstChild("Knobs")
		if have and not on then
			have:Destroy()
		elseif on and not have and w:IsA("BasePart") then
			local k = rubber:Clone()
			k.Size = w.Size * k:GetAttribute("Fit")
			k.CFrame = w.CFrame
			k.CollisionGroup = w.CollisionGroup
			k.Anchored = w.Anchored
			local weld = Instance.new("Weld")
			weld.Part0, weld.Part1 = w, k
			weld.Parent = k
			k.Parent = w
		end
	end
end

-- Paints a car model. look = { paint, finish, rim, glow } with colours as Color3 or hex strings.
function Cars.paint(model: Model, id: string, look: any?)
	local info = list[id]
	local l = look or {}
	local finish = Cars.finishes[l.finish or "Gloss"] or Cars.finishes.Gloss
	local visual = model:FindFirstChild("Visual")
	local body = visual and visual:FindFirstChild("Body") :: BasePart?
	if body then
		body.Color = finish.tint or pick(l.paint) or info.paint
		if finish.material then
			body.MaterialVariant = ""
			body.Material = (Enum.Material :: any)[finish.material]
		else
			body.Material = Enum.Material.SmoothPlastic
			body.MaterialVariant = finish.variant
		end
		body:SetAttribute("Holo", finish.shift or nil)
	end
	local accent = visual and visual:FindFirstChild("Accent") :: BasePart?
	if accent and (l.accent or info.accent) then
		accent.Color = pick(l.accent) or info.accent
	end
	local wheels = model:FindFirstChild("Wheels")
	if wheels and l.rim then
		for _, w in wheels:GetChildren() do
			local rim = w:FindFirstChild("Rim") :: BasePart?
			if rim then
				rim.Color = pick(l.rim)
			end
		end
	end
	Cars.knobs(model, l.knobs == 1)
	local root = model.PrimaryPart
	local under = root and root:FindFirstChild("Underglow")
	local light = under and under:FindFirstChild("Light") :: PointLight?
	if light then
		light.Enabled = l.glow ~= nil and l.glow ~= false
		if l.glow then
			light.Color = pick(l.glow)
		end
	end
	-- the driver's extras from the Custom Shop, read by the effects on every device
	model:SetAttribute("SmokeColor", pick(l.smoke))
	model:SetAttribute("FlameColor", pick(l.flame))
	if l.plate and visual then
		local plate = visual:FindFirstChild("Plate")
		local text = plate and plate:FindFirstChild("Text", true) :: TextLabel?
		if text then
			text.Text = l.plate
		end
	end
end

return Cars
