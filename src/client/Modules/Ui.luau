--[[
	Ui: the look of every screen. Road signs for directions, licence plates for money and cars,
	amber for anything you can press. Red and blue only ever mean police.
]]
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Cars = require(ReplicatedStorage.Shared.Cars)
local Audio = require(script.Parent.Audio)

local rgb = Color3.fromRGB
local me = Players.LocalPlayer
local Ui = {}

Ui.color = {
	ink = rgb(15, 18, 23), slate = rgb(29, 34, 42), soft = rgb(44, 51, 62), text = rgb(244, 246, 248), dim = rgb(160, 170, 182),
	sign = rgb(0, 104, 66), amber = rgb(255, 176, 32), plate = rgb(240, 242, 244), navy = rgb(28, 44, 92),
	red = rgb(255, 72, 62), blue = rgb(70, 140, 255), good = rgb(76, 214, 130),
}
local C = Ui.color
Ui.head = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
Ui.headLight = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Medium)
Ui.body = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)
Ui.bodyBold = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)

function Ui.isTouch(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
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

-- size is the text height in the 720p layout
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
		if k ~= "Parent" then
			(l :: any)[k] = v
		end
	end
	l.Parent = p.Parent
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

-- A button that looks pressable. fn may yield.
function Ui.button(text: string, props: any, fn: (() -> ())?): TextButton
	local color = props.Color or C.amber
	local lum = color.R * 0.3 + color.G * 0.59 + color.B * 0.11
	local b = new("TextButton", {
		Text = text, TextSize = props.TextSize or 18, FontFace = props.FontFace or Ui.head, TextColor3 = props.TextColor3 or (lum > 0.55 and C.ink or C.text),
		BackgroundColor3 = color, AutoButtonColor = false, Size = props.Size or UDim2.fromOffset(160, 44), Position = props.Position or UDim2.new(), AnchorPoint = props.AnchorPoint or Vector2.zero,
		LayoutOrder = props.LayoutOrder or 0, Name = props.Name or "Button", TextWrapped = true, ZIndex = props.ZIndex or 1, Visible = props.Visible ~= false,
	}, { Ui.corner(props.Corner or 9) })
	local scale = new("UIScale", { Parent = b })
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), rgb(218, 218, 222)), Parent = b })
	local busy = false
	local function to(s)
		Ui.tween(scale, { Scale = s })
	end
	b.MouseEnter:Connect(function()
		to(1.035)
	end)
	b.MouseLeave:Connect(function()
		to(1)
	end)
	b.SelectionGained:Connect(function()
		to(1.035)
	end)
	b.SelectionLost:Connect(function()
		to(1)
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
	b.BackgroundTransparency = on and 0 or 0.55
	b.TextTransparency = on and 0 or 0.35
	if text then
		b.Text = text
	end
end

-- White licence plate with big dark letters
function Ui.plate(text: string, props: any): (Frame, TextLabel)
	local h = props.Height or 44
	local f = new("Frame", { BackgroundColor3 = C.plate, Size = props.Size or UDim2.fromOffset(170, h), Position = props.Position or UDim2.new(), AnchorPoint = props.AnchorPoint or Vector2.zero, LayoutOrder = props.LayoutOrder or 0, Name = "Plate" }, {
		Ui.corner(7), Ui.stroke(C.navy, 2, 0.1),
	})
	new("Frame", { BackgroundColor3 = props.Band or C.sign, Size = UDim2.new(1, -8, 0, 5), Position = UDim2.fromOffset(4, 4), Parent = f }, { Ui.corner(3) })
	local t = Ui.label(text, props.TextSize or math.floor(h * 0.6), { FontFace = Ui.head, TextColor3 = C.navy, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, -12, 1, -8), Position = UDim2.fromOffset(6, 7), TextTruncate = Enum.TextTruncate.AtEnd, Parent = f })
	f.Parent = props.Parent
	return f, t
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

-- ------------------------------------------------------------- panels

local layer: ScreenGui
local current: any = nil
Ui.closed = {} :: { () -> () }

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
	Ui.tween(p.scale, { Scale = 0.94 })
	Ui.tween(p.shade, { BackgroundTransparency = 1 })
	task.delay(0.12, function()
		p.shade:Destroy()
	end)
	for _, fn in Ui.closed do
		task.spawn(fn)
	end
