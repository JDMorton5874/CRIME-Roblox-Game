--[[
	Audio: every sound in one place. The music is in Radio.
	Winning and losing is played by a real band (APM), money, metal and everything else are real recordings (Pro Sound
	Effects), all from Roblox's own licensed library, see Takes and Crunch. The small menu sounds were made for this game
	out of recordings of real instruments (tools/stings).
	Nothing here comes from another player, and none of the sounds that every Roblox game has.
]]
local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local State = require(script.Parent.State)
local Takes = require(script.Parent.Takes)

local Audio = {}

-- the short ones are all in one file: { loudness, from, to }
local SHORT = "rbxassetid://130680377725587"
local short = {
	-- everything a menu does stays quiet: a small click, never a whoosh or a beep
	click = { 0.55, 23.544, 23.63 },
	good = { 0.55, 4.844, 6.44 }, -- two soft notes
	wrong = { 0.4, 6.944, 7.40 }, -- two low ones
	message = { 0.7, 21.344, 23.03 }, -- a phone that hums on a table
	cash = { 0.5, 0.244, 1.81 },
	ching = { 0.8, 2.344, 4.40 },
	-- while driving
	objective = { 0.7, 7.844, 9.57 }, -- the mission wants something new
	checkpoint = { 0.65, 10.044, 11.63 },
	count = { 0.6, 12.144, 13.35 }, -- 3, 2, 1
	note = { 0.5, 18.844, 19.75 }, -- one note, higher and higher when things go well
	plate = { 0.5, 20.244, 20.81 }, -- a bullet on a steel target
}
-- The big moments: one real band. Most of it is an album that studio musicians recorded for cop shows (KPM, part of APM, whose
-- music every game on Roblox may use, also one that earns money). Cut on the beat, see tools/stings/README.md.
-- { id, loudness, seconds until the radio may come back, from, to, seconds it takes to fade out }
local big = {
	passed = { 1840354965, 0.64, 5.1, 0.04, 5.65 }, -- 69th Precinct: five hits, a swell, a drum fill, and one last big hit
	delivered = { 1840355016, 0.54, 2.5, 2.86, 5.35 }, -- how the same song ends another time
	levelup = { 1840145306, 0.54, 3.4, 2.86, 6.7, 0.9 }, -- Power House: nothing but brass
	medal = { 1840513331, 0.64, 1.7, 3.05, 5.2 }, -- On the Limit
	yours = { 1840372251, 0.6, 4.6, 0.1, 5.5, 0.9 }, -- Cue the Action: the curtain goes up
	escaped = { 1840323941, 0.52, 3.4, 0.1, 5.6, 1 }, -- Night Wheels Rollin': a guitar drives off into the night
	failed = { 1840354847, 0.7, 5.6, 0.05, 7.2 }, -- Alone in the City: nobody is left but a saxophone
	busted = { 1840354898, 0.85, 4, 0.04, 5.2, 1.4 }, -- the same song, and the band has heard about it
	oof = { 1842838957, 0.4, 4.6, 0.6, 5.2, 2 }, -- It Was Dark Outside
	wanted = { 1840513035, 0.7, 1.1, 2.13, 3.5 }, -- Classic Action: three low notes
	title = { 1840513035, 0.66, 2.2, 0.24, 2.12, 0.12 }, -- and how it begins
}
-- when the hits come, for screens that move with them. big: the last one, stay: how long to look at it
Audio.hits = {
	passed = { 0.6, 0.92, 1.26, big = 3.81, stay = 5.2 },
	delivered = { 0.36, 0.68, 1.04, 1.24 },
	yours = { 0.73, 1.39, 2.2, stay = 4.4 },
	medal = { 0.39, 0.55, 0.7 },
}
-- losing: whatever plays slows down and dies first, like somebody pulled the plug
local lost = { failed = true, busted = true, oof = true }
-- real things that belong to some of them: { name in Takes, loudness, seconds later }
local with = {
	cash = { { "flick", 0.3, 0 }, { "coin", 0.2, 0.07 } },
	ching = { { "till", 0.3, 0 }, { "coins", 0.2, 0.35 } },
	delivered = { { "till", 0.26, 1.02 }, { "coins", 0.2, 1.35 } },
	passed = { { "till", 0.24, 3.78 }, { "coins", 0.22, 4.05 } }, -- the drawer opens on the last hit
	yours = { { "keys", 0.2, 0.15 } },
	busted = { { "cell", 0.42, 0 } }, -- a cell door slams, then the music starts
}
local later = { busted = 0.5 } -- the music waits for the door
-- short sounds that are recordings with several takes: { name in Takes, loudness }
local taken = {
	shot = { "shot", 0.5 }, zap = { "zap", 0.3 }, reload = { "reload", 0.32 }, bump = { "panel", 0.42 }, glass = { "glass", 0.4 }, fall = { "bodyRoad", 0.8 },
	swish = { "swish", 0.3 }, rush = { "rush", 0.3 }, thud = { "thud", 0.45 }, lock = { "lock", 0.22 }, cuffs = { "cuffs", 0.3 }, spray = { "spray", 0.16 }, shake = { "shake", 0.2 },
	go = { "go", 0.7 }, dap = { "dap", 0.4 }, bills = { "bills", 0.3 }, tune = { "tune", 0.13 }, gas = { "gas", 0.16 }, flare = { "flare", 0.2 }, nitro = { "nitro", 0.2 }, pop = { "pop", 0.4 }, shutter = { "shutter", 0.32 }, latch = { "latch", 0.45 },
}
local BELL = "rbxassetid://133386472596338" -- goes round without a seam
-- sirens, made for this game (tools/sirens). Each has two loops: slow from far away, and fast. { from, to, how loud it is }
local SIRENS = "rbxassetid://103174081357690"
local sirens = {
	police = { { 0.15, 9.35, 0.43 }, { 9.85, 13.63, 0.41 } },
	sheriff = { { 14.13, 24.93, 0.34 }, { 25.43, 29.75, 0.45 } }, -- deeper, for big cars
	rescue = { { 30.25, 43.45, 0.35 }, { 43.95, 48.15, 0.44 } }, -- deeper still
}
Audio.tyres = "rbxassetid://9120398490" -- one long skid, tires only
Audio.tyresPart = NumberRange.new(3.62, 5.08)
Audio.road = "rbxassetid://9118747525" -- a low rumble with some wind in it: tyres on tarmac, heard from inside
Audio.scrape = "rbxassetid://9125686374" -- a bonnet dragged over tarmac
Audio.fire = "rbxassetid://87269891224622" -- from DistroKid's own Roblox library
Audio.idle = "rbxassetid://80317022777602" -- a truck ticking over. Generators and the helicopter use it

