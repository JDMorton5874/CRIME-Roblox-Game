--[[
	Boost: the Clicker, a cartoon gadget that opens hot cars with three well timed taps,
	which prompts a player sees on cars, and the start of the time trials.
]]
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Cars = require(Shared.Cars)
local Net = require(Shared.Net)
local Races = require(Shared.Races)
local Util = require(Shared.Util)
local Audio = require(script.Parent.Audio)
local Drive = require(script.Parent.Drive)
local Gps = require(script.Parent.Gps)
local Hud = require(script.Parent.Hud)
local Sky = require(script.Parent.Sky)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local new, C = Ui.new, Ui.color
local rgb = Color3.fromRGB
local V3 = Vector3.new
local me = Players.LocalPlayer
local Boost = {}
local playing = false

-- ----------------------------------------------------------- clicker

local function play(id: number, tier: number, carName: string)
	playing = true
	Drive.frozen = true
	local gui = Ui.screen("Clicker", 30)
	local shade = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = rgb(0, 0, 0), BackgroundTransparency = 0.55, Size = UDim2.fromScale(1, 1), Parent = gui })
	local box = new("Frame", { BackgroundColor3 = rgb(40, 34, 62), Size = UDim2.fromOffset(520, 250), Position = UDim2.fromScale(0.5, 0.55), AnchorPoint = Vector2.new(0.5, 0.5), Parent = shade }, { Ui.corner(26), Ui.stroke(rgb(255, 92, 170), 5) })
	local scale = new("UIScale", { Scale = 0.4, Parent = box })
	Ui.tween(scale, { Scale = 1 }, Ui.pop)
	Ui.label("THE CLICKER", 28, { FontFace = Ui.head, TextColor3 = rgb(255, 150, 205), Position = UDim2.fromOffset(26, 14), Size = UDim2.fromOffset(260, 36), Parent = box })
	Ui.label(carName, 18, { FontFace = Ui.bodyBold, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -306, 0, 20), Size = UDim2.fromOffset(280, 26), Parent = box })
	local track = new("Frame", { BackgroundColor3 = rgb(18, 16, 30), Size = UDim2.fromOffset(468, 62), Position = UDim2.fromOffset(26, 66), ClipsDescendants = true, Parent = box }, { Ui.corner(14) })
	local zone = new("Frame", { BackgroundColor3 = rgb(90, 255, 190), Size = UDim2.fromScale(0.2, 1), AnchorPoint = Vector2.new(0.5, 0), Parent = track }, { Ui.corner(10) })
	local needle = new("Frame", { BackgroundColor3 = rgb(255, 255, 255), Size = UDim2.new(0, 8, 1, 0), AnchorPoint = Vector2.new(0.5, 0), Parent = track }, { Ui.corner(4) })
	local lamps = {}
	for i = 1, 3 do
		lamps[i] = new("Frame", { BackgroundColor3 = rgb(74, 66, 104), Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(26 + (i - 1) * 46, 146), Parent = box }, { Ui.corner(17) })
	end
	local alarm = Ui.label("", 18, { FontFace = Ui.head, TextColor3 = C.red, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -306, 0, 150), Size = UDim2.fromOffset(280, 26), Parent = box })
	local hint = Ui.isTouch() and "TAP WHEN THE LINE IS IN THE GREEN" or "SPACE OR CLICK WHEN THE LINE IS IN THE GREEN"
	Ui.label(hint, 19, { FontFace = Ui.head, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(0, 200), Size = UDim2.new(1, 0, 0, 30), Parent = box })

	local hits, misses, t = 0, 0, 0
	local finished = false
	local outcome = "quit"
	local center, width, speed = 0.5, 0.3, 0.8
	local function round()
		width = math.max(0.09, 0.3 - tier * 0.028 - hits * 0.03)
		speed = 0.62 + tier * 0.1 + hits * 0.13
		center = 0.2 + math.random() * 0.6
		zone.Position = UDim2.fromScale(center, 0)
		zone.Size = UDim2.fromScale(width, 1)
	end
	round()
	local function x(): number
		local p = t * speed % 2
		return p < 1 and p or 2 - p
	end
	local lastTap = 0
	local function tap()
		if finished or os.clock() - lastTap < 0.16 then
			return
		end
		lastTap = os.clock()
		if math.abs(x() - center) < width / 2 + 0.012 then
			hits += 1
			lamps[hits].BackgroundColor3 = rgb(90, 255, 190)
			Audio.play("ping", 1, 0.8 + hits * 0.22)
			if hits >= 3 then
				outcome = "win"
				finished = true
			else
				round()
			end
		else
			misses += 1
			Audio.play("warn")
			alarm.Text = misses == 1 and "Easy..." or "One more and the alarm goes off!"
			box.Rotation = 2
			Ui.tween(box, { Rotation = 0 })
			if misses >= 3 then
				outcome = "alarm"
				finished = true
			end
		end
	end
	local conns = {}
	table.insert(conns, UserInputService.InputBegan:Connect(function(i)
		local k = i.KeyCode
		if k == Enum.KeyCode.Space or k == Enum.KeyCode.ButtonA or i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			if t > 0.35 then
				tap()
			end
		elseif k == Enum.KeyCode.F or k == Enum.KeyCode.ButtonB then
			finished = true
		end
	end))
	while not finished and t < 30 do
		t += RunService.PreRender:Wait()
		needle.Position = UDim2.fromScale(x(), 0)
		local hum = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
		if not hum or hum.Health <= 0 then
			break
		end
	end
	for _, c in conns do
		c:Disconnect()
	end
	if outcome == "win" then
		Ui.tween(box, { BackgroundColor3 = rgb(24, 92, 70) })
		Audio.play("win", 0.8, 1.3)
	end
	task.wait(outcome == "quit" and 0 or 0.3)
	gui:Destroy()
	Drive.frozen = false
	if outcome == "win" then
		local ok = Net.ask("BoostDone", id)
		if not ok then
			Hud.toast("The car got away. Try again.", "warn")
		end
	else
		Net.send("BoostFail", id, outcome == "alarm")
		if outcome == "alarm" then
			Hud.toast("ALARM! Somebody called it in.", "warn")
		end
	end
	playing = false
