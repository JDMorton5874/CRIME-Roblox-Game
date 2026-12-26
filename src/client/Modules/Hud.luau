--[[
	Hud: everything on screen while playing. Money, small map, goal card, stars, the rev counter, pop-ups, and the pedals on
	phones.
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
local Art = require(script.Parent.Art)
local Audio = require(script.Parent.Audio)
local Drive = require(script.Parent.Drive)
local Gps = require(script.Parent.Gps)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local new, C = Ui.new, Ui.color
local shownAir, toldAir = false, false
local rgb = Color3.fromRGB
local me = Players.LocalPlayer
local Hud = {}
Hud.open = {} :: { [string]: () -> () } -- filled in by Menus

local gui: ScreenGui
local E = {} :: any -- every element that moves or changes
local BLACK = rgb(14, 16, 28)

local function center(props)
	props.TextXAlignment = Enum.TextXAlignment.Center
	return props
end

-- --------------------------------------------------------- messages

local toastLook = { good = { C.good, "Check" }, warn = { C.red, "Alert" }, info = { C.cyan, nil } }
function Hud.toast(text: string, kind: string?)
	local look = toastLook[kind or "info"] or toastLook.info
	local f = new("Frame", { BackgroundColor3 = rgb(255, 255, 255), Size = UDim2.fromOffset(0, 44), AutomaticSize = Enum.AutomaticSize.X, Parent = E.toasts }, { Ui.corner(13), Ui.shade("window"), Ui.stroke(look[1], 2), Ui.glow(look[1], 16, 0.55) })
	local l = Ui.label(text, 17, { FontFace = Ui.bodyBold, Size = UDim2.fromOffset(0, 44), AutomaticSize = Enum.AutomaticSize.X, Parent = f })
	new("UIPadding", { PaddingLeft = UDim.new(0, look[2] and 50 or 18), PaddingRight = UDim.new(0, 18), Parent = l })
	if look[2] then
		Ui.icon(look[2], 38, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), Parent = f })
	end
	local s = new("UIScale", { Scale = 0.6, Parent = f })
	Ui.tween(s, { Scale = 1 }, Ui.pop)
	if kind == "warn" then
		Audio.play("wrong")
	elseif kind == "good" then
		Audio.play("good")
	end
	task.delay(3.4, function()
		if f.Parent then
			Ui.vanish(f)
		end
	end)
	local kids = E.toasts:GetChildren()
	if #kids > 5 then
		kids[2]:Destroy()
	end
end

