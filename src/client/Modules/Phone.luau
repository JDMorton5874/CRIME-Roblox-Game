--[[
	Phone: the helper in your pocket. It peeks out of the corner of the screen and always shows the next step of the job
	you have. Pulled up it shows all the steps, messages from dispatch or from your contact on the street, and an app for
	every menu in the game. It works while driving.
]]
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Cars = require(Shared.Cars)
local Gear = require(Shared.Gear)
local Map = require(Shared.MapData)
local Mastery = require(Shared.Mastery)
local Net = require(Shared.Net)
local Perks = require(Shared.Perks)
local Races = require(Shared.Races)
local Spots = require(Shared.MapSpots)
local Stations = require(Shared.Stations)
local Story = require(Shared.Story)
local Teams = require(Shared.Teams)
local Goals = require(Shared.Goals)
local Util = require(Shared.Util)
local Art = require(script.Parent.Art)
local Audio = require(script.Parent.Audio)
local Gps = require(script.Parent.Gps)
local Hud = require(script.Parent.Hud)
local Radio = require(script.Parent.Radio)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local new, C = Ui.new, Ui.color
local rgb = Color3.fromRGB
local V3 = Vector3.new
local me = Players.LocalPlayer
local Phone = {}

local gui, body, screen, clock, title, peek
local page = "home"
local isOpen = false
local pages = {} :: { [string]: { title: string, draw: (Frame) -> () } }

local function mid(p)
	p.TextXAlignment = Enum.TextXAlignment.Center
	return p
end
local function level(): number
	local team = State.team()
	return (Teams.level(State.data.xp and State.data.xp[team] or 0))
end
local function yards(p: Vector3): string
	local pos = State.position()
	return pos and math.floor((p - pos).Magnitude / 5.3) .. " yd" or ""
end
local function go(p: Vector3, text: string)
	State.set("waypoint", p)
	Audio.play("click")
	Hud.toast(text, "good")
end
local function nearest(list: { any }, at: (any) -> Vector3): (any, Vector3?)
	local pos = State.position()
	local best, bp, bd = nil, nil, math.huge
	for _, q in list do
		local p = at(q)
		local d = pos and Util.dist2(p, pos) or 0
		if d < bd then
			best, bp, bd = q, p, d
		end
	end
	return best, bp
end
local function row(s): Vector3
	return V3(s[1], s[2], s[3])
end

-- ------------------------------------------- the list of things to do

local function holds(id: string): boolean
	local tool = me.Character and me.Character:FindFirstChildOfClass("Tool")
	return tool ~= nil and tool:GetAttribute("Gear") == id
end
local function rides(...): boolean
	local id = State.driving and State.driving:GetAttribute("CarId")
	return id ~= nil and table.find({ ... }, id) ~= nil
end
local function out(): boolean -- a team vehicle somewhere
	for _, m in workspace.Vehicles:GetChildren() do
		if m:GetAttribute("OwnerId") == me.UserId and m:GetAttribute("Kind") == "team" then
			return true
		end
	end
	return State.driving ~= nil
end

-- How each kind of call is done. The first step that is not finished is the one to do now.
local guide = {
	runner = function(c)
		return "Stop the runner", {
			{ "Take a patrol car", rides("Regent", "Takt", "Warden", "Vandal", "Falce") }, { "Catch up with them", c.near < 120 }, { "Ram them, drop spikes or shoot the engine", false }, { "Stay close until they give up", false },
		}
	end,
	backup = function(c)
		return "Backup", { { "Get to " .. c.title:gsub(" needs backup", ""), c.near < 50 }, { "Help them out", false } }
	end,
	alarm = function(c)
		return "ATM alarm", { { "Be the first one there", c.near < 45 }, { "Look for somebody with stars", false } }
	end,
	fire = function(c)
		return "Put out the fire", { { "Bring Engine 18, it makes the hose stronger", rides("Engine") }, { "Park close to the fire", c.near < 70 }, { "Take out the hose", holds("Hose") }, { "Hold to spray until it's out", false } }
	end,
	medical = function(c)
		return "Help the patient", { { "Drive there", c.near < 70 }, { "Walk up and hold Treat", false }, { "Medic, Dune, Nomad or Warden: drive them to the hospital", false } }
	end,
	lost = function(c)
		return "Find the hiker", { { "Take the Dune, it's made for sand", rides("Dune", "Nomad") }, { "Search inside the circle", c.near < 60 }, { "Walk up and hold Treat", false }, { "Drive them to the clinic", false } }
	end,
	supply = function(c)
		return "Fetch the air drop", { { "Take the Nomad for 40% more", rides("Nomad") }, { "Park next to the crate", c.near < 50 }, { "Hold Load it", false }, { "Deliver it", false } }
	end,
	repair = function(c)
		return "Fix it", { { "Bring the Lifter for 25% more", rides("Lifter") or c.near < 60 }, { "Walk up and hold Fix it", false }, { "No mistakes pays 10% extra", false } }
	end,
	tow = function(c)
		return "Haul the wreck", { { "Take the Hauler", rides("Hauler") }, { "Back up to the wreck", c.near < 40 }, { "Hold Hook up", false }, { "Bring it to the yard", false } }
	end,
}

