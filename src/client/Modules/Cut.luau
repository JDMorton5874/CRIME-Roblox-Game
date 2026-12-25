--[[
	Cut: what every short scene needs. Black bars, a camera that somebody else decides about, a fade to black, and staying
	dark until you are somewhere else.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Drive = require(script.Parent.Drive)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local me = Players.LocalPlayer
local Cut = {}
local gui: ScreenGui? = nil

-- A scene around the car you sit in. look(t, dt) gives the camera and its field of view, t runs from 0 to 1. The server
-- moves you somewhere else right after secs. Returns when the picture is back
function Cut.play(secs: number, look: (number, number) -> (CFrame, number))
	local car = State.driving
	local root = car and car.PrimaryPart
	if not root or Drive.photo then
		return
	end
	Drive.frozen, Drive.photo = true, true
	Hud.film(true)
	local cam = workspace.CurrentCamera
	gui = gui or Ui.screen("Cut", 4) -- behind the big signs
	local bars = {}
	for i = 0, 1 do
		bars[i] = Ui.new("Frame", { BackgroundColor3 = Color3.new(), Size = UDim2.fromScale(1, 0), Position = UDim2.fromScale(0, i), AnchorPoint = Vector2.new(0, i), Parent = gui })
		TweenService:Create(bars[i], TweenInfo.new(0.4, Enum.EasingStyle.Quint), { Size = UDim2.fromScale(1, 0.1) }):Play()
	end
	local black = Ui.new("Frame", { BackgroundColor3 = Color3.new(), BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = gui })
	local t0, fov = os.clock(), cam.FieldOfView
	while os.clock() - t0 < secs and root.Parent and State.driving == car and me.Parent do
		local dt = RunService.PreRender:Wait()
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame, cam.FieldOfView = look(math.min((os.clock() - t0) / secs, 1), dt)
		black.BackgroundTransparency = math.clamp((secs - 0.15 - (os.clock() - t0)) / 0.35, 0, 1)
	end
	black.BackgroundTransparency = 0
	bars[0]:Destroy()
	bars[1]:Destroy()
	Drive.photo = nil
	cam.FieldOfView = fov
	Hud.film(false)
	-- stays dark until you are somewhere else
	local from = root.Parent and root.Position or cam.CFrame.Position
	local t1, was = os.clock(), false
	while os.clock() - t1 < 5 do
		local body = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
		local moving = me:GetAttribute("Moving")
		was = was or moving == true
		if not moving and (was or body and (body.Position - from).Magnitude > 60 or State.driving and State.driving ~= car) then
			break
		end
		task.wait()
	end
	task.wait(0.35)
	Drive.frozen = false
	TweenService:Create(black, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
	task.delay(0.5, black.Destroy, black)
end

-- Goes from the thing you look at towards the place the camera wants to be, and stops at a wall
local see = RaycastParams.new()
see.FilterType = Enum.RaycastFilterType.Include
function Cut.room(from: Vector3, want: Vector3): Vector3
	see.FilterDescendantsInstances = { workspace.Map }
	local wall = workspace:Raycast(from, want - from, see)
	return wall and wall.Position + (from - want).Unit * 1.2 or want
end

return Cut