-- The big moments: a sign across the screen, light behind it, and a few lines under it one after the other
local banners, showing = {}, false
Hud.held = false -- a mission shows its own big sign: the others wait
Hud.sign = false -- one of these is up
local sad = { wrong = true, busted = true, oof = true }
function Hud.banner(title: string, lines: { string }, color: Color3?, sound: string?, icon: string?)
	table.insert(banners, { title, lines, color or C.blue, sound, icon })
	if showing then
		return
	end
	showing = true
	task.spawn(function()
		while #banners > 0 do
			while Hud.held do
				task.wait(0.1)
			end
			Hud.sign = true
			local b = table.remove(banners, 1)
			local happy = not sad[b[4]]
			local f = new("Frame", { Name = "Banner", Size = UDim2.fromOffset(640, 260), Position = UDim2.fromScale(0.5, 0.37), AnchorPoint = Vector2.new(0.5, 0.5), Parent = gui })
			local s = new("UIScale", { Scale = 0.3, Parent = f })
			local rays = happy and new("ImageLabel", { Image = Art.rays, ImageColor3 = b[3]:Lerp(rgb(255, 255, 255), 0.3), ImageTransparency = 0.35, Size = UDim2.fromOffset(560, 560), Position = UDim2.new(0.5, 0, 0, 60), AnchorPoint = Vector2.new(0.5, 0.5), Parent = f }) or nil
			Ui.light(f, b[3], { Size = UDim2.fromOffset(720, 300), Position = UDim2.new(0.5, 0, 0, 60), AnchorPoint = Vector2.new(0.5, 0.5), ImageTransparency = 0.35 })
			local sign = Ui.sign(b[1], { Color = b[3], Icon = b[5], Height = 88, TextSize = 41, Position = UDim2.new(0.5, b[5] and 22 or 0, 0, 16), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 3, Parent = f })
			Ui.glow(b[3], 30, 0.35).Parent = sign
			Ui.tween(s, { Scale = 1 }, Ui.pop)
			if b[4] then
				Audio.play(b[4])
			end
			local hits = b[4] and Audio.hits[b[4]]
			for i, t in b[2] do
				if t ~= "" then
					local l = Ui.leaning(40, { Name = "Line", ImageColor3 = BLACK, ImageTransparency = 0.08, Size = UDim2.fromOffset(0, 40), AutomaticSize = Enum.AutomaticSize.X, Position = UDim2.new(0.5, -(i - 1) * 11, 0, 68 + i * 45), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 2, Parent = f })
					local w = Ui.label(t, 19, center({ FontFace = Ui.head, TextColor3 = i == 1 and happy and rgb(116, 240, 150) or C.text, Edge = true, Size = UDim2.fromOffset(0, 38), AutomaticSize = Enum.AutomaticSize.X, Parent = l }))
					new("UIPadding", { PaddingLeft = UDim.new(0, 26), PaddingRight = UDim.new(0, 26), Parent = w })
					local q = new("UIScale", { Scale = 0, Parent = l })
					task.delay(hits and hits[i] or 0.16 + i * 0.13, function()
						Ui.tween(q, { Scale = 1 }, Ui.pop)
					end)
				end
			end
			local ends = os.clock() + math.max(2.6 + #b[2] * 0.45, hits and hits.stay or 0)
			while os.clock() < ends do
				local dt = RunService.PreRender:Wait()
				if rays then
					rays.Rotation += dt * 24
				end
			end
			Ui.tween(s, { Scale = 0 })
			task.wait(0.2)
			f:Destroy()
			Hud.sign = false
		end
		showing = false
	end)
end

local lastCash = 0
local hadHeat, starAt = 0, 0 -- the last star, and when it came
local function cashPop(amount: number, why: string)
	local plus = amount >= 0
	local l = Ui.label((plus and "+" or "-") .. Util.short(math.abs(amount)) .. (why ~= "" and "  " .. why or ""), 18, { FontFace = Ui.head, TextColor3 = plus and rgb(96, 232, 136) or C.red, Edge = true, Size = UDim2.new(1, 120, 0, 24), Parent = E.pops })
	l.LayoutOrder = -math.floor(os.clock() * 10)
	local s = new("UIScale", { Scale = 0.5, Parent = l })
	Ui.tween(s, { Scale = 1 }, Ui.pop)
	if plus and amount >= 1000 then
		local k = E.cashScale
		k.Scale = 1.16
		Ui.tween(k, { Scale = 1 }, Ui.pop)
		if os.clock() - lastCash > 1.5 and not Audio.isQuiet() then -- the big moments bring their own coins
			lastCash = os.clock()
			Audio.play(amount > 5000 and "ching" or "cash")
		end
	end
	task.delay(2.4, Ui.vanish, l)
end

-- ------------------------------------------------------------ pieces

local function buildCorner()
	E.corner = new("Frame", { Name = "Corner", Size = UDim2.fromOffset(206, 336), Parent = gui })
	-- money
	E.plate = Ui.leaning(46, { Name = "Cash", ImageColor3 = BLACK, ImageTransparency = 0.06, Size = UDim2.fromOffset(200, 46), Parent = E.corner })
	E.cashScale = new("UIScale", { Parent = E.plate })
	Ui.icon("Cash", 60, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 26, 0.5, -2), ZIndex = 3, Parent = E.plate })
	E.cash = Ui.label("$0", 25, { FontFace = Ui.title, TextColor3 = rgb(96, 232, 136), Edge = true, Position = UDim2.fromOffset(60, 0), Size = UDim2.new(1, -76, 1, -2), Snug = true, ZIndex = 2, Parent = E.plate })
	-- level
	E.level = Ui.leaning(34, { Name = "Level", ImageColor3 = BLACK, ImageTransparency = 0.12, Size = UDim2.fromOffset(194, 34), Parent = E.corner })
	E.levelText = Ui.label("STREET 1", 14, { FontFace = Ui.head, Edge = true, Position = UDim2.fromOffset(20, 2), Size = UDim2.new(1, -40, 0, 20), Parent = E.level })
	local _, set = Ui.bar(E.level, { Size = UDim2.new(1, -44, 0, 5), Position = UDim2.new(0, 16, 1, -10) })
	E.setXp = set
	-- the small map
	E.map = new("Frame", { Name = "Map", BackgroundColor3 = C.ink, Size = UDim2.fromOffset(200, 200), Parent = E.corner }, { Ui.corner(22) })
	E.mapEdge = Ui.stroke(C.amber, 3, 0)
	E.mapEdge.Parent = E.map
	E.mapGlow = Ui.glow(C.amber, 14, 0.62)
	E.mapGlow.Parent = E.map
	local round = new("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = E.map }, { Ui.corner(22) }) -- cuts the picture to round corners
	E.picture = new("Frame", { BackgroundTransparency = 1, Parent = round })
	Gps.paint(E.picture)
	E.dots = new("Frame", { Size = UDim2.fromScale(1, 1), ZIndex = 2, Parent = E.map })
	E.blips = new("Frame", { Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = E.map })
	E.arrow = new("Frame", { BackgroundColor3 = C.orange, Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 5, Parent = E.map }, { Ui.corner(12), Ui.stroke(rgb(255, 255, 255), 2.5) })
	E.arrowIcon = Ui.icon("nav", 17, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Parent = E.arrow })
	E.street = Ui.leaning(26, { Name = "Street", ImageColor3 = C.sign, Size = UDim2.new(1, -8, 0, 26), Position = UDim2.new(0, 4, 1, -15), ZIndex = 6, Parent = E.map })
	E.streetText = Ui.label("", 13, center({ FontFace = Ui.headLight, Edge = Ui.dark(C.sign), Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -24, 1, -1), ZIndex = 7, Snug = true, Parent = E.street }))
	E.party = Ui.leaning(30, { Name = "Party", ImageColor3 = C.pink, Size = UDim2.fromOffset(200, 30), Visible = false, Parent = E.corner })
	E.partyText = Ui.label("", 13, center({ FontFace = Ui.head, Edge = Ui.dark(C.pink), Position = UDim2.fromOffset(10, 0), Size = UDim2.new(1, -20, 1, -1), Snug = true, Parent = E.party }))
	E.pops = new("Frame", { Size = UDim2.fromOffset(200, 130), Parent = gui }, { Ui.list(3, false, { VerticalAlignment = Enum.VerticalAlignment.Bottom }) })
	local open = new("TextButton", { Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 8, Parent = E.map, Selectable = false })
	open.Activated:Connect(function()
		if Hud.open.map then
			Hud.open.map()
		end
	end)