local function duty(): (string, { any })
	local g = Gps.goal()
	local job = State.job
	local team = State.team()
	local heat = State.heat()
	if heat > 0 then
		return heat .. (heat == 1 and " star" or " stars"), {
			{ "Get out of sight", not me:GetAttribute("Seen") }, { "Keep out of their circle", not me:GetAttribute("Close") }, { "Or drive into a respray shop", false },
			job and { "Then " .. job.title:lower(), false } or nil,
		}
	end
	if job and job.kind == "mission" then
		local m = Story[job.mission]
		local list = {}
		for i = math.clamp(job.stage - 1, 1, math.max(1, #m.stages - 3)), #m.stages do
			table.insert(list, { m.stages[i].text, i < job.stage })
		end
		return m.name, list
	end
	if job then
		return job.title, { { "Drive to " .. job.place, false }, { "Stop there", false } }
	end
	if g and g.call then
		local c = table.clone(g.call)
		local pos = State.position()
		c.near = pos and Util.dist2(pos, V3(c.x, 0, c.z)) or 999
		local f = guide[c.radius and "lost" or c.kind]
		if f then
			return f(c)
		end
	end
	if team == "Street" then
		if g and g.pos and (State.data.tut or 9) < 5 then
			return g.title, { { g.detail, false } }
		end
		return "Make some money", { { "Pick a car from the Hot List", State.waypoint ~= nil }, { "Boost it", false }, { "Lose the cops", false }, { "Deliver it for cash and a blueprint", false } }
	end
	return "On duty", { { "Get a vehicle", out() }, { "Wait for a call, they come to this phone", false } }
end

-- -------------------------------------------------------------- pieces

-- the color every icon stands on
local tint: { [string]: Color3 } = {
	Hot = C.orange, Missions = C.violet, Today = C.blue, Garage = C.cyan, Jobs = C.good, Mechanic = rgb(92, 112, 158), Mastery = rgb(214, 128, 24), LayLow = C.pink, Kit = rgb(28, 176, 150), Map = rgb(70, 178, 74),
	Teams = rgb(66, 92, 220), Shop = rgb(236, 60, 176), More = rgb(82, 94, 134), Radio = rgb(128, 74, 226), Dispatch = rgb(196, 84, 30), Backup = C.red, Messages = rgb(30, 150, 210), Wheel = C.cyan,
	Check = rgb(24, 116, 70), Lock = rgb(66, 74, 106), Alert = rgb(150, 96, 12), Cuffs = rgb(66, 92, 220), Medic = C.red, Truck = rgb(196, 140, 20), Signal = rgb(82, 94, 134), Parcel = rgb(176, 110, 50), Atm = rgb(30, 130, 190),
	Race = rgb(66, 92, 220), Cash = C.good, Print = C.blue, Star = rgb(196, 110, 20), Target = C.red, Gold = rgb(196, 110, 20), Silver = rgb(82, 104, 150), Bronze = rgb(150, 84, 40), Nitro = C.cyan, Phone = C.violet,
}
local function rowButton(parent: Instance, icon: string, big: string, small: string, action: string?, fn: (() -> ())?, order: number?): Frame
	local f = Ui.card(parent, { Size = UDim2.new(1, -6, 0, 62), LayoutOrder = order or 0 })
	Ui.tile(icon, tint[icon] or C.soft, 44, { Position = UDim2.fromOffset(8, 9), Parent = f })
	Ui.label(big, 15, { FontFace = Ui.head, Position = UDim2.fromOffset(60, 7), Size = UDim2.new(1, action and -136 or -68, 0, 20), Snug = true, Parent = f })
	Ui.label(small, 13, { TextColor3 = C.dim, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(60, 27), Size = UDim2.new(1, action and -136 or -68, 0, 30), TextTruncate = Enum.TextTruncate.AtEnd, Parent = f })
	if action then
		Ui.button(action, { Size = UDim2.fromOffset(64, 40), Position = UDim2.new(1, -8, 0.5, -2), AnchorPoint = Vector2.new(1, 0.5), TextSize = 15, Parent = f }, fn)
	end
	return f
end
local function empty(parent: Instance, text: string)
	Ui.label(text, 15, mid({ TextColor3 = C.dim, TextWrapped = true, Size = UDim2.new(1, -6, 0, 60), LayoutOrder = 999, Parent = parent }))
end

-- ---------------------------------------------------------------- apps

local checks: { any } = {}
local dutyTitle: TextLabel
local function drawDuty()
	local name, list = duty()
	if peek then
		-- the one thing to do now, readable without pulling the phone up
		local step = nil
		for _, q in list do
			if q and q[2] ~= true then
				step = q[1]
				break
			end
		end
		peek.Step.Text = step and #step < 36 and step or name
		peek.Step.TextColor3 = Teams.list[State.team()].color
	end
	if page ~= "home" or not dutyTitle or not dutyTitle.Parent then
		return
	end
	dutyTitle.Text = string.upper(name)
	local nowAt = nil
	local color = Teams.list[State.team()].color
	for i, l in checks do
		local q = list[i]
		l.row.Visible = q ~= nil
		if q then
			local done = q[2] == true
			nowAt = nowAt or not done and i or nil
			local now = i == nowAt
			l.text.Text = q[1]
			l.text.TextColor3 = done and C.good or now and C.text or C.dim
			l.text.FontFace = now and Ui.bodyBold or Ui.body
			local mark = done and "check" or now and "skip" or "dot"
			if l.mark ~= mark then
				l.mark = mark
				Ui.setIcon(l.icon, mark)
				l.icon.Size = UDim2.fromOffset(mark == "dot" and 8 or 16, mark == "dot" and 8 or 16)
			end
			l.icon.ImageColor3 = done and C.good or now and color or C.soft
		end
	end
end

-- { icon, name, page or function, key, red dot }. The second list stands in the dock at the bottom
local function apps(): ({ any }, { any })
	local list
	if State.team() == "Street" then
		list = {
			{ "Hot", "Hot List", Hud.open.hot, "T", "hot" }, { "Missions", "Missions", "story" }, { "Today", "Today", "today" }, { "Garage", "Garage", Hud.open.cars, "G", "cars" }, { "Jobs", "Jobs", "jobs" }, { "Mechanic", "Mechanic", "fix" }, { "Mastery", "Mastery", "mastery" }, { "LayLow", "Lay low", "low" }, { "Kit", "My kit", "kit" }, { "Map", "Map", Hud.open.map, "M", "map" },
		}
	else
		list = {
			{ "Dispatch", "Dispatch", "calls" }, { "Wheel", "Vehicles", Hud.open.cars, "G", "cars" }, { "Backup", "Backup", "backup" }, { "Kit", "My kit", "kit" }, { "Map", "Map", Hud.open.map, "M", "map" }, { "Messages", "Messages", "chat" },
		}
	end
	return list, { { "Teams", "Teams", Hud.open.team, "K", "team" }, { "Shop", "Shop", Hud.open.shop, "B", "shop" }, { "More", "More", Hud.open.more, "N", "more" }, { "Radio", "Radio", "radio" } }
end

local function app(parent: Instance, i: number, a: any)
	local color = tint[a[1]] or C.soft
	local b = new("TextButton", { Name = a[2], Text = "", AutoButtonColor = false, LayoutOrder = i, Parent = parent })
	local tile = Ui.tile(a[1], color, 54, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 2), Parent = b })
	Ui.lip(Ui.dark(color, 0.5), 3).Parent = tile
	local k = new("UIScale", { Parent = tile })
	Ui.label(a[2], 12, mid({ FontFace = Ui.bodyBold, Edge = true, Size = UDim2.new(1, 8, 0, 15), Position = UDim2.new(0, -4, 0, 60), Parent = b }))
	if a[4] and not Ui.isTouch() then
		Ui.label(a[4], 11, { FontFace = Ui.head, Edge = true, Size = UDim2.fromOffset(14, 13), Position = UDim2.fromOffset(6, 3), ZIndex = 3, Parent = tile })
	end
	if a[5] and Hud.dots[a[5]] then
		new("Frame", { BackgroundColor3 = C.red, Size = UDim2.fromOffset(17, 17), Position = UDim2.new(1, -11, 0, -5), ZIndex = 4, Parent = tile }, { Ui.corner(9), Ui.stroke(rgb(255, 255, 255), 2) })
	end
	b.MouseEnter:Connect(function()
		Ui.tween(k, { Scale = 1.08 })
	end)
	b.MouseLeave:Connect(function()
		Ui.tween(k, { Scale = 1 })
	end)
	b.Activated:Connect(function()
		Audio.play("click")
		k.Scale = 0.9
		Ui.tween(k, { Scale = 1 }, Ui.pop)
		if type(a[3]) == "string" then
			Phone.page(a[3])
		elseif a[3] then
			Phone.close()
			a[3]()
		end
	end)
