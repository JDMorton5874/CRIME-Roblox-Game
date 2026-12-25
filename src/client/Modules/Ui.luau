--[[
	Ui: the look of every screen. Route 18 at night: dark asphalt windows with a neon edge, a leaning sign with a big icon on
	top of them, painted lane dashes, and thick buttons that go down when you press them. Every window has a color of its
	own. Green is for whatever gets you something. Red and blue together only ever mean police.
]]
local ContentProvider = game:GetService("ContentProvider")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cars = require(ReplicatedStorage.Shared.Cars)
local Art = require(script.Parent.Art)
local Audio = require(script.Parent.Audio)

local rgb = Color3.fromRGB
local WHITE, NIGHT = Color3.new(1, 1, 1), rgb(6, 7, 18)
local me = Players.LocalPlayer
local Ui = {}

Ui.color = {
	ink = rgb(17, 19, 32), slate = rgb(35, 40, 64), soft = rgb(58, 66, 98), line = rgb(88, 98, 140), text = rgb(246, 248, 253), dim = rgb(166, 175, 204),
	good = rgb(52, 206, 104), amber = rgb(255, 178, 38), gold = rgb(255, 206, 86), orange = rgb(255, 102, 44), red = rgb(255, 66, 72), pink = rgb(255, 72, 144),
	violet = rgb(150, 86, 255), blue = rgb(58, 142, 255), cyan = rgb(44, 204, 240), sign = rgb(18, 158, 96), plate = rgb(240, 242, 244), navy = rgb(28, 44, 92),
}
local C = Ui.color
local MONT, SANS = "rbxasset://fonts/families/Montserrat.json", "rbxasset://fonts/families/BuilderSans.json"
Ui.title = Font.new(MONT, Enum.FontWeight.Heavy, Enum.FontStyle.Italic) -- signs, speed, big moments
Ui.head = Font.new(MONT, Enum.FontWeight.ExtraBold) -- names, buttons, money
Ui.headLight = Font.new(MONT, Enum.FontWeight.Bold)
Ui.body = Font.new(SANS, Enum.FontWeight.Medium)
Ui.bodyBold = Font.new(SANS, Enum.FontWeight.Bold)

local STUDIO = RunService:IsStudio()
function Ui.isTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch or STUDIO and workspace:GetAttribute("TouchTest") == true
end

-- ------------------------------------------------------------ makers

function Ui.new(class: string, props: any, children: { Instance }?): any
	local o = Instance.new(class)
	if o:IsA("GuiObject") then
		o.BorderSizePixel = 0
		if not props.BackgroundColor3 then
			o.BackgroundTransparency = 1
		end
	end
	for k, v in props do
		if k ~= "Parent" then
			(o :: any)[k] = v
		end
	end
	for _, c in children or {} do
		c.Parent = o
	end
	o.Parent = props.Parent
	return o
end
local new = Ui.new

function Ui.corner(r: number): UICorner
	return new("UICorner", { CornerRadius = UDim.new(0, r) })