end

-- one small fact with a symbol in front
local function fact(parent: Instance, symbol: string, color: Color3, order: number): any
	local f = new("Frame", { Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = order, Parent = parent })
	Ui.icon(symbol, 17, { ImageColor3 = color, Position = UDim2.fromOffset(0, 3), Parent = f })
	local l = Ui.label("", 16, { FontFace = Ui.head, TextColor3 = color, Edge = true, Position = UDim2.fromOffset(21, 0), Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, Parent = f })
	return { frame = f, label = l }
end
local function say(q: any, text: string?)
	q.frame.Visible = text ~= nil
	if text and q.label.Text ~= text then
		q.label.Text = text
	end
end

local function buildGoal()
	E.goal = Ui.card(gui, { Name = "Goal", Size = UDim2.fromOffset(316, 92), Accent = C.good })
	E.goalTile = new("Frame", { BackgroundColor3 = rgb(255, 255, 255), Size = UDim2.fromOffset(60, 60), Position = UDim2.fromOffset(-14, 16), ZIndex = 2, Parent = E.goal }, { Ui.corner(17), new("UIGradient", { Rotation = 90 }), Ui.stroke(C.ink, 3) })
	E.goalIcon = Ui.icon("Map", 50, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = E.goalTile })
	E.goalTitle = Ui.label("", 17, { FontFace = Ui.head, Edge = true, Position = UDim2.fromOffset(58, 9), Size = UDim2.new(1, -70, 0, 24), Snug = true, Parent = E.goal })
	E.goalText = Ui.label("", 15, { Position = UDim2.fromOffset(58, 33), Size = UDim2.new(1, -70, 0, 20), TextColor3 = C.dim, TextTruncate = Enum.TextTruncate.AtEnd, Parent = E.goal })
	local row = new("Frame", { Position = UDim2.fromOffset(57, 58), Size = UDim2.new(1, -60, 0, 24), Parent = E.goal }, { Ui.list(14, true) })
	E.goalFar, E.goalPay, E.goalTime = fact(row, "pin", C.amber, 1), fact(row, "plus", rgb(96, 232, 136), 2), fact(row, "clock", C.text, 3)
end

