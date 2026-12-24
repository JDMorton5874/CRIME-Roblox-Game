--[[
	Goals: three small things to do every day, the same three for everybody. The day decides which.
]]
local Goals = {}
Goals.pay = 6000 -- for each one
Goals.allPay = 30000 -- for the third one on top
Goals.list = {
	{ id = "boost", n = 2, text = "Deliver 2 hot cars", icon = 0x1F525 },
	{ id = "jump", n = 3, text = "Land 3 stunt jumps", icon = 0x2B50 },
	{ id = "event", n = 1, text = "Win a medal in a county event", icon = 0x1F3C6 },
	{ id = "race", n = 2, text = "Finish 2 time trials with a medal", icon = 0x1F3C1 },
	{ id = "mission", n = 1, text = "Pass a mission, new or old", icon = 0x1F3AC },
	{ id = "heat", n = 2, text = "Shake off 3 stars, twice", icon = 0x1F6A8 },
	{ id = "style", n = 15000, text = "Bank 15,000 style points", icon = 0x1F4A8 },
}

-- three different ones for this day
function Goals.of(day: number): { any }
	local rng = Random.new(day * 7919)
	local pool, out = table.clone(Goals.list), {}
	for _ = 1, 3 do
		table.insert(out, table.remove(pool, rng:NextInteger(1, #pool)))
	end
	return out
end
function Goals.today(): number
	return os.time() // 86400
end

return Goals