end

pages.home = {
	title = "",
	draw = function(f)
		local color = Teams.list[State.team()].color
		local touch = Ui.isTouch()
		local lines = touch and 3 or 4
		local high = 34 + lines * 28
		local card = new("Frame", { BackgroundColor3 = rgb(10, 12, 24), BackgroundTransparency = 0.18, Size = UDim2.new(1, 0, 0, high), Parent = f }, { Ui.corner(18), Ui.stroke(color, 2, 0.1) })
		dutyTitle = Ui.label("", 15, { FontFace = Ui.title, TextColor3 = color, Edge = true, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(1, -28, 0, 24), Snug = true, Parent = card })
		checks = {}
		for i = 1, lines do
			local row = new("Frame", { Position = UDim2.fromOffset(12, 2 + i * 28), Size = UDim2.new(1, -20, 0, 27), Parent = card })
			checks[i] = { row = row, icon = Ui.icon("dot", 8, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(8, 14), Parent = row }), text = Ui.label("", 14, { Position = UDim2.fromOffset(24, 0), Size = UDim2.new(1, -24, 1, 0), TextWrapped = true, Parent = row }) }
		end
		drawDuty()
		local list, dock = apps()
		local grid = new("Frame", { Name = "Apps", Size = UDim2.new(1, 0, 1, -high - 92), Position = UDim2.fromOffset(0, high + 9), Parent = f }, { new("UIGridLayout", { CellSize = UDim2.new(touch and 1 / 5 or 1 / 4, 0, 0, 77), CellPadding = UDim2.new(), SortOrder = Enum.SortOrder.LayoutOrder }) })
		for i, a in list do
			app(grid, i, a)
		end
		local bar = new("Frame", { Name = "Dock", BackgroundColor3 = rgb(255, 255, 255), BackgroundTransparency = 0.86, Size = UDim2.new(1, 12, 0, 82), Position = UDim2.new(0, -6, 1, 3), AnchorPoint = Vector2.new(0, 1), Parent = f }, { Ui.corner(24), Ui.stroke(rgb(255, 255, 255), 1, 0.75), new("UIGridLayout", { CellSize = UDim2.new(1 / 4, 0, 0, 77), CellPadding = UDim2.new(), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center }) })
		for i, a in dock do
			app(bar, i, a)
		end
	end,
}

