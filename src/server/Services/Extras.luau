--[[
	Extras: the first five minutes, time trials, parachute crates, the courier job,
	the daily reward, codes, style money and the car radio.
]]
local CollectionService = game:GetService("CollectionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Races = require(Shared.Races)
local Stations = require(Shared.Stations)
local Roads = require(Shared.Roads)
local Spots = require(Shared.MapSpots)
local Util = require(Shared.Util)
local Data = require(script.Parent.Data)
local Economy = require(script.Parent.Economy)
local Garages = require(script.Parent.Garages)
local Heat = require(script.Parent.Heat)
local HotList = require(script.Parent.HotList)
local Dailies = require(script.Parent.Dailies)
local Mastery = require(script.Parent.Mastery)
local Opening = require(script.Parent.Opening)
local Vehicles = require(script.Parent.Vehicles)

local V3 = Vector3.new
local Extras = {}
local styleHooks = {}

-- fn(player, points) whenever a combo is banked
function Extras.onStyle(fn)
	table.insert(styleHooks, fn)
end
local rng = Random.new()

-- ------------------------------------------------ first five minutes
-- 0 pick a car, 1 boost the reserved Kitsune, 2 deliver it, 3 see your garage, 4 buy car two, 5 done

local function tutorial(player: Player, step: number)
	local data = Data.get(player)
	if not data or data.tut >= step then
		return
	end
	data.tut = step
	Data.touch(player, "tut")
end

local function tutorialLoop()
	for _, player in Players:GetPlayers() do
		local data = Data.get(player)
		if data and data.tut == 0 and next(data.cars) ~= nil and not Opening.running(player) then
			tutorial(player, 1) -- left in the middle of the getaway
		end
		if data and data.tut > 0 and data.tut < 5 and player:GetAttribute("Team") == "Street" then
			if data.tut <= 2 and data.stats.boosted > 0 then
				tutorial(player, 3)
			elseif data.tut == 1 then
				if HotList.running(player) then
					tutorial(player, 2)
				else
					HotList.firstCar(player)
				end
			elseif data.tut == 2 and not HotList.running(player) then
				data.tut = 1
				Data.touch(player, "tut")
			elseif data.tut == 3 and Garages.inside(player) then
				tutorial(player, 4)
				Economy.give(player, 1000, "Welcome home")
			elseif data.tut == 4 then
				local n = 0
				for _ in data.cars do
					n += 1
				end
				if n >= 2 then
					tutorial(player, 5)
					Economy.xp(player, "Street", 250)
				end
			end
		end
	end
end

-- ------------------------------------------------------ time trials

local racing: { [Player]: any } = {}

local function raceStart(player: Player, id: string)
	local race = Races[id]
	local model = Vehicles.of(player)
	if type(race) ~= "table" or not race.points or not model then
		return false, "You need a car for this."
	end
	if player:GetAttribute("Mission") then
		return false, "Finish your mission first."
	end
	if model:GetAttribute("Kind") == "hot" or Heat.get(player) > 0 then
		return false, "Not with the cops around."
	end
	if Util.dist2(model.PrimaryPart.Position, V3(race.x, 0, race.z)) > 60 then
		return false, "Drive to the start line."
	end
	-- the first free place at the line or behind it, so two people who start together do not land inside each other
	local line = CFrame.new(race.x, race.y + 0.4, race.z) * CFrame.Angles(0, math.rad(race.yaw), 0)
	local place = nil
	for k = 0, 3 do
		local cf = line * CFrame.new(0, 0, k * 26)
		local hit = k > 0 and Vehicles.ground(cf.Position)
		if hit then
			cf = cf - cf.Position + hit.Position + V3(0, 0.4, 0)
		end
		local free = true
		for _, m in Vehicles.folder:GetChildren() do
			if m ~= model and m:IsA("Model") and m.PrimaryPart and Util.dist2(m.PrimaryPart.Position, cf.Position) < 20 then
				free = false
			end
		end
		if free then
			place = cf
			break
		end
	end
	if not place then
		return false, "The start line is full. Give it a moment."
	end
	Vehicles.place(model, place)
	local at = workspace:GetServerTimeNow() + 3.6
	racing[player] = { race = race, i = 1, at = at, class = Cars.get(model:GetAttribute("CarId")).class, model = model }
	return true, at
end

local function raceFinish(player: Player, r: any, t: number)
	local data = Data.get(player)
	if not data then
		return
	end
	local medal = nil
	for k = 1, 3 do
		if t <= Races.time(r.race, k, r.class) then
			medal = k
			break
		end
	end
	local rec = data.medals[r.race.id] or { best = 9999, medal = 9 }
	local pay = 0
	if medal and medal < rec.medal then
		pay = Races.medals[medal][3] - (rec.medal < 9 and Races.medals[rec.medal][3] or 0)
		rec.medal = medal
	elseif medal then
		pay = ({ 2400, 1600, 900 })[medal]
	end
	local record = t < rec.best
	if record then
		rec.best = math.floor(t * 100) / 100
	end
	data.medals[r.race.id] = rec
	Data.touch(player, "medals")
	if pay > 0 then
		Economy.give(player, pay, r.race.name)
	end
	if player:GetAttribute("Team") == "Street" then
		Economy.xp(player, "Street", medal and 90 - medal * 15 or 20)
	end
	if medal then
		Dailies.add(player, "race")
		Mastery.add(player, Mastery.points.race[medal])
	end
	Net.send(player, "RaceDone", { id = r.race.id, time = t, medal = medal, record = record, pay = pay })
end

local function raceStep()
	local now = workspace:GetServerTimeNow()
	for player, r in racing do
		if Vehicles.of(player) ~= r.model then
			racing[player] = nil
			Net.send(player, "RaceOver", "You left your car.")
		elseif now > r.at then
			local goal = r.race.points[r.i]
			if Util.dist2(r.model.PrimaryPart.Position, goal) < r.race.radius then
				r.i += 1
				if r.i > #r.race.points then
					racing[player] = nil
					raceFinish(player, r, now - r.at)
				else
					Net.send(player, "RaceAt", r.i)
				end
			elseif now - r.at > r.race.gold * 3.5 then
				racing[player] = nil
				Net.send(player, "RaceOver", "Out of time. Try again!")
			end
		end
	end
end

-- ----------------------------------------------------------- crates

local crateNow: { any }? = nil -- what players who join later need to know
local function dropCrate()
	local s = Spots.crate[rng:NextInteger(1, #Spots.crate)]
	local at = V3(s[1], s[2], s[3])
	local lands = workspace:GetServerTimeNow() + 16
	crateNow = { at, lands, Roads.area(at) }
	Net.all("Crate", at, lands, Roads.area(at))
	task.wait(16)
	local box = Instance.new("Part")
	box.Name = "Crate"
	box.Size = V3(5, 5, 5)
	box.CFrame = CFrame.new(at + V3(0, 2.5, 0))
	box.Anchored = true
	box.Transparency = 1
	box.CanCollide = true
	CollectionService:AddTag(box, "Crate")
	local p = Instance.new("ProximityPrompt")
	p.ActionText = "Open"
	p.ObjectText = "Crate"
	p.HoldDuration = 1
	p.MaxActivationDistance = 16
	p.RequiresLineOfSight = false
	p.Parent = box
	box.Parent = workspace
	local opened = false
	p.Triggered:Connect(function(player)
		local data = Data.get(player)
		if opened or not data then
			return
		end
		opened = true
		box:Destroy()
		crateNow = nil
		Net.all("CrateGone")
		local cash = rng:NextInteger(30, 60) * 100 * (1 + s[5] * 0.5)
		Economy.give(player, cash, "Crate")
		local extra = nil
		if rng:NextNumber() < 0.35 then
			local pool = {}
			for _, c in Cars.sorted do
				if Config.Classes[c.class].order <= 3 and (data.prints[c.id] or 0) < Config.Classes[c.class].prints then
					table.insert(pool, c.id)
				end
			end
			if #pool > 0 then
				local id = pool[rng:NextInteger(1, #pool)]
				data.prints[id] = (data.prints[id] or 0) + 1
				Data.touch(player, "prints")
				extra = id
			end
		end
		Net.send(player, "CrateOpen", cash, extra)
		Net.all("News", player.DisplayName .. " got to the crate first", player.UserId)
	end)
	task.delay(150, function()
		if not opened then
			opened = true
			box:Destroy()
			crateNow = nil
			Net.all("CrateGone")
		end
	end)
end

-- ---------------------------------------------------------- courier

local courier: { [Player]: any } = {}

local function courierNext(player: Player, c: any)
	local s = c.stops[c.i]
	Net.send(player, "Job", { kind = "courier", title = "Parcel " .. c.i .. " of " .. #c.stops, place = s.name, x = s.pos.X, y = s.pos.Y, z = s.pos.Z, time = c.ends - os.clock(), pay = c.pay })
end

local function courierStart(player: Player)
	local pos = Vehicles.position(player)
	if not pos or player:GetAttribute("Team") ~= "Street" then
		return false, "Clock off first."
	end
	if courier[player] or HotList.running(player) or Heat.get(player) > 0 or player:GetAttribute("Mission") then
		return false, "Finish what you're doing first."
	end
	if not Vehicles.of(player) then
		return false, "Get in a car first."
	end
	local stops, at, total = {}, pos, 0
	local pool = table.clone(Spots.call)
	for _ = 1, 5 do
		local best, bi = nil, nil
		for _ = 1, 5 do
			local i = rng:NextInteger(1, #pool)
			local d = Util.dist2(at, V3(pool[i][1], 0, pool[i][3]))
			if d > 220 and d < 1100 and (not best or d < best) then
				best, bi = d, i
			end
		end
		bi = bi or rng:NextInteger(1, #pool)
		local s = table.remove(pool, bi)
		local p = V3(s[1], s[2], s[3])
		total += Roads.length(Roads.route(at, p))
		at = p
		table.insert(stops, { pos = p, name = s[6] })
	end
	local c = { stops = stops, i = 1, ends = os.clock() + 30 + total / 62, pay = math.floor(total * 1.5 / 5) }
	courier[player] = c
	courierNext(player, c)
	return true
end

local function courierStep()
	for player, c in courier do
		local pos = Vehicles.position(player)
		if HotList.running(player) or player:GetAttribute("Team") ~= "Street" then
			courier[player] = nil
		elseif os.clock() > c.ends then
			courier[player] = nil
			Net.send(player, "JobOver", "Too slow. The parcels go by drone now.")
		elseif pos and Vehicles.of(player) and Util.dist2(pos, c.stops[c.i].pos) < 22 and Vehicles.speed(player) < 16 then
			Economy.give(player, c.pay, "Parcel delivered")
			Economy.xp(player, "Street", 18)
			c.i += 1
			if c.i > #c.stops then
				courier[player] = nil
				local bonus = math.floor(c.pay * (1 + math.max(0, c.ends - os.clock()) / 40))
				Economy.give(player, bonus, "All delivered")
				Net.send(player, "CallDone", "Route finished", bonus, 40)
				Economy.xp(player, "Street", 40)
			else
				courierNext(player, c)
			end
		end
	end
end

-- -------------------------------------------------- daily, codes, radio

local function daily(player: Player)
	local data = Data.get(player)
	local today = os.time() // 86400
	if not data or data.daily.day == today then
		return false, "Come back tomorrow."
	end
	data.daily.streak = data.daily.day == today - 1 and data.daily.streak + 1 or 1
	data.daily.day = today
	local k = (data.daily.streak - 1) % #Config.Daily + 1
	Economy.give(player, Config.Daily[k], "Day " .. data.daily.streak)
	Data.touch(player, "daily")
	return true, Config.Daily[k]
end

local function code(player: Player, text: string)
	local data = Data.get(player)
	local key = text:upper():gsub("%s", "")
	local amount = Config.Codes[key]
	if not data or not amount then
		return false, "That code does nothing."
	end
	if data.codes[key] then
		return false, "You already used that one."
	end
	data.codes[key] = true
	Economy.give(player, amount, "Code")
	return true, amount
end

-- Only songs from our own stations, so nobody can play just anything to other people
local songs: { [string]: any } = {}
for _, st in Stations.list do
	for _, s in st.songs do
		songs[tostring(s[1])] = s
	end
end
local function radio(player: Player, text: string)
	if Config.RadioPass == 0 then
		return false, "The radio opens in a later update."
	end
	if not player:GetAttribute("PassRadio") then
		MarketplaceService:PromptGamePassPurchase(player, Config.RadioPass)
		return false, "You need the Radio pass."
	end
	local model = Vehicles.of(player)
	if not model then
		return false, "The radio is in your car."
	end
	local song = songs[text]
	local old = model.PrimaryPart:FindFirstChild("Radio")
	if old then
		old:Destroy()
	end
	if not song then
		return true
	end
	local s = Instance.new("Sound")
	s.Name = "Radio"
	s.SoundId = "rbxassetid://" .. song[1]
	s.Looped = true
	s.Volume = math.clamp(0.13 / song[3], 0.2, 1.4) -- all of them equally loud
	s.RollOffMaxDistance = 110
	s.RollOffMinDistance = 14
	CollectionService:AddTag(s, "Radio")
	s.Parent = model.PrimaryPart
	s:Play()
	return true
end

local settingKeys = { music = true, sounds = true, radios = true, arrows = true, camera = true, units = true, autolights = true, alerts = true, stuntcam = true }

function Extras.start()
	Net.on("RaceStart", { "string" }, 1, raceStart)
	Net.on("RaceQuit", {}, 2, function(player)
		racing[player] = nil
	end)
	Net.on("Courier", {}, 1, courierStart)
	Net.on("CourierQuit", {}, 1, function(player)
		courier[player] = nil
	end)
	Net.on("Daily", {}, 1, daily)
	Net.on("Code", { "string" }, 1, code)
	Net.on("Radio", { "string" }, 1, radio)
	Net.on("Setting", { "string", "boolean" }, 5, function(player, key, value)
		local data = Data.get(player)
		if data and settingKeys[key] then
			data.settings[key] = value
			Data.touch(player, "settings")
		end
	end)
	local function onDial(id: string): boolean
		return id == "off" or type(Stations[id]) == "table" and Stations[id].songs ~= nil
	end
	Net.on("Station", { "string" }, 4, function(player, id)
		local data = Data.get(player)
		if data and onDial(id) then
			data.settings.station = id
			Data.touch(player, "settings")
		end
	end)
	-- what the driver has on, for whoever rides along. ahead: seconds the driver skipped
	Net.on("OnAir", { "string", "number" }, 4, function(player, id, ahead)
		local car = Vehicles.of(player)
		if car and onDial(id) then
			car:SetAttribute("OnAir", string.format("%s:%.1f", id, math.clamp(ahead, 0, 1e7)))
		end
	end)
	-- style combos are counted on the driver's device, so the pay is capped by time
	local lastStyle = {}
	Net.on("Style", { "number" }, 1, function(player, score)
		local now = os.clock()
		local gap = math.min(now - (lastStyle[player] or now - 5), 30)
		if not Vehicles.of(player) or score < 100 then
			return
		end
		lastStyle[player] = now
		Economy.give(player, math.min(score * 0.4, gap * 55), "Style")
		local fair = math.min(score, gap * 900)
		Dailies.add(player, "style", math.floor(fair))
		Mastery.add(player, fair * Mastery.points.style)
		for _, fn in styleHooks do
			task.spawn(fn, player, math.floor(fair))
		end
	end)
	Data.onLoaded(function(player)
		if crateNow then
			Net.send(player, "Crate", crateNow[1], crateNow[2], crateNow[3])
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		racing[player], courier[player], lastStyle[player] = nil, nil, nil
	end)
	RunService.Heartbeat:Connect(raceStep)
	task.spawn(function()
		while true do
			task.wait(0.4)
			for _, fn in { tutorialLoop, courierStep } do
				local ok, err = pcall(fn)
				if not ok then
					warn("[Extras]", err)
				end
			end
		end
	end)
	task.spawn(function()
		task.wait(100)
		while true do
			if #Players:GetPlayers() > 0 then
				local ok, err = pcall(dropCrate)
				if not ok then
					warn("[Crate]", err)
				end
			end
			task.wait(rng:NextInteger(200, 320))
		end
	end)
end

return Extras