end
function Ui.stroke(color: Color3, thick: number?, alpha: number?): UIStroke
	return new("UIStroke", { Color = color, Thickness = thick or 1, Transparency = alpha or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end
function Ui.pad(x: number, y: number?): UIPadding
	local py = y or x
	return new("UIPadding", { PaddingLeft = UDim.new(0, x), PaddingRight = UDim.new(0, x), PaddingTop = UDim.new(0, py), PaddingBottom = UDim.new(0, py) })
end
function Ui.list(gap: number, across: boolean?, o: any?): UIListLayout
	local l = new("UIListLayout", { Padding = UDim.new(0, gap), FillDirection = across and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder })
	for k, v in o or {} do
		(l :: any)[k] = v
	end
	return l
end

-- Glow, lips and blur are new in Roblox. Where they do not exist yet there is simply none
local function extra(class: string, props: any): any
	local ok, o = pcall(Instance.new, class)
	if not ok then
		return Instance.new("Folder")
	end
	for k, v in props do
		(o :: any)[k] = v
	end
	return o
end
function Ui.glow(color: Color3, blur: number?, alpha: number?): any
	return extra("UIShadow", { Name = "Glow", Color = color, BlurRadius = UDim.new(0, blur or 20), Transparency = alpha or 0.45 })
end
function Ui.lip(color: Color3, depth: number?): any
	return extra("UIShadow", { Name = "Lip", Color = color, BlurRadius = UDim.new(0, 0), Offset = UDim2.fromOffset(0, depth or 4) })
end
local function shine(alpha: number): any
	return extra("UIShadow", { Name = "Shine", Color = WHITE, BlurRadius = UDim.new(0, 0), Offset = UDim2.fromOffset(0, 2), Transparency = alpha, Inset = true })
end

-- two shades of one color, and a dark one of it
function Ui.duo(color: Color3): ColorSequence
	local h, s, v = color:ToHSV()
	return ColorSequence.new(Color3.fromHSV((h + 0.05) % 1, s * 0.86, math.min(1, v * 1.06)), Color3.fromHSV((h - 0.012) % 1, math.min(1, s * 1.05), v * 0.92))
end
function Ui.dark(color: Color3, much: number?): Color3
	return color:Lerp(NIGHT, much or 0.74)
end
local asphalt = ColorSequence.new(rgb(31, 35, 57), rgb(14, 16, 27))
local slab = ColorSequence.new(rgb(42, 48, 77), rgb(26, 30, 49))
function Ui.shade(kind: string?): UIGradient
	return new("UIGradient", { Rotation = 90, Color = kind == "window" and asphalt or slab })
end

-- the dark line around letters
function Ui.edge(size: number, color: Color3?): UIStroke
	return new("UIStroke", { Name = "Edge", Color = color or NIGHT, Thickness = math.clamp(size * 0.085, 1.3, 5) })
end

-- one line of words that gets smaller until it fits
local function snug(l: any, spare: number?)
	local size, busy = l.TextSize, false
	l.TextWrapped = false
	local function fit()
		if busy then
			return
		end
		busy = true
		l.TextSize = size
		local room, need = l.AbsoluteSize.X - (spare or 0) * Ui.scale, l.TextBounds.X
		if room > 4 and need > room then
			l.TextSize = math.max(8, math.floor(size * room / need * 2) / 2)
		end
		busy = false
	end
	for _, p in { "Text", "AbsoluteSize", "FontFace" } do
		l:GetPropertyChangedSignal(p):Connect(fit)
	end
	task.defer(fit)
	task.delay(0.6, fit) -- the letters may still have been on their way
end

-- size is the text height in the 720p layout. Edge = true or a color draws a line around the letters, Snug = true keeps it
-- on one line
local own = { Edge = true, Snug = true, Parent = true }
function Ui.label(text: string, size: number, props: any?): TextLabel
	local p = props or {}
	local l = new("TextLabel", {
		Text = text, TextSize = size, FontFace = p.FontFace or Ui.body, TextColor3 = p.TextColor3 or C.text, Size = p.Size or UDim2.new(1, 0, 0, math.ceil(size * 1.3)),
		TextXAlignment = p.TextXAlignment or Enum.TextXAlignment.Left,
	})
	if p.BackgroundColor3 then
		l.BackgroundTransparency = 0
	end
	for k, v in p do
		if not own[k] then
			(l :: any)[k] = v
		end
	end
	if p.Edge then
		local e = Ui.edge(size, p.Edge ~= true and p.Edge or nil)
		if p.TextScaled then
			e.StrokeSizingMode, e.Thickness = Enum.StrokeSizingMode.ScaledSize, 0.07
		end
		e.Parent = l
	end
	l.Parent = p.Parent
	if p.Snug then
		snug(l)
	end
	return l
end

-- an icon (Capital name) or a white symbol (small name) in a square of this size
function Ui.icon(name: string, size: number, props: any?): ImageLabel
	local l = new("ImageLabel", { Name = "Icon", Size = UDim2.fromOffset(size, size) })
	Art.show(l, name)
	for k, v in props or {} do
		if k ~= "Parent" then
			(l :: any)[k] = v
		end
	end
	l.Parent = props and props.Parent
	return l
end
Ui.setIcon = Art.show
Ui.hasIcon = Art.has

-- A sign that hangs in the world, w by h studs. From NEAR on it stops growing, or it would fill the screen of whoever
-- stands under it. (Roblox has DistanceLowerLimit for that, which does nothing.)
local NEAR = 34
local boards: { [BillboardGui]: { w: number, h: number, k: number } } = {}
function Ui.board(at: Instance, w: number, h: number, up: number, far: number): BillboardGui
	local g = new("BillboardGui", { Adornee = at, Size = UDim2.fromScale(w, h), StudsOffsetWorldSpace = Vector3.new(0, up, 0), MaxDistance = far, LightInfluence = 0, ResetOnSpawn = false, Parent = me.PlayerGui })
	boards[g] = { w = w, h = h, k = 1 }
	g.Destroying:Connect(function()
		boards[g] = nil
	end)
	return g
end
local function keepSmall()
	for g, b in boards do
		local k = math.clamp(math.ceil(g.CurrentDistance / NEAR * 25) / 25, 0.12, 1)
		if k ~= b.k then
			b.k = k
			g.Size = UDim2.fromScale(b.w * k, b.h * k)
		end
	end
end
-- text that floats over something in the world, with an icon above it if you name one
function Ui.floating(at: Instance, text: string, color: Color3, w: number, h: number, up: number, far: number, icon: string?): (BillboardGui, TextLabel)
	local pic = icon and h * 1.7 or 0
	local all = h + pic
	local g = Ui.board(at, w, all, up + pic / 2, far)
	if icon then
		Ui.icon(icon, 0, { Size = UDim2.fromScale(pic / w, pic / all), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Parent = g })
	end
	local l = Ui.label(text, 20, { Name = "Text", FontFace = Ui.title, TextScaled = true, Edge = true, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = color, Position = UDim2.fromScale(0, pic / all), Size = UDim2.fromScale(1, h / all), Parent = g })
	return g, l
end

-- an icon on a colored tile, like an app
function Ui.tile(name: string, color: Color3, size: number, props: any?): Frame
	local f = new("Frame", { Name = "Tile", BackgroundColor3 = WHITE, Size = UDim2.fromOffset(size, size) }, { Ui.corner(math.floor(size * 0.27)), new("UIGradient", { Rotation = 90, Color = Ui.duo(color) }), shine(0.6) })
	for k, v in props or {} do
		if k ~= "Parent" then
			(f :: any)[k] = v
		end
	end
	local k = math.floor(size * 0.8)
	Ui.icon(name, k, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = f })
	f.Parent = props and props.Parent
	return f
end

-- a small colored label, as long as its word
function Ui.chip(text: string, color: Color3, props: any?): TextLabel
	local p = table.clone(props or {})
	local size = p.TextSize or 13
	p.TextSize = nil
	local h = size + 9
	local l = Ui.label(text, size, { Name = "Chip", FontFace = Ui.head, BackgroundColor3 = color, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromOffset(0, h), AutomaticSize = Enum.AutomaticSize.X, Edge = Ui.dark(color, 0.66) })
	Ui.corner(math.floor(h * 0.34)).Parent = l
	Ui.pad(8, 0).Parent = l
	for k, v in p do
		if k ~= "Parent" then
			(l :: any)[k] = v
		end
	end
	l.Parent = p.Parent
	return l
end

-- a key of the keyboard
function Ui.key(text: string, size: number, props: any?): TextLabel
	local p = table.clone(props or {})
	local parent = p.Parent
	p.Parent = nil
	p.FontFace, p.TextXAlignment, p.BackgroundColor3, p.TextColor3 = Ui.head, Enum.TextXAlignment.Center, C.amber, rgb(40, 24, 4)
	p.Size = p.Size or UDim2.fromOffset(math.max(size * 1.8, size * 0.9 + #text * size * 0.74), size * 1.8)
	local l = Ui.label(text, size, p)
	Ui.corner(math.floor(size * 0.45)).Parent = l
	Ui.lip(rgb(168, 104, 12), 3).Parent = l
	l.Parent = parent
	return l
end

local quick = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local pop = TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
function Ui.tween(o: Instance, props: any, info: TweenInfo?): Tween
	local t = TweenService:Create(o, info or quick, props)
	t:Play()
	return t
end
Ui.pop = pop

-- lets something and all that is in it fade away, then removes it
function Ui.vanish(o: Instance, secs: number?)
	local info = TweenInfo.new(secs or 0.22)
	local list = o:GetDescendants()
	table.insert(list, o)
	for _, d in list do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			Ui.tween(d, { TextTransparency = 1, BackgroundTransparency = 1 }, info)
		elseif d:IsA("ImageLabel") or d:IsA("ImageButton") or d:IsA("ViewportFrame") then
			Ui.tween(d, { ImageTransparency = 1, BackgroundTransparency = 1 }, info)
		elseif d:IsA("GuiObject") then
			Ui.tween(d, { BackgroundTransparency = 1 }, info)
		elseif d:IsA("UIStroke") or d.ClassName == "UIShadow" then
			Ui.tween(d, { Transparency = 1 }, info)
		end
	end
	task.delay((secs or 0.22) + 0.03, function()
		o:Destroy()
	end)
end

-- things fly out of a point and fall
function Ui.burst(parent: Instance, at: UDim2, name: string, n: number)
	local rng = Random.new()
	local all = {}
	for i = 1, n do
		local size = rng:NextInteger(26, 46)
		local a = math.rad(-90 + ((i - 0.5) / n - 0.5) * 170 + rng:NextNumber(-8, 8))
		local v = rng:NextNumber(420, 860)
		all[i] = { o = Ui.icon(name, size, { Position = at, AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 8, Parent = parent }), x = math.cos(a) * v, y = math.sin(a) * v, turn = rng:NextNumber(-420, 420) }
	end
	task.spawn(function()
		local t = 0
		while t < 1.5 do
			t += RunService.PreRender:Wait()
			for _, q in all do
				local air = 1 - math.exp(-2.2 * t) -- they lose their speed quickly and then sail down
				q.o.Position = at + UDim2.fromOffset(q.x * air / 2.2, q.y * air / 2.2 + 330 * t * t)
				q.o.Rotation = q.turn * t
				q.o.ImageTransparency = math.clamp((t - 0.9) / 0.5, 0, 1)
			end
		end
		for _, q in all do
			q.o:Destroy()
		end
	end)
end

-- ----------------------------------------------------------- buttons

local looks: { [Instance]: any } = setmetatable({}, { __mode = "k" }) :: any

-- A thick button that goes down when you press it. fn may yield. Icon puts a picture in front of the words, Flat leaves
-- out the thick edge
function Ui.button(text: string, props: any, fn: (() -> ())?): TextButton
	local color = props.Color or C.good
	local b = new("TextButton", {
		Text = text, TextSize = props.TextSize or 17, FontFace = props.FontFace or Ui.head, TextColor3 = props.TextColor3 or WHITE,
		BackgroundColor3 = color, AutoButtonColor = false, Size = props.Size or UDim2.fromOffset(160, 44), Position = props.Position or UDim2.new(), AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0, Name = props.Name or "Button", ZIndex = props.ZIndex or 1, Visible = props.Visible ~= false,
	}, { Ui.corner(props.Corner or 11) })
	local scale = new("UIScale", { Parent = b })
	local depth = props.Flat and 0 or props.Lip or 4
	local look = { color = color, lip = nil, shine = nil, edge = nil } :: any
	if not props.TextColor3 then
		look.edge = Ui.edge(props.TextSize or 17)
		look.edge.Parent = b
	end
	if depth > 0 then
		look.lip, look.shine = Ui.lip(color, depth), shine(0.62)
		look.lip.Parent, look.shine.Parent = b, b
	end
	looks[b] = look
	local function dress()
		local c = b.BackgroundColor3
		if look.edge then
			look.edge.Color = Ui.dark(c, 0.72)
		end
		if look.lip and look.lip:IsA("UIBase") then
			look.lip.Color = Ui.dark(c, 0.48)
		end
	end
	dress()
	b:GetPropertyChangedSignal("BackgroundColor3"):Connect(dress)
	if props.Icon then
		local h = (props.Size and props.Size.Y.Offset or 44) * (props.IconSize or 0.78)
		new("UIPadding", { PaddingLeft = UDim.new(0, h + 6), PaddingRight = UDim.new(0, 8), Parent = b })
		Ui.icon(props.Icon, h, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0, -2, 0.5, 0), Parent = b })
	end
	if text ~= "" or props.Snug then
		snug(b, props.Icon and 4 or 14)
	end
	local busy = false
	local function to(s)
		Ui.tween(scale, { Scale = s })
	end
	local function sink(down: boolean)
		if look.lip and look.lip:IsA("UIBase") then
			Ui.tween(look.lip, { Offset = UDim2.fromOffset(0, down and 1 or depth) }, TweenInfo.new(0.07))
		end
	end
	b.MouseEnter:Connect(function()
		to(1.035)
	end)
	b.MouseLeave:Connect(function()
		to(1)
		sink(false)
	end)
	b.SelectionGained:Connect(function()
		to(1.035)
	end)
	b.SelectionLost:Connect(function()
		to(1)
	end)
	b.MouseButton1Down:Connect(function()
		sink(true)
	end)
	b.MouseButton1Up:Connect(function()
		sink(false)
	end)
	b.Activated:Connect(function()
		if busy or b:GetAttribute("Off") then
			return
		end
		busy = true
		Audio.play("click")
		scale.Scale = 0.95
		to(1)
		if fn then
			local ok, err = pcall(fn)
			if not ok then
				warn("[Ui] button", text, err)
			end
		end
		busy = false
	end)
	b.Parent = props.Parent
	return b
end
function Ui.enable(b: TextButton, on: boolean, text: string?)
	b:SetAttribute("Off", not on or nil)
	local look = looks[b]
	if look then
		b.BackgroundColor3 = on and look.color or C.slate
		if look.edge then
			look.edge.Transparency = on and 0 or 0.7
		end
		if look.shine and look.shine:IsA("UIBase") then
			look.shine.Transparency = on and 0.62 or 0.92
		end
	end
	b.TextTransparency = on and 0 or 0.45
	if text then
		b.Text = text
	end
end
-- another color for a button that stays usable
function Ui.tint(b: TextButton, color: Color3)
	if looks[b] then
		looks[b].color = color
	end
	b.BackgroundColor3 = color
end

-- on or off
function Ui.switch(on: boolean, props: any, fn: (boolean) -> ()): TextButton
	local b = new("TextButton", { Name = "Switch", Text = "", AutoButtonColor = false, BackgroundColor3 = WHITE, Size = UDim2.fromOffset(62, 32), Position = props.Position or UDim2.new(), AnchorPoint = props.AnchorPoint or Vector2.zero, Parent = props.Parent }, { Ui.corner(16), Ui.stroke(NIGHT, 2, 0.35) })
	local knob = new("Frame", { BackgroundColor3 = WHITE, Size = UDim2.fromOffset(26, 26), AnchorPoint = Vector2.new(0, 0.5), Parent = b }, { Ui.corner(13), Ui.lip(rgb(150, 160, 186), 2) })
	local function draw(fast: boolean?)
		local color, at = on and (props.Color or C.good) or C.soft, UDim2.new(0, on and 33 or 3, 0.5, -1)
		if fast then
			b.BackgroundColor3, knob.Position = color, at
		else
			Ui.tween(b, { BackgroundColor3 = color })
			Ui.tween(knob, { Position = at }, pop)
		end
	end
	draw(true)
	b.Activated:Connect(function()
		on = not on
		Audio.play("click")
		draw()
		fn(on)
	end)
	return b
end

-- White licence plate with big dark letters
function Ui.plate(text: string, props: any): (Frame, TextLabel)
	local h = props.Height or 44
	local f = new("Frame", { BackgroundColor3 = C.plate, Size = props.Size or UDim2.fromOffset(170, h), Position = props.Position or UDim2.new(), AnchorPoint = props.AnchorPoint or Vector2.zero, LayoutOrder = props.LayoutOrder or 0, Name = "Plate" }, {
		Ui.corner(8), Ui.stroke(C.navy, 2, 0.1),
	})
	new("Frame", { BackgroundColor3 = props.Band or C.sign, Size = UDim2.new(1, -8, 0, 5), Position = UDim2.fromOffset(4, 4), Parent = f }, { Ui.corner(3) })
	local t = Ui.label(text, props.TextSize or math.floor(h * 0.5), { FontFace = Ui.head, TextColor3 = C.navy, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -12, 1, -8), Position = UDim2.fromOffset(6, 7), Snug = true, Parent = f })
	f.Parent = props.Parent
	return f, t
