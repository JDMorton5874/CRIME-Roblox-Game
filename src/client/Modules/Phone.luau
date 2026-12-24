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
local Story = require(Shared.Story)
local Teams = require(Shared.Teams)
local Goals = require(Shared.Goals)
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

local function rowButton(parent: Instance, icon: string, big: string, small: string, action: string?, fn: (() -> ())?, order: number?): Frame
	local f = new("Frame", { BackgroundColor3 = C.slate, Size = UDim2.new(1, 0, 0, 58), LayoutOrder = order or 0, Parent = parent }, { Ui.corner(10) })
	Ui.label(icon, 22, mid({ Size = UDim2.fromOffset(40, 58), Parent = f }))
	Ui.label(big, 16, { FontFace = Ui.head, Position = UDim2.fromOffset(42, 7), Size = UDim2.new(1, action and -112 or -50, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd, Parent = f })
	Ui.label(small, 13, { TextColor3 = C.dim, Position = UDim2.fromOffset(42, 30), Size = UDim2.new(1, action and -112 or -50, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd, Parent = f })
	if action then
		Ui.button(action, { Size = UDim2.fromOffset(60, 40), Position = UDim2.new(1, -8, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), TextSize = 15, Parent = f }, fn)
	end
	return f
end
local function empty(parent: Instance, text: string)
	Ui.label(text, 15, mid({ TextColor3 = C.dim, TextWrapped = true, Size = UDim2.new(1, 0, 0, 60), Parent = parent }))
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
	for i, l in checks do
		local q = list[i]
		l.Visible = q ~= nil
		if q then
			local done = q[2] == true
			nowAt = nowAt or not done and i or nil
			l.Text = (done and utf8.char(0x2705) or i == nowAt and ">" or utf8.char(0x2022)) .. "  " .. q[1]
			l.TextColor3 = done and C.good or i == nowAt and C.text or C.dim
			l.FontFace = i == nowAt and Ui.bodyBold or Ui.body
		end
	end
end

local function apps(): { any }
	local team = State.team()
	local list
	if team == "Street" then
		list = {
			{ 0x1F525, "Hot List", Hud.open.hot, "T", "hot" }, { 0x1F3AC, "Missions", "story" }, { 0x1F4C5, "Today", "today" }, { 0x1F697, "Garage", Hud.open.cars, "G", "cars" }, { 0x1F4B0, "Jobs", "jobs" }, { 0x1F527, "Mechanic", "fix" }, { 0x1F3C5, "Mastery", "mastery" }, { 0x1F3A8, "Lay low", "low" }, { 0x1F392, "My kit", "kit" }, { 0x1F5FA, "Map", Hud.open.map, "M", "map" },
		}
	else
		list = {
			{ 0x1F4DF, "Dispatch", "calls" }, { 0x1F69A, "Vehicles", Hud.open.cars, "G", "cars" }, { 0x1F198, "Backup", "backup" }, { 0x1F392, "My kit", "kit" }, { 0x1F5FA, "Map", Hud.open.map, "M", "map" }, { 0x1F4AC, "Messages", "chat" },
		}
	end
	for _, q in { { 0x1F46E, "Teams", Hud.open.team, "K", "team" }, { 0x1F48E, "Shop", Hud.open.shop, "B", "shop" }, { 0x1F381, "More", Hud.open.more, "N", "more" }, { 0x1F4FB, "Radio", "radio" } } do
		table.insert(list, q)
	end
	return list
end

pages.home = {
	title = "",
	draw = function(f)
		local card = new("Frame", { BackgroundColor3 = C.slate, Size = UDim2.new(1, 0, 0, 158), Parent = f }, { Ui.corner(12), Ui.stroke(Teams.list[State.team()].color, 2, 0.3) })
		dutyTitle = Ui.label("", 18, { FontFace = Ui.head, TextColor3 = Teams.list[State.team()].color, Position = UDim2.fromOffset(12, 7), Size = UDim2.new(1, -24, 0, 24), TextTruncate = Enum.TextTruncate.AtEnd, Parent = card })
		checks = {}
		for i = 1, 4 do
			checks[i] = Ui.label("", 14, { Position = UDim2.fromOffset(12, 6 + i * 29), Size = UDim2.new(1, -20, 0, 28), TextWrapped = true, Parent = card })
		end
		drawDuty()
		local grid = new("Frame", { Size = UDim2.new(1, 0, 1, -168), Position = UDim2.fromOffset(0, 168), Parent = f })
		new("UIGridLayout", { CellSize = UDim2.new(Ui.isTouch() and 1 / 5 or 1 / 4, -7, 0, 61), CellPadding = UDim2.fromOffset(8, 7), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grid })
		for i, a in apps() do
			local b = Ui.button("", { Name = a[2], Color = C.slate, Corner = 14, LayoutOrder = i, Parent = grid }, function()
				if type(a[3]) == "string" then
					Phone.page(a[3])
				elseif a[3] then
					Phone.close()
					a[3]()
				end
			end)
			Ui.label(utf8.char(a[1]), 25, mid({ Size = UDim2.new(1, 0, 0, 38), Position = UDim2.fromOffset(0, 3), Parent = b }))
			Ui.label(a[2], 12, mid({ Size = UDim2.new(1, 0, 0, 18), Position = UDim2.new(0, 0, 1, -20), Parent = b }))
			if a[4] and not Ui.isTouch() then
				Ui.label(a[4], 12, { FontFace = Ui.head, TextColor3 = C.dim, Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(8, 4), Parent = b })
			end
			if a[5] and Hud.dots[a[5]] then
				new("Frame", { BackgroundColor3 = C.red, Size = UDim2.fromOffset(13, 13), Position = UDim2.new(1, -18, 0, 6), ZIndex = 4, Parent = b }, { Ui.corner(7) })
			end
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
			rowButton(s, utf8.char(0x1F3AC), "On a mission", "Leave it and come back later", "QUIT", function()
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
				rowButton(s, medal and utf8.char(({ 0x1F947, 0x1F948, 0x1F949 })[medal]) or utf8.char(0x2757), i .. ". " .. m.name, text, medal and "AGAIN" or "GO", function()
					Phone.close()
					Hud.pickMission(m)
					Hud.toast("Follow the arrows to " .. m.place, "good")
				end, i)
			else
				rowButton(s, utf8.char(0x1F512), i .. ". ???", "Finish the one before", nil, nil, i)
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
			rowButton(s, utf8.char(done and 0x2705 or g.icon), g.text, done and "Done. +" .. Util.short(Goals.pay) or Util.commas(n) .. " of " .. Util.commas(g.n) .. "   +" .. Util.short(Goals.pay), nil, nil, i)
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
		Ui.label(n == 0 and "Nobody else is on duty right now." or n .. (n == 1 and " teammate is" or " teammates are") .. " on duty.", 16, mid({ TextWrapped = true, Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 50), Parent = f }))
		local b = Ui.button("CALL BACKUP", { Color = Teams.list[State.team()].color, Size = UDim2.new(1, 0, 0, 70), Position = UDim2.fromOffset(0, 110), TextSize = 24, Parent = f }, function()
			local ok, why = Net.ask("Backup")
			Hud.toast(ok and "They're on their way." or why or "Not right now.", ok and "good" or "warn")
		end)
		Ui.enable(b, n > 0)
		Ui.label("They see where you are for 75 seconds and get paid for showing up.", 14, mid({ TextColor3 = C.dim, TextWrapped = true, Position = UDim2.fromOffset(0, 190), Size = UDim2.new(1, 0, 0, 50), Parent = f }))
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
			local r = rowButton(s, got and utf8.char(0x2705) or utf8.char(0x1F512), info.name, got and info.text or "Level " .. g[2], nil, nil, i)
			r.BackgroundTransparency = got and 0 or 0.5
		end
		if State.team() == "Street" then
			for i, id in Gear.shop do
				local info = Gear.list[id]
				local got = State.data.guns[id]
				rowButton(s, got and utf8.char(0x2705) or utf8.char(0x1F52B), info.name, got and info.text or Util.short(info.price) .. " at The Loadout, level " .. info.level, nil, nil, 20 + i)
			end
		end
		for i, u in team.unlocks do
			if u[1] > mine then
				rowButton(s, utf8.char(0x2B50), "Level " .. u[1], u[2], nil, nil, 40 + i)
			end
		end
	end,
}

pages.jobs = {
	title = "JOBS",
	draw = function(f)
		local s = Ui.scroll(f)
		Ui.list(7).Parent = s
		rowButton(s, utf8.char(0x1F525), "Hot List", "Boost cars. The real money", "OPEN", function()
			Phone.close()
			Hud.open.hot()
		end)
		rowButton(s, utf8.char(0x1F4E6), "Courier run", "Five parcels against the clock", "START", function()
			local ok, why = Net.ask("Courier")
			if ok then
				Phone.page("home")
			else
				Hud.toast(why or "Not right now.", "warn")
			end
		end)
		local _, at = nearest(Spots.atm, row)
		if at then
			rowButton(s, utf8.char(0x1F4B5), "Crack an ATM", "Nearest one: " .. yards(at) .. ". Two stars", "GO", function()
				go(at, "Get out, walk up to it and hold Crack it.")
				Phone.page("home")
			end)
		end
		for _, r in Races.list do
			local rec = State.data.medals[r.id]
			rowButton(s, utf8.char(0x1F3C1), r.name, rec and "Best " .. Util.lap(rec.best) or r.blurb, "GO", function()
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
		local card = new("Frame", { BackgroundColor3 = C.slate, Size = UDim2.new(1, 0, 0, 104), Parent = f }, { Ui.corner(14) })
		Ui.label(m:GetAttribute("Title"), 20, { FontFace = Ui.head, Position = UDim2.fromOffset(14, 10), Size = UDim2.new(1, -28, 0, 26), TextTruncate = Enum.TextTruncate.AtEnd, Parent = card })
		Ui.label(hp <= 0 and "Wrecked. It only limps." or hp < 60 and "Hurt. The engine is losing power." or hp < 99.5 and "A few scratches." or "Runs like new.", 14, { TextColor3 = C.dim, Position = UDim2.fromOffset(14, 38), Size = UDim2.new(1, -28, 0, 20), Parent = card })
		local _, set = Ui.bar(card, { Size = UDim2.new(1, -28, 0, 12), Position = UDim2.fromOffset(14, 72), Color = hp < 40 and C.red or hp < 75 and C.amber or C.good })
		set(hp / 100)
		local need = hp < 99.5 or m:GetAttribute("Dents") ~= nil
		local cost = me:GetAttribute("PassValet") and 0 or math.max(100, Perks.repair(m:GetAttribute("CarId"), hp))
		local b
		b = Ui.button(not need and "NOTHING TO FIX" or cost == 0 and "FIX IT, FREE" or "FIX IT  " .. Util.short(cost), { Size = UDim2.new(1, 0, 0, 56), Position = UDim2.fromOffset(0, 116), TextSize = 20, Parent = f }, function()
			Ui.enable(b, false, "ON IT...")
			local ok, why = Net.ask("Repair")
			if ok then
				Audio.play("good")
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
			local card = new("Frame", { BackgroundColor3 = C.slate, Size = UDim2.new(1, -8, 0, 68), LayoutOrder = i, Parent = s }, { Ui.corner(10) })
			Ui.label(Cars.get(id).full, 16, { FontFace = Ui.head, Position = UDim2.fromOffset(12, 6), Size = UDim2.new(1, -90, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd, Parent = card })
			Ui.label("LEVEL " .. level, 15, { FontFace = Ui.head, TextColor3 = C.amber, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -92, 0, 6), Size = UDim2.fromOffset(80, 22), Parent = card })
			local r = Mastery.rewards[level + 1]
			local cash = r and Mastery.cash(id, level + 1) or 0
			local what = level >= Mastery.Max and "Mastered" or "Next: " .. (cash > 0 and Util.short(cash) or "") .. (cash > 0 and r.text and " and " or "") .. (r.text or "")
			Ui.label(what, 13, { TextColor3 = C.dim, Position = UDim2.fromOffset(12, 28), Size = UDim2.new(1, -24, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd, Parent = card })
			local _, set = Ui.bar(card, { Size = UDim2.new(1, -24, 0, 7), Position = UDim2.fromOffset(12, 52) })
			set(level >= Mastery.Max and 1 or have / need)
		end
		for i, brand in Cars.brands do
			local have, all = Mastery.set(State.data, brand)
			if all > 0 then
				rowButton(s, utf8.char(have >= all and 0x2705 or 0x1F9E9), brand .. " set: " .. have .. " of " .. all, "Own them all: 25% more rent for them", nil, nil, 100 + i)
			end
		end
		empty(s, "Drive, drift, jump, race and win events in your own cars.")
	end,
}

pages.radio = {
	title = "RADIO",
	draw = function(f)
		local card = new("Frame", { BackgroundColor3 = C.slate, Size = UDim2.new(1, 0, 0, 170), Parent = f }, { Ui.corner(14) })
		Ui.label(utf8.char(0x1F4FB), 46, mid({ Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 60), Parent = card }))
		local on = State.setting("music", true)
		Ui.label(on and "NOW PLAYING" or "RADIO OFF", 14, mid({ FontFace = Ui.head, TextColor3 = C.dim, Position = UDim2.fromOffset(0, 82), Size = UDim2.new(1, 0, 0, 20), Parent = card }))
		Ui.label(on and Audio.song() or "", 22, mid({ FontFace = Ui.head, Position = UDim2.fromOffset(8, 104), Size = UDim2.new(1, -16, 0, 34), TextTruncate = Enum.TextTruncate.AtEnd, Parent = card }))
		Ui.enable(Ui.button("NEXT SONG", { Size = UDim2.new(1, 0, 0, 56), Position = UDim2.fromOffset(0, 182), TextSize = 20, Parent = f }, function()
			Audio.skip()
		end), on)
		Ui.button(on and "TURN IT OFF" or "TURN IT ON", { Size = UDim2.new(1, 0, 0, 50), Position = UDim2.fromOffset(0, 246), Color = C.soft, Parent = f }, function()
			State.data.settings.music = not on
			Net.send("Setting", "music", not on)
			Phone.page("radio")
		end)
		Ui.label("The list is shuffled. Another car brings another song.", 14, mid({ TextColor3 = C.dim, TextWrapped = true, Position = UDim2.fromOffset(0, 308), Size = UDim2.new(1, 0, 0, 44), Parent = f }))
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
			rowButton(s, utf8.char(0x1F3A8), r.name, yards(at) .. ". Drive in, stars gone", "GO", function()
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
	screen:ClearAllChildren()
	local p = pages[name]
	title.Text = name == "home" and string.upper(Teams.list[State.team()].name) or p.title
	body.Back.Visible = isOpen and name ~= "home"
	p.draw(screen)
end

local PEEK = 62 -- how much of it sticks out of the pocket
local slide = TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
-- where the phone is: pulled up, or in the pocket at the bottom of the screen
local function spot(): UDim2
	if Ui.isTouch() then
		body.Size, body.AnchorPoint = UDim2.fromOffset(390, 460), Vector2.new(0.5, 0)
		return isOpen and UDim2.new(0.5, 0, 0, 46) or UDim2.new(0.5, 0, 1, 40)
	end
	body.Size, body.AnchorPoint = UDim2.fromOffset(300, 520), Vector2.new(1, 0)
	-- next to the dashboard while driving
	local x = State.driving and -268 or -20
	return UDim2.new(1, x, 1, isOpen and -544 or -PEEK)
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
	local f = new("Frame", { BackgroundColor3 = C.ink, BackgroundTransparency = 0.08, Size = UDim2.fromOffset(330, 66), AnchorPoint = touch and Vector2.new(0.5, 0) or Vector2.new(1, 0), Position = at + UDim2.fromOffset(touch and 0 or 360, touch and -90 or 0), Parent = gui }, { Ui.corner(14), Ui.stroke(Teams.list[State.team()].color, 2, 0.2) })
	Ui.label(icon, 26, mid({ Size = UDim2.fromOffset(52, 66), Parent = f }))
	Ui.label(from, 15, { FontFace = Ui.head, TextColor3 = Teams.list[State.team()].color, Position = UDim2.fromOffset(54, 8), Size = UDim2.new(1, -130, 0, 20), Parent = f })
	Ui.label(text, 14, { Position = UDim2.fromOffset(54, 27), Size = UDim2.new(1, action and -128 or -64, 0, 34), TextWrapped = true, TextTruncate = Enum.TextTruncate.AtEnd, TextYAlignment = Enum.TextYAlignment.Top, Parent = f })
	local function gone()
		if f.Parent then
			Ui.tween(f, { Position = at + UDim2.fromOffset(touch and 0 or 360, touch and -90 or 0) })
			task.wait(0.2)
			f:Destroy()
		end
	end
	if action then
		Ui.button("GO", { Size = UDim2.fromOffset(56, 42), Position = UDim2.new(1, -10, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Parent = f }, function()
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
		message(utf8.char(0x1F525), "MARLOW", Cars.get(best.car).name .. " at " .. best.name .. ". " .. Util.short(best.pay) .. " if you bring it", function()
			State.set("waypoint", V3(best.x, best.y, best.z))
		end)
	end
end

function Phone.start()
	gui = Ui.screen("Phone", 12)
	body = new("Frame", { Name = "Phone", BackgroundColor3 = rgb(8, 10, 13), Active = true, Parent = gui }, { Ui.corner(30), Ui.stroke(rgb(92, 100, 112), 4) })
	new("Frame", { BackgroundColor3 = rgb(34, 38, 46), Size = UDim2.fromOffset(74, 8), Position = UDim2.new(0.5, 0, 0, 10), AnchorPoint = Vector2.new(0.5, 0), Parent = body }, { Ui.corner(4) })
	clock = Ui.label("", 14, { FontFace = Ui.head, Position = UDim2.fromOffset(20, 5), Size = UDim2.fromOffset(60, 20), Parent = body })
	title = Ui.label("", 19, mid({ FontFace = Ui.head, Position = UDim2.fromOffset(50, 27), Size = UDim2.new(1, -100, 0, 30), Parent = body }))
	Ui.button(utf8.char(0x25C0), { Name = "Back", Size = UDim2.fromOffset(38, 32), Position = UDim2.fromOffset(12, 26), Color = C.slate, TextSize = 16, Parent = body }, function()
		Phone.page("home")
	end)
	Ui.button("X", { Name = "Shut", Size = UDim2.fromOffset(38, 32), Position = UDim2.new(1, -12, 0, 26), AnchorPoint = Vector2.new(1, 0), Color = C.slate, TextSize = 16, Parent = body }, Phone.close)
	screen = new("Frame", { Name = "Screen", Size = UDim2.new(1, -24, 1, -80), Position = UDim2.fromOffset(12, 66), Parent = body })
	Hud.open.phone = Phone.toggle
	-- what is visible while it is in the pocket. The whole strip is a button
	peek = new("TextButton", { Name = "Peek", Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 0, PEEK), Parent = body })
	Ui.label("", 16, { Name = "Step", FontFace = Ui.bodyBold, Position = UDim2.fromOffset(20, 26), Size = UDim2.new(1, -76, 0, 28), TextTruncate = Enum.TextTruncate.AtEnd, Parent = peek })
	local cap = Ui.label("P", 15, mid({ FontFace = Ui.head, TextColor3 = C.ink, BackgroundColor3 = C.amber, Size = UDim2.fromOffset(28, 26), Position = UDim2.new(1, -44, 0, 27), Parent = peek }))
	Ui.corner(7).Parent = cap
	local dot = new("Frame", { Name = "Dot", BackgroundColor3 = C.red, Size = UDim2.fromOffset(14, 14), Position = UDim2.new(1, -24, 0, 21), Visible = false, ZIndex = 4, Parent = peek }, { Ui.corner(7) })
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
	State.on("driving", function()
		Ui.tween(body, { Position = spot() }, slide)
	end)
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
