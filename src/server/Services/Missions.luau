--[[
	Missions: runs the story. The list of missions is in Shared.Story, this file knows how each kind of stage is played.
	Every stage is a checkpoint: whoever fails is back in the right car at the start of that stage a moment later.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Bays = require(Shared.Bays)
local Cars = require(Shared.Cars)
local Jumps = require(Shared.StuntJumps)
local Map = require(Shared.MapData)
local Net = require(Shared.Net)
local Story = require(Shared.Story)
local Util = require(Shared.Util)
local Dailies = require(script.Parent.Dailies)
local Data = require(script.Parent.Data)
local Economy = require(script.Parent.Economy)
local Heat = require(script.Parent.Heat)
local HotList = require(script.Parent.HotList)
local Npc = require(script.Parent.Npc)
local Stunts = require(script.Parent.Stunts)
local Vehicles = require(script.Parent.Vehicles)

local V3 = Vector3.new
local Missions = {}
local active: { [Player]: any } = {}

local function stage(s): any
	return s.m.stages[s.i]
end

-- ------------------------------------------------------------- telling

-- Where the stage wants the player to go right now, if anywhere
local function target(s): (Vector3?, string?)
	local st = stage(s)
	if st.kind == "steal" then
		return s.car and s.car.PrimaryPart and s.car.PrimaryPart.Position, Cars.get(st.car).full
	elseif st.kind == "deliver" then
		return V3(st.to[1], st.to[2], st.to[3]), st.to[4]
	elseif st.kind == "points" then
		local n = Map.Nodes[st.list[s.k]]
		return V3(n[1], n[3] or 0, n[2]), "Checkpoint " .. s.k .. " of " .. #st.list
	elseif st.kind == "jump" then
		local j = Jumps[st.id]
		return (j.base * CFrame.new(0, 0, 130)).Position, j.name
	elseif st.kind == "chase" then
		return s.unit and not s.unit.dead and s.unit.root.Position or nil, Cars.get(st.car).full
	end
	return nil, st.kind == "escape" and "Stay out of sight" or "Keep moving"
end

local function tell(player: Player, s, fresh: boolean?)
	local st = stage(s)
	local pos, place = target(s)
	Net.send(player, "Job", {
		kind = "mission", mission = s.m.id, title = st.text, place = place, x = pos and pos.X, y = pos and pos.Y, z = pos and pos.Z,
		time = s.ends and s.ends - os.clock() or nil, stage = s.i, stages = #s.m.stages,
	})
	if fresh then
		Net.send(player, "Stage", { id = s.m.id, i = s.i, text = st.text, say = not s.again and st.say or nil, jump = st.kind == "jump" and st.id or nil })
	end
end

-- ---------------------------------------------------------------- cars

-- The parking spot, or the next free place beside it when someone else's car stands there
local beside = { V3(0, 0, 0), V3(0, 0, 16), V3(10, 0, 0), V3(-10, 0, 0), V3(0, 0, -16), V3(10, 0, 16), V3(-10, 0, 16) }
local function room(cf: CFrame): CFrame
	HotList.clear(cf.Position)
	local solid = RaycastParams.new()
	solid.FilterDescendantsInstances = { workspace.Vehicles }
	solid.RespectCanCollide = true
	for _, o in beside do
		local at = cf * CFrame.new(o)
		local way = cf:VectorToWorldSpace(o)
		local wall = o.Magnitude > 0 and workspace:Raycast(cf.Position + V3(0, 2.5, 0), way + way.Unit * 7, solid)
		if not wall and not Vehicles.near(at.Position, 9) then
			return at
		end
	end
	return cf
end

-- A car that belongs to the mission. Only this player can drive it. It takes a third less damage than others, because it
-- has to last through a chase and often may not arrive as a wreck
local STURDY = 0.35
local function missionCar(player: Player, s, id: string, cf: CFrame): Model
	local model = Vehicles.spawn({ id = id, cf = cf, kind = "hot", look = { paint = Cars.get(id).paint, plate = "ROUTE 18" } })
	model:SetAttribute("BoostedBy", player.UserId)
	model:SetAttribute("Mission", s.m.id)
	model:SetAttribute("Armor", math.max(model:GetAttribute("Armor") or 0, STURDY))
	local old = model.PrimaryPart:FindFirstChild("BoostPrompt")
	if old then
		old:Destroy()
	end
	local p = Instance.new("ProximityPrompt")
	p.Name = "MissionPrompt"
	p.ActionText = "Get in"
	p.ObjectText = Cars.get(id).full
	p.HoldDuration = 0.35
	p.RequiresLineOfSight = false
	p.MaxActivationDistance = 22 -- also from your own car next to it
	p.Parent = model.PrimaryPart
	p.Triggered:Connect(function(who)
		if who == player and active[player] == s and model.Parent then
			-- the car you came in drives itself home
			local mine = Vehicles.out(player)
			if mine and mine ~= model then
				player:SetAttribute("Moving", true)
				Vehicles.remove(mine)
				task.wait(0.12)
			end
			Vehicles.sit(player, model, "DriverSeat")
			task.delay(0.6, function()
				player:SetAttribute("Moving", nil)
			end)
		end
	end)
	return model
end

local function dropCar(player: Player, s)
	if s.car and s.car.Parent then
		if Vehicles.of(player) == s.car then
			player:SetAttribute("Moving", true)
			task.delay(0.8, function()
				player:SetAttribute("Moving", nil)
			end)
		end
		Vehicles.remove(s.car)
	end
	s.car = nil
end

-- puts the player into their own car on the road next to pos
local function ownCar(player: Player, pos: Vector3): Model?
	local data = Data.get(player)
	local cf = Vehicles.roadside(pos)
	if not data or not cf or next(data.cars) == nil then
		return nil
	end
	player:SetAttribute("Moving", true)
	Heat.move(player, cf * CFrame.new(-8, 0.6, 0))
	local model = Vehicles.summon(player, data.cars[data.current] and data.current or next(data.cars), cf)
	task.wait(0.35)
	if model and model.Parent and player.Parent then
		Vehicles.sit(player, model, "DriverSeat")
	end
	player:SetAttribute("Moving", nil)
	return model
end

-- ------------------------------------------------------- start and end

local function quiet(player: Player, s)
	if s.unit then
		if not s.unit.dead then
			Npc.remove(s.unit)
		end
		s.unit = nil
	end
	Npc.callOff(player)
	player:SetAttribute("Bomb", nil)
	player:SetAttribute("BombLow", nil)
	player:SetAttribute("DropBlocked", nil)
end

local function over(player: Player, s, text: string?)
	quiet(player, s)
	active[player] = nil
	player:SetAttribute("Mission", nil)
	Net.send(player, "JobOver", text or "Mission over.")
end

local fail

local function chaseCar(player: Player, s, st)
	local near = Vehicles.position(player) or s.m.pos
	local u = Npc.runner(st.car, near, st.top, { paint = Cars.get(st.car).paint, plate = "MINE" })
	if not u then
		return
	end
	s.unit = u
	u.chaser = player
	u.model:SetAttribute("Mission", s.m.id)
	local last = 0
	u.root.Touched:Connect(function(other)
		local model = other:FindFirstAncestorOfClass("Model")
		if model and model == Vehicles.of(player) and os.clock() - last > 0.6 then
			last = os.clock()
			local hit = (model.PrimaryPart.AssemblyLinearVelocity - u.root.AssemblyLinearVelocity).Magnitude
			Npc.hurt(u.model, 12 + math.min(hit, 80) * 0.3)
			Net.send(player, "HitMark", "car")
		end
	end)
end

local function enter(player: Player, s, i: number)
	quiet(player, s)
	s.i, s.k, s.low, s.lost = i, 1, 0, 0
	local st = stage(s)
	s.born = os.clock()
	-- after two failed tries at the same stage it gets a little easier with every further one
	local ease = s.triesAt == i and math.clamp(s.tries - 1, 0, 3) or 0
	local time = st.time and (st.kind == "bomb" and st.time or math.floor(st.time * (1 + ease * 0.12)))
	s.ends = time and st.kind ~= "bomb" and os.clock() + time or nil
	s.left, s.armed = time, false
	s.grace = 3.2 + ease * 1.2 -- seconds you may be too slow for the bomb
	s.crew = st.crew and { n = math.max(1, st.crew - ease), at = os.clock() + 3 } or nil
	-- where to start again from
	local mine = Vehicles.of(player)
	s.from = { pos = Vehicles.position(player) or s.m.pos, cf = mine and mine.PrimaryPart and mine.PrimaryPart.CFrame or nil, car = s.car ~= nil and mine == s.car }
	if st.kind == "steal" and not s.car then
		local cf = s.wreck or room(CFrame.new(st.at[1], st.at[2], st.at[3]) * CFrame.Angles(0, math.rad(st.at[4]), 0))
		s.car = missionCar(player, s, st.car, cf)
		s.carId = st.car
	elseif st.kind == "chase" then
		chaseCar(player, s, st)
	end
	-- the stars belong to the checkpoint: failing is not a way to get rid of them
	s.stars = math.max(st.heat or 0, s.again and s.stars or Heat.get(player))
	if s.stars > 0 then
		Heat.atLeast(player, math.max(1, s.stars - ease))
	end
	Heat.breathe(player)
	tell(player, s, true)
end

local function pass(player: Player, s)
	local data = Data.get(player)
	Dailies.add(player, "mission")
	local t = os.clock() - s.started
	local at = s.car and s.car.PrimaryPart and s.car.PrimaryPart.Position or Vehicles.position(player) or s.m.pos
	quiet(player, s)
	active[player] = nil
	player:SetAttribute("Mission", nil)
	Heat.clear(player)
	if not data then
		return
	end
	local medal = Story.medal(s.m, t)
	local story = data.story
	local first = s.m.n > story.at
	if first then
		story.at = s.m.n
	end
	story.medals[s.m.id] = math.min(story.medals[s.m.id] or 9, medal)
	story.times[s.m.id] = math.min(story.times[s.m.id] or 9999, math.floor(t * 100) / 100)
	Data.touch(player, "story")
	local pay = Economy.give(player, s.m.pay * (first and 1 or Story.replay) * Story.bonus[medal], "Mission", true)
	Economy.xp(player, "Street", first and 150 + s.m.n * 60 or 60)
	local last = first and s.m.n == #Story.list
	if last and not data.finishes[Story.paint] then
		data.finishes[Story.paint] = true
		Data.touch(player, "finishes")
	end
	Net.send(player, "MissionPassed", { id = s.m.id, time = t, medal = medal, pay = pay, last = last })
	if last then
		Net.all("News", player.DisplayName .. " finished the whole story", player.UserId)
	end
	if s.parked then
		task.wait(Bays.scene - Bays.pay)
	end
	if s.car then
		dropCar(player, s)
		task.wait(0.25)
		ownCar(player, at)
	end
end

fail = function(player: Player, s, why: string)
	if s.failed or s.parked or active[player] ~= s then
		return
	end
	s.failed = os.clock()
	s.tries = s.triesAt == s.i and s.tries + 1 or 1
	s.triesAt = s.i
	quiet(player, s)
	Heat.clear(player)
	Net.send(player, "MissionFailed", { id = s.m.id, why = why })
end

local function retry(player: Player, again: boolean)
	local s = active[player]
	if not s or not s.failed or s.busy then
		return
	end
	if not again then
		dropCar(player, s)
		over(player, s, s.m.name .. " can wait. " .. s.m.from .. " will be there.")
		if not Vehicles.of(player) and not Vehicles.out(player) then
			ownCar(player, Vehicles.position(player) or s.m.pos)
		end
		return
	end
	s.busy = true
	-- somebody who was knocked out has to be back on their feet first
	local t0 = os.clock()
	while player.Parent and os.clock() - t0 < 9 do
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 and not player:GetAttribute("Moving") then
			break
		end
		task.wait(0.15)
	end
	if not player.Parent then
		return
	end
	local from = s.from
	local cf = Vehicles.roadside(from.pos) or from.cf or CFrame.new(from.pos)
	if from.car and s.carId then
		if Vehicles.out(player) then
			player:SetAttribute("Moving", true)
			Vehicles.remove(Vehicles.out(player))
		end
		dropCar(player, s)
		Heat.move(player, cf * CFrame.new(-8, 0.6, 0))
		s.car = missionCar(player, s, s.carId, cf)
		task.wait(0.3)
		Vehicles.sit(player, s.car, "DriverSeat")
	else
		if stage(s).kind == "steal" then
			dropCar(player, s) -- a fresh one
		end
		ownCar(player, from.pos)
	end
	s.failed, s.busy, s.again = nil, nil, true
	if active[player] == s then
		local keep = s.from
		enter(player, s, s.i)
		if not s.from.cf then
			s.from = keep
		end
	end
end

local function start(player: Player, id: string)
	local m = Story[id]
	local data = Data.get(player)
	local pos = Vehicles.position(player)
	if type(m) ~= "table" or not m.stages or not data or not pos then
		return false, "That did not work."
	elseif player:GetAttribute("Team") ~= "Street" then
		return false, "Missions are for the Street Crew. Clock off first."
	elseif active[player] then
		return false, "One mission at a time."
	elseif data.tut < 5 or next(data.cars) == nil then
		return false, "Finish your first jobs first."
	elseif m.n > data.story.at + 1 then
		return false, "That one comes later."
	elseif HotList.running(player) then
		return false, "Deliver the hot car first."
	elseif Heat.get(player) > 0 then
		return false, "Lose the cops first."
	elseif Util.dist2(pos, m.pos) > 45 then
		return false, "Drive to the marker first."
	elseif not Vehicles.of(player) then
		return false, "Come in a car."
	end
	local s = { m = m, i = 1, started = os.clock() }
	active[player] = s
	player:SetAttribute("Mission", id)
	Net.send(player, "MissionStart", id)
	enter(player, s, 1)
	return true
end

-- -------------------------------------------------------------- stages

local function done(player: Player, s)
	s.again = nil
	if s.i >= #s.m.stages then
		pass(player, s)
	else
		enter(player, s, s.i + 1)
	end
end

local play = {}

function play.steal(player, s)
	if not s.car or not s.car.Parent then
		fail(player, s, "The car is gone")
	elseif Vehicles.of(player) == s.car then
		done(player, s)
	end
end

function play.escape(player, s)
	if Heat.get(player) == 0 then
		done(player, s)
	end
end

function play.deliver(player, s, st, dt, pos)
	if st.hp and s.car and (s.car:GetAttribute("Hp") or 100) < st.hp then
		fail(player, s, "The car was worth something. Was.")
		return
	end
	local b = Bays.near(st.to[1], st.to[3])
	local parked = Bays.parked(b, pos, Vehicles.speed(player))
	player:SetAttribute("DropBlocked", Bays.close(b, pos) and Heat.get(player) > 0 or nil)
	if parked then
		if Heat.get(player) == 0 then
			s.parked = true -- from here on nothing can go wrong any more
			Net.send(player, "Parked", b.id)
			task.delay(Bays.pay, function()
				if active[player] == s and player.Parent then
					done(player, s)
				end
			end)
		elseif os.clock() > (s.told or 0) then
			s.told = os.clock() + 5
			Net.send(player, "Toast", "Not with the cops outside! Shake them first.", "warn")
		end
	end
end

function play.points(player, s, st, dt, pos)
	local n = Map.Nodes[st.list[s.k]]
	if Util.dist2(pos, V3(n[1], 0, n[2])) < 42 and math.abs(pos.Y - (n[3] or 0)) < 40 then
		s.k += 1
		if s.k > #st.list then
			done(player, s)
		else
			Net.send(player, "MissionPing", s.k)
			tell(player, s)
		end
	elseif os.clock() > s.ends then
		fail(player, s, "Out of time")
	end
end

function play.jump()
	-- Stunts tells us, see Missions.start
end

function play.bomb(player, s, st, dt)
	local mph = Vehicles.speed(player)
	if not s.armed then
		s.armed = mph >= st.mph
		if not s.armed and os.clock() - s.born > 20 then
			fail(player, s, "Too slow")
			return
		end
	else
		s.left -= dt
		s.low = mph < st.mph and s.low + dt or math.max(0, s.low - dt * 1.5)
		if s.low > s.grace then
			local model = Vehicles.of(player)
			if model then
				Vehicles.hurt(model, 100)
			end
			fail(player, s, "You were too slow")
			return
		elseif s.left <= 0 then
			player:SetAttribute("Bomb", nil)
			player:SetAttribute("BombLow", nil)
			done(player, s)
			return
		end
	end
	player:SetAttribute("Bomb", math.ceil(s.left * 10) / 10)
	player:SetAttribute("BombLow", s.armed and math.floor(s.low / s.grace * 20) / 20 or 0)
end

function play.chase(player, s, st, dt, pos)
	local u = s.unit
	if not u or u.dead then
		-- the road network lost him: send another one instead of failing the player
		s.unit = nil
		chaseCar(player, s, st)
		return
	end
	local at = u.root.Position
	if u.hp <= 0 then
		if u.root.AssemblyLinearVelocity.Magnitude < 12 and Util.dist2(at, pos) < 140 then
			s.wreck = CFrame.lookAt(at, at + Util.flat(u.root.CFrame.LookVector)) * CFrame.new(0, -(u.model:GetAttribute("RootY") or 2), 0)
			done(player, s)
		end
		return
	end
	if Util.dist2(at, pos) < 85 then
		-- somebody on his bumper makes him careless, more so the longer it goes on
		Npc.hurt(u.model, dt * (2.4 + math.clamp((os.clock() - s.born - 60) / 30, 0, 4)))
	end
	s.lost = Util.dist2(at, pos) > 620 and s.lost + dt or 0
	if s.lost > 7 then
		fail(player, s, "He got away")
		return
	end
	if os.clock() > (s.next or 0) then
		s.next = os.clock() + 0.6
		tell(player, s)
	end
end

local needsCar = { escape = true, deliver = true, points = true, bomb = true, jump = true }
local function step(dt: number)
	for player, s in active do
		if not player.Parent then
			active[player] = nil
			continue
		end
		if player:GetAttribute("Team") ~= "Street" then
			dropCar(player, s)
			over(player, s, "You changed sides in the middle of a mission.")
			continue
		end
		if s.failed then
			if os.clock() - s.failed > 90 then
				task.spawn(retry, player, false)
			end
			continue
		end
		local pos = Vehicles.position(player)
		if not pos or s.parked then
			continue
		end
		local st = stage(s)
		if s.car and needsCar[st.kind] then
			if not s.car.Parent or not s.car.PrimaryPart then
				fail(player, s, "The car is gone")
				continue
			elseif s.car:GetAttribute("Wrecked") then
				fail(player, s, "The car is wrecked")
				continue
			end
			s.out = Vehicles.of(player) ~= s.car and (s.out or 0) + dt or 0
			if s.out > 25 or s.out > 3 and Util.dist2(pos, s.car.PrimaryPart.Position) > 260 then
				fail(player, s, "You left the car behind")
				continue
			end
			if s.out > 0 and (st.kind == "deliver" or st.kind == "points" or st.kind == "bomb") then
				continue
			end
		end
		-- a rival crew that wants the same car: whoever is put out of action is replaced once
		if s.crew and os.clock() > s.crew.at then
			if s.crew.n > 0 then
				local n = Npc.hunters(player, s.crew.n, st.crewCar or "Grit", st.crewTop or 112)
				s.crew.n -= n
				s.crew.at = os.clock() + 2
			else
				s.crew = nil
			end
		end
		if s.ends and st.kind ~= "points" and os.clock() > s.ends then
			fail(player, s, "Out of time")
			continue
		end
		local ok, err = pcall(play[st.kind], player, s, st, dt, pos)
		if not ok then
			warn("[Missions]", s.m.id, st.kind, err)
			fail(player, s, "Something went wrong")
		end
	end
end

-- Being caught or knocked out in the middle of a mission costs a retry, never money
function Missions.caught(player: Player, how: string): boolean
	local s = active[player]
	if not s or s.failed then
		return s ~= nil
	end
	fail(player, s, how == "down" and "You were knocked out" or "The cops got you")
	return true
end

function Missions.running(player: Player): boolean
	return active[player] ~= nil
end

function Missions.start()
	Heat.caught = Missions.caught
	Net.on("Mission", { "string" }, 1, start)
	Net.on("MissionRetry", { "boolean" }, 1, retry)
	Net.on("MissionQuit", {}, 1, function(player)
		local s = active[player]
		if s and not s.busy then
			if not s.failed then
				s.failed = os.clock()
				quiet(player, s)
				Heat.clear(player)
			end
			retry(player, false)
		end
	end)
	Stunts.onLand(function(player, id)
		local s = active[player]
		local st = s and not s.failed and stage(s)
		if st and st.kind == "jump" and st.id == id then
			done(player, s)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		local s = active[player]
		if s then
			quiet(player, s)
			if s.car and s.car.Parent then
				Vehicles.remove(s.car)
			end
			active[player] = nil
		end
	end)
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(0.15)
			local now = os.clock()
			local ok, err = pcall(step, now - last)
			last = now
			if not ok then
				warn("[Missions]", err)
			end
		end
	end)
end

return Missions