-- the whole story: what is done, what is next, and every old mission to play again for a better medal
pages.story = {
	title = "MISSIONS",
	draw = function(f)
		local s = Ui.scroll(f)
		Ui.list(8).Parent = s
		local story = State.data.story or { at = 0, medals = {} }
		if me:GetAttribute("Mission") then
			rowButton(s, "Missions", "On a mission", "Leave it and come back later", "QUIT", function()
				Phone.close()
				Net.send("MissionQuit")
			end, 0)
		end
		if (State.data.tut or 0) < 5 then
			empty(s, "Marlow wants to see how you drive first. Follow the arrows.")
			return
		end
		for i, m in Story.list do
			local medal = story.medals[m.id]
			if i <= story.at + 1 then
				local text = medal and Story.medals[medal] .. "  " .. Util.lap(story.times[m.id] or 0) or m.from .. ", " .. m.place
				rowButton(s, medal and ({ "Gold", "Silver", "Bronze" })[medal] or "Missions", i .. ". " .. m.name, text, medal and "AGAIN" or "GO", function()
					Phone.close()
					Hud.pickMission(m)
					Hud.toast("Follow the arrows to " .. m.place, "good")
				end, i)
			else
				rowButton(s, "Lock", i .. ". ???", "Finish the one before", nil, nil, i)
			end
		end
	end,
}

-- three goals, new ones every day
pages.today = {
	title = "TODAY",
	draw = function(f)
		local s = Ui.scroll(f)
		Ui.list(8).Parent = s
		local t = State.data.today or { day = 0, n = {}, got = 0 }
		local day = Goals.today()
		for i, g in Goals.of(day) do
			local n = t.day == day and t.n[g.id] or 0
			local done = n >= g.n
			rowButton(s, done and "Check" or g.icon, g.text, done and "Done. +" .. Util.short(Goals.pay) or Util.commas(n) .. " of " .. Util.commas(g.n) .. "   +" .. Util.short(Goals.pay), nil, nil, i)
		end
		local left = (day + 1) * 86400 - os.time()
		empty(s, "All three: +" .. Util.short(Goals.allPay) .. " on top.\nNew goals in " .. left // 3600 .. "h " .. left % 3600 // 60 .. "m.")
	end,
}

pages.calls = {
	title = "DISPATCH",
	draw = function(f)
		local s = Ui.scroll(f)
		Ui.list(7).Parent = s
		local n = 0
		for _, c in State.calls do
			if c.state == "open" then
				n += 1
				local at = V3(c.x, c.y, c.z)
				rowButton(s, Gps.icon(c.kind), c.title, Util.short(c.pay) .. "  " .. yards(at) .. "  " .. c.detail, Gps.picked == c.id and "ON IT" or "GO", function()
					Gps.picked = c.id
					State.set("waypoint", nil)
					Audio.play("click")
					Phone.page("home")
				end)
			end
		end
		if n == 0 then
			empty(s, "All quiet. New calls show up here by themselves.")
		end
	end,
}

pages.backup = {
	title = "BACKUP",
	draw = function(f)
		local n = 0
		for _, p in Players:GetPlayers() do
			if p ~= me and p:GetAttribute("Team") == State.team() then
				n += 1
			end
		end
		Ui.label(n == 0 and "Nobody else is on duty right now." or n .. (n == 1 and " teammate is" or " teammates are") .. " on duty.", 16, mid({ FontFace = Ui.bodyBold, TextWrapped = true, Position = UDim2.fromOffset(0, 124), Size = UDim2.new(1, 0, 0, 44), Parent = f }))
		Ui.icon("Backup", 120, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Parent = f })
		local b = Ui.button("CALL BACKUP", { Color = C.red, Size = UDim2.new(1, 0, 0, 62), Position = UDim2.fromOffset(0, 178), TextSize = 21, Parent = f }, function()
			local ok, why = Net.ask("Backup")
			Hud.toast(ok and "They're on their way." or why or "Not right now.", ok and "good" or "warn")
		end)
		Ui.enable(b, n > 0)
		Ui.label("They see where you are for 75 seconds and get paid for showing up.", 14, mid({ TextColor3 = C.dim, TextWrapped = true, Position = UDim2.fromOffset(0, 250), Size = UDim2.new(1, 0, 0, 50), Parent = f }))
	end,
}

pages.kit = {
	title = "MY KIT",
	draw = function(f)
		local team, mine = Teams.list[State.team()], level()
		local s = Ui.scroll(f)
		Ui.list(6).Parent = s
		Ui.label(team.name .. ", level " .. mine, 16, { FontFace = Ui.head, TextColor3 = team.color, Parent = s })
		for i, g in team.gear do
			local info = Gear.list[g[1]]
			local got = mine >= g[2]
			local r = rowButton(s, got and "Check" or "Lock", info.name, got and info.text or "Level " .. g[2], nil, nil, i)
			r.Tile.BackgroundTransparency = got and 0 or 0.4
		end
		if State.team() == "Street" then
			for i, id in Gear.shop do
				local info = Gear.list[id]
				local got = State.data.guns[id]
				rowButton(s, got and "Check" or "Target", info.name, got and info.text or Util.short(info.price) .. " at The Loadout, level " .. info.level, nil, nil, 20 + i)
			end
		end
		for i, u in team.unlocks do
			if u[1] > mine then
				rowButton(s, "Star", "Level " .. u[1], u[2], nil, nil, 40 + i)
			end
		end
	end,
}

