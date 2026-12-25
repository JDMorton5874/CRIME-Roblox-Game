--[[
	Takes: the recordings behind the short sounds, cut to the right piece. All of them are real recordings from Roblox's own
	licensed library (Pro Sound Effects). from and to were measured in Studio: from is the moment of the hit, so layers that
	start together also hit together. gain brings every take to the same loudness.
	{ id, from, to, gain }. A name with several takes plays them in turn, so nothing sounds the same twice in a row.
]]
local Takes = {}

Takes.list = {
	-- a car body being hit, one short knock each: thin metal, normal, thick
	panelThin = { { 9120389194, 0, 0.9, 2.3 }, { 9120387869, 0.03, 0.8, 2.6 }, { 9120389069, 0.06, 1, 2.3 }, { 9120388051, 0.06, 0.8, 1.9 }, { 9120389443, 0, 0.9, 2.4 } },
	panel = { { 9120389262, 0, 0.9, 2.1 }, { 9120388203, 0.03, 0.8, 2.1 }, { 9120388005, 0.02, 0.8, 2.3 }, { 9120388240, 0, 0.7, 2.2 }, { 9120388507, 0.06, 0.8, 2.4 }, { 9120388863, 0, 0.7, 2.5 } },
	panelThick = { { 9120388884, 0.1, 1, 2.7 }, { 9120389019, 0.01, 0.9, 2.7 }, { 9120389038, 0, 0.8, 2.7 }, { 9120388006, 0.1, 0.9, 2.1 } },
	-- sheet metal popping in and out
	dent = { { 9116773463, 0.03, 0.9, 2.3 }, { 9116774880, 0.03, 0.7, 3 }, { 9116774064, 0.03, 0.7, 3 }, { 9116774413, 0.05, 0.9, 2.7 }, { 9116773227, 0.05, 1, 2.3 } },
	dentDeep = { { 9116772456, 0, 0.7, 3.2 }, { 9116771576, 0.03, 0.8, 2.1 }, { 9116771832, 0.04, 1.2, 2.2 }, { 9116772695, 0, 1.2, 2.7 } },
	-- whole cars: trucks hitting cars, and cars dropped in a junkyard
	crushBright = { { 9120368953, 0.03, 1.6, 0.9 }, { 9120369181, 0.25, 2.3, 0.9 }, { 9120270688, 0.15, 1.8, 0.7 }, { 9114795278, 0.05, 1.4, 1 } },
	crush = { { 9120378686, 1.12, 3.4, 1.85 }, { 9120378136, 1.33, 2.8, 1.5 }, { 9120378954, 4.13, 6.8, 1.4 }, { 9120377685, 1.15, 3.9, 1.3 }, { 9120270679, 0, 0.6, 1 }, { 9120378421, 3.06, 6.4, 2.1 } },
	crushDeep = { { 9120377677, 2.36, 5.4, 1.2 }, { 9120270925, 0.4, 1.1, 1.2 }, { 9120378807, 4.98, 7.4, 2.1 }, { 9120378136, 1.33, 2.8, 1.5 } },
	-- the weight behind it
	boom = { { 9116546637, 0.27, 2.2, 1.5 }, { 9116547012, 0.24, 2.6, 1.6 }, { 9116546326, 0.25, 3, 1.5 }, { 9116546358, 0.27, 2.6, 1.5 }, { 9116546594, 0.25, 2.4, 1.5 } },
	-- metal that gives way, glass, and what rolls off afterwards
	tear = { { 9114063243, 1.05, 2.4, 0.75 }, { 9125666441, 3.17, 4.4, 0.9 }, { 9114063800, 0.15, 1.2, 0.9 }, { 9114063403, 0.63, 1.5, 1.1 }, { 9125486669, 3.34, 6.6, 0.8 } },
	glass = { { 9119913337, 0.03, 1.1, 1.1 }, { 9119913393, 1, 2.5, 0.95 }, { 9116938119, 0.83, 2.2, 1.05 }, { 9114604477, 0.04, 1.4, 4 }, { 9114590265, 0.57, 3, 3 } },
	debris = { { 9114846425, 0.38, 1.9, 3 }, { 9114845627, 0, 1.4, 2.8 }, { 9114846255, 0.32, 2, 2.9 }, { 9120400752, 0.71, 1.7, 1.5 }, { 9120400568, 0.16, 1.4, 1.8 }, { 9114843685, 0, 2.9, 3.4 } },
	pole = { { 9116673678, 0, 1.4, 0.6 } }, -- a lamp post rings
	wood = { { 9120802353, 0.31, 1.6, 1.3 }, { 9120801590, 0.45, 1.3, 1.1 }, { 9126240449, 1.86, 3.2, 1.2 }, { 9126240840, 1.88, 2.9, 1.9 } }, -- a tree trunk creaks and splits
	bottom = { { 9126155907, 0, 1.1, 1.7 }, { 9126155942, 0.02, 1.1, 1.9 }, { 9126155918, 0.03, 0.9, 2 } }, -- the floor of the car hits the road

	-- an explosion: a sharp bang, a long roll of thunder, fire that rushes out
	bang = { { 9114086964, 0, 4.4, 1.6 }, { 9114086455, 0, 2.7, 1.5 } },
	thunder = { { 9114224721, 0, 5.8, 1.5 } },
	whoosh = { { 9114554564, 0, 7, 1 } },
	rumble = { { 9114363540, 0, 3.4, 2.4 } },

	-- somebody hits the road, a wall or a car
	bodyRoad = { { 9113469374, 0.54, 1.6, 1.2 }, { 9113470802, 0.55, 1.4, 1.35 }, { 9113470178, 0.1, 1.5, 1.45 }, { 9113469657, 0.69, 1.8, 1.9 } },
	bodyCar = { { 9114849175, 0.41, 1.2, 1.7 }, { 9114849327, 0.21, 1, 2.2 }, { 9114849164, 0.9, 1.6, 1.7 }, { 9114849847, 0.78, 1.7, 1.8 } },

	-- the car itself: its door, its starter, a hand on the gear lever, air brakes, and a turbo that lets go of its air
	door = { { 9113001744, 0.07, 0.9, 2.8 }, { 9112928913, 0, 0.7, 1.9 }, { 9112925889, 0, 0.9, 1.6 }, { 9120371230, 0, 0.9, 2 }, { 9113015109, 1.48, 2.4, 2 } },
	stick = { { 9116498253, 0.98, 1.6, 2.4 }, { 9116498926, 0.74, 1, 4 }, { 9116498647, 0.5, 0.75, 4.6 }, { 9116498461, 2.04, 2.4, 6 } },
	air = { { 9125348863, 0.77, 1.7, 1 } },
	blowoff = { { 9114437231, 0, 0.5, 1.6 } },
	startV8 = { { 9112969241, 0.27, 1.9, 2.2 } },
	startExotic = { { 9125556839, 3.37, 4.9, 1.2 } },
	startSix = { { 9112952113, 0.02, 1.4, 1.3 }, { 9112952102, 0.3, 1.5, 1.2 } },
	startFour = { { 9112994669, 0.17, 1.15, 4.4 } },
	startTruck = { { 9125347271, 0.17, 1.6, 2.6 } },

	tune = { { 9118028337, 0.08, 0.86, 1.6 }, { 9118028978, 0.78, 1.45, 1.1 }, { 9118027586, 0.14, 0.56, 1.5 } }, -- between two stations
	-- money: a coin on a table, coins falling into a tray, the drawer of a cash register. And keys for a new car
	coin = { { 9113849011, 0, 0.42, 3 }, { 9125445376, 0, 0.95, 1.7 } },
	coins = { { 9119218550, 0.98, 2.9, 1.2 } },
	till = { { 9113728049, 0, 1.5, 3.4 }, { 9113728042, 0.04, 2.1, 1.25 } },
	keys = { { 9116169917, 0.1, 1.05, 10 } },
	flick = { { 9113948777, 0.45, 0.95, 1.6 }, { 9113948777, 1.95, 2.4, 2 }, { 9113948777, 2.6, 3.05, 2 } }, -- a few bills in a hand
	bills = { { 9113948777, 2, 3.85, 2.2 }, { 9113948680, 1.2, 3.05, 4 } }, -- somebody counts paper money, quickly
	-- the band again (see Audio): one hit for a trick that worked, and one that starts a race
	dap = { { 1840355172, 6.8, 8.1, 1 } },
	go = { { 1840372251, 0.1, 0.8, 1 } },
	-- the law: a cell door that slides and slams (the slam is 0.2 s in), and handcuffs. And a lock that gives in
	cell = { { 9117915383, 1.85, 4.3, 2.2 }, { 9117908810, 1.52, 3.9, 2.6 }, { 9117908505, 1.98, 4.3, 4.5 } },
	cuffs = { { 9114764161, 2.13, 2.9, 6.8 } },
	lock = { { 9117185722, 0.6, 1.02, 0.9 }, { 9117185722, 0.03, 0.5, 1 }, { 9117185720, 0.06, 0.5, 0.65 } },
	-- air: something passes your ear, a jump begins, a bottle of nitrous, smoke, a spray can, a flare, a tire that bursts
	swish = { { 9120709477, 0.15, 0.8, 2.7 }, { 9119696500, 0, 0.63, 2.5 }, { 9119696390, 0.2, 0.9, 1.4 } },
	rush = { { 9126229255, 0, 0.75, 0.95 } },
	nitro = { { 9114437277, 0, 1.75, 1.5 } },
	gas = { { 9116495722, 0, 4.2, 8 }, { 9116495977, 0, 4.2, 6.5 } },
	spray = { { 9113045686, 0, 1.5, 5.3 } },
	shake = { { 9119523840, 0, 1.4, 4.6 }, { 9119524677, 0, 1.2, 6.2 } },
	flare = { { 9114199775, 0.08, 2.8, 5 } },
	pop = { { 9117895522, 0.08, 0.8, 0.5 } },
	shutter = { { 9120273070, 3.3, 4.8, 5.3 }, { 9120272878, 4.2, 5.7, 2.6 } }, -- a roller door comes down,
	latch = { { 9120273070, 5.8, 7.4, 5.3 }, { 9120272878, 6.95, 8.2, 2.6 } }, -- and is shut
	thud = { { 9113480915, 0.04, 0.8, 1.7 }, { 9113480917, 0.08, 0.38, 2.8 } }, -- a box that lands

	-- guns: a real 9 mm, and a magazine that goes in
	shot = { { 9114715210, 0, 1.6, 1.25 }, { 9114715019, 0, 1.6, 1.25 }, { 9114698296, 0, 1.4, 0.9 } },
	reload = { { 9113104176, 0.04, 1.1, 1.3 } },
	zap = { { 9114238222, 2.35, 3.4, 4 }, { 9114238115, 0.68, 1.6, 4 } },
}