end

-- ------------------------------------------------------------- signs

local function leaning(h: number, props: any): ImageLabel
	local l = new("ImageLabel", { Image = Art.tab, ScaleType = Enum.ScaleType.Slice, SliceCenter = Art.slice, SliceScale = h / Art.tall })
	for k, v in props do
		if k ~= "Parent" then
			(l :: any)[k] = v
		end
	end
	-- the ends of a stretched picture do not follow the size of the interface by themselves
	local function ends()
		if l.AbsoluteSize.Y > 1 then
			l.SliceScale = l.AbsoluteSize.Y / Art.tall
		end
	end
	l:GetPropertyChangedSignal("AbsoluteSize"):Connect(ends)
	l.Parent = props.Parent
	ends()
	return l
end
Ui.leaning = leaning

-- A leaning sign, as long as its words, with a big icon at its left end. Returns the sign and its label.
function Ui.sign(text: string, o: any): (ImageLabel, TextLabel)
	local h = o.Height or 62
	local color = o.Color or C.orange
	local s = leaning(h, { Name = "Sign", ImageColor3 = NIGHT, Size = UDim2.fromOffset(o.Least or 0, h), AutomaticSize = Enum.AutomaticSize.X, Position = o.Position or UDim2.new(), AnchorPoint = o.AnchorPoint or Vector2.zero, LayoutOrder = o.LayoutOrder or 0, ZIndex = o.ZIndex or 1 })
	new("UIGradient", { Name = "Paint", Color = Ui.duo(color), Parent = leaning(h - 8, { Name = "Face", Size = UDim2.new(1, -9, 1, -8), Position = UDim2.fromOffset(5, 3), Parent = s }) })
	local l = Ui.label(text, o.TextSize or math.floor(h * 0.49), { Name = "Words", FontFace = Ui.title, Edge = Ui.dark(color, 0.78), Size = UDim2.fromOffset(0, h - 3), AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.fromOffset(o.Icon and h * 1.2 or h * 0.42, 0), ZIndex = 2, Parent = s })
	new("UIPadding", { PaddingRight = UDim.new(0, h * 0.5), Parent = l })
	if o.Icon then
		Ui.icon(o.Icon, h * 1.5, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(h * 0.16, h * 0.32), Rotation = -8, ZIndex = 3, Parent = s })
	end
	s.Parent = o.Parent
	return s, l