pages.jobs = {
	title = "JOBS",
	draw = function(f)
		local s = Ui.scroll(f)
		Ui.list(7).Parent = s
		rowButton(s, "Hot", "Hot List", "Boost cars. The real money", "OPEN", function()
			Phone.close()
			Hud.open.hot()
		end)
		rowButton(s, "Parcel", "Courier run", "Five parcels against the clock", "START", function()
			local ok, why = Net.ask("Courier")
			if ok then
				Phone.page("home")
			else
				Hud.toast(why or "Not right now.", "warn")
			end
		end)
		local _, at = nearest(Spots.atm, row)
		if at then
			rowButton(s, "Atm", "Crack an ATM", "Nearest one: " .. yards(at) .. ". Two stars", "GO", function()
				go(at, "Get out, walk up to it and hold Crack it.")
				Phone.page("home")
			end)
		end
		for _, r in Races.list do
			local rec = State.data.medals[r.id]
			rowButton(s, "Race", r.name, rec and "Best " .. Util.lap(rec.best) or r.blurb, "GO", function()
				go(V3(r.x, r.y, r.z), "Drive into the start of the race.")
				Phone.page("home")
			end)
		end
	end,
}

-- your own car, when it is out
local function myCar(): Model?
	for _, m in workspace.Vehicles:GetChildren() do
		if m:GetAttribute("OwnerId") == me.UserId and m:GetAttribute("Kind") == "own" then
			return m
		end
	end
	return nil
end

pages.fix = {
	title = "MECHANIC",
	draw = function(f)
		local m = myCar()
		if not m then
			empty(f, "Bring out one of your own cars first.")
			return
		end
		local hp = m:GetAttribute("Hp") or 100
		local card = Ui.card(f, { Size = UDim2.new(1, 0, 0, 104) })
		Ui.icon("Repair", 58, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 6), Parent = card })
		Ui.label(m:GetAttribute("Title"), 17, { FontFace = Ui.head, Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -90, 0, 26), Snug = true, Parent = card })
		Ui.label(hp <= 0 and "Wrecked. It only limps." or hp < 60 and "Hurt. The engine is losing power." or hp < 99.5 and "A few scratches." or "Runs like new.", 14, { TextColor3 = C.dim, Position = UDim2.fromOffset(14, 38), Size = UDim2.new(1, -28, 0, 20), Parent = card })
		local _, set = Ui.bar(card, { Size = UDim2.new(1, -28, 0, 12), Position = UDim2.fromOffset(14, 72), Color = hp < 40 and C.red or hp < 75 and C.amber or C.good })
		set(hp / 100)
		local need = hp < 99.5 or m:GetAttribute("Dents") ~= nil
		local cost = me:GetAttribute("PassValet") and 0 or math.max(100, Perks.repair(m:GetAttribute("CarId"), hp))
		local b
		b = Ui.button(not need and "NOTHING TO FIX" or cost == 0 and "FIX IT, FREE" or "FIX IT  " .. Util.short(cost), { Size = UDim2.new(1, 0, 0, 56), Position = UDim2.fromOffset(0, 116), TextSize = 18, Parent = f }, function()
			Ui.enable(b, false, "ON IT...")
			local ok, why = Net.ask("Repair")
			if ok then
				Hud.toast("Good as new.", "good")
			else
				Hud.toast(why or "Not right now.", "warn")
			end
			if isOpen and page == "fix" then
				Phone.page("fix")
			end
		end)
		Ui.enable(b, need)
		Ui.label("Free ways: drive into your garage, or meet somebody from County Works.", 14, mid({ TextColor3 = C.dim, TextWrapped = true, Position = UDim2.fromOffset(0, 182), Size = UDim2.new(1, 0, 0, 44), Parent = f }))
	end,
}

pages.mastery = {
	title = "CAR MASTERY",
	draw = function(f)
		local s = Ui.scroll(f)
		Ui.list(7).Parent = s
		local seen, list = {}, {}
		for _, car in State.data.cars do
			if not seen[car.id] then
				seen[car.id] = true
				table.insert(list, car.id)
			end
		end
		local points = State.data.mastery or {}
		table.sort(list, function(a, b)
			return (points[a] or 0) > (points[b] or 0)
		end)
		for i, id in list do
			local level, have, need = Mastery.level(points[id])
			local card = Ui.card(s, { Size = UDim2.new(1, -8, 0, 70), LayoutOrder = i })
			Ui.label(Cars.get(id).full, 15, { FontFace = Ui.head, Position = UDim2.fromOffset(12, 7), Size = UDim2.new(1, -96, 0, 22), Snug = true, Parent = card })
			Ui.chip("LV " .. level, C.gold, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 7), TextSize = 12, Parent = card })
			local r = Mastery.rewards[level + 1]
			local cash = r and Mastery.cash(id, level + 1) or 0
			local what = level >= Mastery.Max and "Mastered" or "Next: " .. (cash > 0 and Util.short(cash) or "") .. (cash > 0 and r.text and " and " or "") .. (r.text or "")
			Ui.label(what, 13, { TextColor3 = C.dim, Position = UDim2.fromOffset(12, 30), Size = UDim2.new(1, -24, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd, Parent = card })
			local _, set = Ui.bar(card, { Size = UDim2.new(1, -24, 0, 9), Position = UDim2.fromOffset(12, 52) })
			set(level >= Mastery.Max and 1 or have / need)
		end
		for i, brand in Cars.brands do
			local have, all = Mastery.set(State.data, brand)
			if all > 0 then
				rowButton(s, have >= all and "Check" or "Garage", brand .. " set: " .. have .. " of " .. all, "Own them all: 25% more rent for them", nil, nil, 100 + i)
			end
		end
		empty(s, "Drive, drift, jump, race and win events in your own cars.")
	end,
}

