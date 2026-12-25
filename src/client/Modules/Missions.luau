--[[
	Missions: how the story looks. The marker you drive into, the name of the mission across the screen, what people say
	while you drive, the bomb meter, and the big words at the end with a retry that takes one button.
]]
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Story = require(Shared.Story)
local Util = require(Shared.Util)
local Art = require(script.Parent.Art)
local Audio = require(script.Parent.Audio)
local Hud = require(script.Parent.Hud)
local Phone = require(script.Parent.Phone)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local new, C = Ui.new, Ui.color
local rgb = Color3.fromRGB
local V3 = Vector3.new
local me = Players.LocalPlayer
local Missions = {}

local gui: ScreenGui
local GOLD = C.gold
local medalColor = { GOLD, rgb(206, 214, 224), rgb(214, 142, 84) }

local function mid(p)
	p.TextXAlignment = Enum.TextXAlignment.Center
	return p
end

-- ------------------------------------------------------------- markers

local marker: any = nil
local function open(): any -- the mission that waits, or the old one that was picked on the phone
	if State.team() ~= "Street" or not State.ready or (State.data.tut or 0) < 5 or me:GetAttribute("Mission") then
		return nil
	end
	return Missions.pick or Story.next(State.data.story)
end

local function clearMarker()
	if marker then
		marker.part:Destroy()
		marker.glow:Destroy()
		marker.gui:Destroy()
		marker.at:Destroy()
		marker = nil
	end
end

