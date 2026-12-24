--[[
	Welcome: the title, choosing the first car, and one short tip at a time while the player is new.
	The goal in the first five minutes: driving within ten seconds, a hot car within two minutes, a garage by minute five.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Cars = require(Shared.Cars)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Audio = require(script.Parent.Audio)
local Hud = require(script.Parent.Hud)
local Missions = require(script.Parent.Missions)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local new, C = Ui.new, Ui.color
local rgb = Color3.fromRGB
local V3 = Vector3.new
local me = Players.LocalPlayer
local Welcome = {}

local function mid(p)
	p.TextXAlignment = Enum.TextXAlignment.Center
	return p
end

-- ------------------------------------------------------------- title

local title: any = nil
local function showTitle()
	local gui = Ui.screen("Title", 50)
	local back = new("Frame", { BackgroundColor3 = C.ink, Size = UDim2.fromScale(1.4, 1.4), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = gui })
	-- the name on a licence plate, like every car in the county wears
	local plate = new("Frame", { BackgroundColor3 = C.plate, Size = UDim2.fromOffset(560, 250), Position = UDim2.fromScale(0.5, 0.46), AnchorPoint = Vector2.new(0.5, 0.5), Parent = back }, { Ui.corner(26), Ui.stroke(C.navy, 7) })
	new("Frame", { BackgroundColor3 = C.sign, Size = UDim2.new(1, -36, 0, 44), Position = UDim2.fromOffset(18, 18), Parent = plate }, { Ui.corner(10) })
	Ui.label("ROUTE 18", 26, mid({ FontFace = Ui.head, Position = UDim2.fromOffset(18, 18), Size = UDim2.new(1, -36, 0, 44), Parent = plate }))
	Ui.label(string.upper(Config.GameName), 128, mid({ FontFace = Ui.head, TextColor3 = C.navy, Position = UDim2.fromOffset(0, 60), Size = UDim2.new(1, 0, 0, 150), Parent = plate }))
	Ui.label("SINCE 2018", 20, mid({ FontFace = Ui.head, TextColor3 = rgb(110, 118, 140), Position = UDim2.new(0, 0, 1, -40), Size = UDim2.new(1, 0, 0, 26), Parent = plate }))
	for _, p in { { 14, 0.5 }, { -14, 0.5 } } do
		new("Frame", { BackgroundColor3 = rgb(150, 156, 166), Size = UDim2.fromOffset(16, 16), Position = UDim2.new(p[1] > 0 and 0 or 1, p[1] > 0 and 30 or -46, 0, 32), Parent = plate }, { Ui.corner(8) })
	end
	local scale = new("UIScale", { Scale = 0.86, Parent = plate })
	Ui.tween(scale, { Scale = 1 }, Ui.pop)
	local note = Ui.label("Opening the county...", 20, mid({ TextColor3 = C.dim, Position = UDim2.fromScale(0, 0.68), Size = UDim2.new(1, 0, 0, 30), Parent = back }))
	title = { gui = gui, back = back, plate = plate, scale = scale, note = note, born = os.clock() }
end

local function hideTitle()
	if not title then
		return
	end
	local t = title
	title = nil
	task.wait(math.max(0, 1.3 - (os.clock() - t.born)))
	t.note.Visible = false
	Ui.tween(t.scale, { Scale = 1.5 }, TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In))
	local fade = TweenInfo.new(0.4)
	Ui.tween(t.back, { BackgroundTransparency = 1 }, fade)
	for _, d in t.plate:GetDescendants() do
		if d:IsA("TextLabel") then
			Ui.tween(d, { TextTransparency = 1 }, fade)
		elseif d:IsA("Frame") then
			Ui.tween(d, { BackgroundTransparency = 1 }, fade)
		elseif d:IsA("UIStroke") then
			Ui.tween(d, { Transparency = 1 }, fade)
		end
	end
	Ui.tween(t.plate, { BackgroundTransparency = 1 }, fade)
	task.delay(0.45, function()
		t.gui:Destroy()
	end)
end

-- ---------------------------------------------------------- first car

local words = {
	Pocket = "Small and quick to turn",
	Regent = "Big, heavy, loves to drift",
	Grit = "Goes anywhere, even off road",
}
local picked = false
local function picker()
	local body = Ui.panel("starter", "PICK YOUR FIRST CAR. IT'S FREE.", 980, 470, { stay = true, shade = 0.75 })
	for i, id in Cars.starters do
		local info = Cars.get(id)
		local f = Ui.card(body, { Size = UDim2.fromOffset(306, 384), Position = UDim2.fromOffset((i - 1) * 321, 0) })
		Ui.carView(id, nil, { Size = UDim2.new(1, 0, 0, 176), Spin = true, Clear = true, Angle = 0.8 + i * 0.4, Zoom = 1.9, Parent = f })
		Ui.label(info.full, 27, mid({ FontFace = Ui.head, Position = UDim2.fromOffset(0, 178), Size = UDim2.new(1, 0, 0, 34), Parent = f }))
		Ui.label(words[id], 17, mid({ TextColor3 = C.dim, Position = UDim2.fromOffset(0, 211), Size = UDim2.new(1, 0, 0, 24), Parent = f }))
		for k, bar in { { "SPEED", info.top / 150 }, { "DRIFT", info.slide / 0.5 }, { "OFF ROAD", 0.12 + 0.86 * (info.dirt or 0) } } do
			Ui.label(bar[1], 14, { FontFace = Ui.head, TextColor3 = C.dim, Position = UDim2.fromOffset(18, 226 + k * 22), Size = UDim2.fromOffset(80, 20), Parent = f })
			local _, set = Ui.bar(f, { Size = UDim2.new(1, -120, 0, 9), Position = UDim2.fromOffset(100, 232 + k * 22) })
			set(bar[2])
		end
		Ui.button("DRIVE IT", { Size = UDim2.new(1, -36, 0, 54), Position = UDim2.new(0, 18, 1, -70), TextSize = 25, Parent = f }, function()
			if picked then
				return
			end
			picked = true
			local ok = Net.ask("Starter", id)
			if not ok then
				picked = false
				Hud.toast("The keys got stuck. Try again.", "warn")
				return
			end
			Ui.close()
			Audio.play("win", 0.7, 1.2)
		end)
	end
end

local function chooseCar()
	picker()
	-- the camera drifts over the city while the player picks
	task.spawn(function()
		local t = 0
		while next(State.data.cars) == nil do
			t += RunService.PreRender:Wait()
			local cam = workspace.CurrentCamera
			cam.CameraType = Enum.CameraType.Scriptable
			local a = 2.5 + t * 0.03
			cam.CFrame = CFrame.lookAt(V3(-500 + math.cos(a) * 620, 150, 60 + math.sin(a) * 620), V3(-500, 60, 60))
			cam.Focus = CFrame.new(-500, 40, 60)
			if not picked and not Ui.isOpen() then
				picker() -- another menu was opened over it: without a car there is no way on, so ask again
			end
		end
		if Ui.isOpen("starter") then
			Ui.close()
		end
		if not State.driving then
			workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
		end
	end)
end

-- -------------------------------------------------------------- tips

local queue, busy = {}, false
local tipGui: ScreenGui? = nil

-- A road sign with one sentence, or with pairs like { "SPACE", "drift" }: every key stands right in front of what it does.
local function tip(text: string, keys: { any }?, time: number?)
	table.insert(queue, { text, keys or {}, time or 7 })
	if busy then
		return
	end
	busy = true
	task.spawn(function()
		tipGui = tipGui or Ui.screen("Tips", 7)
		while #queue > 0 do
			while me:GetAttribute("Mission") or State.opening or Missions.busy() do
				task.wait(1) -- somebody else is talking
			end
			local q = table.remove(queue, 1)
			local touch = Ui.isTouch()
			local f = new("Frame", { BackgroundColor3 = C.sign, Size = UDim2.fromOffset(0, 58), AutomaticSize = Enum.AutomaticSize.X, AnchorPoint = Vector2.new(0.5, 1), Position = touch and UDim2.new(0.5, 0, 0.62, 0) or UDim2.new(0.5, 0, 1, -98), Parent = tipGui }, { Ui.corner(12), Ui.stroke(rgb(255, 255, 255), 2, 0.1), Ui.pad(16, 0), Ui.list(10, true, { VerticalAlignment = Enum.VerticalAlignment.Center }) })
			for i, pair in q[2] do
				local k = pair[1]
				local cap = Ui.label(k, 18, mid({ FontFace = Ui.head, TextColor3 = C.ink, BackgroundColor3 = C.amber, Size = UDim2.fromOffset(math.max(34, 14 + #k * 12), 34), LayoutOrder = i * 2, Parent = f }))
				Ui.corner(7).Parent = cap
				Ui.label(pair[2], 21, { FontFace = Ui.bodyBold, Size = UDim2.fromOffset(0, 58), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = i * 2 + 1, Parent = f })
			end
			Ui.label(q[1], 21, { FontFace = Ui.bodyBold, Size = UDim2.fromOffset(0, 58), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 20, Parent = f })
			local s = new("UIScale", { Scale = 0.6, Parent = f })
			Ui.tween(s, { Scale = 1 }, Ui.pop)
			task.wait(q[3])
			Ui.tween(s, { Scale = 0 })
			task.wait(0.2)
			f:Destroy()
		end
		busy = false
	end)
end
Welcome.tip = tip

local told = {}
local function once(name: string, text: string, keys: { string }?, time: number?)
	if not told[name] then
		told[name] = true
		tip(text, keys, time)
	end
end

local function onStep(step: number)
	local touch = Ui.isTouch()
	if step == 1 then
		once("go", "Follow the arrows on the road to your first job", nil, 6)
		if touch then
			once("drift", "Hold DRIFT in a corner, tap N2O on a straight", nil, 7)
		else
			once("drift", "", { { "SPACE", "drift, above 40 mph" }, { "SHIFT", "nitro" } }, 7)
		end
	elseif step == 2 then
		once("cops", "Cops! Get out of their sight and the stars go away", nil, 7)
		once("spray", "Or roll through a paint shop. New paint, no stars.", nil, 7)
	elseif step == 3 then
		once("garage", "You have your own garage. Cars on show earn rent every minute.", nil, 7)
	elseif step == 4 then
		once("list", touch and "The Hot List on your phone has more cars. Every one is a payday." or "", not touch and { { "T", "the Hot List: more cars, every one a payday" } } or nil, 7)
	elseif step == 5 then
		once("teams", touch and "Teams on your phone: be a cop, a medic, a firefighter or a tow driver" or "", not touch and { { "K", "be a cop, medic, firefighter or tow driver any time" } } or nil, 8)
	end
end

-- ------------------------------------------------------------- start

function Welcome.start()
	showTitle()
	Net.on("Away", function(pay, minutes)
		task.wait(2.4)
		local h = minutes // 60
		Hud.banner("WHILE YOU WERE AWAY", { "Your garage earned " .. Util.short(pay), h > 0 and h .. "h " .. minutes % 60 .. "m of rent" or minutes .. " minutes of rent" }, C.sign, "cash")
	end)
	local began = false
	local function begin()
		if began then
			return
		end
		began = true
		task.spawn(hideTitle)
		if next(State.data.cars) == nil then
			chooseCar()
		elseif (State.data.tut or 5) < 5 then
			onStep(State.data.tut)
		end
	end
	if State.ready then
		begin()
	else
		State.on("ready", begin)
	end
	State.on("tut", function(step)
		if began then
			onStep(step)
		end
	end)
	State.on("driving", function(model)
		if model and State.team() ~= "Street" and model:GetAttribute("Bar") and not Ui.isTouch() then
			once("siren", "", { { "J", "siren on and off" } }, 5)
		end
	end)
	-- a save that takes too long should not leave anybody looking at a black screen
	task.delay(12, function()
		if title and not began then
			title.note.Text = "Roblox is slow at the moment. Still trying to load your garage..."
		end
	end)
end

return Welcome