pages.radio = {
	title = "RADIO",
	draw = function(f)
		local on = State.setting("music", true)
		local now = on and Radio.station() or nil
		local card = Ui.card(f, { Size = UDim2.new(1, 0, 0, 92), Accent = now and now.color or C.line })
		Ui.icon("Radio", 74, { Position = UDim2.fromOffset(6, 7), ImageTransparency = now and 0 or 0.5, Parent = card })
		Ui.label(now and now.name or "RADIO OFF", 19, { FontFace = Ui.title, Edge = true, TextColor3 = now and now.color or C.dim, Position = UDim2.fromOffset(86, 12), Size = UDim2.new(1, -94, 0, 26), Snug = true, Parent = card })
		Ui.label(now and Radio.song() or "Nothing but the engine", 14, { FontFace = Ui.bodyBold, Position = UDim2.fromOffset(86, 38), Size = UDim2.new(1, -94, 0, 20), Snug = true, Parent = card })
		Ui.label(now and now.about or "", 12, { TextColor3 = C.dim, Position = UDim2.fromOffset(86, 59), Size = UDim2.new(1, -94, 0, 18), Snug = true, Parent = card })
		for i, st in Stations.list do
			Ui.button(st.name, { Size = UDim2.new(1, 0, 0, 46), Position = UDim2.fromOffset(0, 102 + (i - 1) * 53), Color = now == st and st.color or C.soft, TextSize = 18, Parent = f }, function()
				if not on then
					State.data.settings.music = true
					Net.send("Setting", "music", true)
				end
				Radio.pick(st.id)
				Phone.page("radio")
			end)
		end
		Ui.enable(Ui.button("NEXT SONG", { Size = UDim2.new(0.6, -4, 0, 48), Position = UDim2.fromOffset(0, 318), Color = C.pink, Icon = "skip", IconSize = 0.6, TextSize = 16, Parent = f }, Radio.skip), now ~= nil)
		Ui.enable(Ui.button("OFF", { Size = UDim2.new(0.4, -4, 0, 48), Position = UDim2.new(0.6, 4, 0, 318), Color = C.red, Icon = "power", IconSize = 0.6, TextSize = 16, Parent = f }, function()
			Radio.pick("off")
			Phone.page("radio")
		end), now ~= nil)
	end,
}

pages.low = {
	title = "LAY LOW",
	draw = function(f)
		local s = Ui.scroll(f)
		Ui.list(7).Parent = s
		local list = table.clone(Map.Resprays)
		local pos = State.position() or V3()
		table.sort(list, function(a, b)
			return Util.dist2(V3(a.x, 0, a.z), pos) < Util.dist2(V3(b.x, 0, b.z), pos)
		end)
		for _, r in list do
			local at = V3(r.x, r.y, r.z)
			rowButton(s, "LayLow", r.name, yards(at) .. ". Drive in, stars gone", "GO", function()
				go(at, r.name .. " it is.")
				Phone.page("home")
			end)
		end
		empty(s, "Cops lose you when they can't see you: tunnels, garages, alleys, smoke.")
	end,
}

local messages = {} :: { any }
pages.chat = {
	title = "MESSAGES",
	draw = function(f)
		local s = Ui.scroll(f)
		Ui.list(7).Parent = s
		for i = #messages, math.max(1, #messages - 14), -1 do
			rowButton(s, messages[i].icon, messages[i].from, messages[i].text)
		end
		if #messages == 0 then
			empty(s, "Nothing yet.")
		end
	end,
}

-- --------------------------------------------------------- open, close

function Phone.page(name: string)
	page = name
	Ui.accent = Teams.list[State.team()].color
	screen:ClearAllChildren()
	local p = pages[name]
	title.Text = name == "home" and string.upper(Teams.list[State.team()].name) or p.title
	body.Back.Visible = isOpen and name ~= "home"
	Ui.tween(body.Night, { BackgroundTransparency = name == "home" and 0.62 or 0.2 })
	p.draw(screen)
end

local PEEK = 74 -- how much of it sticks out of the pocket
local slide = TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
-- where the phone is: pulled up, or in the pocket at the bottom of the screen
local function spot(): UDim2
	if Ui.isTouch() then
		body.Size, body.AnchorPoint = UDim2.fromOffset(420, 486), Vector2.new(0.5, 0)
		return isOpen and UDim2.new(0.5, 0, 0, 44) or UDim2.new(0.5, 0, 1, 40)
	end
	body.Size, body.AnchorPoint = UDim2.fromOffset(316, 580), Vector2.new(1, 0)
	-- next to the dashboard while driving
	local x = State.inside() and -262 or -20
	return UDim2.new(1, x, 1, isOpen and -604 or -PEEK)
end

local function show()
	local up = isOpen
	peek.Visible = not up
	screen.Visible = up
	body.Shut.Visible = up
	body.Back.Visible = up and page ~= "home"
	title.Visible = up
end

function Phone.open()
	if not State.ready then
		return
	end
	if Ui.isOpen() then
		Ui.close()
	end
	isOpen = true
	Phone.page("home")
	show()
	Ui.tween(body, { Position = spot() }, slide)
	Hud.dot("phone", false)