local function mark()
	local m = open()
	if marker and m and marker.m == m then
		return
	end
	clearMarker()
	if not m then
		return
	end
	local p = Instance.new("Part")
	p.Name = "MissionMarker"
	p.Shape = Enum.PartType.Cylinder
	p.Size = V3(0.4, 22, 22)
	p.CFrame = CFrame.new(m.pos + V3(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material = Enum.Material.Neon
	p.Color = GOLD
	p.Transparency = 0.45
	local glow = p:Clone()
	glow.Size = V3(6, 21, 21)
	glow.CFrame = CFrame.new(m.pos + V3(0, 3.3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	glow.Transparency = 0.84
	glow.Parent = workspace
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Start mission"
	prompt.ObjectText = m.name
	prompt.HoldDuration = 0.2
	prompt.MaxActivationDistance = 24
	prompt.RequiresLineOfSight = false
	prompt.Parent = p
	p.Parent = workspace
	prompt.Triggered:Connect(function()
		local ok, why = Net.ask("Mission", m.id)
		if not ok and type(why) == "string" then
			Hud.toast(why, "warn")
		end
	end)
	local a = Instance.new("Attachment")
	a.Name = "Mission" .. m.id
	a.CFrame = CFrame.new(m.pos + V3(0, 14, 0))
	a.Parent = workspace.Terrain
	local g = Ui.board(a, 24, 10.8, 0, 520)
	Ui.icon("Missions", 0, { Size = UDim2.fromScale(0.27, 0.6), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Parent = g })
	Ui.label(string.upper(m.name), 20, mid({ FontFace = Ui.title, TextScaled = true, Edge = true, TextColor3 = GOLD, Position = UDim2.fromScale(0, 0.62), Size = UDim2.fromScale(1, 0.38), Parent = g }))
	marker = { m = m, part = p, glow = glow, gui = g, at = a }
end

-- where the next mission starts, for the map
function Missions.blip(): any
	return marker and marker.m
end

-- --------------------------------------------------------- what is said

local said: { any } = {}
local talking = false
local box: any
local function talk()
	if talking then
		return
	end
	talking = true
	task.spawn(function()
		while #said > 0 do
			local q = table.remove(said, 1)
			box.who.Text = q[1]
			box.text.Text = q[2]
			box.frame.Visible = true
			box.scale.Scale = 0.8
			Ui.tween(box.scale, { Scale = 1 }, Ui.pop)
			task.wait(math.max(2.3, #q[2] * 0.056))
			box.frame.Visible = false
			task.wait(0.18)
		end
		talking = false
	end)
end

local function hush()
	table.clear(said)
end
-- somebody is talking, or about to
function Missions.busy(): boolean
	return talking or #said > 0
end
-- for others who want somebody to talk: { { who, text }, ... }
function Missions.say(list: { { string } }, after: number?)
	hush()
	for _, q in list do
		table.insert(said, q)
	end
	task.delay(after or 0.4, talk)
end

-- -------------------------------------------------------- big pictures

local function titleCard(m)
	local f = new("Frame", { Size = UDim2.fromOffset(860, 130), Position = UDim2.new(1, 60, 1, -290), AnchorPoint = Vector2.new(1, 1), Parent = gui })
	Ui.label(m.from, 21, { FontFace = Ui.title, Edge = true, TextXAlignment = Enum.TextXAlignment.Right, Size = UDim2.new(1, 0, 0, 30), Parent = f })
	Ui.label(string.upper(m.name), 66, { FontFace = Ui.title, Edge = true, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 80), Snug = true, Parent = f })
	Ui.lanes(f, { Size = UDim2.new(0.6, 0, 0, 12), Position = UDim2.new(0.4, 0, 0, 110) })
	Ui.tween(f, { Position = UDim2.new(1, -40, 1, -290) }, Ui.pop) -- above the rev counter
	Audio.play("title")
	task.delay(4, Ui.vanish, f, 0.6)
end

local order: any
local orderAt = 0
local function objective(text: string, i: number, n: number)
	order.Text = text
	order.TextTransparency, order.Edge.Transparency = 0, 0
	orderAt = os.clock()
	if not Audio.isQuiet() then -- the first one comes with the name of the mission
		Audio.play("objective")
	end
	local s = order:FindFirstChildOfClass("UIScale") or new("UIScale", { Parent = order })
	s.Scale = 1.25
	Ui.tween(s, { Scale = 1 }, Ui.pop)
end

local grey = Instance.new("ColorCorrectionEffect")
grey.Name = "MissionGrey"
grey.Enabled = false

local function band(title: string, color: Color3, h: number, icon: string?)
	local f = new("Frame", { BackgroundColor3 = rgb(8, 9, 20), BackgroundTransparency = 0.16, Size = UDim2.new(1, 0, 0, 0), Position = UDim2.fromScale(0, 0.42), AnchorPoint = Vector2.new(0, 0.5), ClipsDescendants = true, Parent = gui })
	Ui.light(f, color, { Size = UDim2.new(0.9, 0, 0, 420), Position = UDim2.new(0.5, 0, 0, 40), AnchorPoint = Vector2.new(0.5, 0.5), ImageTransparency = 0.45 })
	local rays = icon and new("ImageLabel", { Name = "Rays", Image = Art.rays, ImageColor3 = color, ImageTransparency = 0.6, Size = UDim2.fromOffset(700, 700), Position = UDim2.new(0.5, 0, 0, 60), AnchorPoint = Vector2.new(0.5, 0.5), Parent = f }) or nil
	for _, y in { 0, 1 } do
		new("Frame", { BackgroundColor3 = color, Size = UDim2.new(1, 0, 0, 4), Position = UDim2.fromScale(0, y), AnchorPoint = Vector2.new(0, y), ZIndex = 2, Parent = f })
	end
	local l = Ui.label(title, 70, mid({ FontFace = Ui.title, Edge = true, TextColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 54), Size = UDim2.new(1, 0, 0, 84), ZIndex = 2, Parent = f }))
	local s = new("UIScale", { Scale = 1.6, Parent = l })
	Ui.tween(f, { Size = UDim2.new(1, 0, 0, h) }, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out))
	Ui.tween(s, { Scale = 1 }, Ui.pop)
	if rays then
		Ui.tween(rays, { Rotation = 160 }, TweenInfo.new(8, Enum.EasingStyle.Linear))
	end
	return f
end
local function shut(f)
	Ui.tween(f, { Size = UDim2.new(1, 0, 0, 0) }, TweenInfo.new(0.2))
	task.delay(0.25, function()
		f:Destroy()
	end)
end

-- Every hit of the music brings a line: the name, the medal, the time. The pay counts up while the horns swell, and lands on
-- the last big hit.
local function passed(d)
	local m = Story[d.id]
	local hit = Audio.hits.passed
	hush()
	Missions.pick = nil
	Hud.held = true
	local f = band("MISSION PASSED", GOLD, 256, "Mastery")
	Audio.play("passed")
	local function slam(o: GuiObject, secs: number, from: number)
		local k = new("UIScale", { Scale = 0, Parent = o })
		task.delay(secs, function()
			k.Scale = from
			Ui.tween(k, { Scale = 1 }, Ui.pop)
		end)
	end
	local function line(text: string, size: number, y: number, h: number, color: Color3, font: Font): TextLabel
		return Ui.label(text, size, mid({ FontFace = font, Edge = true, TextColor3 = color, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.new(1, 0, 0, h), ZIndex = 2, Parent = f }))
	end
	slam(line(string.upper(m.name), 23, 115, 30, C.text, Ui.head), hit[1], 1.7)
	local medal = ({ "Gold", "Silver", "Bronze" })[d.medal]
	local row = new("Frame", { Position = UDim2.fromOffset(0, 134), Size = UDim2.new(1, 0, 0, 58), ZIndex = 2, Parent = f }, { Ui.list(12, true, { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center }) })
	slam(Ui.icon(medal, 58, { LayoutOrder = 1, Parent = row }), hit[2], 2)
	slam(Ui.label(Story.medals[d.medal] .. "  " .. Util.lap(d.time) .. (d.medal > 1 and "   (gold: " .. Util.lap(m.gold) .. ")" or ""), 21, { FontFace = Ui.head, Edge = true, TextColor3 = medalColor[d.medal], Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 2, Parent = row }), hit[3], 1.7)
	local pay = line("", 30, 219, 42, rgb(96, 232, 136), Ui.title)
	task.delay(2, function()
		Audio.play("bills")
		local secs, t = hit.big - 2, 0
		while t < secs do
			pay.Text = "+$" .. Util.commas(d.pay * (t / secs) ^ 2)
			t += RunService.PreRender:Wait()
		end
		pay.Text = "+" .. Util.short(d.pay) .. (d.last and "   and " .. Story.paint .. " paint for every car" or "")
		slam(pay, 0, 1.8)
		Ui.burst(gui, UDim2.new(0.5, 0, 0.42, 92), "Cash", 16)
		local rays = f:FindFirstChild("Rays")
		if rays then
			rays.ImageTransparency = 0
			Ui.tween(rays, { ImageTransparency = 0.6 }, TweenInfo.new(0.9))
		end
	end)
	task.wait(5.6)
	shut(f)
	Hud.held = false
	mark()
	-- the next one calls while the last one still feels good
	local n = Story.next(State.data.story)
	if n then
		task.wait(5)
		Missions.call(n)
	end
end

function Missions.call(m)
	if me:GetAttribute("Mission") or State.team() ~= "Street" then
		return
	end
	Phone.message("Phone", m.from, m.hook, function()
		State.set("waypoint", m.pos)
	end)
end

local asking: any = nil
local function calm()
	local a = asking
	if a then
		asking = nil
		Hud.held = false
		Ui.tween(grey, { Saturation = 0 }, TweenInfo.new(0.4))
		task.delay(0.4, function()
			grey.Enabled = asking ~= nil
		end)
		shut(a)
	end
end
local function answer(again: boolean)
	if asking then
		calm()
		Net.send("MissionRetry", again)
	end
end

local function failed(d)
	hush()
	calm()
	box.frame.Visible = false
	-- OOF! has a sign of its own, and it comes first
	local t = os.clock()
	while Hud.sign and os.clock() - t < 4.5 do
		task.wait(0.1)
	end
	Hud.held = true
	grey.Enabled = true
	Ui.tween(grey, { Saturation = -0.85 }, TweenInfo.new(0.5))
	local f = band("MISSION FAILED", C.red, 224)
	asking = f
	Audio.play(d.why == "The cops got you" and "busted" or "failed")
	Ui.label(d.why, 23, mid({ FontFace = Ui.bodyBold, Edge = true, Position = UDim2.fromOffset(0, 100), Size = UDim2.new(1, 0, 0, 32), ZIndex = 2, Parent = f }))
	local pad = UserInputService.GamepadEnabled and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	local key = Ui.isTouch() and "" or pad and "  (A)" or "  (ENTER)"
	Ui.button("RETRY" .. key, { Size = UDim2.fromOffset(250, 56), Position = UDim2.new(0.5, -132, 0, 150), AnchorPoint = Vector2.new(0.5, 0), TextSize = 22, ZIndex = 2, Parent = f }, function()
		answer(true)
	end)
	Ui.button("GIVE UP", { Size = UDim2.fromOffset(200, 56), Position = UDim2.new(0.5, 118, 0, 150), AnchorPoint = Vector2.new(0.5, 0), TextSize = 19, Color = C.soft, ZIndex = 2, Parent = f }, function()
		answer(false)
	end)
end

-- ---------------------------------------------------------------- bomb

local bomb: any
local beepAt = 0
local function bombStep()
	local left = me:GetAttribute("Bomb")
	bomb.frame.Visible = left ~= nil
	if not left then
		return
	end
	bomb.frame.Position = UDim2.new(0.5, 0, 0, State.heat() > 0 and 92 or 58) -- below the stars
	local low = me:GetAttribute("BombLow") or 0
	local hot = low > 0.02
	bomb.time.Text = string.format("%.1f", left)
	bomb.time.TextColor3 = hot and C.red or C.text
	bomb.note.Text = hot and "FASTER!" or "STAY ABOVE " .. (bomb.mph or 55) .. " MPH"
	bomb.note.TextColor3 = hot and rgb(255, 120, 124) or GOLD
	bomb.set(1 - low)
	local gap = hot and 0.16 or math.clamp(left / 40, 0.3, 1)
	if os.clock() - beepAt > gap then
		beepAt = os.clock()
		Audio.play("click", hot and 1 or 0.5, hot and 1.5 or 1.1)
	end
end

-- --------------------------------------------------------------- start

function Missions.start()
	gui = Ui.screen("Missions", 9)
	grey.Parent = Lighting
	local touch = Ui.isTouch()
	local f = new("Frame", { Name = "Talk", BackgroundColor3 = rgb(10, 11, 22), BackgroundTransparency = 0.14, Size = UDim2.fromOffset(0, 54), AutomaticSize = Enum.AutomaticSize.X, Position = touch and UDim2.fromScale(0.5, 0.63) or UDim2.new(0.5, 0, 1, -104), AnchorPoint = Vector2.new(0.5, 1), Visible = false, Parent = gui }, { Ui.corner(16), Ui.stroke(GOLD, 2, 0.35), Ui.pad(22, 0) })
	local tag = Ui.chip("", GOLD, { TextSize = 13, Position = UDim2.fromOffset(-6, -13), ZIndex = 2, Parent = f })
	tag.TextColor3 = rgb(48, 30, 4)
	tag.Edge:Destroy()
	box = {
		frame = f, who = tag, scale = new("UIScale", { Parent = f }),
		text = Ui.label("", 20, mid({ FontFace = Ui.bodyBold, Position = UDim2.fromOffset(0, 1), Size = UDim2.fromOffset(0, 54), AutomaticSize = Enum.AutomaticSize.X, Parent = f })),
	}
	order = Ui.label("", 27, mid({ FontFace = Ui.title, Edge = true, TextColor3 = GOLD, TextTransparency = 1, Size = UDim2.new(1, 0, 0, 40), Position = touch and UDim2.fromScale(0.5, 0.5) or UDim2.new(0.5, 0, 1, -184), AnchorPoint = Vector2.new(0.5, 1), Parent = gui }))
	order.Edge.Transparency = 1
	local b = Ui.card(gui, { Size = UDim2.fromOffset(310, 112), Position = UDim2.new(0.5, 0, 0, 58), AnchorPoint = Vector2.new(0.5, 0), Visible = false, Accent = C.red })
	new("ImageLabel", { Image = Art.stripes, ImageColor3 = C.red, ImageTransparency = 0.88, ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(44, 44), Size = UDim2.fromScale(1, 1), Parent = b }, { Ui.corner(14) })
	bomb = {
		frame = b,
		time = Ui.label("", 46, mid({ FontFace = Ui.title, Edge = true, Position = UDim2.fromOffset(0, 3), Size = UDim2.new(1, 0, 0, 54), Parent = b })),
		note = Ui.label("", 16, mid({ FontFace = Ui.head, Edge = true, Position = UDim2.fromOffset(0, 58), Size = UDim2.new(1, 0, 0, 22), Parent = b })),
	}
	local _, set = Ui.bar(b, { Size = UDim2.new(1, -32, 0, 12), Position = UDim2.fromOffset(16, 86), Color = C.red })
	bomb.set = set

	Net.on("MissionStart", function(id)
		clearMarker()
		hush()
		if State.waypoint then
			State.set("waypoint", nil)
		end
		Phone.close()
		titleCard(Story[id])
	end)
	Net.on("Stage", function(d)
		calm()
		local st = Story[d.id].stages[d.i]
		bomb.mph = st.mph
		objective(st.text, d.i, #Story[d.id].stages)
		if d.say then
			hush()
			for _, q in d.say do
				table.insert(said, q)
			end
			task.delay(d.i == 1 and 1.6 or 0.5, talk)
		end
	end)
	Net.on("Job", function(job)
		if job.say then
			Missions.say(job.say)
			Audio.play("objective")
		end
	end)
	Net.on("MissionPing", function()
		Audio.play("checkpoint")
	end)
	Net.on("MissionPassed", passed)
	Net.on("MissionFailed", failed)
	UserInputService.InputBegan:Connect(function(i, used)
		if asking and not UserInputService:GetFocusedTextBox() and (i.KeyCode == Enum.KeyCode.Return or i.KeyCode == Enum.KeyCode.ButtonA) then
			answer(true)
		end
	end)
	me:GetAttributeChangedSignal("Mission"):Connect(function()
		if not me:GetAttribute("Mission") then
			hush()
			calm()
			task.delay(1, mark)
		else
			clearMarker()
		end
	end)
	for _, k in { "ready", "story", "tut", "team" } do
		State.on(k, function()
			task.defer(mark)
		end)
	end
	Hud.pickMission = function(m)
		Missions.pick = m
		mark()
		State.set("waypoint", m.pos)
	end
	RunService.Heartbeat:Connect(function()
		bombStep()
		if order.TextTransparency == 0 and os.clock() - orderAt > 5 then
			Ui.tween(order, { TextTransparency = 1 }, TweenInfo.new(0.5))
			Ui.tween(order.Edge, { Transparency = 1 }, TweenInfo.new(0.5))
			orderAt = os.clock() + 1e6
		end
	end)
	-- the first call comes a little while after the player knows their way around
	task.spawn(function()
		while true do
			task.wait(25)
			local n = open()
			if n and State.heat() == 0 and not State.job and not State.waypoint then
				Missions.call(n)
				task.wait(200)
			end
		end
	end)
end

return Missions