end

-- painted lane dashes that run a little way and stop
function Ui.lanes(parent: Instance, props: any): Frame
	local f = new("Frame", { Name = "Lanes", Size = UDim2.new(1, 0, 0, 11), ClipsDescendants = true })
	for k, v in props do
		(f :: any)[k] = v
	end
	f.Parent = parent
	local h = f.Size.Y.Offset
	local paint = new("ImageLabel", { Image = Art.lane, ImageColor3 = C.gold, ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(h * 4, h), Size = UDim2.new(1, h * 24, 1, 0), Position = UDim2.fromOffset(-h * 24, 0), Parent = f })
	new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.45, 0.15), NumberSequenceKeypoint.new(1, 1) }), Parent = paint })
	Ui.tween(paint, { Position = UDim2.new() }, TweenInfo.new(1.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out))
	return f
end

-- ------------------------------------------------------------- layers

local screens = {}
function Ui.screen(name: string, order: number, inset: boolean?): ScreenGui
	local g = new("ScreenGui", { Name = name, ResetOnSpawn = false, DisplayOrder = order, IgnoreGuiInset = inset ~= false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, Parent = me:WaitForChild("PlayerGui") })
	local s = new("UIScale", { Parent = g })
	table.insert(screens, s)
	Ui.fit()
	return g
