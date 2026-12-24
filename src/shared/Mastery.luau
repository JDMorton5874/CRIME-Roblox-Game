--[[
	Mastery: every kind of car has ten levels. You get better with a car by driving it, and it pays you back.
	Also the rent of a car, because mastery and full brand sets both add to it.
]]
local Cars = require(script.Parent.Cars)
local Config = require(script.Parent.Config)

local Mastery = {}
Mastery.Max = 10
Mastery.RaceParts = 5 -- from this level a car takes the fourth tuning stage

-- what each level brings. cash is a share of what a hot car of this class pays
Mastery.rewards = {
	[2] = { cash = 0.25 },
	[3] = { rent = 0.1, text = "10% more rent" },
	[4] = { cash = 0.5 },
	[5] = { rent = 0.1, text = "Race parts: a 4th tuning stage" },
	[6] = { cash = 0.75 },
	[7] = { text = "Nitro fills 30% faster" },
	[8] = { cash = 1 },
	[9] = { rent = 0.2, text = "20% more rent" },
	[10] = { cash = 2, rent = 0.2, text = "Gold plate" },
}
-- what playing is worth, in points
Mastery.points = { road = 10, race = { 120, 90, 60 }, jump = 50, event = { 120, 90, 60 }, style = 1 / 60 }

function Mastery.need(level: number): number
	return math.floor(140 * level ^ 1.45 / 10) * 10
end

-- level, points into it, points the next one takes
function Mastery.level(points: number?): (number, number, number)
	local left, level = points or 0, 1
	while level < Mastery.Max and left >= Mastery.need(level) do
		left -= Mastery.need(level)
		level += 1
	end
	return level, left, Mastery.need(level)
end

function Mastery.of(data: any, id: string): number
	return (Mastery.level(data.mastery and data.mastery[id]))
end

function Mastery.cash(id: string, level: number): number
	local r = Mastery.rewards[level]
	return r and r.cash and math.floor(Config.Classes[Cars.get(id).class].payout * r.cash) or 0
end

local function rentShare(level: number): number
	local s = 0
	for l, r in Mastery.rewards do
		if l <= level then
			s += r.rent or 0
		end
	end
	return s
end

-- how many of a brand's cars somebody has, and how many there are
function Mastery.set(data: any, brand: string): (number, number)
	local own = {}
	for _, car in data.cars or {} do
		own[car.id] = true
	end
	local have, all = 0, 0
	for _, c in Cars.sorted do
		if c.brand == brand then
			all += 1
			have += own[c.id] and 1 or 0
		end
	end
	return have, all
end

-- rent of one car in dollars a minute, before the Double Rent pass
function Mastery.rent(data: any, car: any): number
	local info = Cars.get(car.id)
	local finish = Cars.finishes[car.finish or "Gloss"]
	local have, all = Mastery.set(data, info.brand)
	local more = 1 + rentShare(Mastery.of(data, car.id)) + (have >= all and Config.SetRent or 0)
	return math.floor(info.rent * (finish and finish.rent or 1) * more)
end

-- everything on show together
function Mastery.rents(data: any): number
	local sum = 0
	for _, uid in data.display or {} do
		local car = data.cars[uid]
		if car then
			sum += Mastery.rent(data, car)
		end
	end
	return sum
end

return Mastery