local function buildHeat()
	E.heat = new("Frame", { Name = "Heat", Size = UDim2.fromOffset(330, 92), AnchorPoint = Vector2.new(0.5, 0), Visible = false, Parent = gui })
	E.heatLights = { Ui.light(E.heat, C.red, { Size = UDim2.fromOffset(240, 170), Position = UDim2.new(0.5, -110, 0, 26), AnchorPoint = Vector2.new(0.5, 0.5) }), Ui.light(E.heat, C.blue, { Size = UDim2.fromOffset(240, 170), Position = UDim2.new(0.5, 110, 0, 26), AnchorPoint = Vector2.new(0.5, 0.5) }) }
	local row = Ui.leaning(54, { ImageColor3 = BLACK, ImageTransparency = 0.08, Size = UDim2.fromOffset(276, 54), Position = UDim2.fromScale(0.5, 0), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 2, Parent = E.heat })
	Ui.list(3, true, { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center }).Parent = row
	E.stars = {}
	for i = 1, 5 do
		E.stars[i] = Ui.icon("star", 42, { LayoutOrder = i, ImageColor3 = C.soft, Parent = row })
	end
	E.heatText = Ui.label("", 15, center({ FontFace = Ui.head, Edge = true, Position = UDim2.fromOffset(0, 57), Size = UDim2.new(1, 0, 0, 18), ZIndex = 2, Parent = E.heat }))
	local back, set = Ui.bar(E.heat, { Size = UDim2.fromOffset(210, 9), Position = UDim2.new(0.5, 0, 0, 79), AnchorPoint = Vector2.new(0.5, 0), Color = C.good })
	back.ZIndex = 2
	E.hideBar, E.setHide = back, set
	E.bust = Ui.card(gui, { Size = UDim2.fromOffset(370, 74), Position = UDim2.fromScale(0.5, 0.62), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, Accent = C.red, ClipsDescendants = false })
	new("ImageLabel", { Image = Art.stripes, ImageColor3 = C.red, ImageTransparency = 0.86, ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(44, 44), Size = UDim2.fromScale(1, 1), Parent = E.bust }, { Ui.corner(14) })
	Ui.icon("Cuffs", 70, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 6, 0.5, -4), Rotation = -10, ZIndex = 3, Parent = E.bust })
	E.bustText = Ui.label("GET AWAY FROM THEM!", 19, center({ FontFace = Ui.title, Edge = true, Position = UDim2.fromOffset(46, 10), Size = UDim2.new(1, -60, 0, 28), Snug = true, Parent = E.bust }))
	local _, setBust = Ui.bar(E.bust, { Size = UDim2.new(1, -72, 0, 14), Position = UDim2.fromOffset(52, 46), Color = C.red })
	E.setBust = setBust
	E.toasts = new("Frame", { Size = UDim2.fromOffset(700, 200), AnchorPoint = Vector2.new(0.5, 0), Parent = gui }, { Ui.list(9, false, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
end

-- The rev counter. Two halves of a ring, each cut off where the needle is
local FROM, SWEEP = 135, 270
local function revs(v: number)
	local a = FROM + SWEEP * math.clamp(v, 0, 1)
	E.arcs[1].Rotation = math.min(a, 270) + 90
	E.arcs[2].Rotation = math.max(a, 270) + 90
	E.needle.Rotation = a + 90
	local color = v > 0.85 and C.red or v > 0.68 and C.amber or C.cyan
	if color ~= E.arcColor then
		E.arcColor = color
		for _, g in E.arcs do
			g.Parent.ImageColor3 = color
		end
	end
end

local function keyRow(list: { { string } }): Frame
	local row = new("Frame", { Size = UDim2.fromOffset(460, 26), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -2, 0, -46), Parent = E.dash }, { Ui.list(5, true, { HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Center }) })
	for i, q in list do
		local cap = Ui.key(q[1], 11, { LayoutOrder = i * 2, Parent = row })
		cap.BackgroundColor3, cap.TextColor3 = C.slate, C.text
		Ui.label(q[2], 14, { FontFace = Ui.bodyBold, Edge = true, Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = i * 2 + 1, Parent = row })
	end
	return row
end

local function buildDash()
	local D = 206
	E.dash = new("Frame", { Name = "Dash", Size = UDim2.fromOffset(230, D), Visible = false, Parent = gui })
	local f = new("Frame", { Name = "Dial", Size = UDim2.fromOffset(D, D), Position = UDim2.fromScale(1, 1), AnchorPoint = Vector2.new(1, 1), Parent = E.dash })
	new("ImageLabel", { Image = Art.dial, Size = UDim2.fromScale(1, 1), Parent = f })
	E.arcs = {}
	for i = 1, 2 do
		local half = new("Frame", { ClipsDescendants = true, Size = UDim2.fromScale(0.5, 1), Position = UDim2.fromScale((i - 1) / 2, 0), ZIndex = 2, Parent = f })
		E.arcs[i] = new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.502, 1), NumberSequenceKeypoint.new(1, 1) }), Parent = new("ImageLabel", { Image = Art.arc, Size = UDim2.fromScale(2, 1), Position = UDim2.fromScale(1 - i, 0), Parent = half }) })
	end
	E.needle = new("ImageLabel", { Image = Art.needle, Size = UDim2.fromScale(1, 1), ZIndex = 3, Parent = f })
	E.gear = Ui.label("N", 25, center({ FontFace = Ui.title, TextColor3 = C.amber, Edge = true, Position = UDim2.new(0.5, -30, 0, 40), Size = UDim2.fromOffset(60, 28), ZIndex = 4, Parent = f }))
	E.speed = Ui.label("0", 56, center({ FontFace = Ui.title, Edge = true, Position = UDim2.new(0.5, -72, 0, 66), Size = UDim2.fromOffset(140, 58), ZIndex = 4, Parent = f }))
	Ui.label("MPH", 13, center({ FontFace = Ui.head, TextColor3 = C.dim, Position = UDim2.new(0.5, -30, 0, 121), Size = UDim2.fromOffset(60, 16), ZIndex = 4, Parent = f }))
	Ui.icon("nitro", 16, { ImageColor3 = C.cyan, Position = UDim2.new(0.5, -56, 0, 145), ZIndex = 4, Parent = f })
	local _, n = Ui.bar(f, { Size = UDim2.fromOffset(92, 11), Position = UDim2.new(0.5, -37, 0, 148), Color = C.cyan })
	E.setNitro = n
	Ui.icon("wrench", 14, { ImageColor3 = C.good, Position = UDim2.new(0.5, -55, 0, 165), ZIndex = 4, Parent = f })
	local _, h = Ui.bar(f, { Size = UDim2.fromOffset(92, 8), Position = UDim2.new(0.5, -37, 0, 168), Color = C.good })
	E.setHp = h
	revs(0)
	-- the switches: every one can be clicked, tapped or pressed on the keyboard
	E.switches = new("Frame", { Name = "Switches", Size = UDim2.fromOffset(D, 36), Position = UDim2.new(1, 0, 0, -6), AnchorPoint = Vector2.new(1, 1), Parent = E.dash }, { Ui.list(5, true, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
	E.switch = {}
	for i, w in {
		{ "L", "left", "Z", function() Drive.signal("L") end },
		{ "both", "hazard", "X", function() Drive.signal("both") end },
		{ "R", "right", "C", function() Drive.signal("R") end },
		{ "low", "low", "L", Drive.lights },
		{ "high", "high", "U", Drive.high },
	} do
		local b = Ui.button("", { Name = w[1], Size = UDim2.fromOffset(37, 34), Color = C.slate, LayoutOrder = i, Corner = 10, Lip = 3, Parent = E.switches }, w[4])
		Ui.icon(w[2], 23, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.52), ImageColor3 = C.dim, Parent = b })
		Ui.label(w[3], 10, center({ Name = "Key", FontFace = Ui.head, TextColor3 = C.dim, Size = UDim2.fromOffset(12, 11), Position = UDim2.fromOffset(2, 1), ZIndex = 3, Parent = b }))
		E.switch[w[1]] = b
	end
	E.ground = keyRow({ { "SHIFT", "nitro" }, { "SPACE", "drift" }, { "F", "get out" }, { "H", "horn" } })
	E.flying = keyRow({ { "SPACE + A D", "barrel roll" }, { "SPACE + W S", "flip" } })

	-- the style combo: grows with every point and shows how long it is still alive
	E.combo = new("Frame", { Name = "Combo", Size = UDim2.fromOffset(420, 100), Position = UDim2.fromScale(0.5, 0.19), AnchorPoint = Vector2.new(0.5, 0), Visible = false, Parent = gui })
	Ui.light(E.combo, C.amber, { Size = UDim2.fromOffset(460, 190), Position = UDim2.new(0.5, 0, 0, 50), AnchorPoint = Vector2.new(0.5, 0.5), ImageTransparency = 0.6 })
	E.comboName = Ui.label("", 19, center({ FontFace = Ui.title, TextColor3 = C.amber, Edge = true, Size = UDim2.new(1, 0, 0, 26), Parent = E.combo }))
	E.comboScore = Ui.label("", 44, center({ FontFace = Ui.title, Edge = true, Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 50), Parent = E.combo }))
	E.comboScale = new("UIScale", { Parent = E.comboScore })
	local _, set = Ui.bar(E.combo, { Size = UDim2.fromOffset(170, 7), Position = UDim2.new(0.5, 0, 0, 80), AnchorPoint = Vector2.new(0.5, 0), Color = C.amber })
	E.setCombo = set
