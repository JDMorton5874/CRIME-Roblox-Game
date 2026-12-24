--[[
	Mechanic: gets a broken car going again. You call one on your phone and pay, or somebody from County Works walks up
	and does it by hand: then the county pays them and the owner pays nothing.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Perks = require(Shared.Perks)
local Util = require(Shared.Util)
local Data = require(script.Parent.Data)
local Economy = require(script.Parent.Economy)
local Vehicles = require(script.Parent.Vehicles)

local Mechanic = {}
local working: { [Player]: boolean } = {}
local helped: { [string]: number } = {} -- [worker and owner] = when, so two friends cannot farm it

local function broken(model: Model): boolean
	return (model:GetAttribute("Hp") or 100) < 99.5 or model:GetAttribute("Dents") ~= nil
end

local function call(player: Player)
	local model = Vehicles.out(player)
	if not model or not model.PrimaryPart or model:GetAttribute("Kind") ~= "own" then
		return false, "Bring out one of your own cars first."
	elseif working[player] then
		return false, "The mechanic is already on it."
	elseif not broken(model) then
		return false, "Nothing to fix. It runs like new."
	elseif (player:GetAttribute("Heat") or 0) > 0 then
		return false, "No mechanic comes near you with the cops around."
	end
	local pos = Vehicles.position(player)
	if not pos or (model.PrimaryPart.Position - pos).Magnitude > 60 then
		return false, "Stay with your car."
	elseif Vehicles.speed(player) > 4 then
		return false, "Stop the car first."
	end
	local free = player:GetAttribute("PassValet") == true
	local cost = free and 0 or math.max(100, Perks.repair(model:GetAttribute("CarId"), model:GetAttribute("Hp") or 100))
	local data = Data.get(player)
	if not data or data.cash < cost then
		return false, "The mechanic wants " .. Util.short(cost) .. "."
	end
	working[player] = true
	local where = model.PrimaryPart.Position
	task.wait(Config.RepairTime)
	working[player] = nil
	if not player.Parent or not model.Parent or not model.PrimaryPart then
		return false, "The mechanic could not find your car."
	elseif (model.PrimaryPart.Position - where).Magnitude > 8 then
		return false, "You drove off. No charge."
	elseif cost > 0 and not Economy.spend(player, cost) then
		return false, "The mechanic wants " .. Util.short(cost) .. "."
	end
	Vehicles.fix(model)
	return true, cost
end

-- somebody from County Works fixes the car of another player
function Mechanic.help(worker: Player, model: Model)
	local owner = Players:GetPlayerByUserId(model:GetAttribute("OwnerId") or 0)
	local pos = Vehicles.position(worker)
	if worker:GetAttribute("Team") ~= "Tow" or not owner or owner == worker or not broken(model) or not pos then
		return
	elseif not model.PrimaryPart or (model.PrimaryPart.Position - pos).Magnitude > 20 then
		return
	end
	local missing = 1 - (model:GetAttribute("Hp") or 100) / 100
	Vehicles.fix(model)
	Net.send(owner, "Toast", worker.DisplayName .. " fixed your car. It's on the county.", "good")
	local key = worker.UserId .. " " .. owner.UserId
	if os.clock() - (helped[key] or -999) < Config.HelpWait then
		Net.send(worker, "Toast", "Fixed. The county only pays once every few minutes for the same driver.")
		return
	end
	helped[key] = os.clock()
	local level = Economy.level(worker, "Tow")
	local class = Config.Repair[Cars.get(model:GetAttribute("CarId")).class]
	Economy.give(worker, (Config.HelpPay + class * missing) * (level >= 12 and 1.3 or level >= 8 and 1.15 or 1), "Repair done")
	Economy.xp(worker, "Tow", 60)
end

function Mechanic.start()
	Net.on("Repair", {}, 1, call)
	Vehicles.onSpawn(function(_, model)
		local p = Instance.new("ProximityPrompt")
		p.Name = "HelpPrompt"
		p.ActionText, p.ObjectText = "Fix it", model:GetAttribute("Title")
		p.HoldDuration, p.MaxActivationDistance = 2.5, 12
		p.KeyboardKeyCode, p.GamepadKeyCode = Enum.KeyCode.Y, Enum.KeyCode.ButtonB
		p.RequiresLineOfSight, p.Enabled = false, false
		p.UIOffset = Vector2.new(0, 70)
		p:AddTag("HelpPrompt") -- only people from County Works get to see it
		p.Triggered:Connect(function(worker)
			Mechanic.help(worker, model)
		end)
		p.Parent = model.PrimaryPart
		local function look()
			p.Enabled = (model:GetAttribute("Hp") or 100) < 80
		end
		model:GetAttributeChangedSignal("Hp"):Connect(look)
		look()
	end)
	Players.PlayerRemoving:Connect(function(player)
		working[player] = nil
		for key in helped do
			if key:find(tostring(player.UserId), 1, true) then
				helped[key] = nil
			end
		end
	end)
end

return Mechanic
