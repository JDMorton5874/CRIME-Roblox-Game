--[[
	Combat: who may shoot whom, and what a hit does.
	Nobody can hurt a peaceful player. You can be shot when you are wanted, or when you fired first.
	Police on duty can be shot by people who are wanted or already fighting.
	The shooter's device says what it hit, the server checks that this was possible.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Gear = require(Shared.Gear)
local Impact = require(Shared.Impact)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Crews = require(script.Parent.Crews)
local Data = require(script.Parent.Data)
local Economy = require(script.Parent.Economy)
local Heat = require(script.Parent.Heat)
local HotList = require(script.Parent.HotList)
local Kits = require(script.Parent.Kits)
local Npc = require(script.Parent.Npc)
local Officers = require(script.Parent.Officers)
local Vehicles = require(script.Parent.Vehicles)

local V3 = Vector3.new
local Combat = {}
local guns = {} -- [player] = { [gear id] = { ammo, last, reloading } }
local lastHit = {} -- [player] = { by, t }
local since: { [Player]: number } = {} -- when they joined

local function hostile(player: Player): boolean
	return (player:GetAttribute("Hostile") or 0) > workspace:GetServerTimeNow()
end
local function setHostile(player: Player)
	player:SetAttribute("Hostile", workspace:GetServerTimeNow() + Config.HostileTime)
end

-- somebody in their first minutes who has not started anything
local function newcomer(player: Player): boolean
	return Economy.level(player, "Street") == 1 and os.clock() - (since[player] or 0) < Config.NewPlayerShield
end

function Combat.canHurt(a: Player, b: Player): boolean
	if a == b then
		return false
	end
	if newcomer(b) and not hostile(b) then
		return false
	end
	local ta, tb = a:GetAttribute("Team"), b:GetAttribute("Team")
	if ta == tb and ta ~= "Street" then
		return false
	end
	if ta == "Rescue" or ta == "Tow" then
		return false
	end
	if ta == "Police" and Heat.protected(b) and not hostile(b) then
		return false
	end
	if Heat.get(b) > 0 or hostile(b) then
		return true
	end
	if tb == "Police" then
		return Heat.get(a) > 0 or hostile(a)
	end
	return false
end

local function state(player, id)
	guns[player] = guns[player] or {}
	local g = guns[player][id]
	if not g then
		g = { ammo = Gear.list[id].clip, last = 0 }
		guns[player][id] = g
	end
	return g
end

local function holding(player: Player, id: string): Tool?
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	return tool and tool:GetAttribute("Gear") == id and tool or nil
end

local function modelOf(inst: Instance?): (Model?, string?)
	local at = inst
	while at and at ~= workspace do
		if at.Parent == Vehicles.folder then
			return at :: Model, "car"
		elseif at.Parent == workspace:FindFirstChild("Npc") then
			return at :: Model, "npc"
		elseif at.Parent == workspace:FindFirstChild("Officers") then
			return at :: Model, "officer"
		elseif at:IsA("Model") and Players:GetPlayerFromCharacter(at) then
			return at, "person"
		end
		at = at.Parent
	end
	return nil, nil
end

local function knockout(victim: Player, by: Player?)
	local data = Data.get(victim)
	if not data then
		return
	end
	Crews.knockedOut(victim)
	victim:SetAttribute("Hostile", nil) -- the fight is over, nobody gets shot again while waking up
	local stars = Heat.get(victim)
	local cop = by and by:GetAttribute("Team") == "Police"
	if stars > 0 then
		local e = HotList.running(victim)
		if cop and by then
			local less = Heat.again(by, victim)
			local share = (e and not e.shared and e.pay * Config.BustShare or 1800 * stars) * 0.6 / less
			if e then
				e.shared = true -- the driver keeps the car, so its share is only paid once
			end
			Economy.give(by, share, "Stopped " .. victim.DisplayName)
			Economy.xp(by, "Police", (60 + stars * 40) / less)
		end
		Heat.clear(victim)
	end
	local took = Economy.fine(victim, math.min(data.cash * Config.KnockoutFine, 5000), "Hospital")
	Net.send(victim, "KnockedOut", by and by.DisplayName or "", took)
end

local function hitPlayer(shooter: Player, victim: Player, info: any, amount: number, from: Vector3)
	local hum = victim.Character and victim.Character:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return "none"
	end
	if not Combat.canHurt(shooter, victim) then
		return "peace"
	end
	-- a raised shield takes it, tasers too
	if not hum.SeatPart and Kits.block(victim, from, math.max(amount, 12)) == 0 then
		lastHit[victim] = { by = shooter, t = os.clock() }
		return "shield"
	end
	if info.stun then
		if not hum.SeatPart then
			victim:SetAttribute("Stunned", workspace:GetServerTimeNow() + info.stun)
			return "stun"
		end
		return "none"
	end
	lastHit[victim] = { by = shooter, t = os.clock() }
	-- a car around you takes half of it
	if hum.SeatPart then
		amount *= 0.5
	end
	if hum.Health - amount <= 0 then
		knockout(victim, shooter)
	end
	hum:TakeDamage(amount)
	return "hit"
end

local function shoot(player: Player, id: string, origin: Vector3, at: Vector3, target: Instance?, pellets: number?)
	local info = Gear.list[id]
	if not info or info.kind ~= "gun" or not Crews.has(player, id) then
		return
	end
	local tool = holding(player, id)
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not tool or not head or not hum or hum.Health <= 0 then
		return
	end
	local now = os.clock()
	local g = state(player, id)
	if g.ammo <= 0 and not g.reloading then
		tool:SetAttribute("Ammo", 0) -- a fresh copy of the gun shows a full clip, this count knows better
		return
	end
	if g.reloading and now < g.reloading or g.ammo <= 0 or now - g.last < 0.75 / info.rate then
		return
	end
	if hum.SeatPart and not info.car then
		return
	end
	if (player:GetAttribute("Stunned") or 0) > workspace:GetServerTimeNow() or player:GetAttribute("Caught") then
		return
	end
	g.reloading = nil
	g.last = now
	g.ammo -= 1
	tool:SetAttribute("Ammo", g.ammo)
	local ownSpeed = Vehicles.speed(player) * Config.MPH
	if (origin - head.Position).Magnitude > 12 + ownSpeed * 0.35 or (at - origin).Magnitude > info.range * 1.08 then
		return
	end
	Net.near(origin, 420, "Shot", player.UserId, id, origin, at)

	-- gunfire is never quiet
	if player:GetAttribute("Team") == "Street" and Npc.copsNear(origin, 240) + Officers.around(origin, 240) > 0 then
		Heat.atLeast(player, 1)
	end
	local model, kind = modelOf(target)
	if not model or not model.PrimaryPart then
		return
	end
	local part = model.PrimaryPart
	local slack = 13 + part.AssemblyLinearVelocity.Magnitude * 0.35
	if (part.Position - at).Magnitude > slack then
		return
	end
	local ray = at - origin
	if ray.Magnitude > 3 and workspace:Raycast(origin, ray - ray.Unit * 2.5, Vehicles.groundParams) then
		return
	end
	local n = info.pellets and math.clamp(math.floor(pellets or 1), 1, info.pellets) or 1
	local fade = 1 - 0.45 * math.clamp(ray.Magnitude / info.range, 0, 1)
	local result = "none"
	if kind == "person" then
		local victim = Players:GetPlayerFromCharacter(model)
		if victim then
			result = hitPlayer(player, victim, info, info.damage * n * fade, origin)
			if result == "hit" or result == "shield" then
				setHostile(player)
				if player:GetAttribute("Team") == "Street" then
					Heat.atLeast(player, victim:GetAttribute("Team") == "Police" and 3 or 2)
				end
			end
		end
	elseif kind == "npc" then
		local u = Npc.unit(model)
		if u and (u.kind == "cop" or u.kind == "parked") and player:GetAttribute("Team") == "Street" then
			local was = u.hp
			Npc.hurt(model, info.carDamage * n * fade)
			result = "car"
			setHostile(player)
			Heat.atLeast(player, 3)
			if was > 0 and u.hp <= 0 and u.kind == "cop" then
				result = "wreck"
				Economy.give(player, 600, "Cruiser stopped")
				Economy.xp(player, "Street", 25)
			end
		elseif u and u.kind == "runner" and player:GetAttribute("Team") == "Police" then
			Npc.hurt(model, info.carDamage * n * fade)
			u.hitBy = u.hitBy or {}
			u.hitBy[player] = true
			result = "car"
		else
			result = "peace"
		end
	elseif kind == "officer" then
		if player:GetAttribute("Team") ~= "Street" then
			result = "peace"
		elseif info.stun then
			Officers.stun(model, info.stun)
			result = "stun"
		else
			setHostile(player)
			result = Officers.hurt(model, info.damage * n * fade, ray.Unit * math.clamp(info.damage * n * 0.9, 12, 46) + V3(0, 9, 0)) and "oof" or "hit"
			Heat.atLeast(player, 3)
			if result == "oof" then
				-- every second one brings another star
				local downed = (player:GetAttribute("Downed") or 0) + 1
				player:SetAttribute("Downed", downed)
				if downed % 2 == 0 then
					Heat.atLeast(player, math.min(Heat.get(player) + 1, 5))
				end
			end
		end
	elseif kind == "car" then
		local victim = Vehicles.driver(model)
		if victim and Combat.canHurt(player, victim) and info.carDamage > 0 then
			Vehicles.hurt(model, info.carDamage * n * fade)
			result = "car"
			setHostile(player)
			if player:GetAttribute("Team") == "Street" then
				Heat.atLeast(player, victim:GetAttribute("Team") == "Police" and 3 or 2)
			end
		else
			result = "peace"
		end
	end
	Net.send(player, "HitMark", result)
end

-- One player's car hit another player's car. The hitting device says how hard, within what a car can do, and the car that
-- was hit moves on its own driver's device
local rams: { [string]: number } = {}
local function ram(player: Player, mine: Model, model: Model, push: Vector3, spin: number, dent: string?)
	local victim = model.Parent == Vehicles.folder and Vehicles.driver(model) or nil
	local root = victim and model.PrimaryPart
	if not root or victim == player or (mine.PrimaryPart.Position - root.Position).Magnitude > 46 + Vehicles.behind(mine) + Vehicles.behind(model) then
		return
	end
	local key = player.UserId .. " " .. victim.UserId
	if os.clock() - (rams[key] or -9) < 0.8 then
		return
	end
	rams[key] = os.clock()
	push = Util.flat(push)
	local hard = math.min(push.Magnitude, 110)
	if hard < 4 then
		return
	end
	push = push.Unit * hard
	Vehicles.spare(model, 0.8)
	Net.send(victim, "Rammed", mine, push, math.clamp(spin, -4, 4))
	-- it always hurts a little, but only somebody you are allowed to fight can be wrecked this way
	local fair = Combat.canHurt(player, victim)
	local hp = model:GetAttribute("Hp") or 100
	local harm = Impact.damage(hard, Impact.CAR, "side")
	Vehicles.hurt(model, fair and harm or math.min(harm * 0.35, math.max(0, hp - 55)))
	if fair then
		lastHit[victim] = { by = player, t = os.clock() }
		Net.send(player, "HitMark", "car")
	end
	if dent then
		Vehicles.dent(model, dent)
	end
end

function Combat.start()
	-- a bullet from one of the county's officers
	Officers.shot = function(victim: Player, id: string, amount: number, from: Vector3)
		local hum = victim.Character and victim.Character:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 or Kits.block(victim, from, math.max(amount, 12)) == 0 then
			return
		end
		Net.send(victim, "Hurt", from)
		if hum.Health - amount <= 0 then
			knockout(victim, nil)
		end
		hum:TakeDamage(amount)
	end
	Npc.onRam = ram
	Kits.canHurt = Combat.canHurt
	Net.on("Shoot", { "string", "Vector3", "Vector3", "Instance?", "number?" }, 14, shoot)
	-- where somebody points a gun, only so the others see it. Zero means it hangs low
	Net.on("Aim", { "Vector3" }, 12, function(player, dir)
		local char = player.Character
		local tool = char and char:FindFirstChildOfClass("Tool")
		local info = tool and Gear.list[tool:GetAttribute("Gear")]
		if info and info.kind == "gun" and char.PrimaryPart then
			Net.near(char.PrimaryPart.Position, 320, "Aim", player.UserId, dir.Magnitude > 0.01 and dir.Unit or Vector3.zero)
		end
	end)
	Net.on("Reload", { "string" }, 3, function(player, id)
		local info = Gear.list[id]
		if not info or info.kind ~= "gun" or not Crews.has(player, id) then
			return
		end
		local g = state(player, id)
		if g.reloading and os.clock() < g.reloading then
			return
		end
		if g.ammo >= info.clip then
			-- it was filled while it was in the bag
			local tool = holding(player, id)
			if tool then
				tool:SetAttribute("Ammo", g.ammo)
			end
			return
		end
		local t = os.clock() + info.reload * 0.95
		g.reloading = t
		task.delay(info.reload * 0.95, function()
			if g.reloading == t then
				g.ammo = info.clip
				g.reloading = nil
				local tool = holding(player, id)
				if tool then
					tool:SetAttribute("Ammo", g.ammo)
				end
			end
		end)
	end)
	Players.PlayerAdded:Connect(function(player)
		since[player] = os.clock()
	end)
	Players.PlayerRemoving:Connect(function(player)
		guns[player], lastHit[player], since[player] = nil, nil, nil
	end)
end

return Combat