end

function Boost.try(model: Model)
	if playing then
		return
	end
	local id = model:GetAttribute("HotId")
	if not id then
		return
	end
	local ok, info = Net.ask("BoostStart", id)
	if ok then
		play(id, info, Cars.get(model:GetAttribute("CarId")).full)
	elseif type(info) == "string" then
		Hud.toast(info, "warn")
	end
end

-- ----------------------------------------------------------- prompts

-- Only show what this player can really do
local function filter()
	local seated = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	seated = seated and seated.SeatPart ~= nil
	local team = State.team()
	for _, m in workspace.Vehicles:GetChildren() do
		if m:IsA("Model") and m.PrimaryPart then
			local kind = m:GetAttribute("Kind")
			local seat = m:FindFirstChild("DriverSeat")
			local drive = seat and seat:FindFirstChild("DrivePrompt")
			local pass = m:FindFirstChild("PassengerSeat")
			local ride = pass and pass:FindFirstChild("RidePrompt")
			local boost = m.PrimaryPart:FindFirstChild("BoostPrompt")
			if drive then
				local can = kind == "hot" and m:GetAttribute("BoostedBy") == me.UserId or kind ~= "hot" and (m:GetAttribute("OwnerId") == me.UserId or kind == "team" and m:GetAttribute("Team") == team)
				drive.Enabled = can and not seated and not m:GetAttribute("Driver")
			end
			local story = m.PrimaryPart:FindFirstChild("MissionPrompt") -- works from your own car, like a boost
			if story then
				story.Enabled = m:GetAttribute("BoostedBy") == me.UserId and State.driving ~= m
			end
			if ride then
				ride.Enabled = not seated and m:GetAttribute("Driver") ~= nil and pass.Occupant == nil
			end
			if boost then
				local only = m:GetAttribute("Only")
				boost.Enabled = team == "Street" and (only == nil or only == me.UserId) and not playing
			end
		end
	end
	for _, folder in { workspace:FindFirstChild("Scenes") } do
		for _, m in folder:GetChildren() do
			local p = m:IsA("Model") and m.PrimaryPart and m.PrimaryPart:FindFirstChild("CallPrompt")
			if p then
				p.Enabled = m.Name == "Patient" and team == "Rescue" or m.Name == "Wreck" and team == "Tow"
			end
		end
	end