end
Ui.scale = 1
Ui.fitted = {} :: { () -> () } -- called whenever the size of everything changes
-- how far down Roblox's own buttons reach, in our units
function Ui.top(): number
	return math.max(62, GuiService.TopbarInset.Max.Y / Ui.scale + 4)
end
function Ui.fit()
	local v = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	if v.X < 10 then
		return
	end
	local s
	if math.min(v.X, v.Y) < 560 then
		s = math.clamp(math.min(v.X / 1060, v.Y / 540), 0.45, 1) -- phones: fewer, bigger things
	else
		s = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.6, 1.9)
	end
	Ui.scale = s
	for _, u in screens do
		u.Scale = s
	end
	for _, fn in Ui.fitted do
		task.spawn(fn)
	end
end

-- ------------------------------------------------------------ windows

-- the color and the icon of every window
local themes: { [string]: { any } } = {
	dealer = { C.cyan, "Key" }, cars = { C.amber, "Garage" }, paint = { C.violet, "LayLow" }, hot = { C.orange, "Hot" }, map = { C.good, "Map" }, team = { C.blue, "Teams" },
	guns = { C.red, "Target" }, shop = { C.pink, "Shop" }, more = { C.cyan, "More" }, starter = { C.gold, "Key" }, puzzle = { C.amber, "Repair" },
}
local layer: ScreenGui
local current: any = nil
Ui.closed = {} :: { () -> () }
Ui.accent = C.orange

