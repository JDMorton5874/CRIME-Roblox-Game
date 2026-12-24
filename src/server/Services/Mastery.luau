--[[
	Mastery: counts what players do in their own cars and hands out the levels. Only a car you own learns anything.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Rules = require(Shared.Mastery)
local Net = require(Shared.Net)
local Perks = require(Shared.Perks)
local Data = require(script.Parent.Data)
local Economy = require(script.Parent.Economy)
local Vehicles = require(script.Parent.Vehicles)

local Mastery = {}
Mastery.points = Rules.points

-- the plate of a mastered car is gold, and the driver's device wants to know the level for the nitro
function Mastery.show(model: Model, level: number)
	model:SetAttribute("Mastery", level)
	local plate = level >= Rules.Max and model:FindFirstChild("Visual") and model.Visual:FindFirstChild("Plate")
	if plate then
		plate.Color = Color3.fromRGB(255, 196, 60)
	end
end

function Mastery.add(player: Player, points: number)
	local data = Data.get(player)
	local model = Vehicles.of(player)
	if not data or not model or model:GetAttribute("Kind") ~= "own" then
		return
	end
	local id = model:GetAttribute("CarId")
	local before = Rules.of(data, id)
	if before >= Rules.Max then
		return
	end
	data.mastery[id] = (data.mastery[id] or 0) + points * Perks.xp(player)
	local after = Rules.of(data, id)
	Data.touch(player, "mastery")
	for level = before + 1, after do
		local cash = Rules.cash(id, level)
		if cash > 0 then
			Economy.give(player, cash, "Mastery", true)
		end
		Net.send(player, "Mastered", id, level, cash)
	end
	if after > before then
		Mastery.show(model, after)
	end
end

function Mastery.start()
	Vehicles.onRoad(function(player)
		Mastery.add(player, Rules.points.road)
	end)
	Vehicles.onSpawn(function(player, model)
		local data = Data.get(player)
		if data then
			Mastery.show(model, Rules.of(data, model:GetAttribute("CarId")))
		end
	end)
end

return Mastery
