--[[
	Audio: every sound in one place, and a shuffled radio.
	The jingles and the menu sounds were made for this game: one funk band of real instruments (tools/stings).
	Everything else is a real recording from Roblox's own licensed library (Pro Sound Effects, APM), see Takes and Crunch.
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
	cash = { 0.7, 0.244, 1.81 },
	ching = { 0.8, 2.344, 4.40 },
	-- while driving
	objective = { 0.7, 7.844, 9.57 }, -- the mission wants something new
	checkpoint = { 0.65, 10.044, 11.63 },
	count = { 0.6, 12.144, 13.35 }, -- 3, 2, 1
	go = { 0.6, 13.844, 16.04 }, -- and the band jumps in
	dap = { 0.5, 16.544, 18.32 }, -- one hit of the horns for a trick that worked
	note = { 0.5, 18.844, 19.75 }, -- one note, higher and higher when things go well
	plate = { 0.5, 20.244, 20.81 }, -- a bullet on a steel target
}
-- the big moments: { id, loudness, seconds until the radio may come back }
local big = {
	passed = { 135595489688106, 0.56, 4.6 },
	delivered = { 114596252015703, 0.52, 2.6 },
	levelup = { 134432972075407, 0.5, 2.9 },
	medal = { 80557515320202, 0.46, 1.8 },
	yours = { 81114100933001, 0.5, 3 },
	escaped = { 118529461436504, 0.5, 3 },
	failed = { 79502104511109, 0.5, 3.4 },
	busted = { 79090758950681, 0.5, 3.2 },
	oof = { 110084831720012, 0.5, 3 },
	wanted = { 130005035366188, 0.4, 1 },
	title = { 108466191944784, 0.42, 2.4 },
}
-- real things that belong to some of them: { name in Takes, loudness, seconds later }
local with = {
	cash = { { "coin", 0.2, 0 } },
	ching = { { "till", 0.3, 0 }, { "coins", 0.2, 0.35 } },
	delivered = { { "till", 0.26, 1.1 }, { "coins", 0.2, 1.4 } },
	passed = { { "coins", 0.2, 2.85 } },
	yours = { { "keys", 0.2, 0.15 } },
	busted = { { "cell", 0.42, 0 } }, -- a cell door slams, then the music starts
}
local later = { busted = 0.5 } -- the music waits for the door
-- short sounds that are recordings with several takes: { name in Takes, loudness }
local taken = {
	shot = { "shot", 0.5 }, zap = { "zap", 0.3 }, reload = { "reload", 0.32 }, bump = { "panel", 0.42 }, glass = { "glass", 0.4 }, fall = { "bodyRoad", 0.8 },
	swish = { "swish", 0.3 }, rush = { "rush", 0.3 }, thud = { "thud", 0.45 }, lock = { "lock", 0.22 }, cuffs = { "cuffs", 0.3 }, spray = { "spray", 0.16 }, shake = { "shake", 0.2 },
	gas = { "gas", 0.16 }, flare = { "flare", 0.2 }, nitro = { "nitro", 0.2 }, pop = { "pop", 0.4 }, shutter = { "shutter", 0.32 }, latch = { "latch", 0.45 },
}
local BELL = "rbxassetid://133386472596338" -- goes round without a seam
Audio.siren = "rbxassetid://9112871822"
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
	s.SoundGroup = stings
	s.Parent = SoundService
	playing = s
	quiet = os.clock() + d[3] + (later[name] or 0)
	add(name, volume or 1)
	task.delay(later[name] or 0, s.Play, s)
	Debris:AddItem(s, 9)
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

-- ------------------------------------------------------------- radio
-- id, title, how loud the recording is. The last number makes every song play at the same volume.
local stations = {
	cruise = {
		{ 9043873958, "We On Top", 107 }, { 9042104909, "Stop 'Til the Break", 234 }, { 1840007094, "Good Lookin", 217 }, { 1845738513, "Backseat Rock", 195 },
		{ 1840398535, "Big City", 121 }, { 1845739242, "The Right Groove", 139 }, { 1841266468, "Hot Weather", 229 }, { 9047859694, "Streets of Chicago", 267 },
		{ 1848346919, "Jump", 155 }, { 9048433849, "Dream Machine", 231 }, { 1846915608, "In the Lead", 277 }, { 1836705964, "Chart Toppers", 359 }, { 1839954239, "Fuzz and Roll", 325 },
	},
	chase = { { 1837560230, "Classic Chase", 395 }, { 1846910402, "King's Race", 372 }, { 1838687364, "Contender", 325 } },
}
local LEVEL = { cruise = 27, chase = 46 } -- wanted loudness
local rng = Random.new()
local channel = {} -- one Sound for each station

-- The next song of a shuffled list. A list is played to the end before any song comes back
local function nextSong(name: string)
	local c = channel[name]
	if #c.queue == 0 then
		c.queue = table.clone(stations[name])
		rng:Shuffle(c.queue)
		if #c.queue > 1 and c.song and c.queue[#c.queue][1] == c.song[1] then
			c.queue[1], c.queue[#c.queue] = c.queue[#c.queue], c.queue[1] -- never the same one twice in a row
		end
	end
	c.song = table.remove(c.queue)
	c.since = os.clock()
	c.full = LEVEL[name] / c.song[3]
	c.sound:Stop()
	c.sound.Volume = 0
	c.sound.SoundId = "rbxassetid://" .. c.song[1]
	c.sound.TimePosition = 0
	State.fire("song", c.song[2])
end

function Audio.song(): string
	return channel.cruise and channel.cruise.song and channel.cruise.song[2] or ""
end
function Audio.skip()
	nextSong("cruise")
end

-- A song of your own, playing from the car you sit in
local function ownRadio(): boolean
	local car = State.driving
	if car then
		for _, r in game:GetService("CollectionService"):GetTagged("Radio") do
			if r:IsDescendantOf(car) and r.Playing then
				return true
			end
		end
	end
	return false
end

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
	for name in stations do
		local sound = Instance.new("Sound")
		sound.Name = "Radio " .. name
		sound.SoundGroup = music
		sound.Volume = 0
		sound.Parent = SoundService
		channel[name] = { sound = sound, queue = {} }
		nextSong(name)
		sound.Ended:Connect(function()
			nextSong(name)
		end)
	end
	-- another car, another song
	local lastCar = nil
	State.on("driving", function(car)
		if car and car ~= lastCar then
			if lastCar and os.clock() - channel.cruise.since > 20 then
				nextSong("cruise")
			end
			lastCar = car
		end
	end)
	task.spawn(function()
		local chasing = false
		while true do
			local dt = task.wait(0.1)
			local on = State.ready and State.setting("music", true) and not ownRadio()
			local hot = State.heat() > 0
			if hot and not chasing then
				nextSong("chase")
			end
			chasing = hot
			for name, want in { cruise = on and not hot, chase = on and hot } do
				local c = channel[name]
				local q = c.sound
				q.Volume += ((want and c.full or 0) - q.Volume) * math.min(1, dt * 1.6)
				if want and not q.IsPlaying then
					if q.TimePosition > 0 then
						q:Resume()
					else
						q:Play()
					end
				elseif not want and q.Volume < 0.004 and q.IsPlaying then
					q:Pause()
				end
			end
			local sounds = State.setting("sounds", true)
			local back = Audio.isQuiet()
			local rate = math.min(1, dt * (back and 9 or 1.3)) -- steps back at once, returns slowly
			music.Volume += ((sounds and back and 0.1 or 1) - music.Volume) * rate
			effects.Volume = sounds and effects.Volume + ((back and 0.6 or 1) - effects.Volume) * rate or 0
			stings.Volume = sounds and 1 or 0
		end
	end)
end

return Audio