local effects = Instance.new("SoundGroup")
effects.Name = "Effects"
effects.Parent = SoundService
local music = Instance.new("SoundGroup")
music.Name = "Music"
music.Parent = SoundService
-- the big moments. Everything else steps back while one of them plays
local stings = Instance.new("SoundGroup")
stings.Name = "Stings"
stings.Parent = SoundService
-- crashes are many layers at once. This holds them together: full, but never louder than it should be
local hits = Instance.new("SoundGroup")
hits.Name = "Hits"
hits.Parent = effects
local glue = Instance.new("CompressorSoundEffect")
glue.Threshold, glue.Ratio, glue.Attack, glue.Release, glue.GainMakeup = -15, 4, 0.004, 0.16, 1.5
glue.Parent = hits
Audio.effects, Audio.music = effects, music
-- slow motion: everything far away and dull
local dull = Instance.new("EqualizerSoundEffect")
dull.HighGain, dull.MidGain, dull.LowGain = -32, -10, 3
dull.Enabled = false
dull.Parent = effects
function Audio.muffle(on: boolean)
	dull.Enabled = on
end

-- One take of a recording, somewhere in the world, or on the screen when pos is nil.
-- near: { min, range } how far it carries, { low, high } its tone in dB. own: see Takes.next. wait: seconds until it starts
function Audio.take(name: string, pos: Vector3?, volume: number, pitch: number, near: any?, own: number?, wait: number?)
	local t = Takes.next(name, own)
	if not t then
		return
	end
	local home: Instance = SoundService
	if pos then
		home = Instance.new("Attachment");
		(home :: Attachment).WorldPosition = pos
		home.Parent = workspace.Terrain
	end
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. t[1]
	s.Volume = volume * t[4]
	s.PlaybackSpeed = pitch
	s.PlaybackRegionsEnabled = true
	s.PlaybackRegion = NumberRange.new(t[2], t[3])
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = near and near.min or 16
	s.RollOffMaxDistance = near and near.range or 340
	s.SoundGroup = near and (near.hit and hits or near.big and stings) or effects
	if near and (near.low or near.high) then
		local e = Instance.new("EqualizerSoundEffect")
		e.LowGain, e.MidGain, e.HighGain = near.low or 0, 0, near.high or 0
		e.Parent = s
	end
	s.Parent = home
	local secs = (t[3] - t[2]) / pitch
	local function go()
		s:Play()
		-- it is cut out of a longer recording, so it fades instead of stopping
		TweenService:Create(s, TweenInfo.new(0.16, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, math.max(secs - 0.18, 0)), { Volume = 0 }):Play()
	end
	if wait and wait > 0 then
		task.delay(wait, go)
	else
		go()
	end
	Debris:AddItem(pos and home or s, secs + (wait or 0) + 0.6)