function Ui.isOpen(name: string?): boolean
	return current ~= nil and (name == nil or current.name == name)
end

function Ui.close()
	if not current then
		return
	end
	local p = current
	current = nil
	if p.onClose then
		task.spawn(p.onClose)
	end
	GuiService.SelectedObject = nil
	Ui.tween(p.scale, { Scale = p.fit * 0.94 })
	Ui.tween(p.shade, { BackgroundTransparency = 1 })
	task.delay(0.12, function()
		p.shade:Destroy()
	end)
	for _, fn in Ui.closed do
		task.spawn(fn)
	end
end

local OVER = 42 -- how far the sign and its icon stand out at the top
-- Opens a window in the middle of the screen. Its content is w - 20 wide and h - 80 high. Returns the content frame.
function Ui.panel(name: string, title: string, w: number, h: number, o: any?): Frame
	local again = Ui.isOpen(name) -- the same window with new content: no show the second time
	Ui.close()
	local opt = o or {}
	local theme = themes[name] or themes.more
	local color, icon = opt.color or theme[1], opt.icon or theme[2]
	Ui.accent = color
	local shade = new("TextButton", { Name = name, Text = "", AutoButtonColor = false, BackgroundColor3 = NIGHT, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Selectable = false, Parent = layer })
	local bar, room = GuiService.TopbarInset, layer.AbsoluteSize
	local tall = h - 24
	local fit = math.min(1, (room.X / Ui.scale - 52) / w, (room.Y / Ui.scale - 14) / (tall + OVER)) -- never bigger than the screen
	local size = Ui.scale * fit
	local box = new("Frame", { Name = "Window", BackgroundColor3 = WHITE, Size = UDim2.fromOffset(w, tall), Position = UDim2.new(0.5, 0, 0.5, OVER / 2 * fit), AnchorPoint = Vector2.new(0.5, 0.5), Active = true, Parent = shade }, { Ui.corner(18), Ui.shade("window"), Ui.stroke(color, 2.5), Ui.glow(color, 34, 0.35) })
	new("ImageLabel", { Name = "Dots", Image = Art.dots, ImageColor3 = color, ImageTransparency = 0.84, Size = UDim2.fromOffset(300, 300), Position = UDim2.fromScale(1, 0), AnchorPoint = Vector2.new(1, 0), Parent = box }, { Ui.corner(18) })
	new("ImageLabel", { Name = "Dots", Image = Art.dots, ImageColor3 = color, ImageTransparency = 0.92, Size = UDim2.fromOffset(300, 300), Position = UDim2.fromScale(0, 1), AnchorPoint = Vector2.new(0, 1), Rotation = 180, Parent = box }, { Ui.corner(18) })
	local scale = new("UIScale", { Scale = (again and 1 or 0.9) * fit, Parent = box })
	-- on small screens Roblox's own buttons lie on top of the sign, so it starts next to them
	local x0 = 34
	if (room.Y - (tall + OVER) * size) / 2 < bar.Max.Y - 6 then
		x0 = math.max(34, (bar.Min.X - layer.AbsolutePosition.X - (room.X - w * size) / 2) / size + 44)
	end
	Ui.lanes(box, { Size = UDim2.new(1, -x0 - 150, 0, 11), Position = UDim2.fromOffset(x0 + 110, 17) })
	local sign = Ui.sign(title, { Color = color, Icon = icon, Position = UDim2.fromOffset(again and x0 or x0 - 46, -28), Parent = box, ZIndex = 3 })
	local x = Ui.button("", { Name = "Close", Size = UDim2.fromOffset(46, 46), Position = UDim2.new(1, -5, 0, 4), AnchorPoint = Vector2.new(0.5, 0.5), Color = C.red, Corner = 14, ZIndex = 4, Parent = box }, Ui.close)
	Ui.stroke(WHITE, 2.5).Parent = x
	Ui.icon("x", 34, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = x })
	local body = new("Frame", { Name = "Body", Size = UDim2.new(1, -20, 1, -56), Position = UDim2.fromOffset(10, 46), ZIndex = 2, Parent = box })
	current = { name = name, shade = shade, scale = scale, fit = fit, onClose = opt.onClose }
	Ui.tween(shade, { BackgroundTransparency = opt.shade and 1 - opt.shade or 0.42 }, again and TweenInfo.new(0) or nil)
	if not again then
		Ui.tween(scale, { Scale = fit }, pop)
		Ui.tween(sign, { Position = UDim2.fromOffset(x0, -28) }, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out))
		local pic = sign:FindFirstChild("Icon")
		if pic then
			pic.Rotation = -34
			Ui.tween(pic, { Rotation = -8 }, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out))
		end
	end
	shade.Activated:Connect(function()
		if not opt.stay and not opt.firm and current and current.shade == shade then
			Ui.close()
		end
	end)
	x.Visible = not opt.stay
	if UserInputService.GamepadEnabled and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
		task.defer(function()
			GuiService.SelectedObject = body:FindFirstChildWhichIsA("GuiButton", true) or x
		end)
	end
	return body
