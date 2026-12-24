--[[
	Arrest: the moment they have you. The car is held where it stands, the picture moves in low past the patrol car behind
	you, and then it is over. Nobody jumps out of a car that has no player in it.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Util = require(ReplicatedStorage.Shared.Util)
local Audio = require(script.Parent.Audio)
local Drive = require(script.Parent.Drive)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local V3 = Vector3.new
local Arrest = {}
local LONG = 2.7 -- seconds, the server waits as long (Heat)

local gui: ScreenGui? = nil
local see = RaycastParams.new()
see.FilterType = Enum.RaycastFilterType.Include

-- the patrol car that is closest, to look past it
local function closest(pos: Vector3): Vector3?
	local best, bd = nil, 70
	for _, m in workspace.Npc:GetChildren() do
		if m:GetAttribute("Role") == "cop" and m.PrimaryPart then
			local d = (m.PrimaryPart.Position - pos).Magnitude
			if d < bd then
				best, bd = m.PrimaryPart.Position, d
			end
		end
	end
	return best
end

local function scene()
	local car = State.driving
	local root = car and car.PrimaryPart
	if not root or Drive.photo then
		return
	end
	see.FilterDescendantsInstances = { workspace.Map }
	Drive.frozen, Drive.photo = true, true
	Audio.muffle(true)
	Hud.film(true)
	local cam = workspace.CurrentCamera
	gui = gui or Ui.screen("Arrest", 18)
	local bars = {}
	for i = 0, 1 do
		bars[i] = Ui.new("Frame", { BackgroundColor3 = Color3.new(), Size = UDim2.fromScale(1, 0), Position = UDim2.fromScale(0, i), AnchorPoint = Vector2.new(0, i), Parent = gui })
		TweenService:Create(bars[i], TweenInfo.new(0.4, Enum.EasingStyle.Quint), { Size = UDim2.fromScale(1, 0.1) }):Play()
	end
	local cop = closest(root.Position)
	local from = cop and Util.flat(cop - root.Position) or -Util.flat(root.CFrame.LookVector)
	from = from.Magnitude > 1 and from.Unit or V3(0, 0, 1)
	local side = from:Cross(V3(0, 1, 0))
	local black = Ui.new("Frame", { BackgroundColor3 = Color3.new(), Size = UDim2.fromScale(1, 1), Parent = gui })
	black.BackgroundTransparency = 1
	local t0 = os.clock()
	local fov = cam.FieldOfView
	while os.clock() - t0 < LONG and root.Parent and State.driving == car and Players.LocalPlayer.Parent do
		RunService.PreRender:Wait()
		local t = TweenService:GetValue(math.min((os.clock() - t0) / LONG, 1), Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
		local mid = root.Position + V3(0, 1.6, 0)
		-- from the other side of your car, so it stands in front and the lights of the cops are behind it
		local want = mid - from * Util.lerp(21, 15, t) + side * Util.lerp(13, 8, t) + V3(0, Util.lerp(6.5, 2.6, t), 0)
		local wall = workspace:Raycast(mid, want - mid, see)
		local at = wall and wall.Position + (mid - want).Unit * 1.2 or want
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = CFrame.lookAt(at, mid + from * 6)
		cam.FieldOfView = Util.lerp(62, 50, t)
		black.BackgroundTransparency = math.clamp((LONG - 0.15 - (os.clock() - t0)) / 0.35, 0, 1)
	end
	black.BackgroundTransparency = 0
	bars[0]:Destroy()
	bars[1]:Destroy()
	Drive.photo = nil
	cam.FieldOfView = fov
	Audio.muffle(false)
	Hud.film(false)
	-- stays dark until you are somewhere else
	local from_, me = root.Parent and root.Position or cam.CFrame.Position, Players.LocalPlayer
	local t1 = os.clock()
	while os.clock() - t1 < 5 do
		local body = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		if not me:GetAttribute("Moving") and (body and (body.Position - from_).Magnitude > 60 or State.driving and State.driving ~= car) then
			break
		end
		task.wait()
	end
	task.wait(0.35)
	Drive.frozen = false
	TweenService:Create(black, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
	task.wait(0.5)
	gui:ClearAllChildren()
end

function Arrest.start()
	Net.on("Busted", function()
		scene()
	end)
end

return Arrest
