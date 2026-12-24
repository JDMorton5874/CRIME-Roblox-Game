--[[
	Events: every few minutes something starts for everybody who is out on the road. Nobody has to sign up, nobody has to
	go to a menu: you simply take part by driving. Alone you drive for a medal, together you also drive for first place.
	The server measures everything itself.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Map = require(Shared.MapData)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Dailies = require(script.Parent.Dailies)
local Data = require(script.Parent.Data)
local Economy = require(script.Parent.Economy)
local Extras = require(script.Parent.Extras)
local Missions = require(script.Parent.Missions)
local Mastery = require(script.Parent.Mastery)
local Opening = require(script.Parent.Opening)
local Vehicles = require(script.Parent.Vehicles)

local V3 = Vector3.new
local Events = {}
local rng = Random.new()

-- goals: what bronze, silver and gold take
local kinds = {
	rush = { name = "Checkpoint Rush", text = "Grab as many as you can", time = 100, goals = { 3, 6, 10 }, unit = "" },
	speed = { name = "Top Speed", text = "The highest speed wins", time = 80, goals = { 105, 130, 155 }, unit = " mph" },
	zone = { name = "Hold the Lot", text = "Stay in the circle, alone", time = 90, goals = { 15, 35, 60 }, unit = " s" },
	style = { name = "Show Off", text = "Drift, fly, miss them by an inch", time = 90, goals = { 3000, 8000, 18000 }, unit = " pts" },
	air = { name = "Big Air", text = "The longest flight wins", time = 100, goals = { 14, 26, 40 }, unit = " yd" },
}
local pay = { 16000, 10000, 6000 } -- gold, silver, bronze
local place = { 12000, 7000, 4000 } -- on top, when at least two scored
local lots = {
	{ -400, 183, "Eighteen Plaza", 46 }, { -1090, 402, "Beach parking lot", 48 }, { 560, 330, "Redline Park", 70 }, { 1440, 1150, "Dustbowl Airstrip", 60 }, { -400, 930, "Rustport", 60 },
	{ -1340, 280, "Palm Beach", 60 }, { 2290, 935, "Salt Lake", 80 }, { -640, -1075, "Old Orchard", 55 },
}

local now: any = nil -- the event that runs

local function taking(player: Player): boolean
	local data = Data.get(player)
	return data ~= nil and data.tut >= 4 and not Missions.running(player) and not Opening.running(player)
end

local function everybody(name: string, ...)
	for _, p in Players:GetPlayers() do
		if taking(p) then
			Net.send(p, name, ...)
		end
	end
end

local function middle(): Vector3?
	local sum, n = Vector3.zero, 0
	for _, p in Players:GetPlayers() do
		local pos = taking(p) and Vehicles.position(p)
		if pos then
			sum += pos
			n += 1
		end
	end
	return n > 0 and sum / n or nil
end

local function add(player: Player, score: number, best: boolean?)
	local s = now.score
	s[player] = best and math.max(s[player] or 0, score) or (s[player] or 0) + score
end

-- ------------------------------------------------------------- kinds

local function newPoint(e): Vector3
	-- a junction somewhere around the players, away from the others
	local ids = {}
	for id, n in Map.Nodes do
		local p = V3(n[1], n[3] or 0, n[2])
		local ok = Util.dist2(p, e.pos) < 900
		for _, q in e.points do
			ok = ok and Util.dist2(p, q) > 170
		end
		if ok then
			table.insert(ids, p)
		end
	end
	return #ids > 0 and ids[rng:NextInteger(1, #ids)] or e.pos
end

local step = {}
function step.rush(e)
	for _, p in Players:GetPlayers() do
		local pos = taking(p) and Vehicles.of(p) and Vehicles.position(p)
		if pos then
			for i, q in e.points do
				if Util.dist2(pos, q) < 34 and math.abs(pos.Y - q.Y) < 26 then
					add(p, 1)
					e.points[i] = newPoint(e)
					everybody("EventPoints", e.points)
					Net.send(p, "EventHit")
				end
			end
		end
	end
end
function step.speed(e)
	for _, p in Players:GetPlayers() do
		if taking(p) and Vehicles.of(p) then
			add(p, math.floor(Vehicles.speed(p)), true)
		end
	end
end
function step.zone(e, dt)
	local inside = {}
	for _, p in Players:GetPlayers() do
		local pos = taking(p) and Vehicles.of(p) and Vehicles.position(p)
		if pos and Util.dist2(pos, e.points[1]) < e.radius then
			table.insert(inside, p)
		end
	end
	if #inside == 1 then
		add(inside[1], dt)
	end
	e.fight = #inside > 1
end
function step.style() end
function step.air(e)
	for _, p in Players:GetPlayers() do
		local m = taking(p) and Vehicles.of(p)
		local root = m and m.PrimaryPart
		if root then
			local low = workspace:Raycast(root.Position, V3(0, -(m:GetAttribute("RootY") or 2) - 2.6, 0), Vehicles.groundParams)
			local f = e.fly[p]
			if not low then
				if not f then
					e.fly[p] = { from = root.Position, at = os.clock() }
				end
			elseif f then
				e.fly[p] = nil
				local t = os.clock() - f.at
				local far = Util.dist2(root.Position, f.from)
				-- a car that was put somewhere else did not fly there
				if t > 0.5 and t < 9 and far < 260 * t and root.CFrame.UpVector.Y > 0.3 then
					add(p, math.floor(far / 5.3), true)
				end
			end
		end
	end
end

function Events.style(player: Player, points: number)
	if now and now.kind == "style" and taking(player) then
		add(player, points)
	end
end

-- -------------------------------------------------------- run one event

local function table_(e): { any }
	local list = {}
	for p, s in e.score do
		if p.Parent and s > 0 then
			table.insert(list, { p, s })
		end
	end
	table.sort(list, function(a, b)
		return a[2] > b[2]
	end)
	return list
end

local function packet(e)
	local k = kinds[e.kind]
	return { kind = e.kind, name = k.name, text = e.place and k.text .. ": " .. e.place or k.text, goals = k.goals, unit = k.unit, points = e.points, radius = e.radius, starts = e.starts, ends = e.ends }
end

local function tellScores(e)
	local list = table_(e)
	local top = {}
	for i = 1, math.min(3, #list) do
		top[i] = { list[i][1].DisplayName, math.floor(list[i][2]), list[i][1].UserId }
	end
	for _, p in Players:GetPlayers() do
		-- somebody who joins or finishes a mission in the middle of an event still sees it
		if taking(p) ~= (e.told[p] == true) then
			e.told[p] = taking(p) or nil
			Net.send(p, e.told[p] and "Event" or "EventDone", e.told[p] and packet(e) or nil)
		end
		if taking(p) then
			Net.send(p, "EventScore", top, math.floor(e.score[p] or 0), e.fight == true)
		end
	end
end

local function finish(e)
	local k = kinds[e.kind]
	local list = table_(e)
	for i, q in list do
		local p, s = q[1], q[2]
		local data = Data.get(p)
		if data then
			local medal = s >= k.goals[3] and 1 or s >= k.goals[2] and 2 or s >= k.goals[1] and 3 or nil
			local money = medal and pay[medal] or 0
			if #list >= 2 and place[i] then
				money += place[i]
			end
			money = math.floor(money * (1 + 0.04 * ((p:GetAttribute("Level") or 1) - 1)))
			if money > 0 then
				Economy.give(p, money, k.name)
				Economy.xp(p, p:GetAttribute("Team") or "Street", medal and 200 - medal * 40 or 40)
			end
			if medal then
				Dailies.add(p, "event")
				Mastery.add(p, Mastery.points.event[medal])
			end
			if i == 1 and #list >= 2 then
				data.stats.wins = (data.stats.wins or 0) + 1
				Data.touch(p, "stats")
			end
			Net.send(p, "EventDone", { kind = e.kind, name = k.name, place = i, of = #list, score = math.floor(s), unit = k.unit, medal = medal, pay = money })
		end
	end
	if #list >= 2 then
		Net.all("News", list[1][1].DisplayName .. " won " .. k.name, list[1][1].UserId)
	end
	for _, p in Players:GetPlayers() do
		if not e.score[p] or e.score[p] <= 0 then
			Net.send(p, "EventDone", nil)
		end
	end
end

local function drivers(): number
	local n = 0
	for _, p in Players:GetPlayers() do
		n += taking(p) and 1 or 0
	end
	return n
end

function Events.run(kind: string)
	local pos = middle()
	if not pos or now then
		return false
	end
	if kind == "zone" and drivers() < 2 then
		return "skip" -- holding a circle against nobody is no fun
	end
	local k = kinds[kind]
	local t = workspace:GetServerTimeNow()
	local e = { kind = kind, score = {}, points = {}, fly = {}, told = {}, pos = pos, starts = t + 12, ends = t + 12 + k.time }
	if kind == "rush" then
		for _ = 1, 7 do
			table.insert(e.points, newPoint(e))
		end
	elseif kind == "zone" then
		local list = table.clone(lots)
		table.sort(list, function(a, b)
			return Util.dist2(V3(a[1], 0, a[2]), pos) < Util.dist2(V3(b[1], 0, b[2]), pos)
		end)
		local l = list[rng:NextInteger(1, 3)]
		e.points = { V3(l[1], 0, l[2]) }
		e.radius, e.place = l[4], l[3]
		local hit = Vehicles.ground(V3(l[1], 30, l[2]))
		if hit then
			e.points[1] = hit.Position
		end
	end
	for _, p in Players:GetPlayers() do
		if taking(p) then
			e.told[p] = true
			Net.send(p, "Event", packet(e))
		end
	end
	now = e
	task.wait(12)
	local last, told = os.clock(), 0
	while workspace:GetServerTimeNow() < e.ends do
		task.wait(0.1)
		local dt = os.clock() - last
		last = os.clock()
		local ok, err = pcall(step[kind], e, dt)
		if not ok then
			warn("[Events]", kind, err)
			break
		end
		if last - told > 0.7 then
			told = last
			tellScores(e)
		end
	end
	now = nil
	finish(e)
	return true
end

function Events.start()
	Extras.onStyle(Events.style)
	task.spawn(function()
		local order, i = {}, 0
		task.wait(Config.EventFirst)
		while true do
			if i >= #order then
				-- every kind once before one comes back
				order, i = { "rush", "speed", "zone", "style", "air" }, 0
				rng:Shuffle(order)
			end
			local ok, ran = pcall(Events.run, order[i + 1])
			if not ok then
				warn("[Events]", ran)
				now = nil
			end
			if ran == "skip" then
				i += 1
			elseif ran == true then
				i += 1
				task.wait(rng:NextInteger(Config.EventGap[1], Config.EventGap[2]))
			else
				task.wait(8)
			end
		end
	end)
end

return Events