end

-- Riding along with somebody else all you need is the way out
local function buildRide()
	E.ride = Ui.button("", { Name = "Ride", Size = UDim2.fromOffset(162, 50), Position = UDim2.new(1, -20, 1, -24), AnchorPoint = Vector2.new(1, 1), Color = C.slate, Visible = false, Parent = gui }, Drive.exit)
	Ui.icon("exit", 32, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Parent = E.ride })
	Ui.label("GET OUT", 17, { FontFace = Ui.title, Edge = true, Position = UDim2.fromOffset(48, 0), Size = UDim2.new(1, -48, 1, 0), Parent = E.ride })
	E.rideKey = Ui.key("F", 12, { Position = UDim2.new(1, -9, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Parent = E.ride })
end

-- The phone holds every menu. On a touch screen it is one round button in the corner
local function buildMenu()
	E.phone = Ui.button("", { Name = "phone", Size = UDim2.fromOffset(66, 66), Position = UDim2.new(1, -12, 0, 58), AnchorPoint = Vector2.new(1, 0), Color = C.violet, Corner = 18, Visible = false, Parent = gui }, function()
		Hud.open.phone()
	end)
	Ui.icon("Phone", 58, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.48), Parent = E.phone })
	new("Frame", { Name = "Dot", BackgroundColor3 = C.red, Size = UDim2.fromOffset(18, 18), Position = UDim2.new(1, -11, 0, -6), Visible = false, ZIndex = 4, Parent = E.phone }, { Ui.corner(9), Ui.stroke(rgb(255, 255, 255), 2) })
end

