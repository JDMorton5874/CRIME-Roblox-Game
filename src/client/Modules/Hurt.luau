--[[
	Hurt: somebody hit you. The edge of the screen on that side turns red for a moment, and a bar shows how much more you
	can take. Without a scratch, and in a car, there is nothing to see.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = require(ReplicatedStorage.Shared.Net)
local Audio = require(script.Parent.Audio)
local Drive = require(script.Parent.Drive)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local new, C = Ui.new, Ui.color
local V3 = Vector3.new
local me = Players.LocalPlayer
local Hurt = {}

local edges: { [string]: any } = {}
local bar: any, setBar: any, number: any, fill: any
local shown, last = 1, -9
local tint: Color3? = nil

local function build()
	local gui = Ui.screen("Hurt", 4)
	for name, q in { left = { UDim2.fromScale(0.22, 1), Vector2.new(0, 0), 0 }, right = { UDim2.fromScale(0.22, 1), Vector2.new(1, 0), 180 }, up = { UDim2.fromScale(1, 0.24), Vector2.new(0, 0), 90 }, down = { UDim2.fromScale(1, 0.24), Vector2.new(0, 1), -90 } } do
		local f = new("Frame", { BackgroundColor3 = Color3.fromRGB(255, 40, 44), BackgroundTransparency = 1, Size = q[1], AnchorPoint = q[2], Position = UDim2.fromScale(q[2].X, q[2].Y), Parent = gui }, { new("UIGradient", { Rotation = q[3], Transparency = NumberSequence.new(0, 1) }) })
		edges[name] = { frame = f, on = 0 }
	end
	bar = Ui.leaning(30, { Name = "Health", ImageColor3 = C.ink, ImageTransparency = 0.12, Size = UDim2.fromOffset(250, 30), AnchorPoint = Vector2.new(0.5, 1), Visible = false, Parent = gui })
	Ui.icon("Medic", 40, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0, 16, 0.5, -1), ZIndex = 3, Parent = bar })
	local back, set = Ui.bar(bar, { Size = UDim2.new(1, -92, 0, 10), Position = UDim2.new(0, 38, 0.5, -5), Color = C.good })
	setBar, fill = set, back.Fill.UIGradient
	number = Ui.label("100", 15, { FontFace = Ui.head, Edge = true, TextXAlignment = Enum.TextXAlignment.Right, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 0), Size = UDim2.new(0, 40, 1, -1), Parent = bar })
end

-- from: where the shot came from
function Hurt.hit(from: Vector3?)
	last = os.clock()
	local cam = workspace.CurrentCamera.CFrame
	local at = State.position()
	local d = from and at and cam:VectorToObjectSpace(V3(from.X - at.X, 0, from.Z - at.Z)) or Vector3.zero
	d = d.Magnitude > 0.1 and d.Unit or d
	for name, k in { left = -d.X, right = d.X, up = -d.Z, down = d.Z } do
		edges[name].on = math.max(edges[name].on, 0.16 + math.max(k, 0) * 0.6)
	end
	Drive.shake = math.max(Drive.shake, 0.25)
	Audio.play("thud", 0.8, 1.15)
end

function Hurt.start()
	build()
	Net.on("Hurt", Hurt.hit)
	RunService.PreRender:Connect(function(dt)
		local hum = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
		local part = hum and hum.Health / math.max(hum.MaxHealth, 1) or 1
		local low = hum and hum.Health > 0 and part < 0.35 and not State.inside() and 0.14 + 0.1 * math.sin(os.clock() * 5) or 0
		for _, e in edges do
			e.on *= math.exp(-dt * 3.4)
			e.frame.BackgroundTransparency = 1 - math.max(e.on, low)
		end
		local on = hum ~= nil and hum.Health > 0 and not State.inside() and (part < 0.985 or os.clock() - last < 4) and not Ui.isOpen()
		if on ~= bar.Visible then
			bar.Visible = on
			bar.Position = UDim2.new(0.5, 0, 1, Ui.isTouch() and -20 or -118)
		end
		if on then
			shown += (part - shown) * (1 - math.exp(-dt * 12))
			setBar(shown)
			local color = part > 0.6 and C.good or part > 0.3 and C.amber or C.red
			if color ~= tint then
				tint = color
				fill.Color = Ui.duo(color)
			end
			number.Text = tostring(math.ceil(part * 100))
		end
	end)
end

return Hurt
