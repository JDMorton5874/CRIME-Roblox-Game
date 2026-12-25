--[[
	Away: the Offline Rent pass. Nobody earns anything while they are not in the game. Only for owners of this pass the garage
	goes on earning its full rent, for a few hours at most, and pays it out when they come back.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Mastery = require(ReplicatedStorage.Shared.Mastery)
local Net = require(ReplicatedStorage.Shared.Net)
local Data = require(script.Parent.Data)
local Economy = require(script.Parent.Economy)

local Away = {}

function Away.start()
	Data.onLoaded(function(player, data)
		-- data.away: seconds nobody has been asked about yet. Who leaves again before Roblox has said who owns the pass, or
		-- while Roblox does not answer at all, still gets them the next time
		local gone = data.seen > 0 and math.max(os.time() - data.seen, 0) or 0
		data.away = math.min(data.away + gone, Config.OfflineHours * 3600)
		while not player:GetAttribute("CheckedOffline") do
			task.wait(0.5)
			if not player.Parent or Data.get(player) ~= data then
				return
			end
		end
		local minutes = data.away / 60
		data.away = 0
		local pay = player:GetAttribute("PassOffline") and math.floor(minutes * Mastery.rents(data)) or 0
		if minutes >= 1 and pay > 0 then
			Economy.give(player, pay, "Rent while you were away")
			Net.send(player, "Away", pay, math.floor(minutes))
		end
	end)
end

return Away