end

-- A list that scrolls. Leaves a little room at the edges, so the outlines of what is in it are not cut off
function Ui.scroll(parent: Instance, props: any?): ScrollingFrame
	local s = new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 7, ScrollBarImageColor3 = Ui.accent, ScrollingDirection = Enum.ScrollingDirection.Y,
		ElasticBehavior = Enum.ElasticBehavior.WhenScrollable, Selectable = false, Parent = parent,
	}, { new("UIPadding", { PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 3), PaddingTop = UDim.new(0, 3), PaddingBottom = UDim.new(0, 8) }) })
	for k, v in props or {} do
		(s :: any)[k] = v
	end
	return s
end

-- A slab to put things on. Accent gives it a colored edge that glows under the mouse
function Ui.card(parent: Instance, props: any?): Frame
	local p = props or {}
	local color = p.Accent
	local f = new("Frame", { BackgroundColor3 = WHITE, Size = UDim2.new(1, 0, 0, 80), Parent = parent }, { Ui.corner(14), Ui.shade() })
	local edge = Ui.stroke(color or C.line, color and 2 or 1.5, color and 0.15 or 0.55)
	edge.Name = "Rim"
	edge.Parent = f
	for k, v in p do
		if k ~= "Accent" then
			(f :: any)[k] = v
		end
	end
	if color then
		local glow = Ui.glow(color, 14, 0.8)
		glow.Parent = f
		local function lit(on: boolean)
			if glow:IsA("UIBase") then
				Ui.tween(glow, { Transparency = on and 0.35 or 0.8 })
			end
			Ui.tween(edge, { Transparency = on and 0 or 0.15 })
		end
		f.MouseEnter:Connect(function()
			lit(true)
		end)
		f.MouseLeave:Connect(function()
			lit(false)
		end)
	end
	return f
end

-- a soft light behind something
function Ui.light(parent: Instance, color: Color3, props: any): ImageLabel
	local l = new("ImageLabel", { Name = "Light", Image = Art.glow, ImageColor3 = color, ImageTransparency = 0.45 })
	for k, v in props do
		(l :: any)[k] = v
	end
	l.Parent = parent
	return l
end

function Ui.bar(parent: Instance, props: any): (Frame, (number) -> ())
	local h = props.Size and props.Size.Y.Offset or 10
	local r = math.max(2, math.floor(h / 2))
	local back = new("Frame", { Name = "Bar", BackgroundColor3 = props.Back or rgb(11, 13, 23), Size = props.Size or UDim2.new(1, 0, 0, 10), Position = props.Position or UDim2.new(), AnchorPoint = props.AnchorPoint or Vector2.zero, LayoutOrder = props.LayoutOrder or 0, Parent = parent }, { Ui.corner(r), Ui.stroke(C.line, 1, 0.6) })
	local fill = new("Frame", { Name = "Fill", BackgroundColor3 = WHITE, Size = UDim2.fromScale(0, 1), Parent = back }, { Ui.corner(r), new("UIGradient", { Color = Ui.duo(props.Color or C.amber) }) })
	if h >= 7 then
		shine(0.6).Parent = fill
	end
	return back, function(v)
		v = math.clamp(v, 0, 1)
		fill.Size = UDim2.fromScale(v, 1)
		fill.Visible = v > 0.004
	end
