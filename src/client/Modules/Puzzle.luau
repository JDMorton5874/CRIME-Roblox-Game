--[[
	Puzzle: the hands-on part of a repair. Lenses into a stoplight, wires, bolts, a pressure gauge, and the keypad of an
	ATM. The server says which job it is and pays for it. This side only shows it and counts the mistakes.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Audio = require(script.Parent.Audio)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local new, C = Ui.new, Ui.color
local rgb = Color3.fromRGB
local Puzzle = {}
local W, H = 560, 330 -- the work area

local now: any = nil -- the job on screen

local function mid(p)
	p.TextXAlignment = Enum.TextXAlignment.Center
	return p
end

local function oops(what: GuiObject?)
	now.mistakes += 1
	Audio.play("zap", 0.7, 0.8)
	now.count.Text = now.mistakes == 1 and "1 mistake" or now.mistakes .. " mistakes"
	if what then
		local home = what.Position
		for i = 1, 5 do
			what.Position = home + UDim2.fromOffset(i % 2 == 0 and 5 or -5, 0)
			task.wait(0.03)
		end
		what.Position = home
	end
end
local function good()
	Audio.play("reload", 0.8, 1.2)
end

local function shuffled(rng: Random, n: number): { number }
	local t = {}
	for i = 1, n do
		t[i] = i
	end
	rng:Shuffle(t)
	return t
end

-- Every game gets the work area and calls done() at the end
local games = {} :: { [string]: { hint: string, build: (Frame, Random, () -> ()) -> () } }

local lensColor = { rgb(255, 62, 50), rgb(255, 178, 40), rgb(60, 230, 110) }
games.lenses = {
	hint = "Tap a lens, then its place. Red goes on top.",
	build = function(area, rng, done)
		local case = new("Frame", { BackgroundColor3 = rgb(24, 26, 30), Size = UDim2.fromOffset(122, 312), Position = UDim2.fromOffset(96, 8), Parent = area }, { Ui.corner(18), Ui.stroke(rgb(250, 190, 40), 5) })
		local picked: any = nil
		local left = 3
		local lenses = {}
		for slot, i in shuffled(rng, 3) do
			local b
			b = Ui.button("", { Color = lensColor[i], Size = UDim2.fromOffset(86, 86), Corner = 43, Position = UDim2.fromOffset(330 + (slot == 2 and 70 or 0), 14 + (slot - 1) * 104), Parent = area }, function()
				if picked then
					picked.ring.Transparency = 1
				end
				picked = lenses[i]
				picked.ring.Transparency = 0
			end)
			new("Frame", { BackgroundColor3 = rgb(255, 255, 255), BackgroundTransparency = 0.55, Size = UDim2.fromOffset(30, 16), Position = UDim2.fromOffset(18, 14), Rotation = -28, Parent = b }, { Ui.corner(8) })
			local ring = Ui.stroke(rgb(255, 255, 255), 5, 1)
			ring.Parent = b
			lenses[i] = { button = b, ring = ring, i = i }
		end
		for i = 1, 3 do
			local s
			s = Ui.button("", { Color = rgb(52, 56, 64), Size = UDim2.fromOffset(90, 90), Corner = 45, Position = UDim2.fromOffset(16, 10 + (i - 1) * 100), Parent = case }, function()
				if not picked or s:GetAttribute("Full") then
					return
				end
				if picked.i ~= i then
					oops(s)
					return
				end
				good()
				s:SetAttribute("Full", true)
				s.BackgroundColor3 = lensColor[i]
				picked.button:Destroy()
				picked = nil
				left -= 1
				if left == 0 then
					done()
				end
			end)
			Ui.stroke(rgb(10, 11, 13), 4).Parent = s
		end
	end,
}

local wireColor = { rgb(255, 84, 72), rgb(70, 160, 255), rgb(255, 206, 60), rgb(90, 220, 130) }
local wireShape = { 0x25CF, 0x25B2, 0x25A0, 0x25C6 } -- shapes too, for anyone who mixes up colours
games.wires = {
	hint = "Tap a wire, then its partner.",
	build = function(area, rng, done)
		local from: any = nil
		local left = 4
		local starts = {}
		local rightOrder = shuffled(rng, 4)
		for slot, i in shuffled(rng, 4) do
			local b
			b = Ui.button(utf8.char(wireShape[i]), { Color = wireColor[i], TextColor3 = C.ink, TextSize = 34, Size = UDim2.fromOffset(92, 56), Position = UDim2.fromOffset(40, 14 + (slot - 1) * 78), Parent = area }, function()
				if b:GetAttribute("Done") then
					return
				end
				if from then
					from.ring.Transparency = 1
				end
				from = starts[i]
				from.ring.Transparency = 0
			end)
			local ring = Ui.stroke(rgb(255, 255, 255), 4, 1)
			ring.Parent = b
			starts[i] = { button = b, ring = ring, i = i, y = 14 + (slot - 1) * 78 + 28 }
		end
		for slot, i in rightOrder do
			local y = 14 + (slot - 1) * 78
			local b
			b = Ui.button(utf8.char(wireShape[i]), { Color = rgb(52, 56, 64), TextColor3 = wireColor[i], TextSize = 34, Size = UDim2.fromOffset(92, 56), Position = UDim2.fromOffset(W - 132, y), Parent = area }, function()
				if not from or b:GetAttribute("Done") then
					return
				end
				if from.i ~= i then
					oops(b)
					return
				end
				good()
				local a, z = Vector2.new(132, from.y), Vector2.new(W - 132, y + 28)
				local d = z - a
				new("Frame", { BackgroundColor3 = wireColor[i], Size = UDim2.fromOffset(d.Magnitude, 10), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((a.X + z.X) / 2, (a.Y + z.Y) / 2), Rotation = math.deg(math.atan2(d.Y, d.X)), Parent = area }, { Ui.corner(5), Ui.stroke(C.ink, 2, 0.4) })
				b:SetAttribute("Done", true)
				from.button:SetAttribute("Done", true)
				b.BackgroundColor3 = wireColor[i]
				b.TextColor3 = C.ink
				from.ring.Transparency = 1
				from = nil
				left -= 1
				if left == 0 then
					done()
				end
			end)
			Ui.stroke(wireColor[i], 3).Parent = b
		end
	end,
}

games.bolts = {
	hint = "Tighten all four bolts.",
	build = function(area, _, done)
		local plate = new("Frame", { BackgroundColor3 = rgb(96, 104, 116), Size = UDim2.fromOffset(420, 300), Position = UDim2.fromOffset(70, 14), Parent = area }, { Ui.corner(18), Ui.stroke(rgb(40, 44, 52), 5) })
		local turns = now.easy and 1 or 3 -- power tools
		local left = 4
		for i = 1, 4 do
			local n = 0
			local x, y = i % 2 == 1 and 34 or 294, i <= 2 and 26 or 182
			local b
			b = Ui.button("", { Color = rgb(188, 194, 204), Size = UDim2.fromOffset(92, 92), Corner = 46, Position = UDim2.fromOffset(x, y), Parent = plate }, function()
				if n >= turns then
					return
				end
				n += 1
				good()
				Ui.tween(b.Head, { Rotation = b.Head.Rotation + 90 })
				b.Ring.Transparency = 0
				b.Ring.Color = n >= turns and C.good or C.amber
				if n >= turns then
					left -= 1
					if left == 0 then
						done()
					end
				end
			end)
			local r = Ui.stroke(C.amber, 6, 1)
			r.Name = "Ring"
			r.Parent = b
			local h = new("Frame", { Name = "Head", BackgroundColor3 = rgb(74, 80, 92), Size = UDim2.fromOffset(50, 14), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Rotation = i * 17, Parent = b }, { Ui.corner(4) })
			new("Frame", { BackgroundColor3 = rgb(74, 80, 92), Size = UDim2.fromOffset(14, 50), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = h }, { Ui.corner(4) })
		end
	end,
}

games.gauge = {
	hint = "Stop the needle in the green.",
	build = function(area, rng, done)
		local bar = new("Frame", { BackgroundColor3 = rgb(52, 56, 64), Size = UDim2.fromOffset(480, 64), Position = UDim2.fromOffset(40, 70), Parent = area }, { Ui.corner(12), Ui.stroke(rgb(10, 11, 13), 4) })
		local zone = new("Frame", { BackgroundColor3 = C.good, Size = UDim2.new(0.24, 0, 1, 0), Parent = bar }, { Ui.corner(8) })
		local needle = new("Frame", { BackgroundColor3 = rgb(255, 255, 255), Size = UDim2.new(0, 8, 1, 26), Position = UDim2.fromScale(0, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 3, Parent = bar }, { Ui.corner(4), Ui.stroke(C.ink, 2) })
		local need = now.easy and 2 or 3
		local round, at, width = 0, 0, 0.26
		local pips = {}
		for i = 1, need do
			pips[i] = new("Frame", { BackgroundColor3 = rgb(52, 56, 64), Size = UDim2.fromOffset(22, 22), Position = UDim2.fromOffset(W / 2 + (i - (need + 1) / 2) * 34 - 11, 20), Parent = area }, { Ui.corner(11) })
		end
		local function place()
			width = 0.26 - round * 0.055
			at = rng:NextNumber(0.08, 0.92 - width)
			zone.Position, zone.Size = UDim2.fromScale(at, 0), UDim2.fromScale(width, 1)
		end
		place()
		local x, t = 0, rng:NextNumber(0, 2)
		local conn
		conn = RunService.PreRender:Connect(function(dt)
			if not bar.Parent then
				conn:Disconnect()
				return
			end
			t += dt * (0.62 + round * 0.12)
			x = 1 - math.abs(t % 2 - 1)
			needle.Position = UDim2.fromScale(x, 0.5)
		end)
		Ui.button("STOP", { Size = UDim2.fromOffset(220, 74), Position = UDim2.fromOffset(W / 2 - 110, 200), Color = C.red, TextSize = 29, Parent = area }, function()
			if x < at or x > at + width then
				oops(bar)
				return
			end
			good()
			round += 1
			pips[round].BackgroundColor3 = C.good
			if round >= need then
				conn:Disconnect()
				done()
			else
				place()
			end
		end)
	end,
}

games.code = {
	hint = "Remember the code, then type it.",
	build = function(area, rng, done)
		local code = {}
		for i = 1, 4 do
			code[i] = rng:NextInteger(0, 9)
		end
		local show = Ui.label("", 56, mid({ FontFace = Ui.head, TextColor3 = C.good, BackgroundColor3 = rgb(10, 24, 16), Size = UDim2.fromOffset(250, 90), Position = UDim2.fromOffset(20, 60), Parent = area }))
		Ui.corner(12).Parent = show
		local typed, ready = 0, false
		local function peek()
			ready = false
			typed = 0
			show.Text = table.concat(code, " ")
			task.delay(1.7, function()
				if show.Parent then
					show.Text = "_ _ _ _"
					ready = true
				end
			end)
		end
		peek()
		Ui.button("SHOW AGAIN", { Size = UDim2.fromOffset(250, 48), Position = UDim2.fromOffset(20, 170), Color = C.soft, Parent = area }, function()
			if ready then
				oops()
				peek()
			end
		end)
		for k = 0, 9 do
			local n = k == 9 and 0 or k + 1
			Ui.button(tostring(n), { Size = UDim2.fromOffset(72, 66), Position = UDim2.fromOffset((k == 9 and 1 or k % 3) * 80 + 308, (k == 9 and 3 or k // 3) * 74 + 14), Color = rgb(52, 56, 64), TextSize = 28, Parent = area }, function()
				if not ready then
					return
				end
				if code[typed + 1] ~= n then
					task.spawn(oops, show)
					typed = 0
					show.Text = "_ _ _ _"
					return
				end
				typed += 1
				good()
				local t = {}
				for i = 1, 4 do
					t[i] = i <= typed and code[i] or "_"
				end
				show.Text = table.concat(t, " ")
				if typed == 4 then
					ready = false
					done()
				end
			end)
		end
	end,
}

local steps = {
	signal = { "lenses", "wires", "bolts" },
	machine = { "wires", "gauge", "bolts" },
	atm = { "wires", "code", "gauge" },
}
-- power tools leave out one step
local short = { signal = { "lenses", "bolts" }, machine = { "wires", "gauge" } }

local function finish()
	local q = now
	-- the server wants to see that it took a moment
	local early = 5 - (os.clock() - q.at)
	q.over = true
	now = nil
	Audio.play("good")
	if early > 0 then
		task.wait(early)
	end
	Net.send("PuzzleDone", q.mistakes)
	if Ui.isOpen("puzzle") then
		Ui.close()
	end
end

local function step(q, i: number)
	local list = q.easy and short[q.game] or steps[q.game]
	q.area:ClearAllChildren()
	for k, p in q.pips do
		p.BackgroundColor3 = k < i and C.good or k == i and C.amber or C.soft
	end
	local name = list[i]
	if not name then
		q.hint.Text = "All done!"
		task.spawn(finish)
		return
	end
	q.hint.Text = games[name].hint
	games[name].build(q.area, q.rng, function()
		if now == q then
			task.wait(0.35)
			if now == q then
				step(q, i + 1)
			end
		end
	end)
end

function Puzzle.open(d)
	if State.driving then
		return
	end
	local q = { game = d.game, easy = d.easy, rng = Random.new(d.seed), at = os.clock(), mistakes = 0, pips = {}, over = false } :: any
	local body = Ui.panel("puzzle", string.upper(d.title), W + 40, H + 150, { color = d.game == "atm" and C.cyan or C.amber, icon = d.game == "atm" and "Atm" or d.game == "signal" and "Signal" or "Repair", shade = 0.75, firm = true, onClose = function()
		if not q.over then
			q.over = true
			if now == q then
				now = nil
			end
			Net.send("PuzzleQuit")
		end
	end })
	now = q
	q.hint = Ui.label("", 19, { FontFace = Ui.bodyBold, Position = UDim2.fromOffset(6, 0), Size = UDim2.new(1, -230, 0, 28), Parent = body })
	q.count = Ui.label("", 16, { TextColor3 = C.red, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -230, 0, 0), Size = UDim2.fromOffset(120, 28), Parent = body })
	local list = q.easy and short[q.game] or steps[q.game]
	for i = 1, #list do
		q.pips[i] = new("Frame", { BackgroundColor3 = C.soft, Size = UDim2.fromOffset(26, 11), Position = UDim2.new(1, -32 * (#list - i + 1), 0, 9), Parent = body }, { Ui.corner(5) })
	end
	local card = Ui.card(body, { Size = UDim2.fromOffset(W, H), Position = UDim2.fromOffset(0, 36) })
	q.area = new("Frame", { Size = UDim2.fromScale(1, 1), Parent = card }) -- emptied after every step, the card stays
	step(q, 1)
end

function Puzzle.start()
	Net.on("Puzzle", Puzzle.open)
	Net.on("PuzzleOver", function()
		if now then
			now.over = true
			now = nil
			Ui.close()
			Hud.toast("You walked away from it.", "warn")
		end
	end)
end

return Puzzle
