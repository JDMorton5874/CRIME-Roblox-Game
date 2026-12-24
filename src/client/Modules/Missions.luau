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
local Audio = require(script.Parent.Audio)
local Gps = require(script.Parent.Gps)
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
local GOLD = rgb(255, 205, 92)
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
	local g = new("BillboardGui", { Adornee = a, Size = UDim2.fromScale(26, 8), MaxDistance = 520, LightInfluence = 0, ResetOnSpawn = false, Parent = me.PlayerGui })
	Ui.label(m.from .. "\n" .. string.upper(m.name), 20, mid({ FontFace = Ui.head, TextScaled = true, TextColor3 = GOLD, TextStrokeTransparency = 0.3, Size = UDim2.fromScale(1, 1), Parent = g }))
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
			box.frame.BackgroundTransparency = 1
			Ui.tween(box.frame, { BackgroundTransparency = 0.3 })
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
	local f = new("Frame", { Size = UDim2.fromOffset(760, 130), Position = UDim2.new(1, 60, 1, -206), AnchorPoint = Vector2.new(1, 1), Parent = gui })
	local a = Ui.label(m.from, 24, { FontFace = Ui.head, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.4, Size = UDim2.new(1, 0, 0, 30), Parent = f })
	local b = Ui.label(string.upper(m.name), 78, { FontFace = Ui.head, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Right, TextStrokeTransparency = 0.2, Position = UDim2.fromOffset(0, 26), Size = UDim2.new(1, 0, 0, 92), Parent = f })
	Ui.tween(f, { Position = UDim2.new(1, -40, 1, -206) }, Ui.pop)
	Audio.play("whoosh", 0.8, 0.5)
	task.delay(4, function()
		local fade = TweenInfo.new(0.6)
		for _, l in { a, b } do
			Ui.tween(l, { TextTransparency = 1, TextStrokeTransparency = 1 }, fade)
		end
		task.wait(0.7)
		f:Destroy()
	end)
end

local order: any
local orderAt = 0
local function objective(text: string, i: number, n: number)
	order.Text = text
	order.TextTransparency, order.TextStrokeTransparency = 0, 0.25
	orderAt = os.clock()
	Audio.play("ping", 0.8, 1)
	local s = order:FindFirstChildOfClass("UIScale") or new("UIScale", { Parent = order })
	s.Scale = 1.25
	Ui.tween(s, { Scale = 1 }, Ui.pop)
end

local grey = Instance.new("ColorCorrectionEffect")
grey.Name = "MissionGrey"
grey.Enabled = false

local function band(title: string, color: Color3, h: number)
	local f = new("Frame", { BackgroundColor3 = rgb(0, 0, 0), BackgroundTransparency = 0.28, Size = UDim2.new(1, 0, 0, 0), Position = UDim2.fromScale(0, 0.42), AnchorPoint = Vector2.new(0, 0.5), ClipsDescendants = true, Parent = gui })
	local l = Ui.label(title, 86, mid({ FontFace = Ui.head, TextColor3 = color, TextStrokeTransparency = 0.4, Position = UDim2.fromOffset(0, 8), Size = UDim2.new(1, 0, 0, 96), Parent = f }))
	local s = new("UIScale", { Scale = 1.5, Parent = l })
	Ui.tween(f, { Size = UDim2.new(1, 0, 0, h) }, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out))
	Ui.tween(s, { Scale = 1 }, Ui.pop)
	return f
end
local function shut(f)
	Ui.tween(f, { Size = UDim2.new(1, 0, 0, 0) }, TweenInfo.new(0.2))
	task.delay(0.25, function()
		f:Destroy()
	end)
end

local function passed(d)
	local m = Story[d.id]
	hush()
	Missions.pick = nil
	local f = band("MISSION PASSED", GOLD, 236)
	Audio.play("win", 1.1)
	Ui.label(string.upper(m.name), 26, mid({ FontFace = Ui.head, Position = UDim2.fromOffset(0, 104), Size = UDim2.new(1, 0, 0, 30), Parent = f }))
	Ui.label(Story.medals[d.medal] .. "   " .. Util.lap(d.time) .. (d.medal > 1 and "   (gold: " .. Util.lap(m.gold) .. ")" or ""), 24, mid({ FontFace = Ui.head, TextColor3 = medalColor[d.medal], Position = UDim2.fromOffset(0, 138), Size = UDim2.new(1, 0, 0, 30), Parent = f }))
	Ui.label("+" .. Util.short(d.pay) .. (d.last and "   and " .. Story.paint .. " paint for every car" or ""), 30, mid({ FontFace = Ui.head, TextColor3 = C.good, Position = UDim2.fromOffset(0, 176), Size = UDim2.new(1, 0, 0, 38), Parent = f }))
	task.wait(5.2)
	shut(f)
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
	Phone.message(utf8.char(0x1F4F1), m.from, m.hook, function()
		State.set("waypoint", m.pos)
	end)