end

local BIG = { big = true }
local function add(name: string, volume: number)
	for _, w in with[name] or {} do
		Audio.take(w[1], nil, w[2] * volume, 1, big[name] and BIG or nil, nil, w[3])
	end
end

-- a piece of the file with all the short sounds
local function piece(d: { number }, volume: number, pitch: number): Sound
	local s = Instance.new("Sound")
	s.SoundId = SHORT
	s.Volume = d[1] * volume
	s.PlaybackSpeed = pitch
	s.PlaybackRegionsEnabled = true
	s.PlaybackRegion = NumberRange.new(d[2], d[3])
	s.SoundGroup = effects
	return s
end

-- One of the big moments. The radio and the engines step back for it, and a new one takes over from the last one
local playing: Sound? = nil
local quiet = 0 -- until when the radio stays down
local dying = 0 -- until when it is still slowing down
-- Radio puts the real one here: slows its music down until it stands still. False when there was none
Audio.pull = function(): boolean
	return false
end
function Audio.sting(name: string, volume: number?)
	local d = big[name]
	local old = playing
	if old then
		TweenService:Create(old, TweenInfo.new(0.25), { Volume = 0 }):Play()
	end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = "rbxassetid://" .. d[1]
	s.Volume = d[2] * (volume or 1)
	s.PlaybackRegionsEnabled = true
	s.PlaybackRegion = NumberRange.new(d[4], d[5])
	s.SoundGroup = stings
	s.Parent = SoundService
	playing = s
	local wait_ = later[name] or 0
	dying = 0
	if lost[name] and Audio.pull() then
		dying = os.clock() + 0.7
		wait_ = math.max(wait_, 0.6)
	end
	quiet = os.clock() + d[3] + wait_
	add(name, volume or 1)
	local secs = d[5] - d[4]
	task.delay(wait_, function()
		s:Play()
		if d[6] then
			TweenService:Create(s, TweenInfo.new(d[6], Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, secs - d[6]), { Volume = 0 }):Play()
		end
	end)
	Debris:AddItem(s, secs + wait_ + 1.5)
end
function Audio.isQuiet(): boolean
	return os.clock() < quiet
end

-- plays a sound on the screen
function Audio.play(name: string, volume: number?, pitch: number?)
	local r = taken[name]
	if big[name] then
		Audio.sting(name, volume)
	elseif r then
		Audio.take(r[1], nil, r[2] * (volume or 1), pitch or 1)
	elseif short[name] then
		local s = piece(short[name], volume or 1, pitch or 1)
		s.Parent = SoundService
		s:Play()
		Debris:AddItem(s, 4)
		add(name, volume or 1)
	end
end

-- plays a short sound somewhere in the world
function Audio.at(name: string, pos: Vector3, volume: number?, pitch: number?, range: number?)
	local r = taken[name]
	if r then
		Audio.take(r[1], pos, r[2] * (volume or 1), pitch or 1, { min = 18, range = range or 340 })
	end
end