end
function Phone.close()
	if not isOpen then
		return
	end
	isOpen = false
	show()
	Ui.tween(body, { Position = spot() }, slide)
end
function Phone.toggle()
	if isOpen then
		Phone.close()
	else
		Phone.open()
	end
end

-- ------------------------------------------------------------ messages

local lastPop = 0
-- A small message that slides in, with a button to act on it
local function message(icon: string, from: string, text: string, action: (() -> ())?)
	table.insert(messages, { icon = icon, from = from, text = text })
	if #messages > 30 then
		table.remove(messages, 1)
	end
	if isOpen or not State.setting("alerts", true) or os.clock() - lastPop < 7 then
		Hud.dot("phone", not isOpen)
		return
	end
	lastPop = os.clock()
	local touch = Ui.isTouch()
	local at = touch and UDim2.new(0.5, 40, 0, 6) or UDim2.new(1, -20, 0, 70)
	local color = Teams.list[State.team()].color
	local f = new("Frame", { BackgroundColor3 = rgb(255, 255, 255), Size = UDim2.fromOffset(350, 74), AnchorPoint = touch and Vector2.new(0.5, 0) or Vector2.new(1, 0), Position = at + UDim2.fromOffset(touch and 0 or 390, touch and -96 or 0), Parent = gui }, { Ui.corner(18), Ui.shade("window"), Ui.stroke(color, 2, 0.05), Ui.glow(color, 18, 0.5) })
	Ui.tile(icon, tint[icon] or C.soft, 52, { Position = UDim2.fromOffset(11, 11), Parent = f })
	Ui.label(from, 14, { FontFace = Ui.head, TextColor3 = color, Position = UDim2.fromOffset(74, 9), Size = UDim2.new(1, -150, 0, 20), Parent = f })
	Ui.label(text, 14, { Position = UDim2.fromOffset(74, 30), Size = UDim2.new(1, action and -148 or -84, 0, 36), TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, TextYAlignment = Enum.TextYAlignment.Top, Parent = f })
	local function gone()
		if f.Parent then
			Ui.tween(f, { Position = at + UDim2.fromOffset(touch and 0 or 390, touch and -96 or 0) })
			task.wait(0.2)
			f:Destroy()
		end
	end
	if action then
		Ui.button("GO", { Size = UDim2.fromOffset(58, 44), Position = UDim2.new(1, -11, 0.5, -2), AnchorPoint = Vector2.new(1, 0.5), Parent = f }, function()
			action()
			gone()
		end)
	end
	Ui.tween(f, { Position = at }, Ui.pop)
	Audio.play("message")
	task.delay(6.5, gone)
end
Phone.message = message

local known: { [any]: boolean } = {}
local lastTip = 0
local function onCalls(list)
	for _, c in list do
		if not known[c.id] then
			known[c.id] = true
			if c.state == "open" then
				message(Gps.icon(c.kind), "DISPATCH", c.title .. ", " .. c.detail:gsub("%.$", "") .. ". " .. Util.short(c.pay), function()
					Gps.picked = c.id
					State.set("waypoint", nil)
				end)
			end
		end
	end
end

local function onHot(list)
	if State.team() ~= "Street" or not State.ready or (State.data.tut or 9) < 5 then
		return
	end
	local max = Teams.tier(level())
	local best = nil
	for _, e in list do
		local key = "hot" .. tostring(e.id or e.car .. e.x)
		if not known[key] then
			known[key] = true
			if e.state == "listed" and not e.only and e.tier <= max and (not best or e.pay > best.pay) then
				best = e
			end
		end
	end
	if best and os.clock() - lastTip > 100 and not State.job and State.heat() == 0 then
		lastTip = os.clock()
		message("Hot", "MARLOW", Cars.get(best.car).name .. " at " .. best.name .. ". " .. Util.short(best.pay) .. " if you bring it", function()
			State.set("waypoint", V3(best.x, best.y, best.z))
		end)
	end
end

