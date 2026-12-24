--[[
	Hud: everything on screen while playing. Cash plate, small map, goal card, stars, speedometer,
	pop-ups, and the pedals on phones.
]]
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Mastery = require(Shared.Mastery)
local Net = require(Shared.Net)
local Perks = require(Shared.Perks)
local Roads = require(Shared.Roads)
local Teams = require(Shared.Teams)
local Util = require(Shared.Util)
local Audio = require(script.Parent.Audio)
local Drive = require(script.Parent.Drive)
local Gps = require(script.Parent.Gps)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local new, C = Ui.new, Ui.color
local GROUND_KEYS = "SHIFT nitro   SPACE drift   F get out   H horn"
local AIR_KEYS = "SPACE + A D barrel roll   SPACE + W S flip"
local shownAir, toldAir = false, false
local rgb = Color3.fromRGB
local me = Players.LocalPlayer
local Hud = {}
Hud.open = {} :: { [string]: () -> () } -- filled in by Menus

local gui: ScreenGui
local E = {} :: any -- every element that moves or changes

local function center(props)
	props.TextXAlignment = Enum.TextXAlignment.Center
	return props
end

-- --------------------------------------------------------- messages

local toastColors = { good = C.good, warn = C.red, info = C.text }
function Hud.toast(text: string, kind: string?)
	local color = toastColors[kind or "info"] or C.text
	local f = new("Frame", { BackgroundColor3 = C.ink, BackgroundTransparency = 0.12, Size = UDim2.fromOffset(0, 40), AutomaticSize = Enum.AutomaticSize.X, Parent = E.toasts }, { Ui.corner(10), Ui.stroke(color, 2, 0.25), Ui.pad(18, 0) })
	local l = Ui.label(text, 18, center({ FontFace = Ui.bodyBold, TextColor3 = color, Size = UDim2.fromOffset(0, 40), AutomaticSize = Enum.AutomaticSize.X, Parent = f }))
	local s = new("UIScale", { Scale = 0.7, Parent = f })
	Ui.tween(s, { Scale = 1 }, Ui.pop)
	if kind == "warn" then
		Audio.play("warn", 0.7)
	elseif kind == "good" then
		Audio.play("good")
	end
	task.delay(3.4, function()
		Ui.tween(f, { BackgroundTransparency = 1 })
		Ui.tween(l, { TextTransparency = 1 })
		task.wait(0.2)
		f:Destroy()
	end)
	local kids = E.toasts:GetChildren()
	if #kids > 5 then
		kids[2]:Destroy()
	end
end

