--[[
	Menus: every panel that opens over the game, and the glowing pads that open them.
]]
local CollectionService = game:GetService("CollectionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Gear = require(Shared.Gear)
local Mastery = require(Shared.Mastery)
local Net = require(Shared.Net)
local Races = require(Shared.Races)
local Jumps = require(Shared.StuntJumps)
local Roads = require(Shared.Roads)
local Teams = require(Shared.Teams)
local Util = require(Shared.Util)
local Audio = require(script.Parent.Audio)
local Gps = require(script.Parent.Gps)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local new, C = Ui.new, Ui.color
local rgb = Color3.fromRGB
local V3 = Vector3.new
local me = Players.LocalPlayer
local Menus = {}
local open = Hud.open

local function mid(p)
	p.TextXAlignment = Enum.TextXAlignment.Center
	return p
end

-- Asks the server and shows its answer when it says no
local function ask(name: string, ...): boolean
	local ok, why = Net.ask(name, ...)
	if not ok and type(why) == "string" then
		Hud.toast(why, "warn")
	end
	return ok == true
end

-- what class a car is in
local function classTag(parent: Instance, class: string, pos: UDim2): TextLabel
	local color = Config.Classes[class].color
	local t = Ui.label(class, 18, mid({ Name = "Class", FontFace = Ui.title, Edge = Ui.dark(color), BackgroundColor3 = color, Size = UDim2.fromOffset(33, 29), Position = pos, ZIndex = 3, Parent = parent }))
	Ui.corner(9).Parent = t
	Ui.lip(Ui.dark(color, 0.5), 3).Parent = t
	return t
end

-- a slab with a car on it, in the light of its class
local function carCard(parent: Instance, id: string, look: any?, color: Color3, order: number): Frame
	local f = Ui.card(parent, { Accent = color, LayoutOrder = order })
	Ui.light(f, color, { Size = UDim2.new(1, -30, 0, 128), Position = UDim2.fromOffset(15, 0), ImageTransparency = 0.5 })
	Ui.carView(id, look, { Size = UDim2.new(1, 0, 0, 116), Position = UDim2.fromOffset(0, 3), Clear = true, Parent = f, Angle = 0.8, Zoom = 1.6 })
	return f
end

-- three small facts next to each other
local function facts(parent: Instance, y: number, list: { string })
	local row = new("Frame", { Size = UDim2.new(1, -24, 0, 22), Position = UDim2.fromOffset(12, y), Parent = parent }, { Ui.list(5, true) })
	for i, t in list do
		local l = Ui.label(t, 13, mid({ FontFace = Ui.bodyBold, TextColor3 = C.dim, BackgroundColor3 = rgb(14, 16, 28), BackgroundTransparency = 0.35, Size = UDim2.new(1 / #list, -4, 1, 0), LayoutOrder = i, Snug = true, Parent = row }))
		Ui.corner(7).Parent = l
	end
end

-- small steps, some of them reached
local function steps(parent: Instance, n: number, of: number, color: Color3, props: any): (number) -> ()
	local row = new("Frame", { Size = props.Size, Position = props.Position, Parent = parent }, { Ui.list(4, true) })
	local all = {}
	for i = 1, of do
		all[i] = new("Frame", { BackgroundColor3 = C.soft, Size = UDim2.new(1 / of, -4, 1, 0), LayoutOrder = i, Parent = row }, { Ui.corner(4) })
	end
	local function set(k: number)
		for i, p in all do
			p.BackgroundColor3 = i <= k and (props.Last and i == of and props.Last or color) or rgb(14, 16, 28)
		end
	end
	set(n)
	return set
end

local function rentText(): string
	local sum, n = Mastery.rents(State.data), 0
	for _, uid in State.data.display or {} do
		n += State.data.cars[uid] and 1 or 0
	end
	sum *= me:GetAttribute("PassRent") and 2 or 1
	return Util.short(sum) .. " a minute, " .. n .. " of " .. (State.data.bays or 4) .. " bays"
end

-- press twice for things that cost a lot: the first press asks
local function sure(b: TextButton, ask_: string, color: Color3): boolean
	if b:GetAttribute("Sure") then
		return true
	end
	local was, tint = b.Text, b.BackgroundColor3
	b:SetAttribute("Sure", true)
	b.Text = ask_
	Ui.tint(b, color)
	task.delay(2.6, function()
		if b.Parent then
			b:SetAttribute("Sure", nil)
			b.Text = was
			Ui.tint(b, tint)
		end
	end)
	return false
end

-- -------------------------------------------------------------- shop

local shops = { AutoMall = { "COUNTY AUTO MALL", C.cyan }, Gallery = { "KESSLER AND OHMIC", C.violet }, Atelier = { "SERAFINO ATELIER", C.red } }

function Menus.dealer(shop: string?)
	local q = shop and shops[shop]
	local body = Ui.panel("dealer", q and q[1] or "ALL DEALERS", 980, 600, { color = q and q[2] })
	local s = Ui.scroll(body, {})
	new("UIGridLayout", { CellSize = UDim2.fromOffset(307, 252), CellPadding = UDim2.fromOffset(10, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s })
	for i, c in Cars.sorted do
		if not shop or c.shop == shop or (shop == "Atelier" and c.class == "S") then
			local color = Config.Classes[c.class].color
			local f = carCard(s, c.id, nil, color, i)
			classTag(f, c.class, UDim2.fromOffset(10, 10))
			Ui.label(c.full, 18, { FontFace = Ui.head, Position = UDim2.fromOffset(13, 119), Size = UDim2.new(1, -26, 0, 24), Snug = true, Parent = f })
			facts(f, 144, { c.top .. " MPH", string.format("0-60 %.1fs", c.zero), ({ F = "FRONT", R = "REAR", A = "ALL WHEEL" })[c.drive] })
			local need = Config.Classes[c.class].prints
			local have = State.data.prints[c.id] or 0
			local full = have >= need
			Ui.icon("Print", 24, { Position = UDim2.fromOffset(12, 169), Parent = f })
			steps(f, have, need, C.blue, { Size = UDim2.new(1, -118, 0, 9), Position = UDim2.fromOffset(42, 177) })
			Ui.label(full and "40% OFF" or have .. "/" .. need, 13, { FontFace = Ui.head, TextColor3 = full and C.good or C.dim, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -80, 0, 171), Size = UDim2.fromOffset(67, 20), Parent = f })
			local price = math.floor(c.price * (full and 1 - Config.PrintDiscount or 1))
			local poor = (State.data.cash or 0) < price
			local b
			b = Ui.button(Util.short(price), { Size = UDim2.new(1, -24, 0, 42), Position = UDim2.new(0, 12, 1, -54), Color = poor and C.soft or C.good, TextSize = 19, Parent = f }, function()
				if (State.data.cash or 0) < price then
					Hud.toast("You need " .. Util.short(price - State.data.cash) .. " more.", "warn")
					return
				end
				if sure(b, "SURE?  " .. Util.short(price), C.amber) and ask("Buy", c.id) then
					Ui.close()
				end
			end)
		end
	end
end

-- ----------------------------------------------------- paint and parts

function Menus.paint(uid: string)
	local car = State.data.cars[uid]
	if not car then
		return
	end
	local info = Cars.get(car.id)
	local body = Ui.panel("paint", string.upper(info.full), 980, 600)
	local stage = Ui.card(body, { Size = UDim2.fromOffset(424, 290), Accent = C.violet, ClipsDescendants = true })
	Ui.light(stage, C.violet, { Size = UDim2.new(1, 60, 1, 60), Position = UDim2.fromOffset(-30, -10), ImageTransparency = 0.35 })
	local _, repaint = Ui.carView(car.id, car, { Size = UDim2.fromScale(1, 1), Spin = true, Clear = true, Parent = stage, Zoom = 2 })
	classTag(stage, info.class, UDim2.fromOffset(12, 12))
	Ui.label("Tap a color to try it, tap again to buy it", 14, mid({ TextColor3 = C.dim, Position = UDim2.new(0, 0, 1, -26), Size = UDim2.new(1, 0, 0, 20), ZIndex = 3, Parent = stage }))

	-- tuning under the picture
	local tune = new("Frame", { Size = UDim2.fromOffset(424, 206), Position = UDim2.fromOffset(0, 300), Parent = body }, { Ui.list(9) })
	local rows = {}
	local function drawTune()
		for part, r in rows do
			local st = State.data.cars[uid] and State.data.cars[uid][part] or 0
			r.set(st)
			local cost = Config.TuneCost[st + 1]
			local locked = st + 1 == #Config.TuneCost and Mastery.of(State.data, car.id) < Mastery.RaceParts
			Ui.enable(r.button, cost ~= nil and not locked, locked and "MASTERY " .. Mastery.RaceParts or cost and Util.short(math.floor(info.price * cost)) or "MAX")
		end
	end
	for i, t in { { "engine", "ENGINE", "Nitro", C.orange }, { "grip", "TIRES", "Wheel", C.cyan }, { "brakes", "BRAKES", "Target", C.pink } } do
		local f = Ui.card(tune, { Size = UDim2.new(1, 0, 0, 58), LayoutOrder = i })
		Ui.tile(t[3], t[4], 42, { Position = UDim2.fromOffset(8, 8), Parent = f })
		Ui.label(t[2], 16, { FontFace = Ui.head, Position = UDim2.fromOffset(60, 8), Size = UDim2.fromOffset(150, 22), Parent = f })
		local set = steps(f, 0, #Config.TuneCost, t[4], { Size = UDim2.fromOffset(208, 11), Position = UDim2.fromOffset(60, 35), Last = C.red })
		rows[t[1]] = { set = set, button = Ui.button("", { Size = UDim2.fromOffset(122, 38), Position = UDim2.new(1, -10, 0.5, -2), AnchorPoint = Vector2.new(1, 0.5), Snug = true, Parent = f }, function()
			if ask("Tune", uid, t[1]) then
				Audio.play("good")
				task.wait(0.2)
				drawTune()
			end
		end) }
	end
	drawTune()

	local s = Ui.scroll(body, { Size = UDim2.new(1, -434, 1, 0), Position = UDim2.fromOffset(434, 0) })
	Ui.list(9).Parent = s
	local trying: { [string]: any } = {}
	local marks: { (() -> ()) } = {} -- every choice shows whether it is on the car, or only tried on
	local function look()
		local l = table.clone(State.data.cars[uid])
		for k, v in trying do
			l[k] = v ~= "" and v or nil
		end
		return l
	end
	local function refresh()
		repaint(look())
		for _, fn in marks do
			fn()
		end
	end
	local order = 0
	local function section(title: string, price: string, h: number): Frame
		order += 1
		local f = Ui.card(s, { Size = UDim2.new(1, -8, 0, h), LayoutOrder = order })
		Ui.label(title, 16, { FontFace = Ui.head, Position = UDim2.fromOffset(13, 7), Size = UDim2.new(1, -26, 0, 24), Parent = f })
		Ui.label(price, 15, { FontFace = Ui.head, TextColor3 = price == "CUSTOM SHOP" and C.gold or C.good, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromOffset(13, 7), Size = UDim2.new(1, -26, 0, 24), Parent = f })
		return new("Frame", { Size = UDim2.new(1, -26, 1, -46), Position = UDim2.fromOffset(13, 37), Parent = f })
	end
	local function choose(field: string, value: string)
		if trying[field] == value then
			if ask("Look", uid, field, value) then
				trying[field] = nil
				Audio.play("spray", 0.8)
				Hud.toast("Done. Looks good.", "good")
				task.wait(0.15)
			end
		else
			trying[field] = value
		end
		refresh()
	end
	local function ring(b: TextButton, field: string, value: string)
		local line = Ui.stroke(rgb(255, 255, 255), 1.5, 0.65)
		line.Parent = b
		local function draw()
			local c = State.data.cars[uid]
			local on, try = c and (c[field] or "") == value, trying[field] == value
			line.Thickness, line.Transparency = (on or try) and 3.5 or 1.5, (on or try) and 0 or 0.65
			line.Color = try and C.amber or rgb(255, 255, 255)
		end
		table.insert(marks, draw)
		draw()
	end
	local function swatches(title, price, field, list, h)
		local g = section(title, price, h)
		new("UIGridLayout", { CellSize = UDim2.fromOffset(38, 38), CellPadding = UDim2.fromOffset(7, 7), Parent = g })
		for _, col in list do
			local hex = col and col:ToHex() or ""
			local b = Ui.button(col and "" or "OFF", { Color = col or C.soft, TextSize = 11, Corner = 19, Flat = true, Parent = g }, function()
				choose(field, hex)
			end)
			ring(b, field, hex)
		end
	end
	local custom = me:GetAttribute("PassCustom") == true
	local function cost(n: number): string
		return custom and "FREE" or Util.short(n)
	end
	swatches("PAINT", cost(300), "paint", Cars.palette, 178)
	local g = section("FINISH", cost(1500), 134)
	new("UIGridLayout", { CellSize = UDim2.fromOffset(113, 38), CellPadding = UDim2.fromOffset(8, 9), SortOrder = Enum.SortOrder.LayoutOrder, Parent = g })
	for name, f in Cars.finishes do
		local has = State.data.finishes[name] or custom
		local b = Ui.button(string.upper(name), { Color = has and C.violet or C.soft, TextSize = 14, LayoutOrder = f.order, Icon = not has and "lock" or nil, IconSize = 0.5, Lip = 3, Parent = g }, function()
			if not has then
				trying.finish = name
				repaint(look())
				trying.finish = nil
				Hud.toast("Deliver a " .. name .. " car from the Hot List to unlock this, or get the Custom Shop.")
				return
			end
			choose("finish", name)
		end)
		ring(b, "finish", name)
	end
	swatches("WHEELS", cost(500), "rim", Cars.rimColors, 88)
	swatches("UNDERGLOW", cost(2500), "glow", Cars.glowColors, 88)
	swatches("TIRE SMOKE", custom and "FREE" or "CUSTOM SHOP", "smoke", Cars.glowColors, 88)
	swatches("NITRO FLAMES", custom and "FREE" or "CUSTOM SHOP", "flame", Cars.glowColors, 88)
	local p = section("PLATE", Util.short(1000), 98)
	local box = new("TextBox", { Text = car.plate or "", PlaceholderText = "8 letters", TextSize = 23, FontFace = Ui.head, TextColor3 = C.navy, BackgroundColor3 = C.plate, ClearTextOnFocus = false, Size = UDim2.fromOffset(230, 44), Parent = p }, { Ui.corner(9), Ui.stroke(C.navy, 2) })
	Ui.button("SET", { Size = UDim2.fromOffset(96, 42), Position = UDim2.fromOffset(242, 0), Parent = p }, function()
		if ask("Look", uid, "plate", box.Text) then
			Hud.toast("New plate, same you.", "good")
			repaint(look())
		end
	end)
end

-- --------------------------------------------------------- your cars

local function teamCars()
	local team = State.team()
	local t = Teams.list[team]
	local level = Teams.level(State.data.xp[team] or 0)
	local body = Ui.panel("cars", string.upper(t.name), 980, #t.vehicles > 3 and 570 or 330, { color = t.color, icon = "Wheel" })
	local s = Ui.scroll(body, {})
	new("UIGridLayout", { CellSize = UDim2.fromOffset(307, 214), CellPadding = UDim2.fromOffset(10, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s })
	for i, v in t.vehicles do
		local look = table.clone(t.look or {})
		look.paint = v.paint or look.paint
		look.accent = v.accent
		local got = level >= v.level
		local f = carCard(s, v.id, look, got and t.color or C.line, i)
		Ui.label(v.name, 18, { FontFace = Ui.head, Position = UDim2.fromOffset(13, 122), Size = UDim2.new(1, -26, 0, 26), Snug = true, Parent = f })
		local b = Ui.button(got and "GET IT" or "LEVEL " .. v.level, { Size = UDim2.new(1, -24, 0, 42), Position = UDim2.new(0, 12, 1, -54), Icon = not got and "lock" or nil, IconSize = 0.55, Parent = f }, function()
			if ask("TeamCar", i) then
				Ui.close()
				Hud.toast("Your vehicle is parked nearby.", "good")
			end
		end)
		Ui.enable(b, got)
	end
end

function open.cars()
	if not State.ready then
		return
	end
	if State.team() ~= "Street" then
		teamCars()
		return
	end
	local body = Ui.panel("cars", "YOUR CARS", 980, 600)
	Ui.icon("Cash", 34, { Position = UDim2.fromOffset(8, 1), Parent = body })
	local head = Ui.label(rentText(), 16, { FontFace = Ui.head, TextColor3 = C.good, Position = UDim2.fromOffset(50, 4), Size = UDim2.fromOffset(330, 28), Snug = true, Parent = body })
	local bar = new("Frame", { Size = UDim2.new(1, -390, 0, 40), Position = UDim2.fromOffset(386, -2), Parent = body }, { Ui.list(10, true, { HorizontalAlignment = Enum.HorizontalAlignment.Right }) })
	Ui.button("GO HOME", { Size = UDim2.fromOffset(142, 38), Icon = "Home", IconSize = 0.9, Color = C.blue, LayoutOrder = 1, Parent = bar }, function()
		if ask("Home") then
			Ui.close()
		end
	end)
	local cost = Config.BayPrices[(State.data.bays or 4) + 1]
	if cost then
		Ui.button("BAY " .. State.data.bays + 1 .. "  " .. Util.short(cost), { Size = UDim2.fromOffset(170, 38), Icon = "plus", IconSize = 0.6, LayoutOrder = 2, Color = (State.data.cash or 0) >= cost and C.good or C.soft, Parent = bar }, function()
			if ask("BuyBay") then
				task.wait(0.2)
				open.cars()
			end
		end)
	end
	Ui.button("DEALERS", { Size = UDim2.fromOffset(142, 38), Icon = "Key", IconSize = 0.9, Color = C.amber, LayoutOrder = 3, Parent = bar }, function()
		Menus.dealer()
	end)
	local s = Ui.scroll(body, { Size = UDim2.new(1, 0, 1, -46), Position = UDim2.fromOffset(0, 46) })
	new("UIGridLayout", { CellSize = UDim2.fromOffset(307, 222), CellPadding = UDim2.fromOffset(10, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s })
	local shown = {}
	for k, uid in State.data.display do
		shown[uid] = tonumber(k)
	end
	for uid, car in State.data.cars do
		local info = Cars.get(car.id)
		local mine = uid == State.data.current
		local f = carCard(s, car.id, car, Config.Classes[info.class].color, (mine and -99999 or 0) - info.order)
		classTag(f, info.class, UDim2.fromOffset(10, 10))
		Ui.label(info.full, 18, { FontFace = Ui.head, Position = UDim2.fromOffset(13, 114), Size = UDim2.new(1, -26, 0, 24), Snug = true, Parent = f })
		local note = Ui.label("", 14, { FontFace = Ui.bodyBold, Position = UDim2.fromOffset(13, 139), Size = UDim2.new(1, -120, 0, 20), Parent = f })
		local function say()
			note.Text = shown[uid] and "On show in bay " .. shown[uid] or "In storage"
			note.TextColor3 = shown[uid] and C.good or C.dim
		end
		say()
		local level = Mastery.of(State.data, car.id)
		Ui.chip(level >= Mastery.Max and "MASTERED" or "LEVEL " .. level, C.gold, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 138), TextSize = 12, Parent = f })
		Ui.button("DRIVE", { Size = UDim2.fromOffset(104, 40), Position = UDim2.new(0, 12, 1, -52), Parent = f }, function()
			if ask("Summon", uid) then
				Ui.close()
				Hud.toast(info.name .. " is parked at the curb.", "good")
			end
		end)
		Ui.button("TUNE", { Size = UDim2.fromOffset(84, 40), Position = UDim2.new(0, 122, 1, -52), Color = C.violet, Parent = f }, function()
			Menus.paint(uid)
		end)
		local b
		b = Ui.button(shown[uid] and "STORE" or "SHOW", { Size = UDim2.fromOffset(84, 40), Position = UDim2.new(1, -11, 1, -52), AnchorPoint = Vector2.new(1, 0), Color = C.soft, Parent = f }, function()
			local bay = 0
			if not shown[uid] then
				for i = 1, State.data.bays do
					if not State.data.display[tostring(i)] then
						bay = i
						break
					end
				end
				if bay == 0 then
					Hud.toast("Every open bay is full.", "warn")
					return
				end
			end
			if ask("Display", uid, bay) then
				shown[uid] = bay > 0 and bay or nil
				b.Text = shown[uid] and "STORE" or "SHOW"
				say()
				task.wait(0.2)
				head.Text = rentText()
			end
		end)
		local sell
		sell = Ui.button("SELL", { Size = UDim2.fromOffset(74, 26), Position = UDim2.new(1, -10, 0, 10), AnchorPoint = Vector2.new(1, 0), Color = C.soft, TextSize = 12, Corner = 8, Lip = 3, ZIndex = 3, Parent = f }, function()
			if sure(sell, Util.short(info.price * 0.5) .. "?", C.red) and ask("Sell", uid) then
				f:Destroy()
			end
		end)
	end
	-- and room for the next one
	local more = Ui.card(s, { LayoutOrder = 1e6, Accent = C.line })
	local b = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1), Parent = more })
	Ui.icon("plus", 74, { ImageColor3 = C.line, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -22), Parent = b })
	Ui.label("GET ANOTHER CAR", 16, mid({ FontFace = Ui.head, TextColor3 = C.dim, Position = UDim2.new(0, 0, 0.5, 26), Size = UDim2.new(1, 0, 0, 26), Parent = b }))
	b.Activated:Connect(function()
		Audio.play("click")
		Menus.dealer()
	end)
end

-- ----------------------------------------------------------- hot list

local function nothing(parent: Instance, icon: string, text: string)
	Ui.icon(icon, 96, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, -26), ImageTransparency = 0.25, Parent = parent })
	Ui.label(text, 18, mid({ FontFace = Ui.bodyBold, TextColor3 = C.dim, Position = UDim2.new(0, 0, 0.5, 34), Size = UDim2.new(1, 0, 0, 28), Parent = parent }))
end

function open.hot()
	if not State.ready then
		return
	end
	if State.team() ~= "Street" then
		-- on duty this button lists the open calls
		local body = Ui.panel("hot", "OPEN CALLS", 760, 440, { color = Teams.list[State.team()].color, icon = "Dispatch" })
		local s = Ui.scroll(body, {})
		Ui.list(10).Parent = s
		local n = 0
		for _, c in State.calls do
			if c.state == "open" then
				n += 1
				local f = Ui.card(s, { Size = UDim2.new(1, -8, 0, 84), Accent = Ui.accent })
				Ui.icon(Gps.icon(c.kind), 62, { Position = UDim2.fromOffset(12, 11), Parent = f })
				Ui.label(c.title, 20, { FontFace = Ui.head, Position = UDim2.fromOffset(88, 12), Size = UDim2.new(1, -270, 0, 28), Snug = true, Parent = f })
				Ui.label('<font color="#34CE68"><b>' .. Util.short(c.pay) .. "</b></font>   " .. c.detail, 16, { RichText = true, TextColor3 = C.dim, Position = UDim2.fromOffset(88, 42), Size = UDim2.new(1, -270, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd, Parent = f })
				Ui.button("ON MY WAY", { Size = UDim2.fromOffset(156, 48), Position = UDim2.new(1, -14, 0.5, -2), AnchorPoint = Vector2.new(1, 0.5), Parent = f }, function()
					Gps.picked = c.id
					State.set("waypoint", nil)
					Ui.close()
				end)
			end
		end
		if n == 0 then
			nothing(body, "Dispatch", "All quiet. New calls show up here.")
		end
		return
	end
	local body = Ui.panel("hot", "HOT LIST", 940, 600)
	Ui.label("Boost one, lose the cops, deliver it. You keep the cash and a blueprint.", 16, { FontFace = Ui.bodyBold, TextColor3 = C.dim, Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, -12, 0, 22), Parent = body })
	local s = Ui.scroll(body, { Size = UDim2.new(1, 0, 1, -28), Position = UDim2.fromOffset(0, 28) })
	Ui.list(9).Parent = s
	local max = Teams.tier(Teams.level(State.data.xp.Street or 0))
	local list = table.clone(State.hot)
	table.sort(list, function(a, b)
		return a.tier < b.tier
	end)
	for i, e in list do
		if not e.only or e.only == me.UserId then
			local info = Cars.get(e.car)
			local color = Config.Classes[info.class].color
			local can = e.tier <= max
			local f = Ui.card(s, { Size = UDim2.new(1, -8, 0, 92), LayoutOrder = i, Accent = can and color or C.line })
			Ui.light(f, color, { Size = UDim2.fromOffset(190, 104), Position = UDim2.fromOffset(0, -4), ImageTransparency = 0.5 })
			Ui.carView(e.car, { finish = e.finish }, { Size = UDim2.fromOffset(190, 90), Clear = true, Parent = f, Angle = 0.9, Zoom = 1.6 })
			classTag(f, info.class, UDim2.fromOffset(9, 9))
			Ui.label(info.full, 20, { FontFace = Ui.head, TextColor3 = e.finish and C.gold or C.text, Position = UDim2.fromOffset(194, 9), Size = UDim2.new(1, -530, 0, 28), Snug = true, Parent = f })
			Ui.icon("pin", 18, { ImageColor3 = C.dim, Position = UDim2.fromOffset(192, 38), Parent = f })
			Ui.label(e.name, 16, { TextColor3 = C.dim, Position = UDim2.fromOffset(212, 37), Size = UDim2.new(1, -548, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd, Parent = f })
			local need = Config.Classes[info.class].prints
			Ui.icon("Print", 20, { Position = UDim2.fromOffset(191, 62), Parent = f })
			if info.hidden then
				Ui.label("One of a kind", 14, { FontFace = Ui.bodyBold, TextColor3 = C.gold, Position = UDim2.fromOffset(216, 62), Size = UDim2.fromOffset(200, 20), Parent = f })
			else
				steps(f, State.data.prints[e.car] or 0, need, C.blue, { Size = UDim2.fromOffset(need * 26, 8), Position = UDim2.fromOffset(216, 68) })
			end
			if e.finish then
				Ui.chip(string.upper(e.finish), C.gold, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -336, 0, 60), Parent = f })
			end
			local stars = new("Frame", { Size = UDim2.fromOffset(150, 24), Position = UDim2.new(1, -322, 0, 12), Parent = f }, { Ui.list(1, true, { HorizontalAlignment = Enum.HorizontalAlignment.Center }) })
			for k = 1, 5 do
				Ui.icon("star", 24, { ImageColor3 = k <= e.tier and C.gold or C.soft, ImageTransparency = k <= e.tier and 0 or 0.4, LayoutOrder = k, Parent = stars })
			end
			Ui.label(Util.short(e.pay), 29, mid({ FontFace = Ui.title, TextColor3 = C.good, Edge = true, Position = UDim2.new(1, -322, 0, 40), Size = UDim2.fromOffset(150, 38), Snug = true, Parent = f }))
			local b = Ui.button(e.state == "running" and "GONE" or can and "GO" or "LOCKED", { Size = UDim2.fromOffset(140, 56), Position = UDim2.new(1, -14, 0.5, -2), AnchorPoint = Vector2.new(1, 0.5), TextSize = can and 24 or 18, Color = C.orange, Parent = f }, function()
				State.set("waypoint", V3(e.x, e.y, e.z))
				Ui.close()
			end)
			Ui.enable(b, can and e.state == "listed")
		end
	end
