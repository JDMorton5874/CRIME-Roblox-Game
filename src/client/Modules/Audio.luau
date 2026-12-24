--[[
	Audio: every sound id in one place, short sounds, and a shuffled radio.
	rbxasset sounds ship with Roblox itself, the others are from Roblox's own library, Pro Sound Effects and APM.
	Recordings with several takes are in Takes, crashes in Crunch, engines in Engines.
]]
local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local State = require(script.Parent.State)
local Takes = require(script.Parent.Takes)

local Audio = {}

Audio.ids = {
	-- everything a menu does stays quiet: a small click, never a whoosh or a beep
	click = { "rbxassetid://87437544236708", 0.35, 1 },
	message = { "rbxassetid://75568314388208", 0.3, 1 }, -- a phone buzzing in a pocket
	cash = { "rbxassetid://9121189379", 0.35, 1 }, -- a pouch of coins
	ping = { "rbxasset://sounds/electronicpingshort.wav", 0.16, 0.85 }, -- only for mini-games and countdowns
	whoosh = { "rbxasset://sounds/swoosh.wav", 0.2, 1 }, -- things that really fly past
	win = { "rbxasset://sounds/victory.wav", 0.5, 1 },
	warn = { "rbxasset://sounds/bass.wav", 0.6, 0.8 },
	good = { "rbxasset://sounds/button.wav", 0.4, 1.2 },
	thud = { "rbxasset://sounds/collide.wav", 0.6, 0.8 },
	spray = { "rbxasset://sounds/Rocket whoosh 01.wav", 0.35, 1.8 },
	splash = { "rbxasset://sounds/impact_water.mp3", 0.5, 1 },
	nitro = { "rbxasset://sounds/Launching rocket.wav", 0.4, 1.3 },
	boom = { "rbxasset://sounds/impact_explosion_03.mp3", 0.7, 0.9 },
}
-- short sounds that are recordings with several takes: { name in Takes, loudness }
local taken = { shot = { "shot", 0.5 }, zap = { "zap", 0.3 }, reload = { "reload", 0.32 }, bump = { "panel", 0.42 }, glass = { "glass", 0.4 }, fall = { "bodyRoad", 0.8 } }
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
	s.SoundGroup = near and near.hit and hits or effects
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

-- plays a short sound on the screen
function Audio.play(name: string, volume: number?, pitch: number?)
	local r = taken[name]
	if r then
		Audio.take(r[1], nil, r[2] * (volume or 1), pitch or 1)
		return
	end
	local d = Audio.ids[name]
	if not d then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = d[1]
	s.Volume = d[2] * (volume or 1)
	s.PlaybackSpeed = d[3] * (pitch or 1)
	s.SoundGroup = effects
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 7)
end

-- plays a short sound somewhere in the world
function Audio.at(name: string, pos: Vector3, volume: number?, pitch: number?, range: number?)
	local r = taken[name]
	if r then
		Audio.take(r[1], pos, r[2] * (volume or 1), pitch or 1, { min = 18, range = range or 340 })
		return
	end
	local d = Audio.ids[name]
	if not d then
		return
	end
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = workspace.Terrain
	local s = Instance.new("Sound")
	s.SoundId = d[1]
	s.Volume = d[2] * (volume or 1)
	s.PlaybackSpeed = d[3] * (pitch or 1)
	s.RollOffMinDistance = 14
	s.RollOffMaxDistance = range or 340
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.SoundGroup = effects
	s.Parent = a
	s:Play()
	Debris:AddItem(a, 7)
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
local LEVEL = { cruise = 19, chase = 44 } -- wanted loudness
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
	-- the first crash should not wait for its sounds
	task.delay(4, function()
		local list = {}
		for _, id in Takes.all() do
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
			effects.Volume = State.setting("sounds", true) and 1 or 0
		end
	end)
end

return Audio