-- horns: a piece that can go on for as long as somebody leans on it
Takes.horns = {
	small = { 9120386248, 0.12, 0.88, 1.9 }, euro = { 9120382911, 0.62, 1.32, 1.7 }, classic = { 9112930260, 0.16, 0.66, 0.85 },
	utility = { 9120385772, 0.16, 0.78, 1 }, exotic = { 9114402619, 0.46, 1.42, 1.7 }, air = { 9114075901, 1.5, 2.95, 1.1 },
}

-- where each list is right now. It starts somewhere else on every device
local turn: { [string]: number } = {}
local rng = Random.new()

-- the next take of a list. offset: a fixed place in the list to start from, so every car has favorites of its own
function Takes.next(name: string, offset: number?): { number }?
	local l = Takes.list[name]
	if not l then
		return nil
	end
	turn[name] = (turn[name] or rng:NextInteger(0, #l)) + 1
	return l[(turn[name] + (offset or 0)) % #l + 1]
end

-- every recording once, to load them before they are needed
function Takes.all(): { string }
	local seen, out = {}, {}
	for _, l in Takes.list do
		for _, t in l do
			if not seen[t[1]] then
				seen[t[1]] = true
				table.insert(out, "rbxassetid://" .. t[1])
			end
		end
	end
	return out
end

return Takes
