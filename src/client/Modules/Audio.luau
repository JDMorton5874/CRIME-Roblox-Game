--[[
	Audio: every sound id in one place, short sounds, and the music.
	rbxasset sounds ship with Roblox itself. The others are from Roblox's own library, Pro Sound Effects and APM,
	plus four engine loops that are free on the Creator Store.
]]
local Debris = game:GetService("Debris")
local SoundService = game:GetService("SoundService")
local State = require(script.Parent.State)

local Audio = {}

Audio.ids = {
	click = { "rbxasset://sounds/clickfast.wav", 0.35, 1.1 },
	open = { "rbxasset://sounds/swoosh.wav", 0.3, 1.2 },
	ping = { "rbxasset://sounds/electronicpingshort.wav", 0.4, 1.35 },
	cash = { "rbxasset://sounds/electronicpingshort.wav", 0.4, 1.9 },
	win = { "rbxasset://sounds/victory.wav", 0.5, 1 },
	warn = { "rbxasset://sounds/bass.wav", 0.6, 0.8 },
	good = { "rbxasset://sounds/button.wav", 0.4, 1.2 },
	shot = { "rbxasset://sounds/impact_explosion_03.mp3", 0.42, 2.3 },
	zap = { "rbxasset://sounds/flashbulb.wav", 0.6, 1.5 },
	reload = { "rbxasset://sounds/SWITCH3.wav", 0.5, 0.9 },
	crash = { "rbxassetid://9116537007", 0.7, 1 },
	thud = { "rbxasset://sounds/collide.wav", 0.6, 0.8 },
	spray = { "rbxasset://sounds/Rocket whoosh 01.wav", 0.35, 1.8 },
	splash = { "rbxasset://sounds/impact_water.mp3", 0.5, 1 },
	nitro = { "rbxasset://sounds/Launching rocket.wav", 0.4, 1.3 },
	boom = { "rbxasset://sounds/impact_explosion_03.mp3", 0.7, 0.9 },
}
Audio.horn = "rbxassetid://9114402619"
Audio.siren = "rbxassetid://9112871822"
Audio.tyres = "rbxassetid://9120399077"
Audio.fire = "rbxassetid://87269891224622" -- from DistroKid's own Roblox library
Audio.engines = {
	four = { id = "rbxassetid://88371564154279", low = 0.55, high = 1.75, volume = 0.5 },
	six = { id = "rbxassetid://93634035970897", low = 0.5, high = 1.6, volume = 0.5 },
	eight = { id = "rbxassetid://138474360849146", low = 0.75, high = 2.4, volume = 0.75 },
	ten = { id = "rbxassetid://93634035970897", low = 0.62, high = 2.15, volume = 0.55 },
	diesel = { id = "rbxassetid://80317022777602", low = 0.5, high = 1.2, volume = 0.6 },
	volt = { id = "rbxassetid://90128839222187", low = 1.6, high = 4.4, volume = 0.13 },
}

local effects = Instance.new("SoundGroup")
effects.Name = "Effects"
effects.Parent = SoundService
local music = Instance.new("SoundGroup")
music.Name = "Music"
music.Parent = SoundService
Audio.effects, Audio.music = effects, music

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
	local s = Audio.loop(Audio.engines.diesel.id, parent, 420)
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

local cruise, chase

function Audio.start()
	local function track(id, volume)
		local s = Instance.new("Sound")
		s.SoundId = id
		s.Looped = true
		s.Volume = 0
		s.SoundGroup = music
		s.Parent = SoundService
		s:SetAttribute("Full", volume)
		return s
	end
	cruise = track("rbxassetid://9043873958", 0.16)
	chase = track("rbxassetid://1837560230", 0.22)
	task.spawn(function()
		while true do
			local dt = task.wait(0.1)
			local on = State.ready and State.setting("music", true)
			local hot = State.heat() > 0
			for s, want in { [cruise] = on and not hot, [chase] = on and hot } do
				local goal = want and s:GetAttribute("Full") or 0
				s.Volume += (goal - s.Volume) * math.min(1, dt * 1.6)
				if want and not s.Playing then
					s:Play()
				elseif not want and s.Volume < 0.004 and s.Playing then
					s:Pause()
				end
			end
			effects.Volume = State.setting("sounds", true) and 1 or 0
		end
	end)
end

return Audio