-- an alarm bell on a wall, for a few seconds
function Audio.bell(pos: Vector3, secs: number, range: number?)
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = workspace.Terrain
	local s = Audio.loop(BELL, a, range or 380)
	s.RollOffMinDistance = 22
	s.Volume = 0.28
	TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, secs), { Volume = 0 }):Play()
	Debris:AddItem(a, secs + 0.5)
end

-- The helicopter is a diesel engine chopped into beats: no helicopter in Roblox's own library was free to use
function Audio.rotor(parent: Instance): Sound
	local s = Audio.loop(Audio.idle, parent, 420)
	s.PlaybackSpeed = 0.62
	local t = Instance.new("TremoloSoundEffect")
	t.Depth, t.Duty, t.Frequency = 0.92, 0.45, 9
	t.Parent = s
	local e = Instance.new("EqualizerSoundEffect")
	e.LowGain, e.MidGain, e.HighGain = 5, -2, -14
	e.Parent = s
	return s
end

-- a car horn for as long as it is held
function Audio.horn(kind: string, parent: Instance, range: number): Sound
	local t = Takes.horns[kind] or Takes.horns.utility
	local s = Audio.loop("rbxassetid://" .. t[1], parent, range)
	s.PlaybackRegionsEnabled = true
	s.LoopRegion = NumberRange.new(t[2], t[3])
	s.TimePosition = t[2]
	s.Volume = 0.5 * t[4]
	return s
end

-- A siren, silent at first: { the slow loop, the fast one }. Its two volumes follow what the car is doing
function Audio.siren(kind: string, parent: Instance): any
	local pitch = 0.97 + math.random() * 0.06 -- no two of them are quite the same
	local two = {}
	for i, r in sirens[kind] do
		local s = Audio.loop(SIRENS, parent, 700)
		s.PlaybackRegionsEnabled = true
		s.LoopRegion = NumberRange.new(r[1], r[2])
		s.TimePosition = r[1] + math.random() * (r[2] - r[1])
		s.PlaybackSpeed = pitch
		s.RollOffMinDistance = 60
		two[i] = { s = s, gain = 0.4 / r[3] }
	end
	return two
end
function Audio.wail(two: any, loud: number, fast: boolean, dt: number)
	for i, q in two do
		local want = (i == 2) == fast and loud * q.gain or 0
		q.s.Volume += (want - q.s.Volume) * math.min(1, dt * 7)
	end
end

-- a looping sound that somebody else controls
function Audio.loop(id: string, parent: Instance, range: number): Sound
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Looped = true
	s.Volume = 0
	s.RollOffMinDistance = 12
	s.RollOffMaxDistance = range
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.SoundGroup = effects
	s.Parent = parent
	s:Play()
	return s
end

-- ------------------------------------------------------------- start

function Audio.start()
	task.spawn(function() -- a click has to be there right away
		local s = piece(short.click, 0, 1)
		s.Parent = SoundService
		pcall(ContentProvider.PreloadAsync, ContentProvider, { s })
		s:Destroy()
	end)
	-- the first crash should not wait for its sounds
	task.delay(4, function()
		local list, ids = {}, Takes.all()
		for _, d in big do
			table.insert(ids, "rbxassetid://" .. d[1])
		end
		table.insert(ids, BELL)
		for _, id in ids do
			local s = Instance.new("Sound")
			s.SoundId = id
			table.insert(list, s)
		end
		pcall(ContentProvider.PreloadAsync, ContentProvider, list)
		for _, s in list do
			s:Destroy()
		end
	end)
	-- everything makes room for the big moments. The radio has a module of its own, this is only its volume
	task.spawn(function()
		while true do
			local dt = task.wait(0.1)
			local sounds = State.setting("sounds", true)
			local back = Audio.isQuiet() and os.clock() > dying
			local rate = math.min(1, dt * (back and 9 or 1.3)) -- steps back at once, returns slowly
			music.Volume += ((sounds and back and 0.1 or 1) - music.Volume) * rate
			effects.Volume = sounds and effects.Volume + ((back and 0.6 or 1) - effects.Volume) * rate or 0
			stings.Volume = sounds and 1 or 0
		end
	end)
end

return Audio
