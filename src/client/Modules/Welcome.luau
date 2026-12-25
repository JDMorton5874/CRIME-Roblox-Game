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
local Art = require(script.Parent.Art)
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
-- Route 18 at night. The lane dashes come towards you while the county loads
local function showTitle()
	local gui = Ui.screen("Title", 50)
	local back = new("Frame", { BackgroundColor3 = rgb(10, 11, 26), Size = UDim2.fromScale(1.4, 1.4), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = gui })
	local view = new("Frame", { Size = UDim2.fromScale(1 / 1.4, 1 / 1.4), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = back })
	new("ImageLabel", { Image = Art.road, ScaleType = Enum.ScaleType.Crop, Size = UDim2.fromScale(1, 1), Parent = view })
	local zoom = new("UIScale", { Parent = view })
	local far = {}
	for i, color in { C.red, C.blue } do
		far[i] = Ui.light(view, color, { Size = UDim2.fromOffset(150, 90), AnchorPoint = Vector2.new(0.5, 0.5), ImageTransparency = 1 })
	end
	local dashes = {}
	for i = 1, 9 do
		dashes[i] = new("Frame", { BackgroundColor3 = C.gold, AnchorPoint = Vector2.new(0.5, 0), ZIndex = 2, Parent = view })
	end
	local logo = new("ImageLabel", { Image = Art.logo, Size = UDim2.fromOffset(350, 350), Position = UDim2.fromScale(0.5, 0.4), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 4, Parent = back })
	Ui.light(back, C.orange, { Size = UDim2.fromOffset(760, 560), Position = UDim2.fromScale(0.5, 0.4), AnchorPoint = Vector2.new(0.5, 0.5), ImageTransparency = 0.55, ZIndex = 3 })
	local scale = new("UIScale", { Scale = 0.6, Parent = logo })
	Ui.tween(scale, { Scale = 1 }, TweenInfo.new(0.55, Enum.EasingStyle.Back, Enum.EasingDirection.Out))
	local note = Ui.label("Opening the county...", 19, mid({ FontFace = Ui.title, Edge = true, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.79), Size = UDim2.new(1, 0, 0, 30), ZIndex = 4, Parent = back }))
	local t = 0
	local conn = RunService.PreRender:Connect(function(dt)
		t += dt
		local size = view.AbsoluteSize / (Ui.scale * zoom.Scale)
		local tall = math.max(size.Y, size.X * 9 / 16) -- the picture covers the screen, so a part of it can be outside
		local wide = tall * 16 / 9
		local horizon, near = size.Y / 2 + tall * 0.0208, tall * 0.4792
		for i, d in dashes do
			local z = 0.92 + (1 - (i / #dashes + t * 0.32) % 1) * 11 -- how far away its near end is
			local y1, y2 = near / z, near / (z + 0.5)
			d.Position = UDim2.new(0.5, 0, 0, horizon + y2)
			d.Size = UDim2.fromOffset(wide * 0.0155 / (z + 0.2), y1 - y2)
			d.BackgroundTransparency = math.clamp((z - 7) / 5, 0, 1)
		end
		local on = t * 2.6 % 1 < 0.5
		for i, l in far do
			l.Position = UDim2.new(0.5, i == 1 and -16 or 16, 0, horizon - 4)
			l.ImageTransparency = (i == 1) == on and 0.15 or 0.85
		end
		note.TextTransparency = 0.25 + 0.25 * math.sin(t * 4)
	end)
	title = { gui = gui, back = back, view = view, zoom = zoom, logo = logo, scale = scale, note = note, conn = conn, born = os.clock() }
end

local function hideTitle()
	if not title then
		return
	end
	local t = title
	title = nil
	task.wait(math.max(0, 1.6 - (os.clock() - t.born)))
	t.note.Visible = false
	-- down the road and into the game
	Ui.tween(t.zoom, { Scale = 1.7 }, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In))
	Ui.tween(t.scale, { Scale = 1.7 }, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In))
	task.delay(0.55, function()
		t.conn:Disconnect()
	end)
	for _, d in t.back:GetDescendants() do
		if d:IsA("ImageLabel") then
			Ui.tween(d, { ImageTransparency = 1 }, TweenInfo.new(0.5))
		elseif d:IsA("Frame") then
			Ui.tween(d, { BackgroundTransparency = 1 }, TweenInfo.new(0.5))
		end
	end
	Ui.tween(t.back, { BackgroundTransparency = 1 }, TweenInfo.new(0.5))
	task.delay(0.56, function()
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
	local body = Ui.panel("starter", "PICK YOUR FIRST CAR", 980, 500, { stay = true, shade = 0.5 })
	for i, id in Cars.starters do
		local info = Cars.get(id)
		local color = ({ C.cyan, C.orange, C.good })[i] or C.gold
		local f = Ui.card(body, { Size = UDim2.fromOffset(308, 412), Position = UDim2.fromOffset(4 + (i - 1) * 321, 2), Accent = color })
		Ui.light(f, color, { Size = UDim2.new(1, -10, 0, 200), Position = UDim2.fromOffset(5, 0), ImageTransparency = 0.4 })
		Ui.carView(id, nil, { Size = UDim2.new(1, 0, 0, 180), Spin = true, Clear = true, Angle = 0.8 + i * 0.4, Zoom = 1.9, Parent = f })
		Ui.chip("FREE", C.good, { TextSize = 14, Position = UDim2.fromOffset(12, 12), Parent = f })
		Ui.label(string.upper(info.full), 21, mid({ FontFace = Ui.title, Edge = true, Position = UDim2.fromOffset(10, 180), Size = UDim2.new(1, -20, 0, 32), Snug = true, Parent = f }))
		Ui.label(words[id], 16, mid({ TextColor3 = C.dim, Position = UDim2.fromOffset(0, 212), Size = UDim2.new(1, 0, 0, 24), Parent = f }))
		for k, bar in { { "SPEED", info.top / 150 }, { "DRIFT", info.slide / 0.5 }, { "OFF ROAD", 0.12 + 0.86 * (info.dirt or 0) } } do
			Ui.label(bar[1], 13, { FontFace = Ui.head, TextColor3 = C.dim, Position = UDim2.fromOffset(18, 222 + k * 27), Size = UDim2.fromOffset(84, 20), Parent = f })
			local _, set = Ui.bar(f, { Size = UDim2.new(1, -126, 0, 12), Position = UDim2.fromOffset(106, 226 + k * 27), Color = color })
			set(bar[2])
		end
		Ui.button("DRIVE IT", { Size = UDim2.new(1, -36, 0, 54), Position = UDim2.new(0, 18, 1, -72), TextSize = 23, Parent = f }, function()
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
			Audio.play("yours")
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
			local q = queue[1]
			local touch = Ui.isTouch()
			local f = new("Frame", { BackgroundColor3 = rgb(255, 255, 255), Size = UDim2.fromOffset(0, 60), AutomaticSize = Enum.AutomaticSize.X, AnchorPoint = Vector2.new(0.5, 1), Position = touch and UDim2.new(0.5, 0, 0.62, 0) or UDim2.new(0.5, 0, 1, -110), Parent = tipGui }, { Ui.corner(18), Ui.shade("window"), Ui.stroke(C.amber, 2.5), Ui.glow(C.amber, 20, 0.5), Ui.pad(20, 0), Ui.list(11, true, { VerticalAlignment = Enum.VerticalAlignment.Center }) })
			for i, pair in q[2] do
				Ui.key(pair[1], 17, { LayoutOrder = i * 2, Parent = f })
				Ui.label(pair[2], 20, { FontFace = Ui.bodyBold, Size = UDim2.fromOffset(0, 58), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = i * 2 + 1, Parent = f })
			end
			Ui.label(q[1], 20, { FontFace = Ui.bodyBold, Size = UDim2.fromOffset(0, 58), AutomaticSize = Enum.AutomaticSize.X, LayoutOrder = 20, Parent = f })
			local s = new("UIScale", { Scale = 0.6, Parent = f })
			Ui.tween(s, { Scale = 1 }, Ui.pop)
			local t0 = os.clock()
			while os.clock() - t0 < q[3] and not Missions.busy() do
				task.wait(0.2)
			end
			if os.clock() - t0 > q[3] * 0.6 then
				table.remove(queue, 1) -- read. Otherwise it comes again once the talking is over
			end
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
	-- Offline Rent: what the garage made in the meantime
	Net.on("Away", function(pay, minutes)
		task.wait(2.4)
		local h, m = minutes // 60, minutes % 60
		local long = (h > 0 and h .. "h " or "") .. (m > 0 and m .. "m " or "") .. "of rent"
		Hud.banner("WHILE YOU WERE AWAY", { "Your garage earned " .. Util.short(pay), h >= Config.OfflineHours and long .. ", that's the most it can do" or long }, C.good, "ching", "Cash")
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
