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

local function classTag(parent, class: string, pos: UDim2)
	local t = Ui.label(class, 18, mid({ FontFace = Ui.head, TextColor3 = C.ink, BackgroundColor3 = Config.Classes[class].color, Size = UDim2.fromOffset(28, 26), Position = pos, Parent = parent }))
	Ui.corner(6).Parent = t
	return t
end

local function rentText(): string
	local sum, n = Mastery.rents(State.data), 0
	for _, uid in State.data.display or {} do
		n += State.data.cars[uid] and 1 or 0
	end
	sum *= me:GetAttribute("PassRent") and 2 or 1
	return Util.short(sum) .. " rent a minute, " .. n .. " of " .. (State.data.bays or 4) .. " bays"
end

-- -------------------------------------------------------------- shop

local shops = { AutoMall = "COUNTY AUTO MALL", Gallery = "KESSLER AND OHMIC GALLERY", Atelier = "SERAFINO ATELIER" }

function Menus.dealer(shop: string?)
	local body = Ui.panel("dealer", shop and shops[shop] or "EVERY DEALER IN THE COUNTY", 980, 590)
	local s = Ui.scroll(body, {})
	new("UIGridLayout", { CellSize = UDim2.fromOffset(306, 236), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s })
	for i, c in Cars.sorted do
		if not shop or c.shop == shop or (shop == "Atelier" and c.class == "S") then
			local f = Ui.card(s, { LayoutOrder = i })
			Ui.carView(c.id, nil, { Size = UDim2.new(1, 0, 0, 112), Clear = true, Parent = f, Angle = 0.8, Zoom = 1.95 })
			classTag(f, c.class, UDim2.fromOffset(10, 10))
			Ui.label(c.full, 21, { FontFace = Ui.head, Position = UDim2.fromOffset(12, 106), Size = UDim2.new(1, -24, 0, 26), Parent = f })
			Ui.label(c.top .. " mph    0 to 60 in " .. string.format("%.1f", c.zero) .. "s    " .. ({ F = "FWD", R = "RWD", A = "AWD" })[c.drive], 14, { TextColor3 = C.dim, Position = UDim2.fromOffset(12, 132), Size = UDim2.new(1, -24, 0, 18), Parent = f })
			local need = Config.Classes[c.class].prints
			local have = State.data.prints[c.id] or 0
			local full = have >= need
			Ui.label(full and "All blueprints found: 40% off" or "Blueprints " .. have .. " of " .. need, 14, { TextColor3 = full and C.good or C.dim, Position = UDim2.fromOffset(12, 151), Size = UDim2.new(1, -24, 0, 18), Parent = f })
			local price = math.floor(c.price * (full and 1 - Config.PrintDiscount or 1))
			Ui.plate(Util.short(price), { Size = UDim2.fromOffset(150, 40), Height = 40, Position = UDim2.new(0, 12, 1, -52), Parent = f })
			local b
			b = Ui.button("BUY", { Size = UDim2.fromOffset(118, 40), Position = UDim2.new(1, -12, 1, -52), AnchorPoint = Vector2.new(1, 0), Parent = f }, function()
				if (State.data.cash or 0) < price then
					Hud.toast("You need " .. Util.short(price - State.data.cash) .. " more.", "warn")
					return
				end
				if not b:GetAttribute("Sure") then
					b:SetAttribute("Sure", true)
					b.Text = "SURE?"
					task.delay(2.5, function()
						if b.Parent then
							b:SetAttribute("Sure", nil)
							b.Text = "BUY"
						end
					end)
					return
				end
				if ask("Buy", c.id) then
					Ui.close()
				end
			end)
			if (State.data.cash or 0) < price then
				b.BackgroundTransparency = 0.55
			end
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
	local body = Ui.panel("paint", string.upper(info.full), 980, 590)
	local _, repaint = Ui.carView(car.id, car, { Size = UDim2.new(0, 420, 0, 300), Spin = true, Parent = body, Zoom = 2 })
	Ui.label("Tap a color to look, tap again to buy it.", 15, { TextColor3 = C.dim, Position = UDim2.fromOffset(4, 306), Size = UDim2.fromOffset(420, 20), Parent = body })

	-- tuning under the picture
	local tune = new("Frame", { Size = UDim2.fromOffset(420, 172), Position = UDim2.fromOffset(0, 334), Parent = body }, { Ui.list(8) })
	local rows = {}
	local function drawTune()
		for part, r in rows do
			local st = State.data.cars[uid] and State.data.cars[uid][part] or 0
			for i, p in r.pips do
				p.BackgroundColor3 = i <= st and (i == #Config.TuneCost and C.red or C.amber) or C.soft
			end
			local cost = Config.TuneCost[st + 1]
			local locked = st + 1 == #Config.TuneCost and Mastery.of(State.data, car.id) < Mastery.RaceParts
			Ui.enable(r.button, cost ~= nil and not locked, locked and "MASTERY " .. Mastery.RaceParts or cost and Util.short(math.floor(info.price * cost)) or "MAX")
		end
	end
	for _, t in { { "engine", "ENGINE" }, { "grip", "TIRES" }, { "brakes", "BRAKES" } } do
		local f = Ui.card(tune, { Size = UDim2.new(1, 0, 0, 50) })
		Ui.label(t[2], 19, { FontFace = Ui.head, Position = UDim2.fromOffset(14, 12), Size = UDim2.fromOffset(100, 26), Parent = f })
		local pips = {}
		for i = 1, #Config.TuneCost do
			pips[i] = new("Frame", { BackgroundColor3 = C.soft, Size = UDim2.fromOffset(33, 14), Position = UDim2.fromOffset(80 + i * 38, 18), Parent = f }, { Ui.corner(4) })
		end
		rows[t[1]] = { pips = pips, button = Ui.button("", { Size = UDim2.fromOffset(118, 36), Position = UDim2.new(1, -8, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Parent = f }, function()
			if ask("Tune", uid, t[1]) then
				Audio.play("good")
				task.wait(0.2)
				drawTune()
			end
		end) }
	end
	drawTune()

	local s = Ui.scroll(body, { Size = UDim2.new(1, -440, 1, 0), Position = UDim2.fromOffset(440, 0) })
	Ui.list(8).Parent = s
	local trying: { [string]: any } = {}
	local function look()
		local l = table.clone(State.data.cars[uid])
		for k, v in trying do
			l[k] = v ~= "" and v or nil
		end
		return l
	end
	local order = 0
	local function section(title: string, price: string, h: number): Frame
		order += 1
		local f = Ui.card(s, { Size = UDim2.new(1, -10, 0, h), LayoutOrder = order })
		Ui.label(title, 18, { FontFace = Ui.head, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -24, 0, 24), Parent = f })
		Ui.label(price, 15, { TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 20), Parent = f })
		local g = new("Frame", { Size = UDim2.new(1, -24, 1, -40), Position = UDim2.fromOffset(12, 34), Parent = f })
		return g
	end
	local function choose(field: string, value: string, b: TextButton)
		if trying[field] == value then
			if ask("Look", uid, field, value) then
				trying[field] = nil
				Audio.play("spray", 0.8)
				Hud.toast("Done. Looks good.", "good")
			end
		else
			trying[field] = value
		end
		repaint(look())
		local _ = b
	end
	local function swatches(title, price, field, list, h)
		local g = section(title, price, h)
		new("UIGridLayout", { CellSize = UDim2.fromOffset(38, 38), CellPadding = UDim2.fromOffset(6, 6), Parent = g })
		for _, col in list do
			local hex = col and col:ToHex() or ""
			local b
			b = Ui.button(col and "" or "OFF", { Color = col or C.soft, TextSize = 13, Corner = 19, Parent = g }, function()
				choose(field, hex, b)
			end)
			Ui.stroke(rgb(255, 255, 255), 1.5, 0.6).Parent = b
		end
	end
	local custom = me:GetAttribute("PassCustom") == true
	local function cost(n: number): string
		return custom and "FREE" or Util.short(n)
	end
	swatches("PAINT", cost(300), "paint", Cars.palette, 172)
	local g = section("FINISH", cost(1500), 128)
	new("UIGridLayout", { CellSize = UDim2.fromOffset(112, 36), CellPadding = UDim2.fromOffset(7, 7), SortOrder = Enum.SortOrder.LayoutOrder, Parent = g })
	for name, f in Cars.finishes do
		local has = State.data.finishes[name] or custom
		local b
		b = Ui.button(has and string.upper(name) or utf8.char(0x1F512) .. " " .. string.upper(name), { Color = has and C.amber or C.soft, TextSize = 15, LayoutOrder = f.order, Parent = g }, function()
			if not has then
				trying.finish = name
				repaint(look())
				trying.finish = nil
				Hud.toast("Deliver a " .. name .. " car from the Hot List to unlock this, or get the Custom Shop.")
				return
			end
			choose("finish", name, b)
		end)
	end
	swatches("WHEELS", cost(500), "rim", Cars.rimColors, 84)
	swatches("UNDERGLOW", cost(2500), "glow", Cars.glowColors, 84)
	swatches("TIRE SMOKE", custom and "FREE" or "CUSTOM SHOP", "smoke", Cars.glowColors, 84)
	swatches("NITRO FLAMES", custom and "FREE" or "CUSTOM SHOP", "flame", Cars.glowColors, 84)
	local p = section("PLATE", Util.short(1000), 92)
	local box = new("TextBox", { Text = car.plate or "", PlaceholderText = "8 letters", TextSize = 24, FontFace = Ui.head, TextColor3 = C.navy, BackgroundColor3 = C.plate, ClearTextOnFocus = false, Size = UDim2.fromOffset(220, 42), Parent = p }, { Ui.corner(7), Ui.stroke(C.navy, 2) })
	Ui.button("SET", { Size = UDim2.fromOffset(90, 42), Position = UDim2.fromOffset(232, 0), Parent = p }, function()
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
	local body = Ui.panel("cars", string.upper(t.name) .. " VEHICLES", 980, 470)
	local s = Ui.scroll(body, {})
	new("UIGridLayout", { CellSize = UDim2.fromOffset(306, 220), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s })
	for i, v in t.vehicles do
		local f = Ui.card(s, { LayoutOrder = i })
		local look = table.clone(t.look or {})
		look.paint = v.paint or look.paint
		look.accent = v.accent
		Ui.carView(v.id, look, { Size = UDim2.new(1, 0, 0, 126), Clear = true, Parent = f, Angle = 0.8, Zoom = 1.95 })
		Ui.label(v.name, 22, { FontFace = Ui.head, Position = UDim2.fromOffset(12, 126), Size = UDim2.new(1, -24, 0, 28), Parent = f })
		local b = Ui.button(level >= v.level and "GET IT" or "LEVEL " .. v.level, { Size = UDim2.new(1, -24, 0, 42), Position = UDim2.new(0, 12, 1, -54), Color = t.color, Parent = f }, function()
			if ask("TeamCar", i) then
				Ui.close()
				Hud.toast("Your vehicle is parked nearby.", "good")
			end
		end)
		Ui.enable(b, level >= v.level)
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
	local body = Ui.panel("cars", "YOUR CARS", 980, 590)
	local head = Ui.label(rentText(), 17, { FontFace = Ui.bodyBold, TextColor3 = C.good, Size = UDim2.fromOffset(420, 24), Parent = body })
	Ui.button("DEALERS", { Size = UDim2.fromOffset(130, 38), Position = UDim2.new(1, 0, 0, -4), AnchorPoint = Vector2.new(1, 0), Parent = body }, function()
		Menus.dealer()
	end)
	Ui.button("GO HOME", { Size = UDim2.fromOffset(120, 38), Position = UDim2.new(1, -360, 0, -4), AnchorPoint = Vector2.new(1, 0), Color = C.sign, Parent = body }, function()
		if ask("Home") then
			Ui.close()
		end
	end)
	local cost = Config.BayPrices[(State.data.bays or 4) + 1]
	if cost then
		Ui.button("OPEN BAY " .. State.data.bays + 1 .. "  " .. Util.short(cost), { Size = UDim2.fromOffset(210, 38), Position = UDim2.new(1, -140, 0, -4), AnchorPoint = Vector2.new(1, 0), Color = C.soft, Parent = body }, function()
			if ask("BuyBay") then
				task.wait(0.2)
				open.cars()
			end
		end)
	end
	local s = Ui.scroll(body, { Size = UDim2.new(1, 0, 1, -44), Position = UDim2.fromOffset(0, 44) })
	new("UIGridLayout", { CellSize = UDim2.fromOffset(306, 218), CellPadding = UDim2.fromOffset(12, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s })
	local shown = {}
	for k, uid in State.data.display do
		shown[uid] = tonumber(k)
	end
	for uid, car in State.data.cars do
		local info = Cars.get(car.id)
		local f = Ui.card(s, { LayoutOrder = (uid == State.data.current and -99999 or 0) - info.order })
		Ui.carView(car.id, car, { Size = UDim2.new(1, 0, 0, 112), Clear = true, Parent = f, Angle = 0.8, Zoom = 1.95 })
		classTag(f, info.class, UDim2.fromOffset(10, 10))
		Ui.label(info.full, 20, { FontFace = Ui.head, Position = UDim2.fromOffset(12, 108), Size = UDim2.new(1, -24, 0, 26), Parent = f })
		local note = Ui.label(shown[uid] and "On show in bay " .. shown[uid] or "In storage", 14, { TextColor3 = shown[uid] and C.good or C.dim, Position = UDim2.fromOffset(12, 134), Size = UDim2.new(1, -24, 0, 18), Parent = f })
		local level = Mastery.of(State.data, car.id)
		Ui.label(level >= Mastery.Max and "MASTERED" or "LEVEL " .. level, 15, { FontFace = Ui.head, TextColor3 = C.amber, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromOffset(12, 134), Size = UDim2.new(1, -24, 0, 18), Parent = f })
		Ui.button("DRIVE", { Size = UDim2.fromOffset(100, 40), Position = UDim2.new(0, 12, 1, -52), Parent = f }, function()
			if ask("Summon", uid) then
				Ui.close()
				Hud.toast(info.name .. " is parked at the curb.", "good")
			end
		end)
		Ui.button("TUNE", { Size = UDim2.fromOffset(76, 40), Position = UDim2.new(0, 118, 1, -52), Color = C.soft, Parent = f }, function()
			Menus.paint(uid)
		end)
		local b
		b = Ui.button(shown[uid] and "STORE" or "SHOW", { Size = UDim2.fromOffset(88, 40), Position = UDim2.new(1, -12, 1, -52), AnchorPoint = Vector2.new(1, 0), Color = C.soft, Parent = f }, function()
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
				note.Text = shown[uid] and "On show in bay " .. bay or "In storage"
				note.TextColor3 = shown[uid] and C.good or C.dim
				task.wait(0.2)
				head.Text = rentText()
			end
		end)
		local sell
		sell = Ui.button("SELL", { Size = UDim2.fromOffset(54, 24), Position = UDim2.new(1, -10, 0, 10), AnchorPoint = Vector2.new(1, 0), Color = C.soft, TextSize = 13, Parent = f }, function()
			if not sell:GetAttribute("Sure") then
				sell:SetAttribute("Sure", true)
				sell.Text = Util.short(info.price * 0.5) .. "?"
				sell.Size = UDim2.fromOffset(90, 24)
				task.delay(3, function()
					if sell.Parent then
						sell:SetAttribute("Sure", nil)
						sell.Text = "SELL"
						sell.Size = UDim2.fromOffset(54, 24)
					end
				end)
			elseif ask("Sell", uid) then
				f:Destroy()
			end
		end)
	end
end

-- ----------------------------------------------------------- hot list

function open.hot()
	if not State.ready then
		return
	end
	if State.team() ~= "Street" then
		-- on duty this button lists the open calls
		local body = Ui.panel("hot", "OPEN CALLS", 760, 430)
		local s = Ui.scroll(body, {})
		Ui.list(10).Parent = s
		for _, c in State.calls do
			if c.state == "open" then
				local f = Ui.card(s, { Size = UDim2.new(1, -8, 0, 84) })
				Ui.label(c.title, 22, { FontFace = Ui.head, Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -200, 0, 28), Parent = f })
				Ui.label(c.detail .. "    " .. Util.short(c.pay), 16, { TextColor3 = C.dim, Position = UDim2.fromOffset(16, 42), Size = UDim2.new(1, -200, 0, 22), Parent = f })
				Ui.button("ON MY WAY", { Size = UDim2.fromOffset(150, 46), Position = UDim2.new(1, -14, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Parent = f }, function()
					Gps.picked = c.id
					State.set("waypoint", nil)
					Ui.close()
				end)
			end
		end
		return
	end
	local body = Ui.panel("hot", "HOT LIST", 940, 590, { color = rgb(150, 40, 30) })
	Ui.label("Boost one, lose the cops, deliver it. You keep the cash and a blueprint.", 16, { TextColor3 = C.dim, Size = UDim2.new(1, 0, 0, 22), Parent = body })
	local s = Ui.scroll(body, { Size = UDim2.new(1, 0, 1, -30), Position = UDim2.fromOffset(0, 30) })
	Ui.list(8).Parent = s
	local max = Teams.tier(Teams.level(State.data.xp.Street or 0))
	local list = table.clone(State.hot)
	table.sort(list, function(a, b)
		return a.tier < b.tier
	end)
	for i, e in list do
		if not e.only or e.only == me.UserId then
			local info = Cars.get(e.car)
			local f = Ui.card(s, { Size = UDim2.new(1, -8, 0, 88), LayoutOrder = i })
			Ui.carView(e.car, { finish = e.finish }, { Size = UDim2.fromOffset(170, 88), Clear = true, Parent = f, Angle = 0.9, Zoom = 1.9 })
			classTag(f, info.class, UDim2.fromOffset(8, 8))
			Ui.label(info.full .. (e.finish and "  (" .. e.finish .. ")" or ""), 22, { FontFace = Ui.head, TextColor3 = e.finish and C.amber or C.text, Position = UDim2.fromOffset(180, 8), Size = UDim2.new(1, -520, 0, 28), Parent = f })
			Ui.label(e.name, 16, { TextColor3 = C.dim, Position = UDim2.fromOffset(180, 36), Size = UDim2.new(1, -520, 0, 20), Parent = f })
			local need = Config.Classes[info.class].prints
			Ui.label(info.hidden and "One of a kind" or "Blueprints " .. (State.data.prints[e.car] or 0) .. " of " .. need, 14, { TextColor3 = C.dim, Position = UDim2.fromOffset(180, 58), Size = UDim2.new(1, -520, 0, 18), Parent = f })
			Ui.label(string.rep(utf8.char(0x2605), e.tier), 20, { TextColor3 = rgb(255, 214, 90), TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -332, 0, 8), Size = UDim2.fromOffset(150, 24), Parent = f })
			Ui.plate(Util.short(e.pay), { Size = UDim2.fromOffset(150, 40), Height = 40, Position = UDim2.new(1, -332, 0, 38), Parent = f })
			local can = e.tier <= max
			local b = Ui.button(e.state == "running" and "GONE" or can and "GO" or "LOCKED", { Size = UDim2.fromOffset(140, 56), Position = UDim2.new(1, -14, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Parent = f }, function()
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
	local body = Ui.panel("map", "THE COUNTY", 1100, 600)
	local P = Gps.picture
	local W, H = 776, 513
	local pic = new("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(W, H), BackgroundColor3 = C.slate, Selectable = false, Parent = body }, { Ui.corner(12) })
	Gps.paint(new("CanvasGroup", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = pic }, { Ui.corner(12) }))
	local info = Ui.label("Tap the map to set your marker", 18, { FontFace = Ui.bodyBold, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(W + 16, 4), Size = UDim2.new(1, -W - 20, 0, 70), Parent = body })
	local function uv(p: Vector3): UDim2
		return UDim2.fromScale((p.X - P.x) / P.w, (p.Z - P.z) / P.h)
	end
	local legend = Ui.scroll(body, { Position = UDim2.fromOffset(W + 16, 78), Size = UDim2.new(1, -W - 16, 1, -136) })
	Ui.list(5).Parent = legend
	local function mark(p: Vector3, name: string)
		State.set("waypoint", p)
		info.Text = "Marker set: " .. name
		Audio.play("click")
	end
	local blips, here, listed = Gps.blips(), State.position() or V3(0, 0, 0), {}
	table.sort(blips, function(a, b)
		return Util.dist2(a.pos, here) < Util.dist2(b.pos, here)
	end)
	for _, b in blips do
		local d = new("TextButton", { Text = b.icon, TextSize = 14, FontFace = Ui.head, TextColor3 = C.text, BackgroundColor3 = b.color, AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = uv(b.pos), Size = UDim2.fromOffset(b.size or 22, b.size or 22), ZIndex = 3, Parent = pic }, { Ui.corner(12), Ui.stroke(C.ink, 1.5) })
		d.Activated:Connect(function()
			mark(b.pos, b.name)
		end)
		d.MouseEnter:Connect(function()
			info.Text = b.name
		end)
		if b.icon ~= "" and not listed[b.name] then
			listed[b.name] = true
			local row = new("TextButton", { Text = "", BackgroundColor3 = C.slate, Size = UDim2.new(1, -8, 0, 32), AutoButtonColor = true, Parent = legend }, { Ui.corner(8) })
			Ui.label(b.icon, 17, mid({ FontFace = Ui.head, Size = UDim2.fromOffset(32, 32), Parent = row }))
			Ui.label(b.name, 15, { Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -40, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
			row.Activated:Connect(function()
				mark(b.pos, b.name)
			end)
		end
	end
	local pos = State.position()
	if pos then
		Ui.label(utf8.char(0x25CF), 26, mid({ TextColor3 = rgb(255, 255, 255), TextStrokeTransparency = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = uv(pos), Size = UDim2.fromOffset(28, 28), ZIndex = 4, Parent = pic }))
	end
	pic.Activated:Connect(function(input)
		local at = Vector2.new(input.Position.X, input.Position.Y) - pic.AbsolutePosition
		local u, v = at.X / pic.AbsoluteSize.X, at.Y / pic.AbsoluteSize.Y
		local p = V3(P.x + u * P.w, 0, P.z + v * P.h)
		local _, _, d, near = Roads.nearest(p, 400)
		mark(near and d < 300 and near or p, Roads.area(p))
	end)
	Ui.button("CLEAR MARKER", { Size = UDim2.new(1, -W - 16, 0, 46), Position = UDim2.new(0, W + 16, 1, -50), Color = C.soft, Parent = body }, function()
		State.set("waypoint", nil)
		info.Text = "Marker cleared"
	end)
end

-- --------------------------------------------------------------- team

function open.team()
	if not State.ready then
		return
	end
	local body = Ui.panel("team", "CHOOSE YOUR TEAM", 1000, 560)
	for i, id in Teams.order do
		local t = Teams.list[id]
		local level, have, need = Teams.level(State.data.xp[id] or 0)
		local mine = State.team() == id
		local f = Ui.card(body, { Size = UDim2.fromOffset(236, 470), Position = UDim2.fromOffset((i - 1) * 247, 0) })
		Ui.stroke(t.color, mine and 3 or 1, mine and 0 or 0.6).Parent = f
		new("Frame", { BackgroundColor3 = t.color, Size = UDim2.new(1, 0, 0, 58), Parent = f }, { Ui.corner(12) })
		Ui.label(string.upper(t.name), 22, mid({ FontFace = Ui.head, TextColor3 = C.ink, Size = UDim2.new(1, 0, 0, 58), Parent = f }))
		Ui.label(t.pitch, 16, { TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(14, 68), Size = UDim2.new(1, -28, 0, 62), Parent = f })
		Ui.label("LEVEL " .. level, 24, { FontFace = Ui.head, TextColor3 = t.color, Position = UDim2.fromOffset(14, 134), Size = UDim2.new(1, -28, 0, 30), Parent = f })
		local _, set = Ui.bar(f, { Size = UDim2.new(1, -28, 0, 8), Position = UDim2.fromOffset(14, 168), Color = t.color })
		set(have / need)
		local s = Ui.scroll(f, { Size = UDim2.new(1, -20, 0, 214), Position = UDim2.fromOffset(12, 184) })
		Ui.list(4).Parent = s
		for _, u in t.unlocks do
			local got = level >= u[1]
			Ui.label((got and utf8.char(0x2705) or "LV " .. u[1]) .. "  " .. u[2], 15, { TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, -8, 0, 18), TextColor3 = got and C.text or C.dim, Parent = s })
		end
		local b = Ui.button(mine and "ON DUTY" or "JOIN", { Size = UDim2.new(1, -24, 0, 48), Position = UDim2.new(0, 12, 1, -60), Color = t.color, TextSize = 22, Parent = f }, function()
			if ask("Team", id) then
				Ui.close()
				Hud.banner(string.upper(t.name), { id == "Street" and "Back on the street" or Ui.isTouch() and "Get a vehicle on your phone" or "Press G to get a vehicle" }, t.color:Lerp(rgb(0, 0, 0), 0.4), "good")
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
	local body = Ui.panel("guns", "THE LOADOUT", 900, 430, { color = rgb(150, 84, 20) })
	local level = Teams.level(State.data.xp.Street or 0)
	for i, id in Gear.shop do
		local g = Gear.list[id]
		local f = Ui.card(body, { Size = UDim2.fromOffset(284, 340), Position = UDim2.fromOffset((i - 1) * 298, 0) })
		local v = new("ViewportFrame", { Size = UDim2.new(1, 0, 0, 130), Ambient = rgb(190, 190, 200), LightColor = rgb(255, 255, 255), Parent = f })
		local m = ReplicatedStorage.Assets.Gear[id]:Clone()
		m:PivotTo(CFrame.new())
		m.Parent = v
		local cf, size = m:GetBoundingBox()
		local cam = new("Camera", { FieldOfView = 30, Parent = v })
		cam.CFrame = CFrame.lookAt(cf.Position + V3(1, 0.32, -0.35).Unit * size.Z * 2, cf.Position)
		v.CurrentCamera = cam
		Ui.label(g.name, 24, { FontFace = Ui.head, Position = UDim2.fromOffset(16, 132), Size = UDim2.new(1, -32, 0, 30), Parent = f })
		Ui.label((g.auto and "Hold to fire" or "One shot per tap") .. "\n" .. g.clip .. " rounds, reach " .. math.floor(g.range / 3) .. " yd\n" .. (g.car and "Works from the car" or "On foot only"), 16, { TextColor3 = C.dim, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(16, 166), Size = UDim2.new(1, -32, 0, 66), Parent = f })
		local owned = State.data.guns[id]
		Ui.plate(owned and "OWNED" or Util.short(g.price), { Size = UDim2.new(1, -32, 0, 40), Height = 40, Position = UDim2.fromOffset(16, 238), Parent = f })
		local ok = level >= g.level
		local b
		b = Ui.button(owned and "IN YOUR BAG" or ok and "BUY" or "STREET LEVEL " .. g.level, { Size = UDim2.new(1, -32, 0, 44), Position = UDim2.fromOffset(16, 286), Parent = f }, function()
			if ask("BuyGun", id) then
				Audio.play("reload")
				Hud.toast(g.name .. " is in your bag. Take it out on your belt.", "good")
				Ui.enable(b, false, "IN YOUR BAG")
			end
		end)
		Ui.enable(b, ok and not owned)
	end
end

-- --------------------------------------------------------------- more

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

function open.shop()
	if not State.ready then
		return
	end
	local body = Ui.panel("shop", "SHOP", 980, 590, { color = rgb(36, 92, 140) })
	local s = Ui.scroll(body, {})
	Ui.list(10).Parent = s
	-- the real price comes from Roblox, so a changed price is right without an update
	local function price(l: TextLabel, id: number, kind: Enum.InfoType)
		if id ~= 0 then
			task.spawn(function()
				local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, id, kind)
				if ok and info and info.PriceInRobux and l.Parent then
					l.Text = info.PriceInRobux .. " ROBUX"
				end
			end)
		end
	end
	local order = 0
	local function section(title: string, text: string, rows: number): Frame
		order += 1
		local h = new("Frame", { Size = UDim2.new(1, -10, 0, 34), LayoutOrder = order, Parent = s })
		Ui.label(title, 23, { FontFace = Ui.head, Position = UDim2.fromOffset(4, 0), Size = UDim2.fromOffset(300, 34), Parent = h })
		Ui.label(text, 15, { TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(1, -6, 1, 0), Parent = h })
		order += 1
		local g = new("Frame", { Size = UDim2.new(1, -10, 0, rows * 220 - 10), LayoutOrder = order, Parent = s })
		new("UIGridLayout", { CellSize = UDim2.fromOffset(308, 210), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = g })
		return g
	end
	local function card(parent: Frame, i: number, key: string, item: any, kind: Enum.InfoType, owned: boolean, buy: () -> ())
		local f = Ui.card(parent, { LayoutOrder = i })
		if item.id == 0 then
			f:Destroy() -- not for sale yet
			return
		end
		do
			local image = "rbxassetid://" .. item.icon
			new("ImageLabel", { Image = image, BackgroundTransparency = 1, Size = UDim2.fromOffset(62, 62), Position = UDim2.fromOffset(12, 12), Parent = f }, { Ui.corner(12) })
		end
		local x = 84
		Ui.label(item.name, 24, { FontFace = Ui.head, Position = UDim2.fromOffset(x, 10), Size = UDim2.new(1, -x - 10, 0, 30), TextTruncate = Enum.TextTruncate.AtEnd, Parent = f })
		if not item.text then
			Ui.label("$" .. Util.commas(item.cash), 27, { FontFace = Ui.head, TextColor3 = C.good, Position = UDim2.fromOffset(x, 42), Size = UDim2.new(1, -x - 10, 0, 32), Parent = f })
		end
		Ui.label(item.text or "", 18, { TextColor3 = C.dim, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(x, 40), Size = UDim2.new(1, -x - 8, 0, 82), Parent = f })
		local say = not owned and offers[key] and offers[key]()
		if say then
			Ui.label(say, 16, { FontFace = Ui.bodyBold, TextColor3 = C.good, Position = UDim2.fromOffset(16, 122), Size = UDim2.new(1, -28, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd, Parent = f })
		end
		local _, l = Ui.plate(item.price .. " ROBUX", { Size = UDim2.new(0.5, -18, 0, 44), Height = 44, Position = UDim2.new(0, 12, 1, -56), Parent = f })
		price(l, item.id, kind)
		local b = Ui.button(owned and "YOURS" or "BUY", { Size = UDim2.new(0.5, -18, 0, 44), Position = UDim2.new(0.5, 6, 1, -56), Parent = f }, buy)
		Ui.enable(b, not owned)
	end
	local g = section("KEEP FOREVER", "Buy once, it's yours on every server", 2)
	for key, p in Config.Passes do
		card(g, p.order, key, p, Enum.InfoType.GamePass, me:GetAttribute("Pass" .. key) == true, function()
			MarketplaceService:PromptGamePassPurchase(me, p.id)
		end)
	end
	g = section("ONE TIME", "Cash for the garage, and a party for everybody", 2)
	for i, p in Config.Products do
		card(g, i, p.key, p, Enum.InfoType.Product, p.once == true and (State.data.once or {})[p.key] == true, function()
			MarketplaceService:PromptProductPurchase(me, p.id)
		end)
	end
end
State.on("once", function()
	if Ui.isOpen("shop") then
		open.shop()
	end
end)

local toggles = { { "music", "Music" }, { "sounds", "Sounds" }, { "alerts", "Phone messages" }, { "radios", "Other players' radios" }, { "arrows", "Arrows on the road" }, { "autolights", "Automatic headlights" }, { "stuntcam", "Side camera on stunt jumps" } }

function open.more()
	if not State.ready then
		return
	end
	local body = Ui.panel("more", "MORE", 980, 590)
	local left = Ui.scroll(body, { Size = UDim2.new(0.5, -8, 1, 0) })
	Ui.list(10).Parent = left
	local right = Ui.scroll(body, { Size = UDim2.new(0.5, -8, 1, 0), Position = UDim2.fromScale(0.5, 0) + UDim2.fromOffset(8, 0) })
	Ui.list(10).Parent = right
	local function card(parent, title, text, h)
		local f = Ui.card(parent, { Size = UDim2.new(1, -8, 0, h or 84) })
		Ui.label(title, 21, { FontFace = Ui.head, Position = UDim2.fromOffset(16, 9), Size = UDim2.new(1, -170, 0, 28), Parent = f })
		Ui.label(text, 15, { TextColor3 = C.dim, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(16, 38), Size = UDim2.new(1, (h or 84) > 84 and -32 or -176, 1, -44), Parent = f })
		return f
	end
	local function action(f, text, fn, on)
		local b = Ui.button(text, { Size = UDim2.fromOffset(134, 48), Position = UDim2.new(1, -14, 0, 18), AnchorPoint = Vector2.new(1, 0), Parent = f }, fn)
		Ui.enable(b, on ~= false)
		return b
	end
	local today = os.time() // 86400
	local ready = State.data.daily.day ~= today
	local streak = State.data.daily.day >= today - 1 and State.data.daily.streak or 0
	local nextPay = Config.Daily[(ready and streak or math.max(streak - 1, 0)) % #Config.Daily + 1]
	local dailyButton
	dailyButton = action(card(left, "DAILY REWARD", "Day " .. (ready and streak + 1 or streak) .. ": " .. Util.short(nextPay) .. ". Comes back every day."), ready and "COLLECT" or "DONE", function()
		if ask("Daily") then
			Ui.enable(dailyButton, false, "DONE")
			Hud.dot("more", false)
		end
	end, ready)
	action(card(left, "COURIER RUN", "Five parcels against the clock. Totally legal."), "START", function()
		if ask("Courier") then
			Ui.close()
		end
	end)
	for _, r in Races.list do
		local rec = State.data.medals[r.id]
		local medal = rec and rec.medal and Races.medals[rec.medal] and Races.medals[rec.medal][1]
		action(card(left, string.upper(r.name), rec and "Best " .. Util.lap(rec.best) .. (medal and "  " .. medal or "") or r.blurb), "GO THERE", function()
			State.set("waypoint", V3(r.x, r.y, r.z))
			Ui.close()
		end)
	end

	local f = Ui.card(right, { Size = UDim2.new(1, -8, 0, 98) })
	Ui.label("CODES", 21, { FontFace = Ui.head, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(200, 28), Parent = f })
	local box = new("TextBox", { Text = "", PlaceholderText = "Type a code", TextSize = 18, FontFace = Ui.bodyBold, TextColor3 = C.text, PlaceholderColor3 = C.dim, BackgroundColor3 = C.soft, ClearTextOnFocus = false, Size = UDim2.new(1, -170, 0, 42), Position = UDim2.fromOffset(16, 42), Parent = f }, { Ui.corner(8) })
	Ui.button("REDEEM", { Size = UDim2.fromOffset(134, 42), Position = UDim2.new(1, -14, 0, 42), AnchorPoint = Vector2.new(1, 0), Parent = f }, function()
		if #box.Text > 0 and ask("Code", box.Text) then
			box.Text = ""
			Audio.play("win")
		end
	end)
	local rf = Ui.card(right, { Size = UDim2.new(1, -8, 0, 98) })
	Ui.label("CAR RADIO", 21, { FontFace = Ui.head, Position = UDim2.fromOffset(16, 9), Size = UDim2.new(1, -32, 0, 28), Parent = rf })
	if Config.RadioPass == 0 then
		Ui.label("Play your own song from your car. Coming in a later update.", 15, { TextColor3 = C.dim, TextWrapped = true, Position = UDim2.fromOffset(16, 42), Size = UDim2.new(1, -32, 0, 40), Parent = rf })
	else
		local rbox = new("TextBox", { Text = "", PlaceholderText = "Audio id", TextSize = 18, FontFace = Ui.bodyBold, TextColor3 = C.text, PlaceholderColor3 = C.dim, BackgroundColor3 = C.soft, ClearTextOnFocus = false, Size = UDim2.new(1, -170, 0, 42), Position = UDim2.fromOffset(16, 42), Parent = rf }, { Ui.corner(8) })
		Ui.button("PLAY", { Size = UDim2.fromOffset(134, 42), Position = UDim2.new(1, -14, 0, 42), AnchorPoint = Vector2.new(1, 0), Parent = rf }, function()
			ask("Radio", rbox.Text)
		end)
	end
	local sf = Ui.card(right, { Size = UDim2.new(1, -8, 0, 46 + #toggles * 44) })
	Ui.label("SETTINGS", 21, { FontFace = Ui.head, Position = UDim2.fromOffset(16, 9), Size = UDim2.new(1, -32, 0, 28), Parent = sf })
	for i, t in toggles do
		Ui.label(t[2], 17, { Position = UDim2.fromOffset(16, i * 44 + 2), Size = UDim2.new(1, -120, 0, 34), Parent = sf })
		local b
		local function draw()
			local on = State.setting(t[1], true)
			b.Text = on and "ON" or "OFF"
			b.BackgroundColor3 = on and C.good or C.soft
			b.TextColor3 = on and C.ink or C.text
		end
		b = Ui.button("", { Size = UDim2.fromOffset(74, 34), Position = UDim2.new(1, -14, 0, i * 44 + 2), AnchorPoint = Vector2.new(1, 0), Parent = sf }, function()
			local on = not State.setting(t[1], true)
			State.data.settings[t[1]] = on
			Net.send("Setting", t[1], on)
			draw()
		end)
		draw()
	end
	local st = State.data.stats
	card(right, "YOUR RECORD", st.boosted .. " cars delivered, " .. st.busts .. " busts made, busted " .. st.busted .. " times, " .. st.calls .. " calls, " .. st.towed .. " tows, " .. Jumps.count(State.data.jumps) .. " of " .. #Jumps.list .. " stunt jumps")
	card(right, "CONTROLS", "WASD drive, SPACE drift, SHIFT nitro, F get out, H horn, J siren, V look back, R back on the road. In the air hold SPACE with A D W S for rolls and flips. L lights, U high beam, Z and C indicators, X hazards. P phone", 168)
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
	Ui.label(text, 20, mid({ FontFace = Ui.head, TextScaled = true, TextStrokeTransparency = 0.3, Size = UDim2.fromScale(1, 1), Parent = g }))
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