end

-- ------------------------------------------------------- time trials

local function countdown(at: number)
	local gui = Ui.screen("Countdown", 25)
	local l = Ui.label("", 150, { FontFace = Ui.head, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.2, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.36), Size = UDim2.fromOffset(500, 190), Parent = gui })
	local last = -1
	while true do
		local left = at - workspace:GetServerTimeNow()
		if left <= 0 then
			break
		end
		local n = math.ceil(left)
		if n ~= last and n <= 3 then
			last = n
			l.Text = tostring(n)
			l.TextColor3 = n == 3 and C.red or n == 2 and C.amber or rgb(255, 240, 120)
			Audio.play("ping", 1, 0.7)
		end
		task.wait()
	end
	Drive.frozen = false
	l.Text = "GO!"
	l.TextColor3 = C.good
	Audio.play("ping", 1.2, 1.4)
	task.wait(0.8)
	gui:Destroy()
end

function Boost.race(r)
	if Gps.race then
		return
	end
	local ok, at = Net.ask("RaceStart", r.id)
	if ok then
		Drive.frozen, Drive.counting = true, true
		Gps.race = { race = r, i = 1, at = at }
		if r.id == "QuarterMile" then
			Sky.dragStart = at
		end
		State.fire("race")
		countdown(at)
	elseif type(at) == "string" then
		Hud.toast(at, "warn")
	end
end

local function raceStarts()
	local holder = Instance.new("Folder")
	holder.Name = "RaceStarts"
	holder.Parent = workspace
	for _, r in Races.list do
		local p = Instance.new("Part")
		p.Name = r.id
		p.Shape = Enum.PartType.Cylinder
		p.Size = V3(0.3, 24, 24)
		p.CFrame = CFrame.new(r.x, r.y + 0.5, r.z) * CFrame.Angles(0, 0, math.pi / 2)
		p.Anchored = true
		p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
		p.Material = Enum.Material.Neon
		p.Color = C.amber
		p.Transparency = 0.7
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Start"
		prompt.ObjectText = r.name
		prompt.HoldDuration = 0.25
		prompt.MaxActivationDistance = 26
		prompt.RequiresLineOfSight = false
		prompt.Parent = p
		p.Parent = holder
		local g = new("BillboardGui", { Adornee = p, Size = UDim2.fromScale(26, 7), StudsOffsetWorldSpace = V3(0, 15, 0), MaxDistance = 420, LightInfluence = 0, ResetOnSpawn = false, Parent = me.PlayerGui })
		Ui.label(string.upper(r.name) .. "\nTIME TRIAL", 20, { FontFace = Ui.head, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = C.amber, TextStrokeTransparency = 0.3, Size = UDim2.fromScale(1, 1), Parent = g })
		prompt.Triggered:Connect(function()
			Boost.race(r)
		end)
	end
	Net.on("RaceAt", function(i)
		if Gps.race then
			Gps.race.i = i
			Audio.play("ping", 1, 1.1)
			State.fire("race")
		end
	end)
	Net.on("RaceDone", function(d)
		local race = Races[d.id]
		Gps.race = nil
		State.fire("race")
		local lines = { "Time " .. Util.lap(d.time) .. (d.record and "  New record!" or "") }
		table.insert(lines, d.medal and Races.medals[d.medal][1] .. " medal  " .. Util.short(d.pay) or "Bronze needs " .. Util.lap(Races.time(race, 3, Cars.get(State.driving and State.driving:GetAttribute("CarId") or "Regent").class)))
		Hud.banner(string.upper(race.name), lines, d.medal and C.sign or rgb(70, 76, 90), d.medal and "win" or "good")
	end)
	Net.on("RaceOver", function(text)
		Gps.race = nil
		Drive.frozen, Drive.counting = false, false
		State.fire("race")
		Hud.toast(text, "warn")
	end)
end

function Boost.start()
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name == "BoostPrompt" then
			local model = prompt:FindFirstAncestorOfClass("Model")
			if model then
				Boost.try(model)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(filter)
			if not ok then
				warn("[Boost] prompts", err)
				task.wait(2)
			end
		end
	end)
	raceStarts()
end

return Boost