end

local asking: any = nil
local function calm()
	local a = asking
	if a then
		asking = nil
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
	grey.Enabled = true
	Ui.tween(grey, { Saturation = -0.85 }, TweenInfo.new(0.5))
	local f = band("MISSION FAILED", C.red, 224)
	asking = f
	Audio.play("warn", 1, 0.7)
	Ui.label(d.why, 25, mid({ FontFace = Ui.bodyBold, Position = UDim2.fromOffset(0, 102), Size = UDim2.new(1, 0, 0, 32), Parent = f }))
	local pad = UserInputService.GamepadEnabled and UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
	local key = Ui.isTouch() and "" or pad and "  (A)" or "  (ENTER)"
	Ui.button("RETRY" .. key, { Size = UDim2.fromOffset(250, 56), Position = UDim2.new(0.5, -132, 0, 150), AnchorPoint = Vector2.new(0.5, 0), TextSize = 26, Parent = f }, function()
		answer(true)
	end)
	Ui.button("GIVE UP", { Size = UDim2.fromOffset(200, 56), Position = UDim2.new(0.5, 118, 0, 150), AnchorPoint = Vector2.new(0.5, 0), TextSize = 22, Color = C.soft, TextColor3 = C.text, Parent = f }, function()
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
	bomb.note.TextColor3 = hot and C.red or GOLD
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
	local f = new("Frame", { BackgroundColor3 = rgb(0, 0, 0), BackgroundTransparency = 0.3, Size = UDim2.fromOffset(0, 58), AutomaticSize = Enum.AutomaticSize.X, Position = Ui.isTouch() and UDim2.fromScale(0.5, 0.63) or UDim2.new(0.5, 0, 1, -96), AnchorPoint = Vector2.new(0.5, 1), Visible = false, Parent = gui }, { Ui.corner(10), Ui.pad(20, 0) })
	box = {
		frame = f,
		who = Ui.label("", 15, mid({ FontFace = Ui.head, TextColor3 = GOLD, Position = UDim2.fromOffset(0, 5), Size = UDim2.new(1, 0, 0, 18), Parent = f })),
		text = Ui.label("", 21, mid({ FontFace = Ui.bodyBold, Position = UDim2.fromOffset(0, 24), Size = UDim2.fromOffset(0, 28), AutomaticSize = Enum.AutomaticSize.X, Parent = f })),
	}
	order = Ui.label("", 30, mid({ FontFace = Ui.head, TextColor3 = GOLD, TextStrokeTransparency = 0.25, TextTransparency = 1, Size = UDim2.new(1, 0, 0, 40), Position = Ui.isTouch() and UDim2.fromScale(0.5, 0.5) or UDim2.new(0.5, 0, 1, -164), AnchorPoint = Vector2.new(0.5, 1), Parent = gui }))
	order.TextStrokeTransparency = 1
	local b = new("Frame", { BackgroundColor3 = C.ink, BackgroundTransparency = 0.15, Size = UDim2.fromOffset(300, 104), Position = UDim2.new(0.5, 0, 0, 58), AnchorPoint = Vector2.new(0.5, 0), Visible = false, Parent = gui }, { Ui.corner(14), Ui.stroke(C.red, 3) })
	bomb = {
		frame = b,
		time = Ui.label("", 50, mid({ FontFace = Ui.head, Position = UDim2.fromOffset(0, 2), Size = UDim2.new(1, 0, 0, 52), Parent = b })),
		note = Ui.label("", 18, mid({ FontFace = Ui.head, Position = UDim2.fromOffset(0, 54), Size = UDim2.new(1, 0, 0, 22), Parent = b })),
	}
	local _, set = Ui.bar(b, { Size = UDim2.new(1, -32, 0, 10), Position = UDim2.fromOffset(16, 82) })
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
	Net.on("MissionPing", function()
		Audio.play("ping", 1, 1.2)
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
			Ui.tween(order, { TextTransparency = 1, TextStrokeTransparency = 1 }, TweenInfo.new(0.5))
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
