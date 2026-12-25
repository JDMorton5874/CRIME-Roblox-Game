--[[
	Gear: what a player can hold. rate is shots per second, spread is degrees, car means it can be used from a seat.
	kind says how it works: gun, shield, drop (put down or thrown), hose, medkit or tools.
	size: how big it is in somebody's hands, next to its model. zoom: the field of view while you aim closely.
]]
local Gear = {}

Gear.list = {
	Pistol = { name = "Sidearm", kind = "gun", size = 0.75, zoom = 58, damage = 16, carDamage = 7, rate = 4.5, clip = 12, reload = 1.3, range = 260, spread = 1.1, car = true, text = "Works on foot and from the car" },
	SMG = { name = "Compact SMG", kind = "gun", size = 0.66, zoom = 56, price = 45000, level = 4, damage = 9, carDamage = 4, rate = 11, clip = 30, reload = 1.9, range = 220, spread = 2.6, car = true, auto = true, text = "Fast, short range, works from the car" },
	Shotgun = { name = "Pump Shotgun", kind = "gun", size = 0.66, zoom = 60, price = 90000, level = 7, damage = 8, carDamage = 5, rate = 1.15, clip = 6, reload = 2.6, range = 110, spread = 5.5, pellets = 8, text = "Stops cars up close" },
	Rifle = { name = "Assault Rifle", kind = "gun", size = 0.66, zoom = 46, price = 260000, level = 10, damage = 19, carDamage = 11, rate = 6.5, clip = 24, reload = 2.1, range = 420, spread = 0.8, auto = true, text = "Accurate and automatic, on foot only" },
	Marksman = { name = "Marksman Rifle", kind = "gun", size = 0.64, zoom = 24, damage = 42, carDamage = 22, rate = 1.3, clip = 6, reload = 2.8, range = 640, spread = 0.12, text = "One careful shot from far away" },
	Taser = { name = "Taser", kind = "gun", size = 0.75, zoom = 62, damage = 0, carDamage = 0, rate = 0.45, clip = 1, reload = 2.2, range = 46, spread = 0, stun = 3.5, text = "Drops a runner without hurting them" },
	Shield = { name = "Riot Shield", kind = "shield", hp = 260, mend = 25, walk = 14, text = "Stops everything from the front. Click to push" },
	HeavyShield = { name = "Ballistic Shield", kind = "shield", hp = 520, mend = 35, walk = 11, text = "Twice as strong, a bit slower" },
	Door = { name = "Car Door", kind = "shield", hp = 170, mend = 25, walk = 14, text = "Off some unlucky sedan. Stops bullets. Click to push" },
	Spikes = { name = "Spike Strip", kind = "drop", wait = 24, car = true, text = "Drop it on the road. Pops the tires of whoever you're up against" },
	Smoke = { name = "Smoke Can", kind = "drop", wait = 40, car = true, text = "Nobody sees you inside the cloud" },
	Flare = { name = "Flare", kind = "drop", wait = 20, text = "Marks a place. From level 4 it calls in supplies in the desert" },
	Cones = { name = "Road Cones", kind = "drop", wait = 2, text = "Keep traffic out of your work area" },
	Toolkit = { name = "Toolkit", kind = "tools", text = "For stoplights, pumps and everything with wires" },
	Hose = { name = "Fire Hose", kind = "hose", range = 48, text = "Hold to spray. Stronger next to the fire engine" },
	Medkit = { name = "Medkit", kind = "medkit", range = 10, text = "Walk up to a patient and hold Treat" },
}
-- the order in the bag
Gear.order = { "Pistol", "Taser", "Shield", "HeavyShield", "Door", "SMG", "Shotgun", "Rifle", "Marksman", "Spikes", "Smoke", "Medkit", "Hose", "Flare", "Toolkit", "Cones" }
Gear.shop = { "SMG", "Shotgun", "Rifle" }

return Gear