end

-- a row of leaning tabs. fn gets the name of the one that is picked
function Ui.tabs(parent: Instance, names: { { string } }, props: any, fn: (string) -> ()): (string) -> ()
	local row = new("Frame", { Name = "Tabs", Size = props.Size or UDim2.new(1, 0, 0, 44), Position = props.Position or UDim2.new(), Parent = parent }, { Ui.list(-4, true) })
	local all = {}
	local picked = ""
	local function pick(name: string)
		if picked == name then
			return
		end
		picked = name
		for n, t in all do
			local on = n == name
			t.face.ImageColor3 = on and WHITE or C.slate
			t.paint.Enabled = on
			t.words.TextTransparency = on and 0 or 0.25
		end
		fn(name)
	end
	local h = row.Size.Y.Offset
	for i, q in names do
		local b = new("TextButton", { Name = q[1], Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(0, h), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = i, Parent = row })
		local face = leaning(h, { Size = UDim2.fromScale(1, 1), Parent = b })
		local paint = new("UIGradient", { Color = Ui.duo(props.Color or Ui.accent), Enabled = false, Parent = face })
		local words = Ui.label(q[1], math.floor(h * 0.4), { FontFace = Ui.title, Edge = true, Size = UDim2.fromOffset(0, h), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 2, Parent = b })
		new("UIPadding", { PaddingLeft = UDim.new(0, q[2] and h * 1.3 or h * 0.62), PaddingRight = UDim.new(0, h * 0.62), Parent = words })
		if q[2] then
			Ui.icon(q[2], h * 0.84, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, h * 0.4, 0.5, 0), ZIndex = 3, Parent = b })
		end
		all[q[1]] = { face = face, paint = paint, words = words }
		b.Activated:Connect(function()
			Audio.play("click")
			pick(q[1])
		end)
	end
	return pick
end

-- ----------------------------------------------------------- car view

-- A turning 3D picture of a car. Returns the frame and a function that repaints it.
function Ui.carView(id: string, look: any?, props: any): (ViewportFrame, (any) -> ())
	local f = new("ViewportFrame", { BackgroundColor3 = props.BackgroundColor3 or C.soft, Size = props.Size or UDim2.fromScale(1, 1), Position = props.Position or UDim2.new(), LayoutOrder = props.LayoutOrder or 0, Ambient = rgb(170, 176, 190), LightColor = rgb(255, 246, 232), LightDirection = Vector3.new(-0.5, -1, -0.6), Parent = props.Parent }, { Ui.corner(props.Corner or 12) })
	if props.Clear then
		f.BackgroundTransparency = 1
	end
	local src = ReplicatedStorage.Assets.Cars:FindFirstChild(id)
	if not src then
		return f, function() end
	end
	local m = src:Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			if d.MaterialVariant ~= "" and d.Name ~= "Body" then
				d.Reflectance = 0.06
			end
		elseif d:IsA("Weld") or d:IsA("WeldConstraint") or d:IsA("SpotLight") then
			d:Destroy()
		end
	end
	Cars.paint(m, id, look)
	m:PivotTo(CFrame.new(0, m:GetAttribute("RootY"), 0))
	m.Parent = f
	local cam = new("Camera", { FieldOfView = 28, Parent = f })
	f.CurrentCamera = cam
	local len = m:GetAttribute("Length")
	local a = props.Angle or 0.75
	local function place()
		local dist = len * (props.Zoom or 2.15)
		cam.CFrame = CFrame.lookAt(Vector3.new(math.sin(a) * dist, len * 0.42, -math.cos(a) * dist), Vector3.new(0, m:GetAttribute("Height") * 0.42, 0))
	end
	place()
	if props.Spin then
		local conn
		conn = RunService.PreRender:Connect(function(dt)
			if not f.Parent then
				conn:Disconnect()
				return
			end
			a += dt * 0.5
			place()
		end)
	end
	return f, function(l)
		Cars.paint(m, id, l)
	end
end

-- everything an open menu needs is loaded before the first one opens
local function ready()
	local list = {}
	for _, image in Art.all() do
		table.insert(list, new("ImageLabel", { Image = image }))
	end
	for _, f in { Ui.title, Ui.head, Ui.headLight, Ui.body, Ui.bodyBold } do
		table.insert(list, new("TextLabel", { FontFace = f, Text = "Aa0$" }))
	end
	ContentProvider:PreloadAsync(list)
	for _, o in list do
		o:Destroy()
	end
end

function Ui.start()
	layer = Ui.screen("Panels", 20)
	task.spawn(ready)
	RunService.PreRender:Connect(keepSmall)
	local cam = workspace.CurrentCamera
	cam:GetPropertyChangedSignal("ViewportSize"):Connect(Ui.fit)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(Ui.fit)
	UserInputService.InputBegan:Connect(function(i)
		if i.KeyCode == Enum.KeyCode.ButtonB and current then
			Ui.close()
		end
	end)
end

return Ui
