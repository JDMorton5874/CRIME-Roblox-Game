--[[
	HotList: five wanted cars around the county at any time, one per tier.
	Boost one, lose the cops, deliver it to a drop-off: cash and a blueprint of that car.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Bays = require(Shared.Bays)
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Map = require(Shared.MapData)
local Net = require(Shared.Net)
local Spots = require(Shared.MapSpots)
local Teams = require(Shared.Teams)
local Util = require(Shared.Util)
local Data = require(script.Parent.Data)
local Dailies = require(script.Parent.Dailies)
local Economy = require(script.Parent.Economy)
local Garages = require(script.Parent.Garages)
local Heat = require(script.Parent.Heat)
local Npc = require(script.Parent.Npc)
local Vehicles = require(script.Parent.Vehicles)

local HotList = {}
local entries: { any } = {}
local nextId = 1
local changed = true
local rng = Random.new()
local deliverHooks = {}

function HotList.onDeliver(fn)
	table.insert(deliverHooks, fn)
end

local function find(id: number)
	for _, e in entries do
		if e.id == id then
			return e
		end
	end
	return nil
end
local function running(player: Player)
	for _, e in entries do
		if e.by == player then
			return e
		end
	end
	return nil
end
HotList.running = running

-- The hot car this player is on a job with, and a fresh minute to get back into it
function HotList.car(player: Player): Model?
	local e = running(player)
	if e and e.model and e.model.PrimaryPart and not e.closing then
		e.lonely = 0
		return e.model
	end
	return nil
end

local function drop(e)
	local i = table.find(entries, e)
	if i then
		table.remove(entries, i)
	end
	if e.garage then
		Garages.release(e.garage)
	end
	if e.by then
		e.by:SetAttribute("DropBlocked", nil)
	end
	if e.model and e.model.Parent then
		Vehicles.remove(e.model)
	end
	changed = true
end

-- A mission needs this parking spot: a target car nobody has taken yet makes room
function HotList.clear(pos: Vector3)
	for i = #entries, 1, -1 do
		local e = entries[i]
		if e.state == "listed" and not e.only and not e.by and (Vector3.new(e.x, e.y, e.z) - pos).Magnitude < 14 then
			drop(e)
		end
	end
end

local function chooseCar(tier: number, spotName: string): string
	if tier == 5 and (spotName == "Inside Fort 18" or rng:NextNumber() < 0.3) then
		return "Bulwark"
	end
	local class = Config.ClassOrder[tier]
	local pool = {}
	for _, c in Cars.sorted do
		if c.class == class then
			table.insert(pool, c.id)
		end
	end
	return pool[rng:NextInteger(1, #pool)]
end

local function free(s): boolean
	for _, e in entries do
		if math.abs(e.x - s[1]) < 12 and math.abs(e.z - s[3]) < 12 then
			return false
		end
	end
	local pos = Vector3.new(s[1], s[2], s[3])
	if Vehicles.near(pos, 12) then
		return false
	end
	for _, p in Players:GetPlayers() do
		local at = Vehicles.position(p)
		if at and Util.dist2(at, pos) < 130 then
			return false
		end
	end
	return true
end

-- only is a player this car is reserved for (the first run)
local function add(tier: number, o: any?)
	local opt = o or {}
	local cf, name, garage = opt.cf, opt.name, nil
	if not cf and tier >= 2 and tier <= 4 and rng:NextNumber() < 0.34 then
		cf, garage = Garages.npcBay()
		name = "Garage Row"
	end
	if not cf then
		local pool = {}
		for _, s in Spots.hot do
			if math.abs(s[5] - tier) <= 1 and free(s) then
				table.insert(pool, s)
			end
		end
		if #pool == 0 then
			return nil
		end
		local s = pool[rng:NextInteger(1, #pool)]
		cf = CFrame.new(s[1], s[2], s[3]) * CFrame.Angles(0, math.rad(s[4]), 0)
		name = s[6]
	end
	local id = opt.car or chooseCar(tier, name)
	local info = Cars.get(id)
	local finish = nil
	if not opt.car and rng:NextNumber() < Config.RareChance + tier * 0.02 then
		finish = Cars.rareFinishes[rng:NextInteger(1, #Cars.rareFinishes)]
	end
	local pay = Config.Classes[info.class].payout * (finish and 1.5 or 1) * (info.hidden and 1.2 or 1)
	local model = Vehicles.spawn({ id = id, cf = cf, kind = "hot", look = { paint = Cars.palette[rng:NextInteger(1, #Cars.palette)], finish = finish, plate = "HOT 18" } })
	model:SetAttribute("HotId", nextId)
	model:SetAttribute("Tier", tier)
	model:SetAttribute("Finish", finish)
	model:SetAttribute("Only", opt.only and opt.only.UserId or nil)
	local e = {
		id = nextId, car = id, tier = tier, pay = opt.pay or math.floor(pay), finish = finish, name = name, x = cf.X, y = cf.Y, z = cf.Z,
		model = model, state = "listed", born = os.clock(), garage = garage, only = opt.only,
	}
	nextId += 1
	table.insert(entries, e)
	changed = true
	return e
end

-- free bays of the Old Town Lot, so new players who arrive together each get their own
local firstBays = { 0, 15, -15, 30, -30, -45, 60 }

function HotList.firstCar(player: Player)
	for _, e in entries do
		if e.only == player then
			return e
		end
	end
	local s = Spots.starter[1]
	local x = s[1]
	for _, dx in firstBays do
		local taken = false
		for _, e in entries do
			taken = taken or e.state == "listed" and math.abs(e.x - s[1] - dx) < 8 and math.abs(e.z - s[3]) < 12
		end
		if not taken then
			x = s[1] + dx
			break
		end
	end
	return add(1, { cf = CFrame.new(x, s[2], s[3]) * CFrame.Angles(0, math.rad(s[4]), 0), name = s[6], car = "Kitsune", pay = Config.FirstPayout, only = player })
end

local function chooseDrop(pos: Vector3): any
	local list = table.clone(Map.DropOffs)
	table.sort(list, function(a, b)
		return (a.x - pos.X) ^ 2 + (a.z - pos.Z) ^ 2 < (b.x - pos.X) ^ 2 + (b.z - pos.Z) ^ 2
	end)
	return list[rng:NextInteger(2, #list)]
end

-- where this car has to go now. Nobody gets there faster than the fastest car in the county could
local function aim(e, pos: Vector3, d: any)
	e.drop, e.blocked = d, 0
	e.far = Util.dist2(pos, Vector3.new(d.x, 0, d.z))
	e.soonest = os.clock() + e.far / 340
end
local function tell(e, say: any?)
	Net.send(e.by, "Job", { kind = "hot", title = "Deliver the " .. Cars.get(e.car).name, place = e.drop.name, x = e.drop.x, y = e.drop.y, z = e.drop.z, time = math.max(e.expires - os.clock(), 1), pay = e.pay, say = say })
end

-- Halfway there, the buyer wants it somewhere else. Pays better, and there is enough time for it
local EXTRA = 1.2
local excuses = { "Cops are all over the %s. Take it to the %s.", "Somebody talked. Forget the %s, go to the %s.", "The buyer doesn't like the %s anymore. Meet him at the %s." }
local function twist(e, pos: Vector3, d: any?)
	if not d then
		for _, q in Map.DropOffs do
			local far = Util.dist2(pos, Vector3.new(q.x, 0, q.z))
			if q ~= e.drop and far > 300 and (not d or far < Util.dist2(pos, Vector3.new(d.x, 0, d.z))) then
				d = q
			end
		end
	end
	local old = e.drop
	aim(e, pos, d)
	e.twist = false
	e.expires = math.max(e.expires, os.clock()) + 12 + e.far / 90
	e.pay = math.floor(e.pay * EXTRA)
	tell(e, { { "MARLOW", string.format(excuses[rng:NextInteger(1, #excuses)], old.name, d.name) }, { "MARLOW", "Twenty percent on top for the trouble." } })
end
function HotList.move(player: Player, d: any): boolean
	local e, pos = running(player), Vehicles.position(player)
	if not e or e.closing or not pos then
		return false
	end
	twist(e, pos, d)
	return true
end

-- What every client may know about the list
local function public()
	local out = {}
	for _, e in entries do
		table.insert(out, { id = e.id, car = e.car, tier = e.tier, pay = e.pay, finish = e.finish, name = e.name, x = e.x, y = e.y, z = e.z, state = e.state, by = e.by and e.by.DisplayName or nil, only = e.only and e.only.UserId or nil })
	end
	return out
end

local function start(player: Player, id: number)
	local e = find(id)
	local pos = Vehicles.position(player)
	if not e or e.state ~= "listed" or not pos then
		return false, "Somebody was faster."
	end
	if player:GetAttribute("Team") ~= "Street" then
		return false, "Only the Street Crew boosts cars."
	end
	if e.only and e.only ~= player then
		return false, "This one is reserved for a new driver."
	end
	if running(player) then
		return false, "One hot car at a time."
	end
	if player:GetAttribute("Mission") then
		return false, "Finish your mission first."
	end
	if (pos - Vector3.new(e.x, e.y, e.z)).Magnitude > 26 then
		return false, "Get closer."
	end
	if e.tier > Teams.tier(Economy.level(player, "Street")) then
		return false, "Tier " .. e.tier .. " needs a higher street level."
	end
	if e.trying and e.trying ~= player and os.clock() - e.tryAt < 20 then
		return false, "Somebody is already on it."
	end
	if os.clock() < (e.alarm or 0) then
		return false, "The alarm is still going. Give it a moment."
	end
	e.trying, e.tryAt = player, os.clock()
	return true, e.tier
end

local function done(player: Player, id: number)
	local e = find(id)
	local pos = Vehicles.position(player)
	if not e or e.trying ~= player or e.state ~= "listed" or not pos or os.clock() - e.tryAt < 1 or os.clock() - e.tryAt > 45 then
		return false
	end
	if (pos - Vector3.new(e.x, e.y, e.z)).Magnitude > 30 or running(player) or player:GetAttribute("Team") ~= "Street" then
		return false
	end
	local data = Data.get(player)
	if not data then
		return false
	end
	e.state, e.by, e.trying = "running", player, nil
	e.expires = os.clock() + Config.HotTime[e.tier]
	aim(e, pos, data.stats.boosted == 0 and Map.DropOffs[1] or chooseDrop(pos))
	e.lonely = 0
	e.twist = data.stats.boosted >= 3 and e.far > 700 and rng:NextNumber() < 0.25
	if e.garage then
		Garages.release(e.garage)
		e.garage = nil
	end
	local model = e.model
	model:SetAttribute("BoostedBy", player.UserId)
	local p = model.PrimaryPart:FindFirstChild("BoostPrompt")
	if p then
		p:Destroy()
	end
	local back = Instance.new("ProximityPrompt")
	back.Name = "DrivePrompt"
	back.ActionText = "Drive"
	back.ObjectText = Cars.get(e.car).full
	back.RequiresLineOfSight = false
	back.MaxActivationDistance = 11
	back.Parent = model.DriverSeat
	back.Triggered:Connect(function(who)
		if who == player then
			Vehicles.sit(who, model, "DriverSeat")
		end
	end)
	-- the car you came in drives itself home
	if Vehicles.out(player) then
		player:SetAttribute("Moving", true)
		Vehicles.remove(Vehicles.out(player))
		task.delay(0.6, function()
			player:SetAttribute("Moving", nil)
		end)
		task.wait(0.12)
	end
	Vehicles.sit(player, model, "DriverSeat")
	Heat.atLeast(player, data.stats.boosted == 0 and 1 or math.max(e.tier, e.name == "Garage Row" and 3 or 1))
	changed = true
	tell(e)
	Net.all("News", player.DisplayName .. " boosted a " .. Cars.get(e.car).full, player.UserId)
	return true
end

local function deliver(e)
	local player = e.by
	local data = Data.get(player)
	if not data then
		drop(e)
		return
	end
	local info = Cars.get(e.car)
	local level = Economy.level(player, "Street")
	local shape = 0.7 + 0.3 * (e.model:GetAttribute("Hp") or 100) / 100
	local pay = e.pay * (level >= 16 and 1.1 or 1) * (e.late and 0.5 or 1)
	if data.stats.boosted > 0 then
		pay *= shape
	end
	local need = Config.Classes[info.class].prints
	local have = data.prints[e.car] or 0
	local gotPrint = false
	if not info.hidden and have < need then
		have += 1
		data.prints[e.car] = have
		gotPrint = true
	end
	local newFinish = nil
	if e.finish and not data.finishes[e.finish] then
		data.finishes[e.finish] = true
		newFinish = e.finish
	end
	data.stats.boosted += 1
	data.stats.best = math.max(data.stats.best, e.tier)
	Data.touch(player, "prints", "finishes", "stats")
	local paid = Economy.give(player, pay, "Delivery", true)
	local xp = Economy.xp(player, "Street", 80 + e.tier * 90)
	Heat.clear(player)
	Net.send(player, "Delivered", { car = e.car, pay = paid, tier = e.tier, xp = xp, print = gotPrint, have = have, need = need, finish = newFinish, late = e.late, shape = math.floor(shape * 100) })
	task.wait(Bays.scene - Bays.pay) -- a last look at it behind the closed gate
	local d = e.drop
	e.by = nil
	player:SetAttribute("Moving", true)
	drop(e)
	task.wait(0.25)
	-- your own car is waiting outside
	if player.Parent and data.current ~= "" and player:GetAttribute("Team") == "Street" then
		-- on the street in front of it, ready to drive off along the road
		local out = Vehicles.roadside(Vector3.new(d.x, d.y, d.z))
		local model = out and Vehicles.summon(player, data.current, out)
		if model then
			Heat.move(player, out * CFrame.new(-7, 3, 0))
			task.wait(0.35)
			Vehicles.sit(player, model, "DriverSeat")
		end
	end
	player:SetAttribute("Moving", nil)
	Dailies.add(player, "boost")
	for _, fn in deliverHooks do
		task.spawn(fn, player, e)
	end
end

local function chased(player: Player, pos: Vector3): boolean
	if Heat.get(player) == 0 then
		return false
	end
	if Npc.copsNear(pos, Config.DropBlockRange) > 0 then
		return true
	end
	if Heat.protected(player) then
		return false -- police players leave newer players alone
	end
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("Team") == "Police" then
			local at = Vehicles.position(p)
			if at and Util.dist2(at, pos) < Config.DropBlockRange then
				return true
			end
		end
	end
	return false
end

local function step(dt: number)
	for _, e in table.clone(entries) do
		local player = e.by
		if e.state == "running" and not e.closing then
			local root = e.model.PrimaryPart
			local burnt = e.model:GetAttribute("Burnt")
			if not root or burnt or not player or not player.Parent then
				if player and player.Parent then
					Net.send(player, "JobOver", "The " .. Cars.get(e.car).name .. " is scrap. The buyer hung up.")
				end
				if burnt then
					e.model = nil -- the wreck burns out by itself
				end
				drop(e)
				continue
			end
			if not e.late and os.clock() > e.expires then
				e.late = true
				Net.send(player, "Toast", "The buyer is getting nervous. Half pay from now on.", "warn")
			end
			local pos = Vehicles.position(player)
			local inside = Vehicles.of(player) == e.model
			if inside then
				e.lonely = 0
				local b = Bays.near(e.drop.x, e.drop.z)
				local parked = os.clock() > e.soonest and Bays.parked(b, root.Position, Vehicles.speed(player))
				local shut = Bays.close(b, root.Position) and e.blocked < Config.DropBlockMax and chased(player, root.Position)
				player:SetAttribute("DropBlocked", shut or nil)
				if e.twist and not e.late and Util.dist2(pos, Vector3.new(e.drop.x, 0, e.drop.z)) < e.far * 0.5 then
					twist(e, pos)
				elseif parked then
					if shut then
						if e.blocked == 0 then
							Net.send(player, "Toast", "Not with the cops outside! Hold on or shake them.", "warn")
						end
						e.blocked += dt
					else
						e.closing = true
						task.spawn(function()
							Net.send(player, "Parked", b.id)
							task.wait(Bays.pay)
							local ok, err = pcall(deliver, e)
							if not ok then
								warn("[HotList] deliver", err)
								drop(e)
							end
						end)
					end
				end
			else
				e.lonely += dt
				if e.lonely > 45 or (e.lonely > 10 and pos and Util.dist2(pos, root.Position) > 420) then
					Net.send(player, "JobOver", "You left the car behind. The buyer hung up.")
					drop(e)
				end
			end
		elseif e.state == "listed" then
			if e.only and (not e.only.Parent or e.only:GetAttribute("Team") ~= "Street") then
				drop(e)
			elseif not e.only and not (e.trying and os.clock() - e.tryAt < 45) and os.clock() - e.born > Config.HotRefresh then
				local near = false
				for _, p in Players:GetPlayers() do
					local at = Vehicles.position(p)
					if at and Util.dist2(at, Vector3.new(e.x, 0, e.z)) < 260 then
						near = true
					end
				end
				if not near then
					drop(e)
				end
			end
		end
	end
end

local wait = {}
local function refill()
	local have = {}
	for _, e in entries do
		if not e.only then
			have[e.tier] = true
		end
	end
	for tier = 1, Config.HotCount do
		if have[tier] then
			wait[tier] = nil
		else
			wait[tier] = wait[tier] or os.clock() + (os.clock() < 20 and 0 or rng:NextNumber(4, 14))
			if os.clock() > wait[tier] then
				add(tier)
			end
		end
	end
end

function HotList.start()
	Heat.onLost(function(player)
		local e = running(player)
		if not e then
			return 0
		end
		local pay = e.pay
		Net.send(player, "JobOver", "The " .. Cars.get(e.car).name .. " is going back to its owner.")
		player:SetAttribute("Moving", true)
		e.by = nil
		drop(e)
		return pay
	end)
	Net.on("BoostStart", { "number" }, 2, start)
	Net.on("BoostDone", { "number" }, 2, done)
	Net.on("BoostFail", { "number", "boolean" }, 2, function(player, id, alarm)
		local e = find(id)
		if e and e.trying == player then
			e.trying = nil
			if alarm then
				e.alarm = os.clock() + 8
				e.model:SetAttribute("Alarm", workspace:GetServerTimeNow() + 8)
				local data = Data.get(player)
				if data and data.stats.boosted > 0 then
					Heat.add(player, 1)
				end
			end
		end
	end)
	Data.onLoaded(function(player)
		Net.send(player, "Hot", public())
	end)
	task.spawn(function()
		local last = os.clock()
		local tick = 0
		while true do
			task.wait(0.25)
			local now = os.clock()
			local ok, err = pcall(step, now - last)
			last = now
			if not ok then
				warn("[HotList]", err)
			end
			tick += 1
			if tick % 4 == 0 then
				ok, err = pcall(refill)
				if not ok then
					warn("[HotList] refill", err)
				end
			end
			if changed then
				changed = false
				Net.all("Hot", public())
			end
		end
	end)
end

return HotList
