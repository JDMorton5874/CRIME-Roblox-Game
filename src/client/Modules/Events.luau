--[[
	Events: how a county event looks. A small board on the right with the clock, your score, the next medal and the best
	three, the rings or the circle out in the world, and the result at the end.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Audio = require(script.Parent.Audio)
local Gps = require(script.Parent.Gps)
local Hud = require(script.Parent.Hud)
local Ui = require(script.Parent.Ui)

local new, C = Ui.new, Ui.color
local V3 = Vector3.new
local rgb = Color3.fromRGB
local me = Players.LocalPlayer
local Events = {}

local PINK = C.pink
local medalName = { "GOLD", "SILVER", "BRONZE" }
local medalColor = { rgb(255, 205, 92), rgb(206, 214, 224), rgb(214, 142, 84) }
local board: any
local now: any = nil
local world: { Instance } = {}

local function clearWorld()
	for _, p in world do
		p:Destroy()
	end
	table.clear(world)
end

local function ring(at: Vector3, r: number, tall: number, clear: number): Part
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Size = V3(tall, r * 2, r * 2)
	p.CFrame = CFrame.new(at + V3(0, tall / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	p.Material, p.Color, p.Transparency = Enum.Material.Neon, PINK, clear
	p.Name = "EventRing"
	p.Parent = workspace
	table.insert(world, p)
	return p
end

local function drawWorld()
	clearWorld()
	if not now then
		return
	end
	if now.kind == "rush" then
		for _, q in now.points do
			ring(q, 15, 0.5, 0.35)
			ring(q, 14, 60, 0.86)
		end
	elseif now.kind == "zone" then
		ring(now.points[1] - V3(0, 1, 0), now.radius, 1.6, 0.87)
		ring(now.points[1], now.radius, 34, 0.95)
	end
	Gps.event = now.points and #now.points > 0 and now or nil
end

local function build()
	local touch = Ui.isTouch()
	local gui = Ui.screen("Events", 6)
	local f = new("Frame", { Name = "Board", BackgroundColor3 = rgb(255, 255, 255), Size = UDim2.fromOffset(270, 178), Position = UDim2.new(1, 300, 0, 74), AnchorPoint = Vector2.new(1, 0), Parent = gui }, { Ui.corner(16), Ui.shade("window"), Ui.stroke(PINK, 2.5), Ui.glow(PINK, 20, 0.5) })
	board = {
		frame = f, touch = touch,
		name = Ui.label("", 18, { FontFace = Ui.title, TextColor3 = rgb(255, 150, 196), Edge = true, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -104, 0, 28), Snug = true, Parent = f }),
		time = Ui.label("", 20, { FontFace = Ui.head, Edge = true, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -88, 0, 8), Size = UDim2.fromOffset(74, 28), Parent = f }),
		text = Ui.label("", 14, { TextColor3 = C.dim, Position = UDim2.fromOffset(14, 35), Size = UDim2.new(1, -28, 0, 18), TextTruncate = Enum.TextTruncate.AtEnd, Parent = f }),
		mine = Ui.label("", 26, { FontFace = Ui.title, Edge = true, Snug = true, Position = UDim2.fromOffset(14, 54), Size = UDim2.new(0.5, 0, 0, 34), Parent = f }),
		next = Ui.label("", 13, { FontFace = Ui.head, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(0.5, 0, 0, 62), Size = UDim2.new(0.5, -14, 0, 20), Snug = true, Parent = f }),
		top = {},
	}
	local _, set = Ui.bar(f, { Size = UDim2.new(1, -28, 0, 10), Position = UDim2.fromOffset(14, 91), Color = PINK })
	board.set = set
	for i = 1, 3 do
		board.top[i] = {
			Ui.label("", 16, { FontFace = Ui.bodyBold, Position = UDim2.fromOffset(14, 86 + i * 22), Size = UDim2.new(1, -90, 0, 20), TextTruncate = Enum.TextTruncate.AtEnd, Parent = f }),
			Ui.label("", 14, { FontFace = Ui.head, TextXAlignment = Enum.TextXAlignment.Right, Position = UDim2.new(1, -84, 0, 86 + i * 22), Size = UDim2.fromOffset(70, 20), Parent = f }),
		}
	end
end

local function slide(on: boolean)
	Ui.tween(board.frame, { Position = UDim2.new(1, on and -22 or 300, 0, Ui.isTouch() and 146 or 74) }, TweenInfo.new(0.35, Enum.EasingStyle.Quint, Enum.EasingDirection.Out))
end

local function showScore(top: { any }, mine: number, fight: boolean?)
	if not now then
		return
	end
	local g = now.goals
	local nextOne = mine < g[1] and 3 or mine < g[2] and 2 or mine < g[3] and 1 or nil
	board.mine.Text = Util.commas(mine) .. now.unit
	if fight then
		board.next.Text = "SOMEBODY ELSE IS IN HERE!"
		board.next.TextColor3 = C.red
	elseif nextOne then
		board.next.Text = medalName[nextOne] .. " AT " .. Util.commas(g[4 - nextOne])
		board.next.TextColor3 = medalColor[nextOne]
	else
		board.next.Text = "GOLD!"
		board.next.TextColor3 = medalColor[1]
	end
	local from = nextOne and nextOne < 3 and g[3 - nextOne] or 0
	board.set(nextOne and (mine - from) / math.max(g[4 - nextOne] - from, 1) or 1)
	if board.had and (nextOne or 0) < board.had then
		Audio.play("win", 0.5, 1.3)
	end
	board.had = nextOne or 0
	local rows = math.min(#top, 3)
	board.frame.Size = UDim2.fromOffset(270, rows > 0 and 116 + rows * 22 or 114)
	for i = 1, 3 do
		local q = top[i]
		board.top[i][1].Text = q and i .. "  " .. q[1] or ""
		board.top[i][2].Text = q and Util.commas(q[2]) .. now.unit or ""
		board.top[i][1].TextColor3 = q and q[3] == me.UserId and PINK or C.text
	end
end

local function begin(e)
	now = e
	board.had = nil
	board.name.Text = string.upper(e.name)
	board.text.Text = e.text
	showScore({}, 0)
	drawWorld()
	slide(true)
	Audio.play("message", 1)
	if e.starts > workspace:GetServerTimeNow() + 3 then
		Hud.toast("County event: " .. e.name .. "!", "good")
	end
end

local function over(r)
	if not now then
		return
	end
	now = nil
	Gps.event = nil
	clearWorld()
	slide(false)
	if type(r) == "table" and r.score > 0 then
		local lines = { Util.commas(r.score) .. r.unit .. (r.medal and "   " .. medalName[r.medal] or "") }
		if r.of > 1 then
			table.insert(lines, "Place " .. r.place .. " of " .. r.of)
		end
		if r.pay > 0 then
			table.insert(lines, "+" .. Util.short(r.pay))
		end
		Hud.banner(r.medal and string.upper(r.name) or "GOOD TRY", lines, r.medal and PINK or C.blue, r.medal and "win" or nil, r.medal and ({ "Gold", "Silver", "Bronze" })[r.medal] or "Race")
	end
end

function Events.start()
	build()
	Net.on("Event", begin)
	Net.on("EventScore", showScore)
	Net.on("EventPoints", function(points)
		if now then
			now.points = points
			drawWorld()
		end
	end)
	Net.on("EventHit", function()
		Audio.play("ping", 1.4, 1.5)
	end)
	Net.on("EventDone", over)
	Net.on("GoalDone", function(text, n)
		Hud.toast(text .. ". " .. (n >= 3 and "That was all three!" or n .. " of 3 today."), "good")
		Audio.play("win", 0.6, 1.2)
	end)
	RunService.Heartbeat:Connect(function()
		if not now then
			return
		end
		local t = workspace:GetServerTimeNow()
		local wait = now.starts - t
		if wait > 0 then
			board.time.Text = "IN " .. math.ceil(wait)
			board.time.TextColor3 = C.amber
		else
			local left = math.max(0, now.ends - t)
			board.time.Text = Util.clock(left)
			board.time.TextColor3 = left < 10 and C.red or C.text
			if left == 0 and t > now.ends + 4 then
				over(nil) -- the result never came
			end
		end
		board.frame.Visible = not Ui.isOpen()
	end)
end

return Events
