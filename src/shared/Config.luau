--[[
	Config: every number a designer might want to change, in one place.
]]
local Config = {}

Config.GameName = "Crime County" -- the full name on Roblox is Crime County: Route 18
Config.MPH = 1.2 -- studs per second in one mph
Config.MaxPlayers = 12

-- ------------------------------------------------------------- money
Config.StartCash = 2500
Config.FirstPayout = 25000 -- the very first delivery
Config.PrintDiscount = 0.4 -- off the price once every blueprint of a car is found

Config.Classes = {
	D = { order = 1, price = 28000, rent = 50, payout = 10000, prints = 3, drive = 2000, color = Color3.fromRGB(150, 160, 170) },
	C = { order = 2, price = 75000, rent = 100, payout = 18000, prints = 3, drive = 2400, color = Color3.fromRGB(80, 200, 120) },
	B = { order = 3, price = 250000, rent = 200, payout = 35000, prints = 4, drive = 3000, color = Color3.fromRGB(60, 160, 255) },
	A = { order = 4, price = 2000000, rent = 400, payout = 70000, prints = 5, drive = 3600, color = Color3.fromRGB(190, 100, 255) },
	S = { order = 5, price = 17000000, rent = 800, payout = 140000, prints = 5, drive = 4400, color = Color3.fromRGB(255, 176, 32) },
}
Config.ClassOrder = { "D", "C", "B", "A", "S" }

-- ----------------------------------------------------------- hot list
Config.HotCount = 5
Config.HotTime = { 240, 270, 300, 330, 360 } -- seconds to deliver, by tier
Config.HotRefresh = 420 -- an untouched hot car is swapped after this long
Config.DropRadius = 24
Config.DropBlockRange = 120
Config.DropBlockMax = 15
Config.RareChance = 0.09

-- --------------------------------------------------------------- heat
Config.MaxHeat = 5
Config.HeatLose = { 6, 8, 9, 11, 13 } -- seconds out of sight to lose one star, by star
Config.SightRange = 190
Config.BustRange = 24
Config.BustSpeed = 9 -- mph
Config.BustTime = 4.5 -- seconds with a cop inside your circle
Config.WatchTime = 40 -- seconds in plain sight until they have you anyway
Config.FinePercent = 0.03
Config.BustShare = 0.5
Config.ResprayCost = 500

-- ------------------------------------------------------------ garages
Config.Bays = 8
Config.StartBays = 4
Config.BayPrices = { [5] = 40000, [6] = 120000, [7] = 400000, [8] = 1500000 }
Config.OfflineShare = 0.5
Config.OfflineHours = 8

-- ------------------------------------------------------------ driving
Config.TuneCost = { 0.1, 0.2, 0.35 } -- share of the car's price per stage
Config.TuneGain = { engine = 0.05, grip = 0.06, brakes = 0.1 } -- per stage
Config.SummonWait = 12
Config.ExitSpeed = 22 -- mph
-- The county drives like the big open-world crime games of 2008 and 2013, not like a simulator: cars bite, turn in at
-- once, stop hard, fly far and forgive. Every number here works on top of what each car brings along itself.
Config.Feel = {
	Grip = 0.92, -- static friction: what the tyres hold before they let go
	Skid = 0.74, -- kinetic friction: what is left of it once they slide
	Pull = 1.22, -- engine
	Brakes = 1.06,
	Lean = 1.25, -- how far the body rolls away from a corner
	Dive = 1.3, -- how far it squats and dives
	DriftFrom = 42, DriftTo = 27, -- mph: a slide needs momentum to start, and is over when the momentum is gone
	Carry = 58, -- how much speed a slide keeps while you stay on the gas
	Bend = 60, -- how much a slide pulls itself around the corner
	Press = 0.0009, -- downforce: how hard the air presses the car onto the road, times speed squared
	PressMax = 70,
	Climb = 2.6, -- studs: things this high are a ramp and not a wall
	AirGravity = 0.42, -- gravity while flying, 1 is the normal pull
	Roll = 6.6, Flip = 5, Spin = 4.6, -- tricks in the air, radians per second
	Draft = { range = 90, build = 0.9, fade = 1.6, pull = 0.5, top = 0.12 }, -- slipstream: seconds to build up and to fade
	Launch = { window = 0.32, time = 1.4, pull = 1.7 }, -- gas right on GO
}

-- ------------------------------------------------------------- combat
Config.HostileTime = 30
Config.NewPlayerShield = 300
Config.SafeLevel = 5 -- police players cannot shoot, tase or catch street players up to this level
Config.KnockoutFine = 0.02

-- -------------------------------------------------------- jobs
Config.AtmPay = { 900, 350 } -- base, and per street level
Config.AtmWait = 300 -- seconds until an ATM is full again
Config.SupplyFlareWait = 240

-- -------------------------------------------------------------- store
-- An id of 0 means: not for sale yet. Prices here are only shown until Roblox reports the real one.
Config.Passes = {
	Vip = { id = 2128939576, order = 1, price = 199, name = "VIP", text = "25% more cash from every job, and a gold sign on your garage" },
	Rent = { id = 2130470035, order = 2, price = 149, name = "Double Rent", text = "Your garage earns twice as much, also while you are away" },
	Radio = { id = 2130356164, order = 3, price = 99, name = "Car Radio", text = "Play your own song from your car" },
}
Config.Products = {
	{ id = 3750842788, key = "Cash1", price = 25, cash = 50000, name = "Glovebox Cash" },
	{ id = 3750842958, key = "Cash2", price = 79, cash = 200000, name = "Trunk of Cash" },
	{ id = 3750842965, key = "Cash3", price = 249, cash = 1000000, name = "Armored Van" },
}
Config.Badges = { Welcome = 1568785750020870, FirstBoost = 1245729219287640, FiveStar = 2576664786898252, OnDuty = 1065739055320198, ClassS = 3126681535658169 }
Config.VipBonus = 1.25
Config.RadioPass = Config.Passes.Radio.id

Config.Codes = {
	CRIME2018 = 5000,
	ROUTE18 = 5000,
}
Config.EventFirst = 100 -- seconds after a server opens
Config.EventGap = { 150, 230 } -- quiet time between two county events
Config.Daily = { 3000, 5000, 8000, 12000, 18000, 25000, 50000 }

return Config
