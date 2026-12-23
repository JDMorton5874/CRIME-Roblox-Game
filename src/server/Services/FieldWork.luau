--[[
	FieldWork: the jobs with tools in your hands. Broken stoplights and machines for County Works, lost hikers
	and air drops for Rescue, ATMs for the Street Crew, and calling for backup.
	The little puzzles run on the player's device. The server decides who may start one, how long it must have
	taken at least, and what it pays.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Map = require(Shared.MapData)
local Net = require(Shared.Net)
local Roads = require(Shared.Roads)
local Spots = require(Shared.MapSpots)
local Util = require(Shared.Util)
local Calls = require(script.Parent.Calls)
local Crews = require(script.Parent.Crews)
local Economy = require(script.Parent.Economy)
local Heat = require(script.Parent.Heat)
local Kits = require(script.Parent.Kits)
local Vehicles = require(script.Parent.Vehicles)

local V3 = Vector3.new
local FieldWork = {}
local rng = Random.new()
local folder = workspace:FindFirstChild("Scenes")
local puzzles: { [Player]: any } = {} -- who is working on what right now

local function level(player: Player, team: string): number
	return Economy.level(player, team)
end
local function onFoot(player: Player): Vector3?
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 or hum.SeatPart then
		return nil
	end
	return Vehicles.position(player)
end

-- An invisible block with a prompt on it
local function handle(pos: Vector3, action: string, object: string, hold: number, team: string): (BasePart, ProximityPrompt)
	local p = Instance.new("Part")
	p.Name = "Work"
	p.Anchored = true
	p.Transparency = 1
	p.Size = V3(2, 2, 2)
	p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
	p.Position = pos + V3(0, 3.4, 0)
	p.Parent = folder
	return p, Calls.prompt(p, action, object, hold, team)
end

-- ----------------------------------------------------------- repairs

local machines = { Pump = "Oil pump stuck", Radio = "Radio mast is down", Solar = "Solar farm offline" }

local function signalSpots(near: Vector3): { any }
	local out = {}
	local f = workspace.Map:FindFirstChild("Signals")
	for _, m in f and f:GetChildren() or {} do
		local pole = m:FindFirstChild("TrafficPole")
		if pole and not m:GetAttribute("Broken") then
			local base = pole.CFrame * CFrame.new(-pole:GetAttribute("Offset"))
			local d = Util.dist2(near, base.Position)
			if d > 130 and d < 1300 then
				table.insert(out, { model = m, pos = base.Position, look = (base * CFrame.new(-10, 18.4, 0)).Position })
			end
		end
	end
	return out
end

local function repairCall(near: Vector3, lvl: number)
	local desert = near.X > 900
	local c
	if not desert or rng:NextNumber() < 0.25 then
		local list = signalSpots(near)
		if #list == 0 then
			return nil
		end
		local s = list[rng:NextInteger(1, #list)]
		s.model:SetAttribute("Broken", true)
		c = { kind = "repair", game = "signal", title = "Broken stoplight", detail = Roads.name(s.pos), pos = s.pos, look = s.look, signal = s.model, pay = 3200 + lvl * 140 }
	else
		local pool = {}
		for _, s in Spots.repair do
			if not Calls.used(s) and Util.dist2(near, V3(s[1], 0, s[3])) > 90 then
				table.insert(pool, s)
			end
		end
		if #pool == 0 then
			return nil
		end
		local s = pool[rng:NextInteger(1, #pool)]
		local at = V3(s[1], s[2], s[3])
		c = { kind = "repair", game = "machine", title = machines[s[6]:match("^%a+")] or "Machine broken", detail = Roads.area(at), pos = at, look = at + V3(0, 5, 0), pay = 3900 + lvl * 160 }
	end
	c.team, c.xp = "Tow", 110
	local part, prompt = handle(c.pos, "Fix it", c.title, 0.5, "Tow")
	c.model = part
	CollectionService:AddTag(part, "Sparking")
	part:SetAttribute("At", c.look)
	Calls.register(c)
	prompt.Triggered:Connect(function(player)
		if player:GetAttribute("Team") ~= "Tow" or c.state ~= "open" or puzzles[player] then
			return
		end
		if not Crews.has(player, "Toolkit") then
			return
		end
		c.state, c.by, c.at = "busy", player, os.clock()
		prompt.Enabled = false
		-- the bucket truck reaches up by itself
		local truck = Vehicles.out(player)
		if truck and truck:GetAttribute("CarId") == "Lifter" and truck.PrimaryPart and Util.dist2(truck.PrimaryPart.Position, c.pos) < 75 then
			c.lifter = truck
			truck:SetAttribute("Reach", c.look)
		end
		c.prompt = prompt
		puzzles[player] = { call = c, at = os.clock(), pos = c.pos }
		Net.send(player, "Puzzle", { game = c.game, title = c.title, look = c.look, easy = level(player, "Tow") >= 4, seed = rng:NextInteger(1, 1e6) })
		Calls.changed("Tow")
	end)
	return c
end

local function release(c)
	if c.lifter and c.lifter.Parent then
		c.lifter:SetAttribute("Reach", nil)
	end
	c.lifter = nil
end

local function repairDone(player: Player, c: any, mistakes: number)
	local lvl = level(player, "Tow")
	local lifted = c.lifter ~= nil
	local pay = c.pay * (lvl >= 12 and 1.3 or lvl >= 8 and 1.15 or 1) * (lifted and 1.25 or 1) * (mistakes == 0 and 1.1 or 1)
	if c.signal then
		c.signal:SetAttribute("Broken", nil)
	end
	release(c)
	c.state = "done"
	pay = math.floor(pay)
	Calls.reward(c, { player }, pay, c.xp, "Repair done")
	Net.send(player, "CallDone", (c.signal and "Stoplight fixed" or "Running again") .. (lifted and ", with the Lifter" or ""), pay, c.xp)
	Calls.finish(c)
end

local function repairStep(c)
	if c.state ~= "busy" then
		return
	end
	local p = c.by
	local pos = p.Parent and onFoot(p)
	if not pos or Util.dist2(pos, c.pos) > 34 or os.clock() - c.at > 180 or p:GetAttribute("Team") ~= "Tow" then
		if p.Parent then
			Net.send(p, "PuzzleOver")
		end
		puzzles[p] = nil
		release(c)
		c.state, c.by = "open", nil
		c.prompt.Enabled = true
		Calls.changed("Tow")
	end
end

-- -------------------------------------------------------------- ATMs

local atms = {}
local function atmDone(player: Player, a: any, mistakes: number)
	a.ready = os.clock() + Config.AtmWait
	a.part:SetAttribute("Empty", workspace:GetServerTimeNow() + Config.AtmWait)
	a.prompt.Enabled = false
	task.delay(Config.AtmWait, function()
		a.prompt.Enabled = true
		a.part:SetAttribute("Empty", nil)
	end)
	local pay = (Config.AtmPay[1] + Config.AtmPay[2] * level(player, "Street")) * math.max(0.4, 1 - mistakes * 0.15)
	Economy.give(player, pay, "ATM cracked")
	Economy.xp(player, "Street", 45)
	Heat.add(player, 2)
	Net.send(player, "Toast", "The alarm is on. Get out of here!", "warn")
	local c = { team = "Police", kind = "alarm", title = "ATM alarm", detail = Roads.area(a.pos), pos = a.pos, pay = 900, xp = 40, extra = true }
	Calls.register(c)
	Net.near(a.pos, 260, "Alarm", a.pos)
end

local function alarmStep(c)
	if os.clock() - c.born > 90 then
		Calls.finish(c)
		return
	end
	for _, p in Calls.onDuty("Police") do
		if Util.dist2(Vehicles.position(p), c.pos) < 45 then
			Calls.reward(c, { p }, c.pay, c.xp, "First on scene")
			Net.send(p, "CallDone", "Alarm checked", c.pay, c.xp)
			Calls.finish(c)
			return
		end
	end
end

local function buildAtms()
	for i, s in Spots.atm do
		local a = { pos = V3(s[1], s[2], s[3]), ready = 0 }
		a.part, a.prompt = handle(a.pos, "Crack it", "ATM", 0.6, "Street")
		a.part.Name = "Atm" .. i
		CollectionService:AddTag(a.part, "AtmSpot")
		a.prompt.Triggered:Connect(function(player)
			if player:GetAttribute("Team") ~= "Street" then
				Net.send(player, "Toast", "Not in this uniform.", "warn")
				return
			end
			local other = a.by and puzzles[a.by]
			if puzzles[player] or other and other.atm == a or os.clock() < a.ready or not onFoot(player) then
				return
			end
			a.by = player
			puzzles[player] = { atm = a, at = os.clock(), pos = a.pos }
			Net.send(player, "Puzzle", { game = "atm", title = "Crack the ATM", look = a.pos + V3(0, 4.6, 0), seed = rng:NextInteger(1, 1e6) })
		end)
		atms[i] = a
	end
end

-- ------------------------------------------------------- lost hikers

local stories = { "Followed a lizard", "Phone at 1 percent", "Said it was a shortcut", "Lost a race with the sun", "Ran out of water", "Looking for the salt lake" }

local function hikerCall(near: Vector3, lvl: number)
	local pool = {}
	for _, s in Spots.wild do
		if not Calls.used(s) and Util.dist2(near, V3(s[1], 0, s[3])) > 160 then
			table.insert(pool, s)
		end
	end
	if #pool == 0 then
		return nil
	end
	local a, r = rng:NextNumber(0, 6.28), rng:NextNumber(25, 75)
	Calls.medical(near, lvl, {
		spot = pool[rng:NextInteger(1, #pool)], title = "Lost in the desert", detail = stories[rng:NextInteger(1, #stories)] .. ". Search the circle.",
		pay = 5200 + lvl * 160, xp = 150, lost = V3(math.cos(a) * r, 0, math.sin(a) * r), radius = 110,
	})
	return true
end

-- --------------------------------------------------------- air drops

local goals = {
	{ "Dustbowl Clinic", Map.Places.Clinic }, { "Dry Creek", Map.Places.DryCreek }, { "Rattlesnake Oil", Map.Places.OilField }, { "Dustbowl Airstrip", { x = 1400, z = 1010, y = 6 } },
}
local hauls = { Dune = 1, Nomad = 1.4, Warden = 1, Medic = 0.9, Engine = 1 }

local function supplyAt(at: Vector3, lvl: number, by: Player?): any
	local lands = workspace:GetServerTimeNow() + 17
	local a = rng:NextNumber(0, 6.28)
	Net.all("Plane", at, V3(math.cos(a), 0, math.sin(a)), lands)
	local c = Calls.register({ team = "Rescue", kind = "supply", title = "Air drop", detail = Roads.area(at) .. (by and ", called in by " .. by.DisplayName or ""), pos = at, pay = 4600 + lvl * 150, xp = 140, lands = lands, extra = by ~= nil })
	return c
end

local function supplyCall(near: Vector3, lvl: number)
	local pool = {}
	for _, s in Spots.supply do
		if not Calls.used(s) and Util.dist2(near, V3(s[1], 0, s[3])) > 160 then
			table.insert(pool, s)
		end
	end
	if #pool == 0 then
		return nil
	end
	local s = pool[rng:NextInteger(1, #pool)]
	return supplyAt(V3(s[1], s[2], s[3]), lvl)
end

local function crateDown(c)
	local crate = ReplicatedStorage.Assets.Kits.Crate:Clone()
	crate.Name = "SupplyCrate"
	crate.Size *= 1.15
	crate.Color = Color3.fromRGB(255, 236, 214)
	crate.Anchored = true
	crate.CanCollide = true
	crate.CFrame = CFrame.new(c.pos) * CFrame.Angles(0, rng:NextNumber(0, 6), 0) * CFrame.new(crate:GetAttribute("Offset") * 1.15)
	crate.Parent = folder
	CollectionService:AddTag(crate, "Supply")
	c.model = crate
	local p = Calls.prompt(crate, "Load it", "Supplies", 1.4, "Rescue")
	p.Triggered:Connect(function(player)
		if player:GetAttribute("Team") ~= "Rescue" or c.state ~= "open" then
			return
		end
		local van = Vehicles.out(player)
		local id = van and van:GetAttribute("CarId")
		if not van or not hauls[id] or not van.PrimaryPart or Util.dist2(van.PrimaryPart.Position, c.pos) > 50 then
			Net.send(player, "Toast", "Park your rescue vehicle next to the crate first.", "warn")
			return
		end
		if van:FindFirstChild("SupplyCrate") then
			Net.send(player, "Toast", "You already have one on board.", "warn")
			return
		end
		p:Destroy()
		CollectionService:RemoveTag(crate, "Supply")
		c.state, c.by, c.van = "transport", player, van
		-- onto the bed of the Nomad, onto the roof of everything else
		crate.Anchored = false
		crate.CanCollide = false
		crate.Massless = true
		local root = van.PrimaryPart
		local up = id == "Nomad" and 7.0 - van:GetAttribute("RootY") or van:GetAttribute("Height") - van:GetAttribute("RootY") + (id == "Dune" and 2.6 or 2)
		crate.Size *= id == "Nomad" and 1 or 0.72
		crate.CFrame = root.CFrame * CFrame.new(0, up, id == "Nomad" and 6 or 3)
		local w = Instance.new("WeldConstraint")
		w.Part0, w.Part1 = root, crate
		w.Parent = crate
		crate.Parent = van
		local best, bd = goals[1], 0
		for _, g in goals do
			local d = Util.dist2(c.pos, V3(g[2].x, 0, g[2].z))
			if d > 420 and (bd == 0 or rng:NextNumber() < 0.45) then
				best, bd = g, d
			end
		end
		local to = V3(best[2].x, best[2].y or 0, best[2].z)
		local d = Roads.length(Roads.route(c.pos, to))
		c.pay = math.floor((c.pay + d * 1.4) * hauls[id])
		c.pos = to
		Net.send(player, "Job", { kind = "supply", title = "Bring the supplies to " .. best[1], place = best[1], x = to.X, y = to.Y, z = to.Z, pay = c.pay })
		Calls.changed("Rescue")
	end)
end

local function supplyStep(c)
	if c.state == "open" then
		if not c.model and workspace:GetServerTimeNow() >= c.lands then
			crateDown(c)
			Calls.changed("Rescue")
		end
		return
	elseif c.state ~= "transport" then
		return
	end
	local player, van = c.by, c.van
	if not player.Parent or player:GetAttribute("Team") ~= "Rescue" or not van.Parent then
		if player.Parent then
			Net.send(player, "JobOver", "The supplies fell off.")
		end
		Calls.finish(c)
		return
	end
	if van.PrimaryPart and Util.dist2(van.PrimaryPart.Position, c.pos) < 42 and Vehicles.speed(player) < 16 then
		local pay = math.floor(c.pay * (level(player, "Rescue") >= 13 and 1.15 or 1))
		Calls.reward(c, { player }, pay, c.xp, "Supplies delivered")
		Net.send(player, "CallDone", "Supplies delivered", pay, c.xp)
		Calls.finish(c)
	end
end

-- ------------------------------------------------------------ backup

local lastBackup: { [Player]: number } = {}
local function backup(player: Player)
	local team = player:GetAttribute("Team")
	local pos = Vehicles.position(player)
	if team == "Street" or not pos then
		return false, "Nobody's coming."
	end
	local wait = 60 - (os.clock() - (lastBackup[player] or -99))
	if wait > 0 then
		return false, "Try again in " .. math.ceil(wait) .. "s."
	end
	local friends = 0
	for _, p in Calls.onDuty(team) do
		if p ~= player then
			friends += 1
		end
	end
	if friends == 0 then
		return false, "You're the only one on duty."
	end
	lastBackup[player] = os.clock()
	Calls.register({ team = team, kind = "backup", title = player.DisplayName .. " needs backup", detail = Roads.area(pos), pos = pos, pay = 400, xp = 25, who = player, extra = true })
	return true
end

local function backupStep(c)
	local pos = c.who.Parent and Vehicles.position(c.who)
	if not pos or os.clock() - c.born > 75 then
		Calls.finish(c)
		return
	end
	if (pos - c.pos).Magnitude > 30 then
		c.pos = pos
		Calls.changed(c.team)
	end
	for _, p in Calls.onDuty(c.team) do
		if p ~= c.who and Util.dist2(Vehicles.position(p), pos) < 55 then
			Calls.reward(c, { p }, c.pay, c.xp, "Backup")
			Net.send(p, "CallDone", "Backup arrived", c.pay, c.xp)
			Net.send(c.who, "Toast", p.DisplayName .. " is here.", "good")
			Calls.finish(c)
			return
		end
	end
end

local lastFlare: { [Player]: number } = {}

function FieldWork.start()
	folder = workspace:WaitForChild("Scenes")
	Calls.maker("Tow", 0.55, repairCall)
	Calls.maker("Rescue", 0.24, hikerCall)
	Calls.maker("Rescue", 0.24, supplyCall)
	Calls.step("repair", repairStep)
	Calls.step("supply", supplyStep)
	Calls.step("alarm", alarmStep)
	Calls.step("backup", backupStep)
	buildAtms()
	Kits.onFlare = function(player, pos)
		if player:GetAttribute("Team") ~= "Rescue" or pos.X < 1000 or level(player, "Rescue") < 4 then
			return
		end
		local wait = Config.SupplyFlareWait - (os.clock() - (lastFlare[player] or -999))
		if wait > 0 then
			Net.send(player, "Toast", "The plane is refuelling. " .. math.ceil(wait) .. "s.", "warn")
			return
		end
		lastFlare[player] = os.clock()
		Net.send(player, "Toast", "Supply plane is on its way to your flare.", "good")
		supplyAt(pos, level(player, "Rescue"), player)
	end
	Net.on("Backup", {}, 1, backup)
	Net.on("PuzzleDone", { "number" }, 1, function(player, mistakes)
		local q = puzzles[player]
		local pos = onFoot(player)
		if not q or not pos or Util.dist2(pos, q.pos) > 34 or os.clock() - q.at < 4.5 then
			return
		end
		puzzles[player] = nil
		local n = math.clamp(math.floor(mistakes), 0, 20)
		if q.atm then
			atmDone(player, q.atm, n)
		elseif q.call.state == "busy" and q.call.by == player then
			repairDone(player, q.call, n)
		end
	end)
	Net.on("PuzzleQuit", {}, 2, function(player)
		local q = puzzles[player]
		puzzles[player] = nil
		if q and q.call and q.call.state == "busy" and q.call.by == player then
			release(q.call)
			q.call.state, q.call.by = "open", nil
			q.call.prompt.Enabled = true
			Calls.changed("Tow")
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		puzzles[player], lastBackup[player], lastFlare[player] = nil, nil, nil
	end)
	-- ATMs: walking away gives up
	task.spawn(function()
		while true do
			task.wait(0.5)
			for player, q in puzzles do
				if q.atm then
					local pos = onFoot(player)
					if not pos or Util.dist2(pos, q.pos) > 20 or os.clock() - q.at > 90 then
						puzzles[player] = nil
						Net.send(player, "PuzzleOver")
					end
				end
			end
		end
	end)
end

return FieldWork