end

-- Opens a centred panel with a road sign header. Returns the content frame.
function Ui.panel(name: string, title: string, w: number, h: number, o: any?): Frame
	Ui.close()
	local opt = o or {}
	local shade = new("TextButton", { Name = name, Text = "", AutoButtonColor = false, BackgroundColor3 = rgb(0, 0, 0), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Selectable = false, Parent = layer })
	local box = new("Frame", { BackgroundColor3 = C.ink, BackgroundTransparency = 0.04, Size = UDim2.fromOffset(w, h), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Active = true, Parent = shade }, { Ui.corner(16), Ui.stroke(rgb(255, 255, 255), 1, 0.86) })
	local bar, room = GuiService.TopbarInset, layer.AbsoluteSize
	local fit = math.min(1, (room.X / Ui.scale - 16) / w, (room.Y / Ui.scale - 8) / h) -- never bigger than the screen
	local size = Ui.scale * fit
	local scale = new("UIScale", { Scale = 0.9 * fit, Parent = box })
	local header = new("Frame", { BackgroundColor3 = opt.color or C.sign, Size = UDim2.new(1, -20, 0, 50), Position = UDim2.fromOffset(10, 10), Parent = box }, { Ui.corner(10), Ui.stroke(rgb(255, 255, 255), 2, 0.1) })
	-- on small screens Roblox's own buttons lie on top of the header, so the title starts next to them
	local pad = 16
	if (room.Y - h * size) / 2 + 10 * size < bar.Max.Y - 6 then
		pad = math.max(16, (bar.Min.X - layer.AbsolutePosition.X - (room.X - w * size) / 2) / size)
	end
	Ui.label(title, 26, { FontFace = Ui.head, Size = UDim2.new(1, -pad - 64, 1, 0), Position = UDim2.fromOffset(pad, 0), Parent = header })
	local x = Ui.button("X", { Size = UDim2.fromOffset(38, 38), Position = UDim2.new(1, -6, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Color = rgb(255, 255, 255), TextColor3 = C.ink, TextSize = 20, Parent = header, Name = "Close" }, Ui.close)
	local body = new("Frame", { Name = "Body", Size = UDim2.new(1, -20, 1, -80), Position = UDim2.fromOffset(10, 70), Parent = box })
	current = { name = name, shade = shade, scale = scale, onClose = opt.onClose }
	Ui.tween(shade, { BackgroundTransparency = opt.shade or 0.5 })
	Ui.tween(scale, { Scale = fit }, pop)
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

function Ui.scroll(parent: Instance, props: any?): ScrollingFrame
	local s = new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 6, ScrollBarImageColor3 = C.dim, ScrollingDirection = Enum.ScrollingDirection.Y,
		ElasticBehavior = Enum.ElasticBehavior.WhenScrollable, Selectable = false, Parent = parent,
	})
	for k, v in props or {} do
		(s :: any)[k] = v
	end
	return s
end

function Ui.card(parent: Instance, props: any?): Frame
	local f = new("Frame", { BackgroundColor3 = C.slate, Size = UDim2.new(1, 0, 0, 80), Parent = parent }, { Ui.corner(12) })
	for k, v in props or {} do
		(f :: any)[k] = v
	end
	return f
end

function Ui.bar(parent: Instance, props: any): (Frame, (number) -> ())
	local back = new("Frame", { BackgroundColor3 = props.Back or C.soft, Size = props.Size or UDim2.new(1, 0, 0, 10), Position = props.Position or UDim2.new(), AnchorPoint = props.AnchorPoint or Vector2.zero, LayoutOrder = props.LayoutOrder or 0, Parent = parent }, { Ui.corner(5) })
	local fill = new("Frame", { BackgroundColor3 = props.Color or C.amber, Size = UDim2.fromScale(0, 1), Parent = back }, { Ui.corner(5) })
	return back, function(v)
		fill.Size = UDim2.fromScale(math.clamp(v, 0, 1), 1)
	end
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

function Ui.start()
	layer = Ui.screen("Panels", 20)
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