-- Big result in the middle of the screen: a sign with up to a few lines under it
local banners, showing = {}, false
function Hud.banner(title: string, lines: { string }, color: Color3?, sound: string?)
	table.insert(banners, { title, lines, color or C.sign, sound })
	if showing then
		return
	end
	showing = true
	task.spawn(function()
		while #banners > 0 do
			local b = table.remove(banners, 1)
			local h = 74 + #b[2] * 30
			local f = new("Frame", { BackgroundColor3 = b[3], Size = UDim2.fromOffset(480, h), Position = UDim2.fromScale(0.5, 0.3), AnchorPoint = Vector2.new(0.5, 0.5), Parent = gui }, { Ui.corner(16), Ui.stroke(rgb(255, 255, 255), 4, 0.05) })
			local s = new("UIScale", { Scale = 0.3, Parent = f })
			Ui.label(b[1], 42, center({ FontFace = Ui.head, Position = UDim2.fromOffset(0, 10), Size = UDim2.new(1, 0, 0, 52), Parent = f }))
			for i, t in b[2] do
				Ui.label(t, 21, center({ FontFace = Ui.bodyBold, Position = UDim2.fromOffset(0, 32 + i * 30), Size = UDim2.new(1, 0, 0, 28), Parent = f }))
			end
			Ui.tween(s, { Scale = 1 }, Ui.pop)
			if b[4] then
				Audio.play(b[4])
			end
			task.wait(2.6 + #b[2] * 0.45)
			Ui.tween(s, { Scale = 0 })
			task.wait(0.2)
			f:Destroy()
		end
		showing = false
	end)
end

local lastCash = 0
local function cashPop(amount: number, why: string)
	local plus = amount >= 0
	local l = Ui.label((plus and "+" or "-") .. Util.short(math.abs(amount)) .. (why ~= "" and "  " .. why or ""), 20, { FontFace = Ui.head, TextColor3 = plus and C.good or C.red, TextStrokeTransparency = 0.55, Size = UDim2.new(1, 60, 0, 24), Parent = E.pops })
	l.LayoutOrder = -math.floor(os.clock() * 10)
	if plus and amount >= 1000 and os.clock() - lastCash > 1.5 then
		lastCash = os.clock()
		Audio.play("cash", amount > 5000 and 1.1 or 0.7)
	end
	task.delay(2.4, function()
		Ui.tween(l, { TextTransparency = 1, TextStrokeTransparency = 1 })
		task.wait(0.2)
		l:Destroy()
	end)
end

-- ------------------------------------------------------------ pieces

local function buildCorner()
	E.corner = new("Frame", { Name = "Corner", Size = UDim2.fromOffset(200, 320), Parent = gui })
	E.plate, E.cash = Ui.plate("$0", { Size = UDim2.fromOffset(200, 46), Height = 46, Parent = E.corner })
	E.level = new("Frame", { BackgroundColor3 = C.ink, BackgroundTransparency = 0.15, Size = UDim2.fromOffset(200, 26), Parent = E.corner }, { Ui.corner(7) })
	E.levelText = Ui.label("STREET 1", 16, { FontFace = Ui.head, Position = UDim2.fromOffset(9, 0), Size = UDim2.new(1, -18, 1, -4), Parent = E.level })
	local _, set = Ui.bar(E.level, { Size = UDim2.new(1, -16, 0, 3), Position = UDim2.new(0, 8, 1, -6) })
	E.setXp = set
	E.map = new("Frame", { BackgroundColor3 = C.ink, Size = UDim2.fromOffset(200, 200), Parent = E.corner }, { Ui.corner(16), Ui.stroke(rgb(255, 255, 255), 3, 0.1) })
	local round = new("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = E.map }, { Ui.corner(16) }) -- cuts the picture to round corners
	E.picture = new("Frame", { BackgroundTransparency = 1, Parent = round })
	Gps.paint(E.picture)
	E.dots = new("Frame", { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = E.map })
	E.blips = new("Frame", { Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = E.map })
	E.arrow = Ui.label(utf8.char(0x25B2), 22, center({ Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), TextColor3 = rgb(255, 255, 255), TextStrokeTransparency = 0.2, ZIndex = 5, Parent = E.map }))
	E.street = new("Frame", { BackgroundColor3 = C.sign, Size = UDim2.new(1, -12, 0, 24), Position = UDim2.new(0, 6, 1, -30), ZIndex = 6, Parent = E.map }, { Ui.corner(6), Ui.stroke(rgb(255, 255, 255), 1, 0.2) })
	E.streetText = Ui.label("", 15, center({ FontFace = Ui.headLight, Size = UDim2.fromScale(1, 1), ZIndex = 7, TextTruncate = Enum.TextTruncate.AtEnd, Parent = E.street }))
	E.party = new("Frame", { BackgroundColor3 = rgb(255, 90, 160), Size = UDim2.fromOffset(200, 26), Visible = false, Parent = E.corner }, { Ui.corner(7) })
	E.partyText = Ui.label("", 15, center({ FontFace = Ui.head, Size = UDim2.fromScale(1, 1), Parent = E.party }))
	E.pops = new("Frame", { Size = UDim2.fromOffset(200, 120), Parent = gui }, { Ui.list(2, false, { VerticalAlignment = Enum.VerticalAlignment.Bottom }) })
	local open = new("TextButton", { Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 8, Parent = E.map, Selectable = false })
	open.Activated:Connect(function()
		if Hud.open.map then
			Hud.open.map()
		end
	end)
end

local function buildGoal()
	E.goal = new("Frame", { Name = "Goal", BackgroundColor3 = C.sign, BackgroundTransparency = 0.05, Size = UDim2.fromOffset(300, 92), Parent = gui }, { Ui.corner(12), Ui.stroke(rgb(255, 255, 255), 2, 0.12) })
	E.goalTitle = Ui.label("", 22, { FontFace = Ui.head, Position = UDim2.fromOffset(14, 7), Size = UDim2.new(1, -28, 0, 28), TextTruncate = Enum.TextTruncate.AtEnd, Parent = E.goal })
	E.goalText = Ui.label("", 16, { Position = UDim2.fromOffset(14, 35), Size = UDim2.new(1, -28, 0, 22), TextColor3 = rgb(214, 240, 226), TextTruncate = Enum.TextTruncate.AtEnd, Parent = E.goal })
	E.goalInfo = Ui.label("", 17, { FontFace = Ui.head, Position = UDim2.fromOffset(14, 60), Size = UDim2.new(1, -28, 0, 24), TextColor3 = C.amber, Parent = E.goal })
end

local function buildHeat()
	E.heat = new("Frame", { Name = "Heat", Size = UDim2.fromOffset(300, 78), AnchorPoint = Vector2.new(0.5, 0), Visible = false, Parent = gui })
	local row = new("Frame", { BackgroundColor3 = C.ink, BackgroundTransparency = 0.2, Size = UDim2.fromOffset(230, 46), Position = UDim2.fromScale(0.5, 0), AnchorPoint = Vector2.new(0.5, 0), Parent = E.heat }, { Ui.corner(12), Ui.list(4, true, { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center }) })
	E.stars = {}
	for i = 1, 5 do
		E.stars[i] = Ui.label(utf8.char(0x2605), 34, center({ Size = UDim2.fromOffset(38, 42), LayoutOrder = i, TextColor3 = C.soft, Parent = row }))
	end
	E.heatText = Ui.label("", 16, center({ FontFace = Ui.head, Position = UDim2.fromOffset(0, 48), Size = UDim2.new(1, 0, 0, 18), TextStrokeTransparency = 0.5, Parent = E.heat }))
	local back, set = Ui.bar(E.heat, { Size = UDim2.fromOffset(200, 7), Position = UDim2.new(0.5, 0, 0, 68), AnchorPoint = Vector2.new(0.5, 0), Color = C.good })
	E.hideBar, E.setHide = back, set
	E.bust = new("Frame", { BackgroundColor3 = C.ink, BackgroundTransparency = 0.1, Size = UDim2.fromOffset(330, 60), Position = UDim2.fromScale(0.5, 0.62), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, Parent = gui }, { Ui.corner(12), Ui.stroke(C.red, 3) })
	E.bustText = Ui.label("GET AWAY FROM THEM!", 24, center({ FontFace = Ui.head, TextColor3 = C.red, Position = UDim2.fromOffset(0, 6), Size = UDim2.new(1, 0, 0, 30), Parent = E.bust }))
	local _, setBust = Ui.bar(E.bust, { Size = UDim2.new(1, -30, 0, 10), Position = UDim2.fromOffset(15, 40), Color = C.red })
	E.setBust = setBust
	E.toasts = new("Frame", { Size = UDim2.fromOffset(700, 200), AnchorPoint = Vector2.new(0.5, 0), Parent = gui }, { Ui.list(6, false, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
end

local function buildDash()
	E.dash = new("Frame", { Name = "Dash", Size = UDim2.fromOffset(230, 128), Visible = false, Parent = gui })
	local f = new("Frame", { BackgroundColor3 = C.ink, BackgroundTransparency = 0.18, Size = UDim2.fromScale(1, 1), Parent = E.dash }, { Ui.corner(18), Ui.stroke(rgb(255, 255, 255), 1, 0.85) })
	E.speed = Ui.label("0", 72, { FontFace = Ui.head, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromOffset(6, 0), Size = UDim2.fromOffset(142, 78), Parent = f })
	Ui.label("MPH", 18, { FontFace = Ui.head, TextColor3 = C.dim, Position = UDim2.fromOffset(156, 46), Size = UDim2.fromOffset(60, 22), Parent = f })
	E.gear = Ui.label("N", 30, center({ FontFace = Ui.head, TextColor3 = C.amber, Position = UDim2.fromOffset(152, 10), Size = UDim2.fromOffset(44, 34), Parent = f }))
	E.ticks = {}
	for i = 1, 18 do
		E.ticks[i] = new("Frame", { BackgroundColor3 = C.soft, Size = UDim2.fromOffset(9, 9 + math.floor(i / 3)), Position = UDim2.fromOffset(4 + i * 11, 90), AnchorPoint = Vector2.new(0, 1), Parent = f }, { Ui.corner(2) })
	end
	local _, n = Ui.bar(f, { Size = UDim2.fromOffset(198, 9), Position = UDim2.fromOffset(16, 96), Color = rgb(90, 200, 255) })
	E.setNitro = n
	local _, h = Ui.bar(f, { Size = UDim2.fromOffset(198, 5), Position = UDim2.fromOffset(16, 110), Color = C.good })
	E.setHp = h
	-- the switches: every one can be clicked, tapped or pressed on the keyboard
	E.switches = new("Frame", { Name = "Switches", Size = UDim2.fromOffset(230, 34), Position = UDim2.fromOffset(0, -40), Parent = E.dash }, { Ui.list(5, true) })
	E.switch = {}
	for i, w in {
		{ "L", utf8.char(0x25C0), "Z", function() Drive.signal("L") end },
		{ "both", utf8.char(0x26A0), "X", function() Drive.signal("both") end },
		{ "R", utf8.char(0x25B6), "C", function() Drive.signal("R") end },
		{ "low", "LIGHT", "L", Drive.lights },
		{ "high", "HIGH", "U", Drive.high },
	} do
		local b = Ui.button(w[2], { Name = w[1], Size = UDim2.fromOffset(i > 3 and 55 or 34, 34), Color = C.ink, TextSize = i > 3 and 14 or 17, LayoutOrder = i, Corner = 8, Parent = E.switches }, w[4])
		b.BackgroundTransparency = 0.18
		local key = Ui.label(w[3], 11, center({ Name = "Key", FontFace = Ui.head, TextColor3 = C.dim, Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset(2, 0), Parent = b }))
		key.ZIndex = 3
		E.switch[w[1]] = b
	end
	E.keys = Ui.label(GROUND_KEYS, 14, { TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = C.dim, TextStrokeTransparency = 0.7, Size = UDim2.fromOffset(460, 18), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 0, -46), Parent = E.dash })

	E.combo = new("Frame", { Size = UDim2.fromOffset(360, 74), Position = UDim2.fromScale(0.5, 0.2), AnchorPoint = Vector2.new(0.5, 0), Visible = false, Parent = gui })
	E.comboName = Ui.label("", 22, center({ FontFace = Ui.head, TextColor3 = C.amber, TextStrokeTransparency = 0.4, Size = UDim2.new(1, 0, 0, 26), Parent = E.combo }))
	E.comboScore = Ui.label("", 40, center({ FontFace = Ui.head, TextStrokeTransparency = 0.3, Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 46), Parent = E.combo }))
end

-- The phone holds every menu. On a touch screen it is one round button in the corner
local function buildMenu()
	E.phone = Ui.button(utf8.char(0x1F4F1), { Name = "phone", Size = UDim2.fromOffset(66, 66), Position = UDim2.new(1, -12, 0, 58), AnchorPoint = Vector2.new(1, 0), Color = C.ink, TextSize = 32, Corner = 14, Visible = false, Parent = gui }, function()
		Hud.open.phone()
	end)
	Ui.stroke(C.amber, 2, 0.2).Parent = E.phone
	new("Frame", { Name = "Dot", BackgroundColor3 = C.red, Size = UDim2.fromOffset(16, 16), Position = UDim2.new(1, -9, 0, -6), Visible = false, ZIndex = 4, Parent = E.phone }, { Ui.corner(8) })
end

-- red dots: something new in this part of the phone
Hud.dots = {} :: { [string]: boolean }
function Hud.dot(name: string, on: boolean)
	Hud.dots[name] = on or nil
	if E.phone then
		E.phone.Dot.Visible = next(Hud.dots) ~= nil
	end
	State.fire("dots")
end

-- ------------------------------------------------------------ phones

local function pedal(text: string, key: string, size: number, pos: UDim2, color: Color3?)
	local b = new("TextButton", { Name = key, Text = text, TextSize = 30, FontFace = Ui.head, TextColor3 = C.text, AutoButtonColor = false, BackgroundColor3 = color or C.ink, BackgroundTransparency = 0.35, Size = UDim2.fromOffset(size, size), Position = pos, AnchorPoint = Vector2.new(0.5, 0.5), Parent = E.pedals, Selectable = false }, { Ui.corner(math.floor(size / 2)), Ui.stroke(rgb(255, 255, 255), 2, 0.5) })
	local function set(on)
		(Drive.touch :: any)[key] = on
		b.BackgroundTransparency = on and 0.05 or 0.35
	end
	b.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1 then
			set(true)
			local conn
			conn = i:GetPropertyChangedSignal("UserInputState"):Connect(function()
				if i.UserInputState == Enum.UserInputState.End or i.UserInputState == Enum.UserInputState.Cancel then
					set(false)
					conn:Disconnect()
				end
			end)
		end
	end)
	return b
end

local function buildPedals()
	E.pedals = new("Frame", { Name = "Pedals", Size = UDim2.fromScale(1, 1), Visible = false, Parent = gui })
	pedal(utf8.char(0x25C0), "left", 104, UDim2.new(0, 78, 1, -84))
	pedal(utf8.char(0x25B6), "right", 104, UDim2.new(0, 200, 1, -84))
	pedal(utf8.char(0x25B2), "gas", 116, UDim2.new(1, -84, 1, -96), rgb(24, 92, 60))
	pedal(utf8.char(0x25BC), "brake", 92, UDim2.new(1, -198, 1, -72), rgb(120, 34, 30))
	pedal("DRIFT", "hand", 80, UDim2.new(1, -196, 1, -176)).TextSize = 20
	pedal("N2O", "nitro", 80, UDim2.new(1, -84, 1, -210), rgb(20, 84, 124)).TextSize = 22
	local function tool(text, x, y, fn)
		return Ui.button(text, { Size = UDim2.fromOffset(60, 46), Position = UDim2.new(1, x, 1, y), AnchorPoint = Vector2.new(0.5, 0.5), Color = C.ink, TextSize = 22, Parent = E.pedals }, fn)
	end
	tool(utf8.char(0x1F6AA), -290, -40, Drive.exit)
	E.sirenButton = tool(utf8.char(0x1F6A8), -290, -92, Drive.siren)
	local horn = tool(utf8.char(0x1F4EF), -356, -40)
	horn.InputBegan:Connect(function()
		Drive.horn(true)
	end)
	horn.InputEnded:Connect(function()
		Drive.horn(false)
	end)
	-- dragging on the free part of the screen looks around
	local last = {}
	UserInputService.TouchStarted:Connect(function(i, used)
		if not used then
			last[i] = i.Position
		end
	end)
	UserInputService.TouchMoved:Connect(function(i)
		if last[i] and State.driving then
			local d = i.Position - last[i]
			Drive.swipe = Vector2.new(d.X, d.Y) + (Drive.swipe or Vector2.zero)
			last[i] = i.Position
		end
	end)
	UserInputService.TouchEnded:Connect(function(i)
		last[i] = nil
	end)
end

-- ------------------------------------------------------------ layout

local function layout()
	local touch = Ui.isTouch()
	local small = touch
	local map = small and 138 or 200
	local top = Ui.top()
	E.map.Size = UDim2.fromOffset(map, map)
	if small then
		E.corner.Position, E.corner.AnchorPoint = UDim2.fromOffset(12, top), Vector2.zero
		E.map.Position = UDim2.fromOffset(0, 0)
		E.plate.Position, E.plate.Size = UDim2.fromOffset(map + 8, 0), UDim2.fromOffset(150, 40)
		E.level.Position, E.level.Size = UDim2.fromOffset(map + 8, 44), UDim2.fromOffset(150, 24)
		E.party.Position, E.party.Size = UDim2.fromOffset(map + 8, 72), UDim2.fromOffset(150, 22)
		E.pops.Position, E.pops.AnchorPoint = UDim2.fromOffset(12 + map + 10, top + (E.party.Visible and 98 or 72)), Vector2.zero
		E.pops.UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Top
		E.goal.Position, E.goal.AnchorPoint = UDim2.fromOffset(12, top + map + 8), Vector2.zero
		E.goal.Size = UDim2.fromOffset(270, 88)
		E.dash.Position, E.dash.AnchorPoint = UDim2.new(0.5, -20, 1, -8), Vector2.new(0.5, 1)
	else
		E.corner.Position, E.corner.AnchorPoint = UDim2.new(0, 18, 1, -18), Vector2.new(0, 1)
		E.map.Position = UDim2.fromOffset(0, 120)
		E.plate.Position, E.plate.Size = UDim2.fromOffset(0, 36), UDim2.fromOffset(200, 46)
		E.level.Position, E.level.Size = UDim2.fromOffset(0, 88), UDim2.fromOffset(200, 26)
		E.party.Position, E.party.Size = UDim2.fromOffset(0, 5), UDim2.fromOffset(200, 26)
		E.pops.Position, E.pops.AnchorPoint = UDim2.new(0, 20, 1, E.party.Visible and -336 or -304), Vector2.new(0, 1)
		E.goal.Position, E.goal.AnchorPoint = UDim2.fromOffset(18, 66), Vector2.zero
		E.dash.Position, E.dash.AnchorPoint = UDim2.new(1, -20, 1, -20), Vector2.new(1, 1)
	end
	E.heat.Position = UDim2.new(0.5, 0, 0, small and 58 or 14)
	E.toasts.Position = UDim2.new(0.5, 0, 0, small and 146 or 104)
	E.keys.Visible = not touch and UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad
	E.phone.Visible = touch
	for _, b in E.switch do
		b.Key.Visible = not touch
	end
	E.pedals.Visible = touch and State.driving ~= nil
end

-- ----------------------------------------------------------- updates

local VIEW = 640 -- studs across the small map
local blipPool, dotPool = {}, {}

local function getBlip(i)
	if not blipPool[i] then
		local f = Ui.label("", 13, center({ FontFace = Ui.head, BackgroundColor3 = C.amber, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(18, 18), ZIndex = 4, Parent = E.blips }))
		Ui.corner(9).Parent = f
		Ui.stroke(rgb(12, 14, 18), 1.5, 0.1).Parent = f
		blipPool[i] = f
	end
	return blipPool[i]
end

local function drawMap(pos: Vector3, yaw: number)
	local P = Gps.picture
	local half = VIEW / 2
	local cx = math.clamp(pos.X, P.x + half, P.x + P.w - half)
	local cz = math.clamp(pos.Z, P.z + half, P.z + P.h - half)
	E.picture.Size = UDim2.fromScale(P.w / VIEW, P.h / VIEW)
	E.picture.Position = UDim2.fromScale((P.x - cx) / VIEW + 0.5, (P.z - cz) / VIEW + 0.5)
	local function to(p: Vector3): (number, number)
		return (p.X - cx) / VIEW + 0.5, (p.Z - cz) / VIEW + 0.5
	end
	local ax, az = to(pos)
	E.arrow.Position = UDim2.fromScale(ax, az)
	E.arrow.Rotation = yaw
	-- the way to go, as dots
	local n = 0
	local g = Gps.current()
	if g and g.pos then
		for i = 1, #Gps.route, 2 do
			local x, y = to(Gps.route[i])
			if x > 0.03 and x < 0.97 and y > 0.03 and y < 0.97 then
				n += 1
				if n > 46 then
					break
				end
				if not dotPool[n] then
					dotPool[n] = new("Frame", { BackgroundColor3 = C.good, Size = UDim2.fromOffset(6, 6), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 2, Parent = E.dots }, { Ui.corner(3) })
				end
				dotPool[n].Visible = true
				dotPool[n].Position = UDim2.fromScale(x, y)
				dotPool[n].BackgroundColor3 = g.color
			end
		end
	end
	for i = n + 1, #dotPool do
		dotPool[i].Visible = false
	end
	local list = Gps.blips()
	if g and g.pos then
		table.insert(list, { pos = g.pos, icon = "", color = g.color, edge = true, size = 16 })
	end
	local b = 0
	for _, q in list do
		local x, y = to(q.pos)
		local inside = x > 0.05 and x < 0.95 and y > 0.05 and y < 0.95
		if inside or q.edge then
			b += 1
			local f = getBlip(b)
			f.Visible = true
			f.Text = q.icon
			f.BackgroundColor3 = q.color
			local s = (q.size or 20) * (inside and 1 or 0.8)
			if q.radius and inside then
				-- somewhere inside this circle
				s = q.radius * 2 / VIEW * E.map.Size.X.Offset
				f.Text = ""
			end
			f.BackgroundTransparency = q.radius and inside and 0.6 or 0
			f.Size = UDim2.fromOffset(s, s)
			f.TextSize = math.floor(s * 0.66)
			f.UICorner.CornerRadius = UDim.new(0, s / 2)
			f.Position = UDim2.fromScale(math.clamp(x, 0.05, 0.95), math.clamp(y, 0.05, 0.95))
		end
	end
	for i = b + 1, #blipPool do
		blipPool[i].Visible = false
	end
end

local shownCash = 0
local slow = 0
local function update(dt: number)
	if not State.ready then
		return
	end
	local car = State.driving
	-- cash counts up instead of jumping
	local cash = State.data.cash or 0
	if shownCash ~= cash then
		local d = cash - shownCash
		shownCash = math.abs(d) < 3 and cash or shownCash + d * math.min(1, dt * 9)
		E.cash.Text = Util.short(math.floor(shownCash))
	end
	if car then
		E.speed.Text = tostring(math.floor(Drive.mph + 0.5))
		E.gear.Text = Drive.gear
		local lit = math.floor(Drive.rpm * 18 + 0.5)
		for i, t in E.ticks do
			t.BackgroundColor3 = i > lit and C.soft or i > 15 and C.red or i > 11 and C.amber or C.text
		end
		E.setNitro(Drive.nitro / 100)
		local flying = Drive.air > 0.25
		if flying ~= shownAir then
			shownAir = flying
			E.keys.Text = flying and AIR_KEYS or GROUND_KEYS
			E.keys.TextColor3 = flying and C.amber or C.dim
			if flying and Ui.isTouch() and not toldAir then
				toldAir = true
				Hud.toast("Hold DRIFT and steer in the air for tricks")
			end
		end
		E.setHp((car:GetAttribute("Hp") or 100) / 100)
		local signal = car:GetAttribute("Signal")
		local flash = os.clock() * 2.6 % 1 < 0.5
		for name, b in E.switch do
			local lit = nil
			if name == "low" then
				lit = car:GetAttribute("Lights") and C.good
			elseif name == "high" then
				lit = car:GetAttribute("High") and C.blue
			else
				lit = flash and (signal == name or signal == "both") and C.good
			end
			b.TextColor3 = lit or C.dim
		end
	end
	local combo = Drive.combo
	local on = combo.score > 60 and combo.left > 0
	E.combo.Visible = on
	if on then
		E.comboName.Text = combo.label .. (combo.mult > 1 and "  x" .. combo.mult or "")
		E.comboScore.Text = Util.commas(combo.score)
	end

	slow += dt
	if slow < 0.06 then
		return
	end
	slow = 0
	local left = Perks.party()
	if E.party.Visible ~= (left > 0) then
		E.party.Visible = left > 0
		layout() -- money text moves out of the way
	end
	if left > 0 then
		E.partyText.Text = string.format("PARTY TIME  CASH x2  %d:%02d", left // 60, left % 60)
	end
	local pos = State.position()
	if not pos then
		return
	end
	local look = car and car.PrimaryPart and car.PrimaryPart.CFrame.LookVector or workspace.CurrentCamera.CFrame.LookVector
	drawMap(pos, math.deg(math.atan2(look.X, -look.Z)))

	-- goal card
	local g = Gps.current()
	E.goal.Visible = g ~= nil and not Ui.isOpen()
	if g then
		E.goalTitle.Text = string.upper(g.title)
		E.goalText.Text = g.detail or ""
		local bits = {}
		if g.pos then
			table.insert(bits, math.floor((Gps.left > 0 and Gps.left or (g.pos - pos).Magnitude) / 5.3) .. " yd")
		end
		if g.pay then
			table.insert(bits, Util.short(g.pay))
		end
		if g.ends then
			local left = g.ends - os.clock()
			table.insert(bits, left > 0 and Util.clock(left) or "LATE")
		end
		if g.race and Gps.race then -- over since the last picture
			table.insert(bits, Util.lap(math.max(0, workspace:GetServerTimeNow() - Gps.race.at)))
		end
		E.goalInfo.Text = table.concat(bits, "   ")
	end

	-- stars
	local heat = State.heat()
	E.heat.Visible = heat > 0
	if heat > 0 then
		local seen = me:GetAttribute("Seen")
		local blink = os.clock() * 4 % 1 < 0.5
		for i, s in E.stars do
			s.TextColor3 = i > heat and rgb(86, 94, 106) or seen and (blink and C.red or C.blue) or rgb(255, 214, 90)
		end
		E.heatText.Text = seen and "THEY SEE YOU" or "STAY OUT OF SIGHT"
		E.heatText.TextColor3 = seen and C.red or C.good
		E.hideBar.Visible = not seen
		E.setHide(me:GetAttribute("Hiding") or 0)
	end
	local bust = me:GetAttribute("Bust")
	E.bust.Visible = bust ~= nil and bust > 0.05
	E.setBust(bust or 0)
	E.bustText.Text = me:GetAttribute("Close") and "THEY'VE GOT YOU! GET AWAY!" or me:GetAttribute("Seen") and "THEY SEE YOU! HIDE!" or "LOSING THEM..."
end

local function refreshLevel()
	local team = State.team()
	local xp = State.data.xp and State.data.xp[team] or 0
	local level, have, need = Teams.level(xp)
	E.levelText.Text = Teams.list[team].short .. "  LEVEL " .. level
	E.levelText.TextColor3 = Teams.list[team].color
	E.setXp(have / need)
end

function Hud.start()
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	end)
	gui = Ui.screen("Hud", 5)
	Hud.gui = gui
	buildHeat()
	buildCorner()
	buildGoal()
	buildDash()
	buildMenu()
	buildPedals()
	layout()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
	table.insert(Ui.fitted, layout)
	local function driving()
		E.dash.Visible = State.driving ~= nil
		E.pedals.Visible = Ui.isTouch() and State.driving ~= nil
		E.sirenButton.Visible = State.driving ~= nil and State.driving:GetAttribute("Bar") ~= nil
		local pad = Ui.isTouch() and State.driving ~= nil
		pcall(function()
			GuiService.TouchControlsEnabled = not pad
		end)
	end
	State.on("driving", driving)
	State.on("xp", refreshLevel)
	State.on("team", refreshLevel)
	State.on("ready", refreshLevel)
	RunService.PreRender:Connect(update)
	task.spawn(function()
		while true do
			task.wait(0.7)
			local pos = State.position()
			if pos then
				local street = Roads.name(pos)
				local area = Roads.area(pos)
				E.streetText.Text = street ~= "" and street ~= area and street .. ", " .. area or area
			end
		end
	end)

	Net.on("Toast", Hud.toast)
	Net.on("Cash", cashPop)
	Net.on("News", function(text, who)
		if who ~= me.UserId then
			Hud.toast(text)
		end
	end)
	Net.on("HeatLost", function()
		Hud.banner("HEAT LOST", {}, C.sign, "good")
	end)
	Net.on("JobOver", function(text)
		Hud.toast(text, "warn")
	end)
	Net.on("CallDone", function(title, pay, xp)
		pay, xp = math.floor(pay * Perks.cash(me)), math.floor(xp * Perks.xp(me)) -- what really arrived
		Hud.banner(string.upper(title), { Util.short(pay) .. "    +" .. xp .. " XP" }, C.sign, "win")
	end)
	Net.on("Busted", function(fine, by, stars)
		Hud.banner("BUSTED", { "by " .. by, fine > 0 and "Fine: " .. Util.short(fine) or "No fine this time" }, rgb(170, 30, 34), "warn")
	end)
	Net.on("Oof", function(why)
		Hud.banner("OOF!", { why }, rgb(60, 66, 80), "warn")
	end)
	Net.on("KnockedOut", function(by, fine)
		Hud.banner("KNOCKED OUT", { by ~= "" and "by " .. by or "Mercy Hospital sends its regards", fine > 0 and "Hospital bill: " .. Util.short(fine) or "" }, rgb(60, 66, 80), "warn")
	end)
	Net.on("LevelUp", function(team, level, news)
		local lines = {}
		for _, n in news do
			table.insert(lines, "Unlocked: " .. n)
		end
		Hud.banner(Teams.list[team].short .. " LEVEL " .. level, lines, Teams.list[team].color:Lerp(rgb(0, 0, 0), 0.4), "win")
	end)
	Net.on("Delivered", function(d)
		local info = Cars.get(d.car)
		local lines = { Util.short(d.pay) .. "    +" .. d.xp .. " XP" }
		if d.print then
			table.insert(lines, info.name .. " blueprint " .. d.have .. " of " .. d.need .. (d.have >= d.need and ": 40% off now!" or ""))
		end
		if d.finish then
			table.insert(lines, d.finish .. " paint unlocked for every car!")
		end
		if d.late then
			table.insert(lines, "Late: half pay")
		end
		Hud.banner("DELIVERED", lines, C.sign, "win")
	end)
	Net.on("Mastered", function(id, level, cash)
		local lines = {}
		local r = Mastery.rewards[level]
		if cash > 0 then
			table.insert(lines, "+" .. Util.short(cash))
		end
		if r and r.text then
			table.insert(lines, r.text)
		end
		Hud.banner(string.upper(Cars.get(id).name) .. (level >= Mastery.Max and " MASTERED" or " MASTERY " .. level), lines, rgb(120, 84, 20), "win")
	end)
	Net.on("Bought", function(key)
		local what = Config.Passes[key]
		for _, p in Config.Products do
			what = what or p.key == key and p or nil
		end
		if what then
			Hud.banner("THANK YOU!", { what.name .. " is yours", what.cash and "+" .. Util.short(what.cash) or what.party and "Double job cash for the whole server" or "It works right now, and for good" }, rgb(36, 92, 140), "win")
		end
	end)
	Net.on("NewCar", function(id)
		Hud.banner("IT'S YOURS", { Cars.get(id).full }, C.sign, "win")
	end)
	State.on("start", function(perfect)
		Hud.toast(perfect and "PERFECT START" or "Wheelspin! Hit the gas right on GO.", perfect and "good" or "warn")
	end)
	State.on("styleBank", function(score)
		Hud.toast("Style " .. Util.commas(score) .. " banked", "good")
	end)
	State.on("stuck", function()
		if Ui.isTouch() or State.heat() == 0 then
			Drive.unstick() -- nobody is chasing: just put the car back
		else
			Hud.toast("Stuck? Press R to get back on the road.")
		end
	end)
	State.on("styleLost", function()
		Hud.toast("Combo lost")
	end)
	shownCash = State.data.cash or 0
end

return Hud
