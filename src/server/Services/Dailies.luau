--[[
	Dailies: counts the three goals of the day. Other services only say that something happened.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Net = require(ReplicatedStorage.Shared.Net)
local Goals = require(ReplicatedStorage.Shared.Goals)
local Data = require(script.Parent.Data)
local Economy = require(script.Parent.Economy)

local Dailies = {}

local function fresh(data)
	local t = data.today
	if t.day ~= Goals.today() then
		t.day, t.n, t.got = Goals.today(), {}, 0
	end
	return t
end

function Dailies.add(player: Player, id: string, amount: number?)
	local data = Data.get(player)
	if not data then
		return
	end
	local t = fresh(data)
	for _, g in Goals.of(t.day) do
		if g.id == id and (t.n[id] or 0) < g.n then
			t.n[id] = math.min(g.n, (t.n[id] or 0) + (amount or 1))
			if t.n[id] >= g.n then
				t.got += 1
				local all = t.got >= 3
				Economy.give(player, Goals.pay + (all and Goals.allPay or 0), all and "All goals of the day" or "Goal of the day")
				Economy.xp(player, player:GetAttribute("Team") or "Street", all and 300 or 100)
				Net.send(player, "GoalDone", g.text, t.got)
			end
			Data.touch(player, "today")
		end
	end
end

function Dailies.start()
	Data.onLoaded(function(player)
		local data = Data.get(player)
		if data then
			fresh(data)
			Data.touch(player, "today")
		end
	end)
end

return Dailies
