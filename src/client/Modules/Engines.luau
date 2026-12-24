--[[
	Engines: what the cars sound like. Every engine was built as a real one (cylinders, firing order, pipes, muffler) in a
	gas flow simulation made for this game, and what came out of its tailpipe was recorded at idle, at five speeds under
	power and at three rolling without gas (see tools/engines). Here these loops fade into each other, by how fast the engine
	turns and by how much it has to work. The pitch of a loop is never stretched far, so it always sounds like metal.
	Your own car gets all nine loops, a tone of its own, and its turbo or blower. Everybody else's gets three.
]]
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Motors = require(ReplicatedStorage.Shared.Motors)
local Audio = require(script.Parent.Audio)
local Loops = require(script.Parent.EngineLoops)

local Engines = {}

local cabin = Instance.new("SoundGroup")
cabin.Name = "Engine"
cabin.Parent = Audio.effects
local tone = Instance.new("EqualizerSoundEffect")
tone.Parent = cabin

type Layer = { sound: Sound, revs: number }
export type Voice = { motor: any, book: any, near: boolean, on: { Layer }, off: { Layer }, idle: Sound?, extra: Sound?, spool: number, load: number, hissed: number, born: number, all: { Sound } }

local function loop(id: number, l: any, parent: Instance, range: number, group: SoundGroup): Sound
	local s = Audio.loop("rbxassetid://" .. id, parent, range)
	s.SoundGroup = group
	s.PlaybackRegionsEnabled = true
	s.LoopRegion = NumberRange.new(l[1], l[2])
	s.TimePosition = l[1] + math.random() * (l[2] - l[1]) * 0.9
	return s
end

function Engines.voice(model: Model, parent: Instance, range: number, near: boolean): Voice
	local motor = Motors.of(model)
	local book = Loops[motor.engine]
	local v: Voice = { motor = motor, book = book, near = near, on = {}, off = {}, idle = nil, extra = nil, spool = 0, load = 0, hissed = 0, born = os.clock(), all = {} }
	local group = near and cabin or Audio.effects
	local function add(l): Layer
		local s = loop(book.id, l, parent, range, group)
		table.insert(v.all, s)
		return { sound = s, revs = l[3] }
	end
	if near then
		tone.LowGain, tone.MidGain, tone.HighGain = motor.low, 0, motor.high
		if book.idle then
			local first = add(book.idle)
			table.insert(v.on, first)
			table.insert(v.off, first)
		end
		for _, l in book.on do
			table.insert(v.on, add(l))
		end
		for _, l in book.off or {} do
			table.insert(v.off, add(l))
		end
		local e = motor.extra and Loops[motor.extra]
		if e then
			v.extra = loop(e.id, e.on[1], parent, range, group)
			table.insert(v.all, v.extra)
		end
	else
		-- from outside three are enough
		for _, i in #book.on > 1 and { 2, 4 } or { 1 } do
			table.insert(v.on, add(book.on[i]))
		end
		if book.off then
			table.insert(v.off, add(book.off[2]))
		end
	end
	return v
end

-- neighbors fade into each other around the middle between them, without getting quieter there
local function blend(list: { Layer }, revs: number, loud: number, done: { [Sound]: number })
	local n = #list
	local x = math.log(math.max(revs, 1))
	for i, l in list do
		local w = 1
		if i > 1 then
			local a, b = math.log(list[i - 1].revs), math.log(l.revs)
			w = math.sin(math.clamp((x - a) / (b - a) * 1.7 - 0.35, 0, 1) * math.pi / 2)
		end
		if i < n then
			local a, b = math.log(l.revs), math.log(list[i + 1].revs)
			w *= math.cos(math.clamp((x - a) / (b - a) * 1.7 - 0.35, 0, 1) * math.pi / 2)
		end
		done[l.sound] = (done[l.sound] or 0) + w * loud
		l.sound.PlaybackSpeed = math.clamp(revs / l.revs, 0.4, 2.4)
	end
end

-- rpm: 0 idle to 1 red line. load: 0 rolling to 1 flat out. bite: see Gears
function Engines.rev(v: Voice, rpm: number, load: number, bite: number, dt: number)
	local m, book = v.motor, v.book
	local revs = (book.low + (book.red - book.low) * math.clamp(rpm, 0, 1.02)) * m.tune
	local k = math.clamp(load, 0, 1)
	local wake = math.clamp((os.clock() - v.born) / 0.5, 0, 1)
	local all = book.loud * m.loud * wake
	local vol: { [Sound]: number } = {}
	if #v.off == 0 then
		-- electric: quiet when it stands, and it hums louder the harder it pulls
		blend(v.on, revs, all * (0.12 + 0.88 * math.min(rpm * 3, 1)) * (0.35 + 0.65 * k), vol)
	else
		blend(v.on, revs, all * math.sin(k * math.pi / 2) * (0.5 + 0.5 * rpm) * (1 + 0.22 * bite), vol)
		blend(v.off, revs, all * math.cos(k * math.pi / 2) * (0.34 + 0.2 * rpm), vol)
	end
	for s, w in vol do
		s.Volume = w
	end
	local e = v.extra
	if e then
		if m.extra == "blower" then
			e.PlaybackSpeed = 0.35 + 1.25 * rpm
			e.Volume = all * (0.05 + 0.17 * k) * (0.4 + 0.6 * rpm)
		else
			-- the wheel needs a moment to spin up, and longer to come to rest
			local want = k * (0.2 + 0.8 * rpm)
			v.spool += (want - v.spool) * math.min(1, dt * (want > v.spool and 2 or 1.3))
			e.PlaybackSpeed = 0.45 + 0.85 * v.spool
			e.Volume = all * 0.13 * v.spool ^ 2 * (0.25 + 0.75 * k)
			-- foot off: the air it had ready goes somewhere else
			if v.load > 0.7 and k < 0.35 and v.spool > 0.5 and os.clock() - v.hissed > 1.6 then
				v.hissed = os.clock()
				local at = e.Parent
				local pos = at and at:IsA("BasePart") and at.Position or nil
				Audio.take("blowoff", pos, 0.1 + 0.14 * v.spool, m.engine == "diesel" and 0.8 or 1.25, { min = 14, range = 120 })
			end
			v.load += (k - v.load) * math.min(1, dt * 6)
		end
	end
end

function Engines.hush(v: Voice)
	for _, s in v.all do
		s.Volume = 0
	end
end

function Engines.drop(v: Voice)
	for _, s in v.all do
		s:Destroy()
	end
end

return Engines
