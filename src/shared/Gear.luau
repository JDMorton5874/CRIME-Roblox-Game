--[[
	Gear: what a player can hold. rate is shots per second, spread is degrees, car means it can be fired from a seat.
]]
local Gear = {}

Gear.list = {
	Pistol = { name = "Sidearm", kind = "gun", price = 6000, level = 2, damage = 16, carDamage = 7, rate = 4.5, clip = 12, reload = 1.3, range = 260, spread = 1.1, car = true, icon = "Pistol" },
	SMG = { name = "Compact SMG", kind = "gun", price = 45000, level = 4, damage = 9, carDamage = 4, rate = 11, clip = 30, reload = 1.9, range = 220, spread = 2.6, car = true, auto = true, icon = "SMG" },
	Shotgun = { name = "Pump Shotgun", kind = "gun", price = 90000, level = 7, damage = 8, carDamage = 5, rate = 1.15, clip = 6, reload = 2.6, range = 110, spread = 5.5, pellets = 8, icon = "Shotgun" },
	Rifle = { name = "Patrol Rifle", kind = "gun", damage = 19, carDamage = 11, rate = 6.5, clip = 24, reload = 2.1, range = 420, spread = 0.8, auto = true, icon = "Rifle" },
	Taser = { name = "Taser", kind = "gun", damage = 0, carDamage = 0, rate = 0.45, clip = 1, reload = 2.2, range = 46, spread = 0, stun = 3.5, icon = "Taser" },
	Hose = { name = "Fire Hose", kind = "hose", range = 48 },
	Medkit = { name = "Medkit", kind = "medkit", range = 10 },
}
Gear.shop = { "Pistol", "SMG", "Shotgun" }

return Gear
