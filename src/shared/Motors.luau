--[[
	Motors: what is under the hood of each car, for the sound and for the way it shifts.
	engine: which of the recorded engines (see the client's Engines). tune: how fast it turns compared to that recording, so
	two cars with the same engine are still two different cars. box: the kind of gearbox (see Gears).
	horn: see Takes. extra: "turbo" whistles, "blower" howls. low, high: the tone of its exhaust in dB. loud: how open the pipes are.
]]
local Motors = {}

local cars: { [string]: any } = {
	Pocket = { engine = "four", tune = 1.07, box = "stick", loud = 0.8, low = -1, high = 2, horn = "small" },
	Parcel = { engine = "four", tune = 0.9, box = "auto", loud = 0.75, low = 2, high = -4, horn = "utility" },
	Kitsune = { engine = "sport4", tune = 1, box = "stick", loud = 1, low = 0, high = 1, horn = "small" },
	Takt = { engine = "six", tune = 1, box = "paddle", loud = 0.78, low = 1, high = -2, extra = "turbo", horn = "euro" },
	Raiju = { engine = "rally6", tune = 1, box = "paddle", loud = 1.05, low = 1, high = 1, extra = "turbo", horn = "small" },
	Tangent = { engine = "flat6", tune = 1, box = "paddle", loud = 1.05, low = -1, high = 2, horn = "euro" },
	Regent = { engine = "cruiser8", tune = 0.96, box = "auto", loud = 0.8, low = 3, high = -3, horn = "classic" },
	Grit = { engine = "cruiser8", tune = 1.09, box = "stick", loud = 0.95, low = 1, high = 1, horn = "utility" },
	Warden = { engine = "cruiser8", tune = 1.03, box = "auto", loud = 0.9, low = 2, high = -1, horn = "utility" },
	Dune = { engine = "muscle8", tune = 0.93, box = "auto", loud = 0.95, low = 1, high = -2, horn = "utility" },
	Vandal = { engine = "muscle8", tune = 1, box = "stick", loud = 1.1, low = 2, high = 0, horn = "classic" },
	Widowmaker = { engine = "blown8", tune = 1, box = "stick", loud = 1.2, low = 3, high = 1, extra = "blower", horn = "classic" },
	Falce = { engine = "italian8", tune = 1, box = "paddle", loud = 1.1, low = -1, high = 2, horn = "exotic" },
	Notturna = { engine = "twelve", tune = 1, box = "paddle", loud = 1.15, low = 0, high = 2, horn = "exotic" },
	Slab = { engine = "volt", tune = 0.9, box = "single", loud = 1, low = 2, high = -2, horn = "euro" },
	Hush = { engine = "volt", tune = 1.12, box = "single", loud = 0.8, low = 0, high = 0, horn = "small" },
	Bulwark = { engine = "diesel", tune = 0.86, box = "truck", loud = 1.1, low = 3, high = -2, extra = "turbo", horn = "air" },
	Engine = { engine = "diesel", tune = 0.9, box = "truck", loud = 1.1, low = 3, high = -1, extra = "turbo", horn = "air" },
	Nomad = { engine = "diesel", tune = 0.95, box = "truck", loud = 1, low = 2, high = 0, extra = "turbo", horn = "air" },
	Hauler = { engine = "diesel", tune = 1.03, box = "truck", loud = 1, low = 1, high = 1, extra = "turbo", horn = "air" },
	Lifter = { engine = "diesel", tune = 1, box = "auto", loud = 0.9, low = 1, high = -1, horn = "utility" },
	Medic = { engine = "diesel", tune = 1.12, box = "auto", loud = 0.9, low = 0, high = 1, horn = "utility" },
}
-- a car nobody described yet: by the engine it is sold with
local plain: { [string]: any } = {
	four = cars.Pocket, six = cars.Takt, eight = cars.Warden, ten = cars.Falce, diesel = cars.Lifter, volt = cars.Hush,
}

function Motors.of(model: Model): any
	return cars[model:GetAttribute("CarId") or ""] or plain[model:GetAttribute("Engine") or ""] or cars.Pocket
end

return Motors