function Phone.start()
	gui = Ui.screen("Phone", 12)
	-- a dark metal frame with a shiny edge, two keys at the side, and the county at night as wallpaper
	body = new("Frame", { Name = "Phone", BackgroundColor3 = rgb(9, 10, 18), Active = true, Parent = gui }, { Ui.corner(40) })
	local rim = Ui.stroke(rgb(255, 255, 255), 4)
	new("UIGradient", { Rotation = 65, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(196, 206, 230)), ColorSequenceKeypoint.new(0.25, rgb(74, 82, 112)), ColorSequenceKeypoint.new(0.6, rgb(50, 56, 82)), ColorSequenceKeypoint.new(1, rgb(150, 160, 192)) }), Parent = rim })
	rim.Parent = body
	Ui.glow(rgb(0, 0, 0), 26, 0.4).Parent = body
	for _, q in { { 1, 5, 120, 58 }, { 0, -5, 104, 34 }, { 0, -5, 148, 34 } } do
		new("Frame", { BackgroundColor3 = rgb(96, 106, 138), Size = UDim2.fromOffset(5, q[4]), Position = UDim2.new(q[1], q[2], 0, q[3]), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 0, Parent = body }, { Ui.corner(2) })
	end
	local wall = new("ImageLabel", { Name = "Wall", Image = Art.wall, ScaleType = Enum.ScaleType.Crop, Size = UDim2.new(1, -16, 1, -16), Position = UDim2.fromOffset(8, 8), Parent = body }, { Ui.corner(32) })
	wall.BackgroundColor3, wall.BackgroundTransparency = rgb(18, 16, 40), 0
	new("Frame", { Name = "Night", BackgroundColor3 = rgb(8, 8, 22), BackgroundTransparency = 0.62, Size = UDim2.new(1, -16, 1, -16), Position = UDim2.fromOffset(8, 8), Parent = body }, { Ui.corner(32) })
	new("Frame", { BackgroundColor3 = rgb(0, 0, 0), Size = UDim2.fromOffset(86, 19), Position = UDim2.new(0.5, 0, 0, 15), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 3, Parent = body }, { Ui.corner(10) })
	clock = Ui.label("", 14, { FontFace = Ui.head, Edge = true, Position = UDim2.fromOffset(30, 14), Size = UDim2.fromOffset(60, 20), ZIndex = 3, Parent = body })
	for i = 1, 4 do
		new("Frame", { BackgroundColor3 = rgb(255, 255, 255), Size = UDim2.fromOffset(3, 2 + i * 2.4), Position = UDim2.new(1, -72 + i * 5, 0, 30), AnchorPoint = Vector2.new(0, 1), ZIndex = 3, Parent = body }, { Ui.corner(1) })
	end
	new("Frame", { BackgroundColor3 = rgb(255, 255, 255), Size = UDim2.fromOffset(15, 7), Position = UDim2.new(1, -45, 0, 21), ZIndex = 3, Parent = body }, { Ui.corner(2), new("UIStroke", { Color = rgb(255, 255, 255), Thickness = 1.5, BorderOffset = UDim.new(0, 2) }) })
	title = Ui.label("", 17, mid({ FontFace = Ui.title, Edge = true, Position = UDim2.fromOffset(60, 42), Size = UDim2.new(1, -120, 0, 32), Snug = true, ZIndex = 3, Parent = body }))
	local function small(name: string, symbol: string, props: any, fn)
		props.Name, props.Size, props.Color, props.Corner, props.Lip, props.ZIndex, props.Parent = name, UDim2.fromOffset(38, 32), C.slate, 11, 3, 3, body
		Ui.icon(symbol, 22, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = Ui.button("", props, fn) })
	end
	small("Back", "back", { Position = UDim2.fromOffset(20, 42) }, function()
		Phone.page("home")
	end)
	small("Shut", "x", { Position = UDim2.new(1, -20, 0, 42), AnchorPoint = Vector2.new(1, 0) }, function()
		Phone.close()
	end)
	screen = new("Frame", { Name = "Screen", Size = UDim2.new(1, -40, 1, -106), Position = UDim2.fromOffset(20, 86), ZIndex = 2, Parent = body })
	-- the line at the bottom of every screen: a tap on it puts the phone away
	local home = new("TextButton", { Name = "Line", Text = "", AutoButtonColor = false, BackgroundColor3 = rgb(255, 255, 255), BackgroundTransparency = 0.25, Size = UDim2.fromOffset(110, 5), Position = UDim2.new(0.5, 0, 1, -15), AnchorPoint = Vector2.new(0.5, 1), ZIndex = 3, Selectable = false, Parent = body }, { Ui.corner(3) })
	home.Activated:Connect(function()
		Phone.close()
	end)
	Hud.open.phone = Phone.toggle
	-- what is visible while it is in the pocket. The whole strip is a button
	peek = new("TextButton", { Name = "Peek", Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 0, PEEK), ZIndex = 4, Parent = body })
	Ui.label("", 16, { Name = "Step", FontFace = Ui.bodyBold, Edge = true, Position = UDim2.fromOffset(28, 36), Size = UDim2.new(1, -96, 0, 26), Snug = true, Parent = peek })
	Ui.key("P", 14, { Position = UDim2.new(1, -56, 0, 36), Parent = peek })
	local dot = new("Frame", { Name = "Dot", BackgroundColor3 = C.red, Size = UDim2.fromOffset(16, 16), Position = UDim2.new(1, -40, 0, 29), Visible = false, ZIndex = 4, Parent = peek }, { Ui.corner(8), Ui.stroke(rgb(255, 255, 255), 2) })
	peek.Activated:Connect(Phone.open)
	State.on("dots", function()
		dot.Visible = next(Hud.dots) ~= nil
	end)
	show()
	body.Position = spot()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		body.Position = spot()
	end)

	UserInputService.InputBegan:Connect(function(i, used)
		if used or UserInputService:GetFocusedTextBox() then
			return
		end
		if i.KeyCode == Enum.KeyCode.P then
			Phone.toggle()
		end
	end)
	State.on("calls", function(list)
		onCalls(list)
		if isOpen and page == "calls" then
			Phone.page("calls")
		end
	end)
	State.on("hot", onHot)
	State.on("song", function()
		if isOpen and page == "radio" then
			Phone.page("radio")
		end
	end)
	State.on("team", function()
		known = {}
		if isOpen then
			Phone.page("home")
		end
	end)
	for _, k in { "driving", "riding" } do
		State.on(k, function()
			Ui.tween(body, { Position = spot() }, slide)
		end)
	end
	-- a big panel takes the place of the phone
	task.spawn(function()
		while true do
			task.wait(0.3)
			if isOpen and Ui.isOpen() then
				Phone.close()
			end
			if State.ready then
				local t = Lighting.ClockTime
				clock.Text = string.format("%d:%02d", math.floor(t), math.floor(t % 1 * 60))
				drawDuty()
			end
		end
	end)
end

return Phone
