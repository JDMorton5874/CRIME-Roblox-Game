--[[
	Economy: the only place that adds or removes cash and experience.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Perks = require(Shared.Perks)
local Teams = require(Shared.Teams)
local Data = require(script.Parent.Data)

local Economy = {}

local function stat(player, name, value)
	local folder = player:FindFirstChild("leaderstats")
	local v = folder and folder:FindFirstChild(name)
	if v then
		v.Value = value
	end
end

-- why is a short label the player sees next to the amount. quiet skips the pop-up.
function Economy.give(player: Player, amount: number, why: string?, quiet: boolean?)
	local data = Data.get(player)
	local earned = Perks.earned(why)
	local n = math.floor(amount * (earned and Perks.cash(player) or 1))
	if not data or n <= 0 then
		return 0
	end
	if earned and not player:GetAttribute("PassVip") then
		-- what VIP would have added so far. The shop shows it
		data.stats.vipMissed = (data.stats.vipMissed or 0) + math.floor(n * (Config.VipBonus - 1))
	end
	data.cash += n
	data.earned += n
	stat(player, "Cash", data.cash)
	Data.touch(player, "cash")
	if not quiet then
		Net.send(player, "Cash", n, why or "")
	end
	return n
end

function Economy.spend(player: Player, amount: number): boolean
	local data = Data.get(player)
	local n = math.floor(amount)
	if not data or n < 0 or data.cash < n then
		return false
	end
	data.cash -= n
	stat(player, "Cash", data.cash)
	Data.touch(player, "cash")
	return true
end

-- Takes up to amount and returns what was really taken
function Economy.fine(player: Player, amount: number, why: string?): number
	local data = Data.get(player)
	if not data then
		return 0
	end
	local n = math.clamp(math.floor(amount), 0, data.cash)
	if n > 0 then
		data.cash -= n
		stat(player, "Cash", data.cash)
		Data.touch(player, "cash")
		Net.send(player, "Cash", -n, why or "Fine")
	end
	return n
end

function Economy.level(player: Player, team: string): number
	local data = Data.get(player)
	return data and (Teams.level(data.xp[team] or 0)) or 1
end

-- returns what really arrived
function Economy.xp(player: Player, team: string, amount: number): number
	local data = Data.get(player)
	if not data or not data.xp[team] then
		return 0
	end
	local before = Teams.level(data.xp[team])
	local n = math.floor(amount * Perks.xp(player))
	data.xp[team] += n
	local after = Teams.level(data.xp[team])
	Data.touch(player, "xp")
	if player:GetAttribute("Team") == team then
		player:SetAttribute("Level", after)
		stat(player, "Level", after)
	end
	if after > before then
		local news = {}
		for _, u in Teams.list[team].unlocks do
			if u[1] > before and u[1] <= after then
				table.insert(news, u[2])
			end
		end
		Net.send(player, "LevelUp", team, after, news)
	end
	return n
end

function Economy.start()
	Data.onLoaded(function(player, data)
		local folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		for _, n in { "Cash", "Level" } do
			local v = Instance.new("IntValue")
			v.Name = n
			v.Value = n == "Cash" and data.cash or Teams.level(data.xp.Street)
			v.Parent = folder
		end
		folder.Parent = player
	end)
end

return Economy