end

-- ---------------------------------------------------------------- map

function open.map()
	if not State.ready then
		return
	end
	local body = Ui.panel("map", "THE COUNTY", 1100, 610)
	local P = Gps.picture
	local W, H = 794, 525
	local pic = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(W, H), BackgroundColor3 = C.slate, Selectable = false, Parent = body }, { Ui.corner(14), Ui.stroke(C.line, 2, 0.3) })
	Gps.paint(new("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = pic }, { Ui.corner(14) }))
	local info = Ui.label("Tap the map to set your marker", 16, { FontFace = Ui.bodyBold, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Center, Position = UDim2.fromOffset(W + 18, 0), Size = UDim2.new(1, -W - 20, 0, 46), Parent = body })
	local function uv(p: Vector3): UDim2
		return UDim2.fromScale((p.X - P.x) / P.w, (p.Z - P.z) / P.h)
	end
	local legend = Ui.scroll(body, { Position = UDim2.fromOffset(W + 14, 50), Size = UDim2.new(1, -W - 14, 1, -108) })
	Ui.list(5).Parent = legend
	local function mark(p: Vector3, name: string)
		State.set("waypoint", p)
		info.Text = "Marker set: " .. name
		Audio.play("click")
	end
	-- the sign of a place: its icon on a round spot, or a number
	local function face(parent: Instance, b: any, size: number, z: number)
		if Ui.hasIcon(b.icon) then
			Ui.icon(b.icon, size * 0.94, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = z, Parent = parent })
		elseif b.icon ~= "" then
			Ui.label(b.icon, size * 0.6, mid({ FontFace = Ui.head, Edge = true, Size = UDim2.fromScale(1, 1), ZIndex = z, Parent = parent }))
		end
	end
	local blips, here, listed = Gps.blips(), State.position() or V3(0, 0, 0), {}
	table.sort(blips, function(a, b)
		return Util.dist2(a.pos, here) < Util.dist2(b.pos, here)
	end)
	for _, b in blips do
		local size = (b.size or 22) + 4
		local d = new("TextButton", { Text = "", BackgroundColor3 = b.color, AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = uv(b.pos), Size = UDim2.fromOffset(size, size), ZIndex = 3, Parent = pic }, { Ui.corner(size), Ui.stroke(C.ink, 2) })
		face(d, b, size, 4)
		d.Activated:Connect(function()
			mark(b.pos, b.name)
		end)
		d.MouseEnter:Connect(function()
			info.Text = b.name
			d.ZIndex = 6
		end)
		d.MouseLeave:Connect(function()
			d.ZIndex = 3
		end)
		if b.icon ~= "" and not listed[b.name] then
			listed[b.name] = true
			local row = new("TextButton", { Text = "", BackgroundColor3 = C.slate, Size = UDim2.new(1, -8, 0, 38), AutoButtonColor = true, Parent = legend }, { Ui.corner(10) })
			local spot = new("Frame", { BackgroundColor3 = b.color, Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(4, 4), Parent = row }, { Ui.corner(9) })
			face(spot, b, 28, 2)
			Ui.label(b.name, 15, { FontFace = Ui.bodyBold, Position = UDim2.fromOffset(42, 0), Size = UDim2.new(1, -46, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
			row.Activated:Connect(function()
				mark(b.pos, b.name)
			end)
		end
	end
	local pos = State.position()
	if pos then
		local look = workspace.CurrentCamera.CFrame.LookVector
		local dot = new("Frame", { BackgroundColor3 = C.orange, AnchorPoint = Vector2.new(0.5, 0.5), Position = uv(pos), Size = UDim2.fromOffset(26, 26), ZIndex = 5, Parent = pic }, { Ui.corner(13), Ui.stroke(rgb(255, 255, 255), 3), Ui.glow(C.orange, 14, 0.2) })
		Ui.icon("nav", 19, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = math.deg(math.atan2(look.X, -look.Z)), ZIndex = 5, Parent = dot })
	end
	pic.Activated:Connect(function(input)
		local at = Vector2.new(input.Position.X, input.Position.Y) - pic.AbsolutePosition
		local u, v = at.X / pic.AbsoluteSize.X, at.Y / pic.AbsoluteSize.Y
		local p = V3(P.x + u * P.w, 0, P.z + v * P.h)
		local _, _, d, near = Roads.nearest(p, 400)
		mark(near and d < 300 and near or p, Roads.area(p))
	end)
	Ui.button("CLEAR MARKER", { Size = UDim2.new(1, -W - 18, 0, 44), Position = UDim2.new(0, W + 16, 1, -50), Color = C.soft, Parent = body }, function()
		State.set("waypoint", nil)
		info.Text = "Marker cleared"
	end)
end

-- --------------------------------------------------------------- team

local teamIcon = { Street = "Garage", Police = "Teams", Rescue = "Engine", Tow = "Truck" }

function open.team()
	if not State.ready then
		return
	end
	local body = Ui.panel("team", "PICK YOUR SIDE", 1010, 580)
	for i, id in Teams.order do
		local t = Teams.list[id]
		local level, have, need = Teams.level(State.data.xp[id] or 0)
		local mine = State.team() == id
		local f = Ui.card(body, { Size = UDim2.fromOffset(238, 490), Position = UDim2.fromOffset(3 + (i - 1) * 248, 2), Accent = t.color })
		if mine then
			f.Rim.Thickness = 3.5
		end
		Ui.light(f, t.color, { Size = UDim2.new(1, 0, 0, 170), Position = UDim2.fromOffset(0, -8), ImageTransparency = 0.25 })
		Ui.icon(teamIcon[id], 126, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Parent = f })
		Ui.label(string.upper(t.name), 21, mid({ FontFace = Ui.title, Edge = Ui.dark(t.color), Position = UDim2.fromOffset(8, 128), Size = UDim2.new(1, -16, 0, 28), Snug = true, Parent = f }))
		Ui.label(t.pitch, 15, mid({ TextColor3 = C.dim, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(12, 157), Size = UDim2.new(1, -24, 0, 42), Parent = f }))
		Ui.label("LEVEL " .. level, 16, { FontFace = Ui.head, TextColor3 = t.color, Position = UDim2.fromOffset(14, 204), Size = UDim2.new(1, -28, 0, 22), Parent = f })
		Ui.label(Util.commas(have) .. " / " .. Util.commas(need), 13, { FontFace = Ui.bodyBold, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromOffset(14, 205), Size = UDim2.new(1, -28, 0, 20), Parent = f })
		local _, set = Ui.bar(f, { Size = UDim2.new(1, -28, 0, 10), Position = UDim2.fromOffset(14, 229), Color = t.color })
		set(have / need)
		local s = Ui.scroll(f, { Size = UDim2.new(1, -16, 0, 176), Position = UDim2.fromOffset(9, 246), ScrollBarThickness = 5, ScrollBarImageColor3 = t.color })
		Ui.list(5).Parent = s
		for k, u in t.unlocks do
			local got = level >= u[1]
			local row = new("Frame", { Size = UDim2.new(1, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = k, Parent = s })
			if got then
				Ui.icon("check", 17, { ImageColor3 = C.good, Position = UDim2.fromOffset(6, 2), Parent = row })
			else
				Ui.label(tostring(u[1]), 13, mid({ FontFace = Ui.head, TextColor3 = C.dim, BackgroundColor3 = rgb(14, 16, 28), Size = UDim2.fromOffset(28, 19), Parent = row }, nil))
			end
			Ui.label(u[2], 15, { TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Position = UDim2.fromOffset(34, 0), Size = UDim2.new(1, -34, 0, 19), TextColor3 = got and C.text or C.dim, Parent = row })
		end
		local b = Ui.button(mine and "YOU'RE IN" or "JOIN", { Size = UDim2.new(1, -24, 0, 48), Position = UDim2.new(0, 12, 1, -61), Color = t.color, TextSize = 21, Parent = f }, function()
			if ask("Team", id) then
				Ui.close()
				Hud.banner(string.upper(t.name), { id == "Street" and "Back on the street" or Ui.isTouch() and "Get a vehicle on your phone" or "Press G to get a vehicle" }, t.color, "good", teamIcon[id])
			end
		end)
		Ui.enable(b, not mine)
	end
end

-- --------------------------------------------------------------- guns

function Menus.guns()
	if State.team() ~= "Street" then
		Hud.toast("Your team brings its own gear.")
		return
	end
	local body = Ui.panel("guns", "THE LOADOUT", 920, 450)
	local level = Teams.level(State.data.xp.Street or 0)
	for i, id in Gear.shop do
		local g = Gear.list[id]
		local ok = level >= g.level
		local owned = State.data.guns[id]
		local color = owned and C.good or ok and C.red or C.line
		local f = Ui.card(body, { Size = UDim2.fromOffset(290, 360), Position = UDim2.fromOffset(3 + (i - 1) * 302, 2), Accent = color })
		Ui.light(f, color, { Size = UDim2.new(1, -10, 0, 170), Position = UDim2.fromOffset(5, -4), ImageTransparency = 0.45 })
		local v = new("ViewportFrame", { Size = UDim2.new(1, 0, 0, 150), Ambient = rgb(190, 190, 200), LightColor = rgb(255, 255, 255), Parent = f })
		local m = ReplicatedStorage.Assets.Gear[id]:Clone()
		m:PivotTo(CFrame.new())
		m.Parent = v
		local cf, size = m:GetBoundingBox()
		local cam = new("Camera", { FieldOfView = 30, Parent = v })
		cam.CFrame = CFrame.lookAt(cf.Position + V3(1, 0.32, -0.35).Unit * size.Z * 2, cf.Position)
		v.CurrentCamera = cam
		Ui.label(g.name, 21, { FontFace = Ui.head, Position = UDim2.fromOffset(16, 150), Size = UDim2.new(1, -32, 0, 30), Snug = true, Parent = f })
		for k, t in { { "nitro", g.auto and "Hold to fire" or "One shot per tap" }, { "eye", g.clip .. " rounds, reaches " .. math.floor(g.range / 3) .. " yd" }, { "gas", g.car and "Works from the car" or "On foot only" } } do
			Ui.icon(t[1], 20, { ImageColor3 = color, Position = UDim2.fromOffset(16, 158 + k * 25), Parent = f })
			Ui.label(t[2], 16, { TextColor3 = C.dim, Position = UDim2.fromOffset(44, 157 + k * 25), Size = UDim2.new(1, -56, 0, 22), Parent = f })
		end
		Ui.label(Util.short(g.price), 26, { FontFace = Ui.title, TextColor3 = C.good, Edge = true, Position = UDim2.fromOffset(16, 262), Size = UDim2.new(1, -32, 0, 34), Visible = not owned, Parent = f })
		local b
		b = Ui.button(owned and "IN YOUR BAG" or ok and "BUY" or "STREET LEVEL " .. g.level, { Size = UDim2.new(1, -32, 0, 46), Position = UDim2.fromOffset(16, 300), Icon = not ok and "lock" or nil, IconSize = 0.55, Parent = f }, function()
			if ask("BuyGun", id) then
				Audio.play("reload")
				Hud.toast(g.name .. " is in your bag. Take it out on your belt.", "good")
				Ui.enable(b, false, "IN YOUR BAG")
			end
		end)
		Ui.enable(b, ok and not owned)
	end
end

-- --------------------------------------------------------------- shop

-- what a pass or a pack means for this very player, in plain numbers
local offers: { [string]: () -> string? } = {
	Vip = function()
		local n = State.data.stats.vipMissed or 0
		return n >= 1000 and "Would have made you " .. Util.short(n) .. " more so far" or nil
	end,
	Rent = function()
		local r = Mastery.rents(State.data)
		return r > 0 and "Your garage: " .. Util.short(r) .. " a minute, then " .. Util.short(r * 2) or nil
	end,
	Party = function()
		local n = #Players:GetPlayers()
		return n > 1 and n .. " players here would get it" or nil
	end,
}
local passColor = { Vip = C.gold, Custom = C.violet, Rent = C.good, Mastery = C.blue, Valet = C.cyan, Radio = C.pink }
local ROBUX = utf8.char(0xE002)

function open.shop()
	if not State.ready then
		return
	end
	local body = Ui.panel("shop", "SHOP", 980, 600)
	local s = Ui.scroll(body, {})
	Ui.list(10).Parent = s
	-- the real price comes from Roblox, so a changed price is right without an update
	local function price(b: TextButton, id: number, kind: Enum.InfoType)
		task.spawn(function()
			local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, id, kind)
			if ok and info and info.PriceInRobux and b.Parent and not b:GetAttribute("Off") then
				b.Text = ROBUX .. " " .. info.PriceInRobux
			end
		end)
	end
	local order = 0
	local function section(title: string, text: string): Frame
		order += 1
		local h = new("Frame", { Size = UDim2.new(1, -8, 0, 32), LayoutOrder = order, Parent = s }, { Ui.list(14, true, { VerticalAlignment = Enum.VerticalAlignment.Center }) })
		Ui.label(title, 19, { FontFace = Ui.title, Edge = true, Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 1, Parent = h })
		local line = new("Frame", { BackgroundColor3 = Ui.accent, Size = UDim2.fromOffset(20, 3), LayoutOrder = 2, Parent = h }, { Ui.corner(2), new("UIGradient", { Transparency = NumberSequence.new(0.1, 0.8) }), new("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill }) })
		line.Name = "Line"
		Ui.label(text, 15, { TextColor3 = C.dim, Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 3, Parent = h })
		order += 1
		return new("Frame", { Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, Parent = s }, { new("UIGridLayout", { CellSize = UDim2.fromOffset(308, 190), CellPadding = UDim2.fromOffset(10, 11), SortOrder = Enum.SortOrder.LayoutOrder }) })
	end
	local function card(parent: Frame, i: number, key: string, item: any, color: Color3, kind: Enum.InfoType, owned: boolean, buy: () -> ())
		if item.id == 0 then
			return -- not for sale yet
		end
		local f = Ui.card(parent, { LayoutOrder = i, Accent = color })
		Ui.light(f, color, { Size = UDim2.fromOffset(170, 160), Position = UDim2.fromOffset(-32, -34), ImageTransparency = 0.3 })
		new("ImageLabel", { Image = "rbxassetid://" .. item.icon, Size = UDim2.fromOffset(84, 84), Position = UDim2.fromOffset(13, 13), Parent = f }, { Ui.corner(42), Ui.stroke(color, 3, 0.1) })
		local x = 110
		Ui.label(item.name, 18, { FontFace = Ui.head, TextColor3 = color:Lerp(rgb(255, 255, 255), 0.35), Position = UDim2.fromOffset(x, 11), Size = UDim2.new(1, -x - 12, 0, 26), Snug = true, Parent = f })
		if item.text then
			Ui.label(item.text, 15, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(x, 38), Size = UDim2.new(1, -x - 10, 0, 74), Parent = f })
		else
			Ui.label("+$" .. Util.commas(item.cash), 27, { FontFace = Ui.title, TextColor3 = C.good, Edge = true, Position = UDim2.fromOffset(x, 42), Size = UDim2.new(1, -x - 12, 0, 40), Snug = true, Parent = f })
		end
		local say = not owned and offers[key] and offers[key]()
		if say then
			Ui.label(say, 14, { FontFace = Ui.bodyBold, TextColor3 = C.good, Position = UDim2.fromOffset(15, 112), Size = UDim2.new(1, -28, 0, 20), Snug = true, Parent = f })
		end
		local b = Ui.button(owned and "YOURS" or ROBUX .. " " .. item.price, { Size = UDim2.new(1, -26, 0, 42), Position = UDim2.new(0, 13, 1, -54), TextSize = 20, Icon = owned and "Check" or nil, Parent = f }, buy)
		Ui.enable(b, not owned)
		if not owned then
			price(b, item.id, kind)
		end
	end
	local g = section("KEEP FOREVER", "Buy once, it's yours on every server")
	for key, p in Config.Passes do
		card(g, p.order, key, p, passColor[key] or C.pink, Enum.InfoType.GamePass, me:GetAttribute("Pass" .. key) == true, function()
			MarketplaceService:PromptGamePassPurchase(me, p.id)
		end)
	end
	g = section("ONE TIME", "Cash for the garage, and a party for everybody")
	for i, p in Config.Products do
		local once = p.once == true
		card(g, once and 0 or i, p.key, p, once and C.orange or p.party and C.pink or C.good, Enum.InfoType.Product, once and (State.data.once or {})[p.key] == true, function()
			MarketplaceService:PromptProductPurchase(me, p.id)
		end)
	end
end
State.on("once", function()
	if Ui.isOpen("shop") then
		open.shop()
	end
end)

-- --------------------------------------------------------------- more

local toggles = { { "music", "Music" }, { "sounds", "Sounds" }, { "alerts", "Phone messages" }, { "radios", "Other players' radios" }, { "arrows", "Arrows on the road" }, { "autolights", "Automatic headlights" }, { "stuntcam", "Side camera on stunt jumps" } }
local help = {
	{ "W A S D", "Drive" }, { "SPACE", "Drift" }, { "SHIFT", "Nitro" }, { "F", "Get in or out" }, { "H", "Horn" }, { "J", "Siren" }, { "V", "Look back" }, { "R", "Back on the road" }, { "L", "Lights" }, { "U", "High beam" }, { "Z  C", "Indicators" }, { "X", "Hazards" }, { "P", "Phone" }, { "SPACE + A D", "Roll in the air" }, { "SPACE + W S", "Flip in the air" },
}

-- a line with a picture, two texts and a button
local function line(parent: Instance, icon: string, color: Color3, title: string, text: string, button: string?, fn: (() -> ())?, on: boolean?): (Frame, TextButton?)
	local f = Ui.card(parent, { Size = UDim2.new(1, -8, 0, 76) })
	Ui.tile(icon, color, 54, { Position = UDim2.fromOffset(11, 11), Parent = f })
	Ui.label(title, 17, { FontFace = Ui.head, Position = UDim2.fromOffset(78, 11), Size = UDim2.new(1, button and -236 or -90, 0, 25), Snug = true, Parent = f })
	Ui.label(text, 15, { TextColor3 = C.dim, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(78, 36), Size = UDim2.new(1, button and -236 or -90, 0, 36), Parent = f })
	local b = nil
	if button then
		b = Ui.button(button, { Size = UDim2.fromOffset(134, 46), Position = UDim2.new(1, -13, 0.5, -2), AnchorPoint = Vector2.new(1, 0.5), Parent = f }, fn)
		Ui.enable(b, on ~= false)
	end
	return f, b
end
local function field(parent: Instance, hint: string, props: any): TextBox
	return new("TextBox", { Text = "", PlaceholderText = hint, TextSize = 18, FontFace = Ui.bodyBold, TextColor3 = C.text, PlaceholderColor3 = C.dim, BackgroundColor3 = rgb(12, 14, 24), ClearTextOnFocus = false, Size = props.Size, Position = props.Position, Parent = parent }, { Ui.corner(10), Ui.stroke(C.line, 1.5, 0.4) })
end

local tabs: { [string]: (ScrollingFrame) -> () } = {}

tabs.REWARDS = function(s)
	-- a week of rewards, today's is the one that glows
	local today = os.time() // 86400
	local ready = State.data.daily.day ~= today
	local streak = State.data.daily.day >= today - 1 and State.data.daily.streak or 0
	local done = ready and streak or math.max(streak - 1, 0) -- full days before the one that counts now
	local f = Ui.card(s, { Size = UDim2.new(1, -8, 0, 214), LayoutOrder = 1 })
	Ui.label("DAILY REWARD", 19, { FontFace = Ui.title, Edge = true, Position = UDim2.fromOffset(15, 9), Size = UDim2.new(0.5, 0, 0, 28), Parent = f })
	Ui.label("Day " .. (ready and streak + 1 or streak) .. " in a row", 15, { FontFace = Ui.bodyBold, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromOffset(0, 11), Size = UDim2.new(1, -16, 0, 24), Parent = f })
	local row = new("Frame", { Size = UDim2.new(1, -28, 0, 106), Position = UDim2.fromOffset(14, 42), Parent = f }, { Ui.list(8, true) })
	for i, pay in Config.Daily do
		local at = done % #Config.Daily + 1
		local got, now = i < at or i == at and not ready, i == at and ready
		local c = Ui.card(row, { Size = UDim2.new(1 / #Config.Daily, -7, 1, 0), LayoutOrder = i, Accent = now and C.gold or got and C.good or C.line })
		if now then
			Ui.light(c, C.gold, { Size = UDim2.new(1, 10, 1, 0), Position = UDim2.fromOffset(-5, -8), ImageTransparency = 0.25 })
		end
		Ui.label("DAY " .. i, 13, mid({ FontFace = Ui.head, TextColor3 = now and C.gold or C.dim, Position = UDim2.fromOffset(0, 5), Size = UDim2.new(1, 0, 0, 18), Parent = c }))
		Ui.icon(got and "Check" or i == #Config.Daily and "Daily" or "Cash", 50, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 24), ImageTransparency = (got or now) and 0 or 0.3, Parent = c })
		Ui.label(Util.short(pay), 15, mid({ FontFace = Ui.head, TextColor3 = got and C.dim or C.good, Position = UDim2.new(0, 0, 1, -27), Size = UDim2.new(1, 0, 0, 20), Parent = c }))
	end
	local b
	b = Ui.button(ready and "COLLECT" or "COME BACK TOMORROW", { Size = UDim2.new(1, -28, 0, 44), Position = UDim2.new(0, 14, 1, -57), TextSize = 19, Parent = f }, function()
		if ask("Daily") then
			Hud.dot("more", false)
			task.wait(0.2)
			open.more()
		end
	end)
	Ui.enable(b, ready)
	line(s, "Parcel", C.orange, "COURIER RUN", "Five parcels against the clock. Totally legal.", "START", function()
		if ask("Courier") then
			Ui.close()
		end
	end).LayoutOrder = 2
	local cf = line(s, "Codes", C.violet, "CODES", "")
	cf.LayoutOrder = 3
	local box = field(cf, "Type a code", { Size = UDim2.new(1, -330, 0, 42), Position = UDim2.fromOffset(170, 17) })
	Ui.button("REDEEM", { Size = UDim2.fromOffset(134, 44), Position = UDim2.new(1, -13, 0.5, -2), AnchorPoint = Vector2.new(1, 0.5), Parent = cf }, function()
		if #box.Text > 0 and ask("Code", box.Text) then
			box.Text = ""
			Audio.play("win")
		end
	end)
end

tabs.RACES = function(s)
	for i, r in Races.list do
		local rec = State.data.medals[r.id]
		local medal = rec and rec.medal and Races.medals[rec.medal] and Races.medals[rec.medal][1]
		local f = line(s, medal and ({ "Gold", "Silver", "Bronze" })[rec.medal] or "Race", medal and C.gold or C.blue, string.upper(r.name), rec and "Best " .. Util.lap(rec.best) .. (medal and ", " .. medal or "") or r.blurb, "GO THERE", function()
			State.set("waypoint", V3(r.x, r.y, r.z))
			Ui.close()
		end)
		f.LayoutOrder = i
	end
end

tabs.SETTINGS = function(s)
	for i, t in toggles do
		local f = Ui.card(s, { Size = UDim2.new(1, -8, 0, 52), LayoutOrder = i })
		Ui.label(t[2], 18, { FontFace = Ui.bodyBold, Position = UDim2.fromOffset(18, 0), Size = UDim2.new(1, -120, 1, 0), Parent = f })
		Ui.switch(State.setting(t[1], true), { Position = UDim2.new(1, -16, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Parent = f }, function(on)
			State.data.settings[t[1]] = on
			Net.send("Setting", t[1], on)
		end)
	end
	local rf = line(s, "Radio", C.pink, "CAR RADIO", me:GetAttribute("PassRadio") and "" or "Play your own song from your car. You need the Car Radio from the shop.", not me:GetAttribute("PassRadio") and "SHOP" or nil, open.shop)
	rf.LayoutOrder = 20
	if me:GetAttribute("PassRadio") then
		local box = field(rf, "Audio id", { Size = UDim2.new(1, -370, 0, 42), Position = UDim2.fromOffset(210, 17) })
		Ui.button("PLAY", { Size = UDim2.fromOffset(134, 44), Position = UDim2.new(1, -13, 0.5, -2), AnchorPoint = Vector2.new(1, 0.5), Parent = rf }, function()
			ask("Radio", box.Text)
		end)
	end
end

tabs.HELP = function(s)
	local f = Ui.card(s, { Size = UDim2.new(1, -8, 0, 5 * 44 + 22), LayoutOrder = 1 })
	new("UIGridLayout", { CellSize = UDim2.new(1 / 3, -8, 0, 38), CellPadding = UDim2.fromOffset(8, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = f })
	Ui.pad(12, 12).Parent = f
	for i, q in help do
		local row = new("Frame", { LayoutOrder = i, Parent = f }, { Ui.list(9, true, { VerticalAlignment = Enum.VerticalAlignment.Center }) })
		Ui.key(q[1], 14, { LayoutOrder = 1, Parent = row })
		Ui.label(q[2], 16, { FontFace = Ui.bodyBold, Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2, Parent = row })
	end
	local st = State.data.stats
	local r = Ui.card(s, { Size = UDim2.new(1, -8, 0, 178), LayoutOrder = 2 })
	Ui.label("YOUR RECORD", 19, { FontFace = Ui.title, Edge = true, Position = UDim2.fromOffset(15, 9), Size = UDim2.new(0.5, 0, 0, 28), Parent = r })
	local g = new("Frame", { Size = UDim2.new(1, -28, 0, 126), Position = UDim2.fromOffset(14, 42), Parent = r }, { new("UIGridLayout", { CellSize = UDim2.new(1 / 3, -8, 0, 58), CellPadding = UDim2.fromOffset(10, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })
	for i, q in { { "Hot", st.boosted, "cars delivered" }, { "Cuffs", st.busts, "busts made" }, { "Backup", st.busted, "times busted" }, { "Dispatch", st.calls, "calls answered" }, { "Truck", st.towed, "cars towed" }, { "Star", Jumps.count(State.data.jumps) .. " of " .. #Jumps.list, "stunt jumps" } } do
		local c = new("Frame", { BackgroundColor3 = rgb(14, 16, 28), BackgroundTransparency = 0.3, LayoutOrder = i, Parent = g }, { Ui.corner(11) })
		Ui.icon(q[1], 44, { Position = UDim2.fromOffset(8, 7), Parent = c })
		Ui.label(type(q[2]) == "number" and Util.commas(q[2]) or tostring(q[2] or 0), 19, { FontFace = Ui.head, Position = UDim2.fromOffset(62, 7), Size = UDim2.new(1, -68, 0, 24), Snug = true, Parent = c })
		Ui.label(q[3], 14, { TextColor3 = C.dim, Position = UDim2.fromOffset(62, 31), Size = UDim2.new(1, -68, 0, 18), Parent = c })
	end
end

local lastTab = "REWARDS"
function open.more(tab: string?)
	if not State.ready then
		return
	end
	local body = Ui.panel("more", "MORE", 900, 600)
	local s = nil
	local pick = Ui.tabs(body, { { "REWARDS", "Daily" }, { "RACES", "Race" }, { "SETTINGS", "Settings" }, { "HELP", "Target" } }, { Size = UDim2.new(1, 0, 0, 44), Position = UDim2.fromOffset(4, 0) }, function(name)
		lastTab = name
		if s then
			s:Destroy()
		end
		s = Ui.scroll(body, { Size = UDim2.new(1, 0, 1, -54), Position = UDim2.fromOffset(0, 54) })
		Ui.list(9).Parent = s
		tabs[name](s)
	end)
	pick(type(tab) == "string" and tabs[tab] and tab or lastTab)
end

-- --------------------------------------------------------------- pads

local function padWatch()
	local inside: BasePart? = nil
	while true do
		task.wait(0.25)
		local pos = State.position()
		if pos and State.ready then
			local found = nil
			for _, tag in { "DealerPad", "TunePad", "GunPad", "TeamPad", "GearPad" } do
				for _, pad in CollectionService:GetTagged(tag) do
					local p = pad.CFrame:PointToObjectSpace(pos)
					if math.abs(p.X) < pad.Size.X / 2 + 1 and math.abs(p.Z) < pad.Size.Z / 2 + 1 and math.abs(p.Y) < 9 then
						found = pad
					end
				end
			end
			if found and found ~= inside and not Ui.isOpen() and State.heat() == 0 then
				if found:HasTag("DealerPad") then
					Menus.dealer(found:GetAttribute("Dealer"))
				elseif found:HasTag("TunePad") then
					local uid = State.driving and State.driving:GetAttribute("Uid") or State.data.current
					if uid and State.data.cars[uid] then
						Menus.paint(uid)
					end
				elseif found:HasTag("GunPad") then
					Menus.guns()
				elseif found:HasTag("TeamPad") then
					if State.team() == found:GetAttribute("Team") then
						open.cars()
					else
						open.team()
					end
				elseif State.team() ~= found:GetAttribute("Team") then
					Hud.toast("Staff only.")
				else
					Hud.toast("Your gear is in your bag. New gear unlocks with your level.")
				end
			end
			inside = found
		end
	end
end

local padText = { DealerPad = "BUY A CAR", TunePad = "PAINT AND TUNE", GunPad = "GUNS", TeamPad = "CLOCK IN", GearPad = "GEAR" }
local function padLabel(pad: BasePart, text: string)
	local g = new("BillboardGui", { Name = "PadLabel", Adornee = pad, Size = UDim2.fromScale(12, 2.6), StudsOffsetWorldSpace = V3(0, 6, 0), MaxDistance = 130, LightInfluence = 0, ResetOnSpawn = false, Parent = me.PlayerGui })
	Ui.label(text, 20, mid({ FontFace = Ui.title, TextScaled = true, Edge = true, Size = UDim2.fromScale(1, 1), Parent = g }))
	pad.Destroying:Connect(function()
		g:Destroy()
	end)
end

function Menus.start()
	local keys = { G = "cars", T = "hot", M = "map", K = "team", B = "shop", N = "more" }
	UserInputService.InputBegan:Connect(function(i, used)
		if used or UserInputService:GetFocusedTextBox() then
			return
		end
		local name = keys[i.KeyCode.Name]
		if i.KeyCode == Enum.KeyCode.ButtonSelect then
			name = "map"
		elseif i.KeyCode == Enum.KeyCode.DPadLeft then
			name = "cars"
		elseif i.KeyCode == Enum.KeyCode.DPadRight then
			name = "hot"
		end
		if name then
			if Ui.isOpen(name) then
				Ui.close()
			else
				open[name]()
			end
		end
	end)
	for tag, text in padText do
		for _, pad in CollectionService:GetTagged(tag) do
			padLabel(pad, text)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(pad)
			padLabel(pad, text)
		end)
	end
	task.spawn(padWatch)
	-- fixing other people's cars is for County Works only, the server checks it again
	local function helpPrompt(p: ProximityPrompt)
		local mine = p:FindFirstAncestorOfClass("Model")
		p.MaxActivationDistance = State.team() == "Tow" and mine and mine:GetAttribute("OwnerId") ~= me.UserId and 12 or 0
	end
	local function allHelp()
		for _, p in CollectionService:GetTagged("HelpPrompt") do
			helpPrompt(p)
		end
	end
	CollectionService:GetInstanceAddedSignal("HelpPrompt"):Connect(helpPrompt)
	allHelp()
	State.on("team", allHelp)
	State.on("ready", function()
		Hud.dot("more", State.data.daily.day ~= os.time() // 86400)
	end)
end

return Menus
