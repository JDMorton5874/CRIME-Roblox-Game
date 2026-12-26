--[[
	Heat: wanted stars, hiding, respray shops and getting busted.
	Stars live in the player attribute Heat. Seen, Hiding and Bust are there for the screen.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Spots = require(Shared.MapSpots)
local Util = require(Shared.Util)
local Dailies = require(script.Parent.Dailies)
local Data = require(script.Parent.Data)
local Economy = require(script.Parent.Economy)
local Npc = require(script.Parent.Npc)
local Smoke = require(script.Parent.Smoke)
local Vehicles = require(script.Parent.Vehicles)

local V3 = Vector3.new
local Heat = {}
local state = {} -- [player] = { unseen, bust, spray }
local repeats = {} -- [cop id .. suspect id] = how often this pair met today
Heat.caught = nil :: ((Player, string) -> boolean)? -- the missions: true means they deal with it
local carHook: ((Player) -> number)? = nil -- tells the Hot List that a car was lost, returns its payout
local copsByStars = { 1, 2, 3, 3, 4 }

function Heat.get(player: Player): number
	return player:GetAttribute("Heat") or 0
end
-- newer players only deal with the county's own cops, unless they shoot at somebody
function Heat.protected(player: Player): boolean
	return player:GetAttribute("Team") == "Street" and Economy.level(player, "Street") <= Config.SafeLevel and (player:GetAttribute("Hostile") or 0) < workspace:GetServerTimeNow()
end
function Heat.onLost(fn)
	carHook = fn
end

local function apply(player: Player, stars: number)
	local s = state[player]
	if not s then
		s = { unseen = 0, bust = 0, spray = 0 }
		state[player] = s
	end
	s.top = math.max(s.top or 0, stars)
	player:SetAttribute("Heat", stars > 0 and stars or nil)
	if stars == 0 then
		s.unseen, s.bust, s.top, s.met = 0, 0, 0, nil
		for _, k in { "Seen", "Hiding", "Bust", "Close", "Downed" } do
			player:SetAttribute(k, nil)
		end
	end
end

function Heat.add(player: Player, stars: number)
	if player:GetAttribute("Team") ~= "Street" then
		return
	end
	local now = Heat.get(player)
	apply(player, math.clamp(now + stars, 0, Config.MaxHeat))
	state[player].unseen = 0
	if now == 0 then
		player:SetAttribute("Since", workspace:GetServerTimeNow())
	end
end
-- raises stars to at least this many
function Heat.atLeast(player: Player, stars: number)
	local now = Heat.get(player)
	if stars > now then
		Heat.add(player, stars - now)
	elseif now > 0 then
		state[player].unseen = 0
	end
end
-- a fresh start for the bust bar, the stars stay
function Heat.breathe(player: Player)
	local s = state[player]
	if s then
		s.bust = 0
		player:SetAttribute("Bust", nil)
	end
end
function Heat.clear(player: Player)
	apply(player, 0)
end
-- Dying or resetting while wanted is no way out: the hot car is gone and it costs the same as a bust
function Heat.fell(player: Player)
	local stars, data = Heat.get(player), Data.get(player)
	if Heat.caught and Heat.caught(player, "down") then
		Heat.clear(player)
		return
	end
	if stars == 0 or not data then
		return
	end
	if data.stats.boosted == 0 then
		-- the very first run: no fine, and the car is still theirs
		Heat.clear(player)
		return
	end
	if carHook then
		carHook(player)
	end
	Economy.fine(player, math.min(data.cash * Config.FinePercent, 2500 * stars), "Busted")
	Heat.clear(player)
end

-- Moves a player on foot, with the map loaded around the new place first
function Heat.move(player: Player, cf: CFrame)
	player:SetAttribute("Moving", true)
	Vehicles.eject(player)
	pcall(function()
		player:RequestStreamAroundAsync(cf.Position, 4)
	end)
	local char = player.Character
	if char and char.PrimaryPart then
		char:PivotTo(cf * CFrame.new(0, 3.2, 0))
		char.PrimaryPart.AssemblyLinearVelocity = Vector3.zero
	end
	task.delay(0.4, function()
		player:SetAttribute("Moving", nil)
	end)
end

local function spot(list): CFrame
	local s = list[math.random(#list)]
	return CFrame.new(s[1], s[2], s[3]) * CFrame.Angles(0, math.rad(s[4]), 0)
end
Heat.spot = spot

-- The same pair pays half as much every time: divide by 1, 2, 4, 8 and so on
function Heat.again(cop: Player, suspect: Player): number
	local key = cop.UserId .. "_" .. suspect.UserId
	repeats[key] = (repeats[key] or 0) + 1
	return 2 ^ (repeats[key] - 1)
end

-- officers is a list of police players who made the bust. Empty when the county's own cops did it.
local function busted(player: Player, officers: { Player })
	local stars = Heat.get(player)
	local data = Data.get(player)
	if not data then
		return
	end
	if Heat.caught and Heat.caught(player, "bust") then
		Heat.clear(player)
		return
	end
	local payout = carHook and carHook(player) or 0
	local fine = math.floor(data.cash * Config.FinePercent)
	if payout > 0 then
		fine = math.min(fine, payout * 0.25)
	else
		fine = math.min(fine, 2500 * stars)
	end
	local took = Economy.fine(player, fine, "Busted")
	data.stats.busted += 1
	Data.touch(player, "stats")
	for _, cop in officers do
		local less = Heat.again(cop, player)
		local share = (payout > 0 and payout * Config.BustShare or 1800 * stars) / less / #officers
		Economy.give(cop, share, "Bust: " .. player.DisplayName)
		Economy.xp(cop, "Police", (90 + stars * 60) / less)
		local cd = Data.get(cop)
		if cd then
			cd.stats.busts += 1
			Data.touch(cop, "stats")
		end
	end
	player:SetAttribute("Bust", nil)
	player:SetAttribute("Close", nil)
	player:SetAttribute("Caught", true) -- the fight is over
	Net.send(player, "Busted", took, #officers > 0 and officers[1].DisplayName or "the county", stars)
	-- the cops stay where they are until it is over (see Arrest on the player's side)
	task.wait(Vehicles.with(player) and 2.7 or 1)
	if not player.Parent then
		return
	end
	player:SetAttribute("Caught", nil)
	player:SetAttribute("Hostile", nil)
	Heat.clear(player)
	if Vehicles.out(player) then
		player:SetAttribute("Moving", true)
		Vehicles.remove(Vehicles.out(player))
	end
	task.wait(0.15)
	if player.Parent then
		if Heat.wake then
			Heat.wake(player, "garage")
		else
			Heat.move(player, spot(Spots.cell))
		end
	end
end
Heat.bust = busted

local function onFootSpeed(player): number
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root and Util.flat(root.AssemblyLinearVelocity).Magnitude / Config.MPH or 0
end

-- Which police players can see this spot, and which are close enough to make a bust
local function policeAround(pos: Vector3): (boolean, { Player })
	local seen, close = false, {}
	for _, p in Players:GetPlayers() do
		if p:GetAttribute("Team") == "Police" then
			local at = Vehicles.position(p)
			if at then
				local d = Util.dist2(at, pos)
				local range = Config.BustRange * ((p:GetAttribute("Level") or 1) >= 14 and 1.2 or 1)
				if d < Config.SightRange and Npc.clearView(at + V3(0, 3, 0), pos + V3(0, 2.5, 0)) then
					seen = true
					if d < range then
						table.insert(close, p)
					end
				end
			end
		end
	end
	return seen, close
end

function Heat.watched(player: Player): boolean
	local pos = Vehicles.position(player)
	if not pos then
		return false
	end
	return not Smoke.covers(pos) and (Npc.sees(player) or not Heat.protected(player) and (policeAround(pos)))
end

local function step(dt: number)
	for _, player in Players:GetPlayers() do
		local stars = Heat.get(player)
		local s = state[player]
		if stars > 0 and s and not s.busy then
			local pos = Vehicles.position(player)
			if pos then
				Npc.cops(player, copsByStars[stars], stars)
				local seen, close = policeAround(pos)
				if Heat.protected(player) then
					seen, close = false, {}
				end
				seen = (seen or Npc.sees(player)) and not Smoke.covers(pos)
				if seen then
					s.unseen, s.met = 0, true
				else
					s.unseen += dt * (s.met and 1 or 0.4) -- nobody is gone before the first cop even arrived
				end
				local need = Config.HeatLose[stars] * ((player:GetAttribute("Level") or 1) >= 12 and 0.75 or 1)
				player:SetAttribute("Seen", seen or nil)
				player:SetAttribute("Hiding", math.floor(s.unseen / need * 20) / 20)
				if s.unseen >= need then
					s.unseen = 0
					local top = s.top or 0
					apply(player, stars - 1)
					if stars == 1 then
						if top >= 3 then
							Dailies.add(player, "heat")
						end
						Net.send(player, "HeatLost")
						Economy.xp(player, "Street", 40)
					end
				end
				-- busting
				-- on foot it takes somebody who can really grab you, a car cannot
				local foot = Vehicles.with(player) == nil and #close == 0
				local npcNear = foot and Npc.grip and Npc.grip(player) or Npc.copsNear(pos, Config.BustRange)
				local model = Vehicles.of(player)
				local speed = model and Vehicles.speed(player) or onFootSpeed(player)
				local data = Data.get(player)
				local safe = data and data.stats.boosted == 0 and Economy.level(player, "Street") == 1 -- the first run never ends in a cell
				-- a cop inside your circle fills the bar fast, being watched fills it slowly, getting away empties it.
				-- Speed keeps you safe: nobody is pulled out of a car that does eighty
				local rush = Util.lerp(1, 0.25, math.clamp((speed - 30) / 50, 0, 1))
				if safe then
					s.bust = 0
				elseif foot and npcNear > 0 then
					s.bust += dt * 1.9
				elseif foot then
					s.bust = seen and math.max(s.bust - dt * 0.4, math.min(s.bust + dt * Config.BustTime / Config.WatchTime, Config.BustTime * 0.5)) or math.max(0, s.bust - dt * 0.9)
				elseif npcNear > 0 or #close > 0 then
					s.bust += dt * (speed < Config.BustSpeed and 1 or 0.35 * rush)
				elseif seen then
					s.bust += dt * Config.BustTime / Config.WatchTime * rush
				else
					s.bust = math.max(0, s.bust - dt * 0.9)
				end
				player:SetAttribute("Close", (npcNear > 0 or #close > 0) or nil)
				player:SetAttribute("Bust", s.bust > 0 and math.floor(s.bust / Config.BustTime * 20) / 20 or nil)
				-- they can only have you when you are slow. A full bar means: the next time you stop, it is over
				if speed > Config.CatchSpeed and #close == 0 then
					s.bust = math.min(s.bust, Config.BustTime * 0.94)
				end
				if s.bust >= Config.BustTime then
					s.busy = true
					task.spawn(function()
						local ok, err = pcall(busted, player, close)
						if not ok then
							warn("[Heat] bust", err)
						end
						s.busy = nil
					end)
				end
			end
		elseif stars == 0 then
			Npc.cops(player, 0, 0)
		end
	end
end

-- Respray shops: roll in, wait two seconds, roll out clean
local function sprayStep(dt: number)
	for _, zone in CollectionService:GetTagged("RespraySpot") do
		for _, player in Players:GetPlayers() do
			local model = Vehicles.of(player)
			local root = model and model.PrimaryPart
			if root and (root.Position - zone.Position).Magnitude < 40 then
				local p = zone.CFrame:PointToObjectSpace(root.Position)
				local inside = math.abs(p.X) < zone.Size.X / 2 and math.abs(p.Z) < zone.Size.Z / 2
				local s = state[player] or { unseen = 0, bust = 0, spray = 0 }
				state[player] = s
				local needs = Heat.get(player) > 0 or (model:GetAttribute("Hp") or 100) < 95 or model:GetAttribute("Dents") ~= nil
				if inside and needs and Vehicles.speed(player) < 30 and os.clock() > (s.sprayWait or 0) then
					if Heat.get(player) > 0 and Heat.watched(player) then
						if os.clock() > (s.sprayTold or 0) then
							s.sprayTold = os.clock() + 4
							Net.send(player, "Toast", "The shop won't open while a cop can see you.", "warn")
						end
						s.spray = 0
					else
						if s.spray == 0 then
							Net.near(zone.Position, 260, "Spray", zone.Position)
						end
						s.spray += dt
						if s.spray > 1.8 then
							s.spray = 0
							s.sprayWait = os.clock() + 5
							Economy.fine(player, Config.ResprayCost, "Respray")
							local had = Heat.get(player)
							Heat.clear(player)
							Vehicles.fix(model)
							if model:GetAttribute("Kind") == "hot" and not model:GetAttribute("Finish") then
								Cars.paint(model, model:GetAttribute("CarId"), { paint = Cars.palette[math.random(#Cars.palette)] })
							end
							Net.send(player, "Toast", had > 0 and "New paint. No questions. Heat gone." or "Good as new.", "good")
						end
					end
				elseif not inside then
					s.spray = 0
				end
			end
		end
	end
end

function Heat.start()
	Players.PlayerRemoving:Connect(function(player)
		state[player] = nil
		Npc.cops(player, 0, 0)
	end)
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(0.2)
			local now = os.clock()
			local dt = now - last
			last = now
			for _, fn in { step, sprayStep } do
				local ok, err = pcall(fn, dt)
				if not ok then
					warn("[Heat]", err)
				end
			end
		end
	end)
end

return Heat
