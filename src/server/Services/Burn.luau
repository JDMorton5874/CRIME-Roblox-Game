--[[
	Burn: the end of a car. It takes a lot to get there: first it steams, then it smokes darker and darker (see CarFx).
	When nothing is left of it the engine burns. A mechanic, a paint shop or a fire hose still saves it, otherwise it blows
	up. How long that takes depends on how it was wrecked: a car worn down bit by bit burns for a long time, one that was
	hit very hard goes up soon.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Combat = require(script.Parent.Combat)
local Economy = require(script.Parent.Economy)
local Heat = require(script.Parent.Heat)
local Npc = require(script.Parent.Npc)
local Oof = require(script.Parent.Oof)
local Vehicles = require(script.Parent.Vehicles)

local V3 = Vector3.new
local Burn = {}
local REACH = 36 -- studs an explosion pushes things
local STAYS = 12 -- seconds a burnt out car stands there

local fires: { [Model]: any } = {}

-- seconds until it blows up. by: who did it, if somebody did
function Burn.light(model: Model, seconds: number, by: Player?)
	if fires[model] or model:GetAttribute("Burnt") then
		return
	end
	fires[model] = { by = by, wet = 0 }
	model:SetAttribute("Burn", workspace:GetServerTimeNow() + seconds)
	for _, p in Vehicles.inside(model) do
		Net.send(p, "Toast", "The car is on fire! Get out, or call the mechanic before it blows.", "warn")
	end
end

local function explode(model: Model, by: Player?, last: Player?)
	local root = model.PrimaryPart
	if not root then
		return
	end
	local at = root.Position
	for _, n in { "Burn", "Siren", "Lights", "High", "Horn", "Signal" } do
		model:SetAttribute(n, nil)
	end
	model:SetAttribute("Burnt", true)
	model:SetAttribute("Wrecked", true)
	-- The wreck hops and comes down again. With somebody at the wheel their device works that out, so it runs smoothly
	-- for whoever sees it from closest
	local driver = Vehicles.driver(model)
	local inside = Vehicles.inside(model)
	local hop = V3(math.random(-5, 5), 40, math.random(-5, 5))
	local turn = V3(math.random(-18, 18) / 10, math.random(-9, 9) / 10, math.random(-22, 22) / 10)
	for _, p in Players:GetPlayers() do
		local pos = Vehicles.position(p)
		if pos and (pos - at).Magnitude < 1100 then
			Net.send(p, "Boom", at, model, p == driver and hop or nil, turn)
		end
	end
	for _, p in inside do
		Oof.down(p, "The car blew up with you in it.")
	end
	root.Anchored = false
	if not driver then
		pcall(root.SetNetworkOwner, root, nil)
		root.AssemblyLinearVelocity, root.AssemblyAngularVelocity = hop, turn
	end
	task.delay(3, function()
		if model.Parent and model:GetAttribute("Burnt") then
			root.Anchored = true -- it burns out where it came down
		end
	end)

	-- everybody else's car gets pushed away. It only gets really hurt if the two are allowed to fight
	for _, m in Vehicles.folder:GetChildren() do
		local r = m:IsA("Model") and m ~= model and m.PrimaryPart
		local d = r and (r.Position - at).Magnitude or math.huge
		if r and d < REACH then
			local k = 1 - d / REACH
			local who = Vehicles.driver(m)
			local out = Util.flat(r.Position - at)
			out = out.Magnitude > 0.1 and out.Unit or V3(1, 0, 0)
			if who then
				Vehicles.spare(m, 0.8)
				Net.send(who, "Rammed", model, out * 66 * k, (math.random() - 0.5) * 4 * k)
			end
			local hp = m:GetAttribute("Hp") or 100
			local fair = who == nil or by ~= nil and Combat.canHurt(by, who)
			Vehicles.hurt(m, fair and 34 * k or math.min(16 * k, math.max(0, hp - 55)))
		end
	end
	Npc.blast(at, REACH, 78)
	-- people on foot: whoever wrecked it or drove it, and whoever is in a fight anyway
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local r = char and char.PrimaryPart
		if hum and r and hum.Health > 0 and not hum.SeatPart then
			local to = r.Position - at
			local k = 1 - to.Magnitude / 17
			if k > 0 and (p == by or p == last or Heat.get(p) > 0) then
				local harm = 135 * k
				if hum.Health - harm <= 0 then
					Oof.down(p, "A little too close.", Util.flat(to).Unit * 40 * k + V3(0, 46, 0))
				else
					hum:TakeDamage(harm)
				end
			end
		end
	end

	if not Npc.ours(model) then
		task.delay(STAYS, function()
			if model.Parent then
				Vehicles.remove(model)
			end
		end)
	end
end

-- A fire hose keeps on it. Returns true when the fire is out
function Burn.douse(model: Model, seconds: number): boolean
	local f = fires[model]
	if not f then
		return false
	end
	f.wet += seconds
	if f.wet < 2.5 then
		return false
	end
	fires[model] = nil
	model:SetAttribute("Burn", nil)
	return true
end

-- the burning car closest to a place
function Burn.near(pos: Vector3, reach: number): Model?
	local best, bd = nil, reach
	for model in fires do
		local d = model.PrimaryPart and (model.PrimaryPart.Position - pos).Magnitude or math.huge
		if d < bd then
			best, bd = model, d
		end
	end
	return best
end

function Burn.start()
	-- harm: what the last hits did to it
	Vehicles.onWreck = function(model: Model, harm: number)
		Burn.light(model, math.clamp(30 - harm * 0.32, 9, 28))
	end
	Npc.onWreck = function(u: any, harm: number)
		-- most of them only smoke
		if u.kind == "runner" or math.random() > (harm > 30 and 0.6 or 0.25) then
			return
		end
		local seconds = math.random(5, 9)
		u.gone = os.clock() + seconds + STAYS
		Burn.light(u.model, seconds)
	end
	Net.on("Douse", {}, 8, function(player)
		local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
		local pos = Vehicles.position(player)
		if player:GetAttribute("Team") ~= "Rescue" or not tool or tool:GetAttribute("Gear") ~= "Hose" or not pos then
			return
		end
		local model = Burn.near(pos, 46)
		if model and Burn.douse(model, 0.15) then
			Economy.give(player, 900, "Fire out")
			Economy.xp(player, "Rescue", 45)
			local d = Vehicles.driver(model)
			if d and d ~= player then
				Net.send(d, "Toast", player.DisplayName .. " put out the fire.", "good")
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.2)
			local now = workspace:GetServerTimeNow()
			for model, f in fires do
				local when = model:GetAttribute("Burn")
				f.last = Vehicles.driver(model) or f.last
				if not model.Parent or not model.PrimaryPart or not when then
					fires[model] = nil -- gone, or somebody repaired it
				elseif now >= when then
					fires[model] = nil
					local ok, err = pcall(explode, model, f.by, f.last)
					if not ok then
						warn("[Burn]", err)
					end
				elseif when - now < 5 and not f.told then
					f.told = true
					for _, p in Vehicles.inside(model) do
						Net.send(p, "Toast", "It's about to blow! Get out!", "warn")
					end
				end
			end
		end
	end)
end

return Burn