-- a scene is on: everything about driving goes away
function Hud.film(on: boolean)
	E.corner.Visible, E.dash.Visible = not on, not on and State.driving ~= nil
	E.ride.Visible = not on and State.riding ~= nil
	State.film = on
	for _, name in { "Belt", "Phone", "Events", "Tips" } do
		local g = me.PlayerGui:FindFirstChild(name)
		if g then
			g.Enabled = not on
		end
	end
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

local function pedal(symbol: string, key: string, size: number, pos: UDim2, color: Color3?)
	local b = new("TextButton", { Name = key, Text = "", AutoButtonColor = false, BackgroundColor3 = color or C.slate, BackgroundTransparency = 0.38, Size = UDim2.fromOffset(size, size), Position = pos, AnchorPoint = Vector2.new(0.5, 0.5), Parent = E.pedals, Selectable = false }, { Ui.corner(math.floor(size * 0.32)), Ui.stroke(rgb(255, 255, 255), 2.5, 0.45) })
	local k = new("UIScale", { Parent = b })
	Ui.icon(symbol, size * 0.62, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = b })
	local function set(on)
		(Drive.touch :: any)[key] = on
		b.BackgroundTransparency = on and 0.05 or 0.38
		k.Scale = on and 0.94 or 1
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
	pedal("left", "left", 104, UDim2.new(0, 78, 1, -84))
	pedal("right", "right", 104, UDim2.new(0, 200, 1, -84))
	pedal("gas", "gas", 116, UDim2.new(1, -84, 1, -96), rgb(22, 150, 78))
	pedal("brake", "brake", 92, UDim2.new(1, -198, 1, -72), rgb(196, 44, 48))
	pedal("drift", "hand", 80, UDim2.new(1, -196, 1, -176), rgb(206, 132, 18))
	pedal("nitro", "nitro", 80, UDim2.new(1, -84, 1, -210), rgb(22, 140, 190))
	local function tool(symbol, x, y, fn)
		local b = Ui.button("", { Size = UDim2.fromOffset(60, 46), Position = UDim2.new(1, x, 1, y), AnchorPoint = Vector2.new(0.5, 0.5), Color = C.slate, Parent = E.pedals }, fn)
		Ui.icon(symbol, 32, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = b })
		return b
	end
	tool("exit", -290, -40, Drive.exit)
	E.sirenButton = tool("siren", -290, -94, Drive.siren)
	local horn = tool("horn", -358, -40)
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
		if last[i] and State.inside() then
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
	local map = touch and 138 or 200
	local top = Ui.top()
	E.map.Size = UDim2.fromOffset(map, map)
	if touch then
		E.corner.Position, E.corner.AnchorPoint = UDim2.fromOffset(12, top), Vector2.zero
		E.map.Position = UDim2.fromOffset(0, 0)
		E.plate.Position, E.plate.Size = UDim2.fromOffset(map + 14, 0), UDim2.fromOffset(170, 44)
		E.level.Position, E.level.Size = UDim2.fromOffset(map + 10, 48), UDim2.fromOffset(166, 32)
		E.party.Position, E.party.Size = UDim2.fromOffset(map + 6, 84), UDim2.fromOffset(170, 28)
		E.pops.Position, E.pops.AnchorPoint = UDim2.fromOffset(12 + map + 16, top + (E.party.Visible and 118 or 86)), Vector2.zero
		E.pops.UIListLayout.VerticalAlignment = Enum.VerticalAlignment.Top
		E.goal.Position, E.goal.AnchorPoint = UDim2.fromOffset(28, top + map + 22), Vector2.zero
		E.dash.Position, E.dash.AnchorPoint = UDim2.new(0.5, -20, 1, -8), Vector2.new(0.5, 1)
	else
		E.corner.Position, E.corner.AnchorPoint = UDim2.new(0, 20, 1, -26), Vector2.new(0, 1)
		E.map.Position = UDim2.fromOffset(0, 136)
		E.plate.Position, E.plate.Size = UDim2.fromOffset(4, 40), UDim2.fromOffset(200, 46)
		E.level.Position, E.level.Size = UDim2.fromOffset(0, 92), UDim2.fromOffset(196, 34)
		E.party.Position, E.party.Size = UDim2.fromOffset(6, 4), UDim2.fromOffset(200, 30)
		E.pops.Position, E.pops.AnchorPoint = UDim2.new(0, 28, 1, E.party.Visible and -366 or -332), Vector2.new(0, 1)
		E.goal.Position, E.goal.AnchorPoint = UDim2.fromOffset(36, 68), Vector2.zero
		E.dash.Position, E.dash.AnchorPoint = UDim2.new(1, -18, 1, -16), Vector2.new(1, 1)
	end
	E.heat.Position = UDim2.new(0.5, 0, 0, touch and 58 or 14)
	-- the pop-ups are at the very top, below the stars when there are any
	E.toasts.Position = UDim2.new(0.5, 0, 0, (touch and 58 or 16) + (E.heat.Visible and 100 or 0))
	E.keysOn = not touch and UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad
	E.ground.Visible, E.flying.Visible = E.keysOn and not shownAir, E.keysOn and shownAir
	E.phone.Visible = touch
	for _, b in E.switch do
		b.Key.Visible = not touch
	end
	E.pedals.Visible = touch and State.driving ~= nil
	E.ride.Visible, E.rideKey.Visible = State.riding ~= nil and not State.film, E.keysOn
	E.ride.Size = UDim2.fromOffset(E.keysOn and 162 or 134, 50)
