--[[
	Perks: what passes and Party Time do to a payout, and what a repair costs. The server pays with these numbers and the
	menus show them, so both always say the same.
]]
local Cars = require(script.Parent.Cars)
local Config = require(script.Parent.Config)

local Perks = {}

-- money that is not earned by playing: no bonus on top of it
local plain = { ["Rent"] = true, ["Rent while you were away"] = true, ["Sold"] = true, ["Code"] = true, ["Welcome home"] = true, ["Mastery"] = true, ["Test"] = true }
for _, p in Config.Products do
	plain[p.name] = true
end

-- why is the label a payout has, such as "Delivery" or "Bust: somebody"
function Perks.earned(why: string?): boolean
	return why ~= nil and why ~= "" and not plain[why:match("^[^:]*") or why]
end

-- seconds of Party Time that are left on this server
function Perks.party(): number
	return math.max(0, (workspace:GetAttribute("PartyUntil") or 0) - workspace:GetServerTimeNow())
end

-- times how much this player is paid for a job right now
function Perks.cash(player: Player): number
	return (player:GetAttribute("PassVip") and Config.VipBonus or 1) * (Perks.party() > 0 and Config.PartyBonus or 1)
end
function Perks.xp(player: Player): number
	return player:GetAttribute("PassMastery") and 2 or 1
end

-- what the mechanic asks for this car, 0 when there is nothing to do
function Perks.repair(id: string, hp: number): number
	local missing = math.clamp(1 - hp / 100, 0, 1)
	local cost = Config.Repair[Cars.get(id).class] * missing
	return missing > 0 and math.max(100, math.floor(cost / 50) * 50) or 0
end

return Perks
