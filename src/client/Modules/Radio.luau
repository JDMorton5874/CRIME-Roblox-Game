--[[
	Radio: four stations and the music of a chase.
	The stations are on the air whether anybody listens or not: everybody in the county hears the same song at the same
	moment, and whoever comes back to a station has missed a bit. A car you take still has somebody else's station on, your
	own cars remember yours. Riding along with somebody else you hear what the driver has on.
	While cops are after you, the radio makes room for chase music. It starts where the song gets going, and turns dull when
	they lose sight of you.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage.Shared.Net)
local Stations = require(ReplicatedStorage.Shared.Stations)
local Audio = require(script.Parent.Audio)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local new = Ui.new
local me = Players.LocalPlayer
local Radio = {}
local CRUISE, CHASE = 0.016, 0.027 -- how loud the two are. Divided by the loudness of a song, so all songs are the same
local AWAY = 0.3 -- on foot you only hear it from outside

local rng = Random.new()
local station: any = nil -- nil is off
local song: any = nil
local shift: { [string]: number } = {} -- seconds you skipped ahead of everybody else
local tuned: { [string]: string } = {} -- what was on in each of your cars
local ticket = 0

local function voice(name: string): (Sound, EqualizerSoundEffect)
	local s = Instance.new("Sound")
	s.Name = name
	s.Volume = 0
	s.SoundGroup = Audio.music
	local e = Instance.new("EqualizerSoundEffect")
	e.LowGain, e.MidGain, e.HighGain = 0, 0, 0
	e.Parent = s
	s.Parent = SoundService
	return s, e
end
local air, airTone = voice("Radio")
local hunt, huntTone = voice("Chase")

-- What a station plays right now, and how far into it. The songs come in another order every time around
local function onAir(st: any, later: number?): (any, number)
	local now = workspace:GetServerTimeNow() + (shift[st.id] or 0) + (later or 0)
	local round = now // st.total
	local at = now - round * st.total
	local order = {}
	for i = 1, #st.songs do
		order[i] = i
	end
	Random.new(round % 100000 + st.seed):Shuffle(order)
	for _, i in order do
		local s = st.songs[i]
		if at < s[4] then
			return s, at
		end
		at -= s[4]
	end
	return st.songs[order[1]], 0
end

local function start(sound: Sound, id: number, from: () -> number, mine: number?)
	sound:Stop()
	sound.Volume = 0
	sound.SoundId = "rbxassetid://" .. id
	task.spawn(function()
		local t0 = os.clock()
		while not sound.IsLoaded and os.clock() - t0 < 12 do
			task.wait()
		end
		if sound.SoundId ~= "rbxassetid://" .. id or mine and mine ~= ticket then
			return -- somebody turned the dial in the meantime
		end
		local at = from()
		sound.TimePosition = at
		sound:Play()
		sound.TimePosition = at
	end)
end

-- ------------------------------------------------------------- the card

local card: any
local function show()
	if not card or State.opening or me:GetAttribute("Mission") and State.heat() > 0 then
		return
	end
	local color = station and station.color or Ui.color.dim
	card.name.Text = station and station.name or "RADIO OFF"
	card.name.TextColor3 = color
	card.song.Text = station and song and song[2] or ""
	card.edge.Color, card.glow.Color = color, color
	card.icon.ImageTransparency = station and 0 or 0.5
	card.until_ = os.clock() + 4
	if not card.open then
		card.open = true
		card.frame.Visible = true
		Ui.tween(card.frame, { Position = card.home }, Ui.pop)
		task.spawn(function()
			while os.clock() < card.until_ do
				-- four bars that dance to what is playing
				local beat = math.clamp(air.PlaybackLoudness / 420, 0.12, 1)
				for i, b in card.bars do
					Ui.tween(b, { Size = UDim2.new(0, 5, math.clamp(beat * rng:NextNumber(0.5, 1.25), 0.12, 1), 0) }, TweenInfo.new(0.09))
				end
				task.wait(0.09)
			end
			Ui.tween(card.frame, { Position = card.away })
			task.wait(0.25)
			card.open = false
			card.frame.Visible = false
		end)
	end
end

local function build()
	local gui = Ui.screen("Radio", 6)
	local touch = Ui.isTouch()
	local home = touch and UDim2.new(0.5, 0, 0, 10) or UDim2.fromOffset(22, 172) -- below the goal
	local away = touch and UDim2.new(0.5, 0, 0, -90) or UDim2.fromOffset(-340, 172)
	local edge, glow = Ui.stroke(Ui.color.pink, 2.5), Ui.glow(Ui.color.pink, 18, 0.55)
	local f = new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.fromOffset(touch and 306 or 342, 66), AnchorPoint = Vector2.new(touch and 0.5 or 0, 0), Position = away, Visible = false, Parent = gui }, { Ui.corner(16), Ui.shade("window"), edge, glow })
	local bars = {}
	if not touch then
		Ui.key("Q", 13, { Position = UDim2.new(1, -12, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Parent = f })
	end
	local room = touch and 0 or 36
	local box = new("Frame", { Size = UDim2.fromOffset(32, 26), Position = UDim2.new(1, -14 - room, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Parent = f })
	for i = 1, 4 do
		bars[i] = new("Frame", { BackgroundColor3 = Color3.new(1, 1, 1), Size = UDim2.new(0, 5, 0.3, 0), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, (i - 1) * 9, 1, 0), Parent = box }, { Ui.corner(2) })
	end
	card = {
		frame = f, edge = edge, glow = glow, home = home, away = away, bars = bars, open = false, until_ = 0,
		icon = Ui.icon("Radio", 56, { Position = UDim2.fromOffset(8, 4), Parent = f }),
		name = Ui.label("", 20, { FontFace = Ui.title, Edge = true, Position = UDim2.fromOffset(74, 9), Size = UDim2.new(1, -130 - room, 0, 26), Snug = true, Parent = f }),
		song = Ui.label("", 15, { FontFace = Ui.bodyBold, TextColor3 = Ui.color.dim, Position = UDim2.fromOffset(74, 35), Size = UDim2.new(1, -130 - room, 0, 21), Snug = true, Parent = f }),
	}
end

-- ------------------------------------------------------------- the dial

local hunting = false

local function tune(st: any, later: number?)
	ticket += 1
	station = st
	song = nil
	if st then
		song = onAir(st, later)
		if hunting then
			air:Stop()
		else
			local mine = ticket
			start(air, song[1], function()
				local s, at = onAir(st)
				return s == song and at or 0
			end, mine)
		end
	else
		air:Stop()
	end
	State.fire("song", song and song[2] or "")
end

local function favorite(): any
	local id = State.setting("station", "")
	return id ~= "off" and (Stations[id] or false) or nil
end
-- the station this car has on when you get in
local function stationOf(car: Model): any
	local uid = car:GetAttribute("Uid")
	if State.setting("station", "") == "off" then
		return nil
	elseif uid and tuned[uid] then
		return Stations[tuned[uid]]
	elseif uid or car:GetAttribute("Kind") == "team" then
		local f = favorite()
		if f then
			return f
		end
	end
	-- somebody else had it before you
	local h = car:GetAttribute("HotId") or 0
	for i = 1, #(car:GetAttribute("CarId") or "") do
		h = h * 31 + car:GetAttribute("CarId"):byte(i)
	end
	return Stations.list[h % #Stations.list + 1]
end

-- whoever rides along hears the same
local function tell()
	if State.driving then
		Net.send("OnAir", station and station.id or "off", station and shift[station.id] or 0)
	end
end
-- in somebody else's car the driver has a hand on the dial
local function along()
	local on = State.riding and State.riding:GetAttribute("OnAir")
	if not on then
		return
	end
	local id, ahead = on:match("^(.-):(.+)$")
	local st = Stations[id]
	local skipped = tonumber(ahead) or 0
	if st == station and (not st or math.abs((shift[id] or 0) - skipped) < 0.2) then
		return
	end
	if st then
		shift[id] = skipped
	end
	tune(st)
	if not hunting then
		show()
	end
end

function Radio.pick(id: string)
	local st = Stations[id]
	if State.data then
		State.data.settings.station = id
	end
	Net.send("Station", id)
	local uid = State.driving and State.driving:GetAttribute("Uid")
	if uid and st then
		tuned[uid] = id
	end
	Audio.play("tune")
	tune(st)
	show()
	tell()
end
-- one further on the dial. Off is a place on it too
function Radio.turn()
	local i = station and table.find(Stations.list, station) or 0
	local st = Stations.list[i + 1]
	Radio.pick(st and st.id or "off")
end
function Radio.skip()
	if station and song then
		local _, at = onAir(station)
		shift[station.id] = (shift[station.id] or 0) + math.max(song[4] - at, 0) + 0.2
		tune(station)
		show()
		tell()
	end
end
function Radio.song(): string
	return song and song[2] or ""
end
function Radio.station(): any
	return station
end

-- ------------------------------------------------------------- chases

local queue, chaseSong, over = {}, nil, -99
local function nextChase()
	if #queue == 0 then
		queue = table.clone(Stations.chase)
		rng:Shuffle(queue)
		if chaseSong and queue[#queue] == chaseSong then
			queue[1], queue[#queue] = queue[#queue], queue[1]
		end
	end
	chaseSong = State.opening and Stations.chase[1] or table.remove(queue)
	start(hunt, chaseSong[1], function()
		return chaseSong[5]
	end)
end

-- a song of your own, from the car you sit in
local function ownSong(): boolean
	local car = State.driving
	if car then
		for _, r in CollectionService:GetTagged("Radio") do
			if r:IsDescendantOf(car) and r.Playing then
				return true
			end
		end
	end
	return false
end

-- somebody pulls the plug: the song slows down until it stands still, and stays silent until the bad news is over
local pulled = false
local function pull(): boolean
	local heard = false
	for _, s in { air, hunt } do
		if s.Playing and s.Volume > 0.004 and s.PlaybackSpeed == 1 then
			heard = true
			TweenService:Create(s, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { PlaybackSpeed = 0.06 }):Play()
			task.delay(0.72, function()
				s:Pause()
				s.Volume = 0
				s.PlaybackSpeed = 1
			end)
		end
	end
	pulled = pulled or heard
	return heard
end

local function towards(s: Sound, want: number, rate: number)
	s.Volume += (want - s.Volume) * math.min(1, rate)
end

local function run()
	while true do
		local dt = task.wait(0.1)
		if pulled then
			if Audio.isQuiet() then
				continue
			end
			pulled = false
			if hunting then
				hunt:Resume()
			else
				tune(station)
			end
		end
		local on = State.ready and State.setting("music", true) and not ownSong()
		-- the chase of whoever drives you around is yours as well
		local driver = State.riding and Players:GetPlayerByUserId(State.riding:GetAttribute("Driver") or 0)
		local wanted = State.heat() == 0 and driver or me
		local hot = (wanted:GetAttribute("Heat") or 0) > 0
		if hot and not hunting then
			hunting = true
			-- the same chase goes on when they find you again a moment later
			if chaseSong and os.clock() - over < 20 and hunt.IsLoaded then
				hunt:Resume()
			else
				nextChase()
			end
		elseif not hot and hunting then
			hunting = false
			over = os.clock()
			tune(station)
		end
		local seen = wanted:GetAttribute("Seen")
		towards(hunt, on and hot and chaseSong and CHASE / chaseSong[3] * (seen and 1 or 0.62) or 0, dt * (hot and 3 or 1.3))
		huntTone.HighGain += ((seen and 0 or -16) - huntTone.HighGain) * math.min(1, dt * 2)
		huntTone.MidGain += ((seen and 0 or -5) - huntTone.MidGain) * math.min(1, dt * 2)
		if not hot and hunt.Playing and hunt.Volume < 0.002 then
			hunt:Pause()
		end
		local foot = State.driving == nil and State.riding == nil
		towards(air, on and not hot and song and CRUISE / song[3] * (foot and AWAY or 1) or 0, dt * 2.2)
		airTone.HighGain += ((foot and -20 or 0) - airTone.HighGain) * math.min(1, dt * 4)
		airTone.MidGain += ((foot and -7 or 0) - airTone.MidGain) * math.min(1, dt * 4)
	end
end

function Radio.start()
	build()
	Audio.pull = pull
	air.Ended:Connect(function()
		if station then
			tune(station, 2) -- the clock may be a second behind the end of the song
			if State.driving and not hunting then
				show()
			end
		end
	end)
	hunt.Ended:Connect(function()
		if hunting then
			nextChase()
		end
	end)
	local last: Model? = nil
	State.on("driving", function(car)
		if not car or car == last then
			return
		end
		last = car
		local st = stationOf(car)
		if st ~= station then
			tune(st)
		end
		tell()
		task.delay(1.1, function()
			if State.driving == car and station and not hunting then
				show()
			end
		end)
	end)
	local dial: RBXScriptConnection? = nil
	State.on("riding", function(car: Model?)
		if dial then
			dial:Disconnect()
			dial = nil
		end
		if car then
			dial = car:GetAttributeChangedSignal("OnAir"):Connect(along)
			along()
		end
	end)
	State.on("ready", function()
		if not station then
			tune(favorite() or Stations.list[1])
		end
	end)
	UserInputService.InputBegan:Connect(function(i, used)
		if used or not State.driving or UserInputService:GetFocusedTextBox() then
			return
		end
		if i.KeyCode == Enum.KeyCode.Q or i.KeyCode == Enum.KeyCode.DPadDown then
			Radio.turn()
		end
	end)
	task.spawn(run)
end

return Radio