end

-- ----------------------------------------------------------- updates

local VIEW = 640 -- studs across the small map
local blipPool, dotPool = {}, {}

local function getBlip(i)
	if not blipPool[i] then
		local f = new("Frame", { BackgroundColor3 = C.amber, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(18, 18), ZIndex = 4, Parent = E.blips }, { Ui.corner(9), Ui.stroke(rgb(12, 14, 18), 1.5, 0.1) })
		Ui.icon("dot", 16, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.94, 0.94), Parent = f })
		Ui.label("", 13, center({ Name = "Text", FontFace = Ui.head, Edge = true, Size = UDim2.fromScale(1, 1), Parent = f }))
		blipPool[i] = f
	end
	return blipPool[i]
end
-- a blip shows an icon, a number, or nothing
local function face(f: any, icon: string, size: number)
	if f:GetAttribute("Face") ~= icon then
		f:SetAttribute("Face", icon)
		local pic = Ui.hasIcon(icon)
		f.Icon.Visible = pic
		f.Text.Text = pic and "" or icon
		if pic then
			Ui.setIcon(f.Icon, icon)
		end
	end
	f.Text.TextSize = math.floor(size * 0.6)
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
	E.arrowIcon.Rotation = yaw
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
			f.BackgroundColor3 = q.color
			local icon = q.icon
			local s = (q.size or 22) * (inside and 1.08 or 0.86)
			if q.radius and inside then
				-- somewhere inside this circle
				s = q.radius * 2 / VIEW * E.map.Size.X.Offset
				icon = ""
			end
			f.BackgroundTransparency = q.radius and inside and 0.6 or 0
			f.Size = UDim2.fromOffset(s, s)
			face(f, icon, s)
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
		revs(Drive.rpm)
		E.setNitro(Drive.nitro / 100)
		local flying = Drive.air > 0.25
		if flying ~= shownAir then
			shownAir = flying
			E.ground.Visible, E.flying.Visible = E.keysOn and not flying, E.keysOn and flying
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
			b.Icon.ImageColor3 = lit or C.dim
		end
	end
	local combo = Drive.combo
	local on = combo.score > 60 and combo.left > 0
	E.combo.Visible = on
	if on then
		E.comboName.Text = string.upper(combo.label) .. (combo.mult > 1 and "  x" .. combo.mult or "")
		E.comboScore.Text = Util.commas(combo.score)
		E.setCombo(combo.left / 1.7)
		-- every new point gives it a push
		if combo.score > (E.comboWas or 0) then
			E.comboKick = math.min((E.comboKick or 0) + (combo.score - (E.comboWas or 0)) * 0.0011, 0.3)
		end
		E.comboKick = (E.comboKick or 0) * math.exp(-dt * 7)
		E.comboScale.Scale = 1 + E.comboKick + math.min(combo.score / 40000, 0.35)
	end
	E.comboWas = on and combo.score or 0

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
	E.goal.Visible = g ~= nil and not Ui.isOpen() and not State.film
	if g then
		if E.goalTitle.Text ~= string.upper(g.title) then
			E.goalTitle.Text = string.upper(g.title)
		end
		E.goalText.Text = g.detail or ""
		local color, icon = g.color or C.good, g.icon or "Map"
		if E.goalLook ~= icon .. color:ToHex() then
			E.goalLook = icon .. color:ToHex()
			E.goalTile.UIGradient.Color = Ui.duo(color)
			E.goal.Rim.Color = color
			Ui.setIcon(E.goalIcon, icon)
		end
		say(E.goalFar, g.pos and math.floor((Gps.left > 0 and Gps.left or (g.pos - pos).Magnitude) / 5.3) .. " yd" or nil)
		say(E.goalPay, g.pay and Util.short(g.pay) or nil)
		local time = nil
		if g.ends then
			local left = g.ends - os.clock()
			time = left > 0 and Util.clock(left) or "LATE"
			E.goalTime.label.TextColor3 = left < 30 and C.red or C.text
		elseif g.race and Gps.race then -- over since the last picture
			time = Util.lap(math.max(0, workspace:GetServerTimeNow() - Gps.race.at))
			E.goalTime.label.TextColor3 = C.text
		end
		say(E.goalTime, time)
	end

	-- stars
	local heat = State.heat()
	if E.heat.Visible ~= (heat > 0) then
		E.heat.Visible = heat > 0
		layout()
	end
	if heat > hadHeat and not Audio.isQuiet() and os.clock() - starAt > 6 then
		starAt = os.clock()
		Audio.play("wanted")
	end
	hadHeat = heat
	if heat > 0 then
		local seen = me:GetAttribute("Seen")
		local blink = os.clock() * 4 % 1 < 0.5
		for i, s in E.stars do
			s.ImageColor3 = i > heat and C.soft or seen and (blink and C.red or C.blue) or C.gold
		end
		E.heatLights[1].ImageTransparency = seen and (blink and 0.25 or 0.8) or 1
		E.heatLights[2].ImageTransparency = seen and (blink and 0.8 or 0.25) or 1
		E.heatText.Text = seen and "THEY SEE YOU" or "STAY OUT OF SIGHT"
		E.heatText.TextColor3 = seen and C.red or rgb(96, 232, 136)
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
	E.mapEdge.Color = Teams.list[team].color
	if E.mapGlow:IsA("UIBase") then
		E.mapGlow.Color = Teams.list[team].color
	end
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
	buildRide()
	buildMenu()
	buildPedals()
	layout()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
	table.insert(Ui.fitted, layout)
	local function driving()
		E.dash.Visible = State.driving ~= nil
		E.pedals.Visible = Ui.isTouch() and State.driving ~= nil
		E.sirenButton.Visible = State.driving ~= nil and State.driving:GetAttribute("Bar") ~= nil
		E.ride.Visible = State.riding ~= nil and not State.film
		-- sitting down there is nothing to walk with
		local pad = Ui.isTouch() and (State.driving or State.riding) ~= nil
		pcall(function()
			GuiService.TouchControlsEnabled = not pad
		end)
	end
	State.on("driving", driving)
	State.on("riding", driving)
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
		Hud.banner("HEAT LOST", {}, C.good, "escaped", "Check")
	end)
	Net.on("JobOver", function(text)
		Hud.toast(text, "warn")
	end)
	Net.on("CallDone", function(title, pay, xp)
		pay, xp = math.floor(pay * Perks.cash(me)), math.floor(xp * Perks.xp(me)) -- what really arrived
		Hud.banner(string.upper(title), { "+" .. Util.short(pay) .. "    +" .. xp .. " XP" }, C.good, "medal", "Check")
	end)
	Net.on("Busted", function(fine, by, stars)
		Hud.banner("BUSTED", { "by " .. by, fine > 0 and "Fine: " .. Util.short(fine) or "No fine this time" }, C.red, "busted", "Cuffs")
	end)
	Net.on("Oof", function(why)
		Hud.banner("OOF!", { why }, C.red, "oof", "Medic")
	end)
	Net.on("KnockedOut", function(by, fine)
		Hud.banner("KNOCKED OUT", { by ~= "" and "by " .. by or "Mercy Hospital sends its regards", fine > 0 and "Hospital bill: " .. Util.short(fine) or "" }, C.red, "oof", "Medic")
	end)
	Net.on("LevelUp", function(team, level, news)
		local lines = {}
		for _, n in news do
			table.insert(lines, "Unlocked: " .. n)
		end
		Hud.banner(Teams.list[team].short .. " LEVEL " .. level, lines, Teams.list[team].color, "levelup", "Star")
	end)
	Net.on("Delivered", function(d)
		local info = Cars.get(d.car)
		local lines = { "+" .. Util.short(d.pay) .. "    +" .. d.xp .. " XP" }
		if d.print then
			table.insert(lines, info.name .. " blueprint " .. d.have .. " of " .. d.need .. (d.have >= d.need and ": 40% off now!" or ""))
		end
		if d.finish then
			table.insert(lines, d.finish .. " paint unlocked for every car!")
		end
		if d.late then
			table.insert(lines, "Late: half pay")
		end
		Hud.banner("DELIVERED", lines, C.good, "delivered", "Cash")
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
		Hud.banner(string.upper(Cars.get(id).name) .. (level >= Mastery.Max and " MASTERED" or " MASTERY " .. level), lines, C.gold, "levelup", "Mastery")
	end)
	Net.on("Bought", function(key)
		local what = Config.Passes[key]
		for _, p in Config.Products do
			what = what or p.key == key and p or nil
		end
		if what then
			Hud.banner("THANK YOU!", { what.name .. " is yours", what.cash and "+" .. Util.short(what.cash) or what.party and "Double job cash for the whole server" or "It works right now, and for good" }, C.pink, "yours", "Daily")
		end
	end)
	Net.on("NewCar", function(id)
		Hud.banner("IT'S YOURS", { Cars.get(id).full }, C.cyan, "yours", "Key")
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
	State.on("slog", function()
		Hud.toast("Dirt slows street tires down. Get Off-Road Tires for this car in your garage.")
	end)
	State.on("styleLost", function()
		Hud.toast("Combo lost")
	end)
	shownCash = State.data.cash or 0
end

return Hud
