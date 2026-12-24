--[[
	Audio: every sound id in one place, short sounds, and a shuffled radio.
	rbxasset sounds ship with Roblox itself. The others are from Roblox's own library, Pro Sound Effects and APM,
	the engines are made for this game: smooth loops at three rev speeds that fade into each other.
]]
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local State = require(script.Parent.State)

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
	shot = { "rbxasset://sounds/impact_explosion_03.mp3", 0.42, 2.3 },
	zap = { "rbxasset://sounds/flashbulb.wav", 0.6, 1.5 },
	reload = { "rbxasset://sounds/SWITCH3.wav", 0.5, 0.9 },
	crash = { "rbxassetid://9116537007", 0.62, 1 },
	bump = { "rbxassetid://118707575989766", 0.5, 1 }, -- a dull knock of bodywork, no bang
	glass = { "rbxassetid://543280386", 0.3, 1 },
	thud = { "rbxasset://sounds/collide.wav", 0.6, 0.8 },
	spray = { "rbxasset://sounds/Rocket whoosh 01.wav", 0.35, 1.8 },
	splash = { "rbxasset://sounds/impact_water.mp3", 0.5, 1 },
	nitro = { "rbxasset://sounds/Launching rocket.wav", 0.4, 1.3 },
	boom = { "rbxasset://sounds/impact_explosion_03.mp3", 0.7, 0.9 },
	fall = { "rbxasset://sounds/collide.wav", 0.7, 0.62 }, -- somebody hits the ground
	blast = { "rbxasset://sounds/impact_explosion_03.mp3", 1.6, 0.62 }, -- a car blowing up
}
Audio.horn = "rbxassetid://9114402619"
Audio.siren = "rbxassetid://9112871822"
Audio.tyres = "rbxassetid://9120399077"
Audio.road = "rbxassetid://9118747525" -- a low rumble with some wind in it: tyres on tarmac, heard from inside
Audio.scrape = "rbxassetid://9125686374" -- a bonnet dragged over tarmac
Audio.fire = "rbxassetid://87269891224622" -- from DistroKid's own Roblox library
Audio.idle = "rbxassetid://80317022777602" -- a truck ticking over. Generators and the helicopter use it

-- { loop, the revs it was made at }. Playing one loop much too fast sounds like a sewing machine, so every
-- engine has three and none of them is ever stretched far.
local V8 = { { 137785987049567, 900 }, { 108954863935680, 2500 }, { 79040362061637, 5000 } }
local SIX = { { 94156043661664, 1200 }, { 139075041286617, 3000 }, { 87361902764747, 6000 } }
local FOUR = { { 90357716827656, 1500 }, { 75191245339944, 2900 }, { 103741228899972, 5600 } }
Audio.engines = {
	four = { loops = FOUR, idle = 1200, red = 6600, volume = 0.8 },
	six = { loops = SIX, idle = 950, red = 7000, volume = 0.85 },
	eight = { loops = V8, idle = 850, red = 6200, volume = 1 },
	ten = { loops = SIX, idle = 1000, red = 8000, volume = 0.95 },
	diesel = { loops = V8, idle = 620, red = 2700, volume = 0.9 },
	volt = { loops = { { 94219607854883, 3000 } }, idle = 900, red = 6600, volume = 0.3 },
}

local effects = Instance.new("SoundGroup")
effects.Name = "Effects"
effects.Parent = SoundService
local music = Instance.new("SoundGroup")
music.Name = "Music"
music.Parent = SoundService
Audio.effects, Audio.music = effects, music
-- slow motion: everything far away and dull
local dull = Instance.new("EqualizerSoundEffect")
dull.HighGain, dull.MidGain, dull.LowGain = -32, -10, 3
dull.Enabled = false
dull.Parent = effects
function Audio.muffle(on: boolean)
	dull.Enabled = on
end

-- plays a short sound on the screen
function Audio.play(name: string, volume: number?, pitch: number?)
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

-- ------------------------------------------------------------ engines

export type Voice = { info: any, layers: { { sound: Sound, revs: number, tone: EqualizerSoundEffect } } }

function Audio.voice(kind: string, parent: Instance, range: number): Voice
	local info = Audio.engines[kind] or Audio.engines.four
	local v = { info = info, layers = {} }
	for i, l in info.loops do
		local s = Audio.loop("rbxassetid://" .. l[1], parent, range)
		s.Name = "Engine" .. i
		local tone = Instance.new("EqualizerSoundEffect")
		tone.LowGain, tone.MidGain, tone.HighGain = 1, 0, -4
		tone.Parent = s
		v.layers[i] = { sound = s, revs = l[2], tone = tone }
	end
	return v
end

-- how much of layer i is heard at these revs: neighbours fade into each other halfway between them
local function share(v: Voice, i: number, revs: number): number
	local x, w = math.log(revs), 1
	local at = math.log(v.layers[i].revs)
	local below, above = v.layers[i - 1], v.layers[i + 1]
	if below then
		local b = math.log(below.revs)
		w = math.min(w, math.clamp((x - b) / (at - b) * 1.6 - 0.3, 0, 1))
	end
	if above then
		w = math.min(w, 1 - math.clamp((x - at) / (math.log(above.revs) - at) * 1.6 - 0.3, 0, 1))
	end
	return math.sin(w * math.pi / 2)
end

-- rpm 0 to 1, load 0 (coasting) to 1 (flat out)
function Audio.rev(v: Voice, rpm: number, load: number)
	local info = v.info
	local revs = info.idle + (info.red - info.idle) * math.clamp(rpm, 0, 1)
	local loud = info.volume * (0.35 + 0.65 * load) * (0.6 + 0.4 * rpm)
	for i, l in v.layers do
		l.sound.PlaybackSpeed = revs / l.revs
		l.sound.Volume = loud * share(v, i, revs)
		-- off the gas the engine turns duller, not only quieter
		l.tone.HighGain = -4 - 12 * (1 - load)
		l.tone.MidGain = -4 * (1 - load)
	end
end

function Audio.hush(v: Voice)
	for _, l in v.layers do
		l.sound.Volume = 0
	end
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
