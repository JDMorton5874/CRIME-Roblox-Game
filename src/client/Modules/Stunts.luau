--[[
	Stunts: the big jumps. Leave a stunt ramp fast enough and time stretches, a camera at the side watches you fly,
	and you are back behind the car before it touches down.
]]
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config)
local Jumps = require(Shared.StuntJumps)
local Net = require(Shared.Net)
local Util = require(Shared.Util)
local Audio = require(script.Parent.Audio)
local Drive = require(script.Parent.Drive)
local Hud = require(script.Parent.Hud)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local V3 = Vector3.new
local C = Ui.color
local me = Players.LocalPlayer
local Stunts = {}
local now: any = nil -- the jump in the air
local labels = {}

local see = RaycastParams.new()
see.FilterType = Enum.RaycastFilterType.Include
see.IgnoreWater = true

-- a place at the side with a clear look at the whole flight, or nothing
local function side(j): CFrame?
	see.FilterDescendantsInstances = { workspace.Map, workspace.Terrain }
	for _, far in { 52, 38 } do
		for _, s in { 1, -1 } do
			for _, up in { 5, 16 } do
				local eye = (j.lip * CFrame.new(s * far, up, -62)).Position
				local open = true
				for _, z in { -4, -40, -80, -115 } do
					local at = (j.lip * CFrame.new(0, 9 - math.abs(z + 50) * 0.08, z)).Position
					if workspace:Raycast(eye, at - eye, see) then
						open = false
						break
					end
				end
				if open and not workspace:Raycast(eye + V3(0, 1, 0), V3(0, -3, 0), see) then
					return CFrame.new(eye)
				end
			end
		end
	end
	return nil
end

local function chaseView()
	if now and now.eye then
		now.eye = nil
		Drive.photo = nil
		workspace.CurrentCamera.FieldOfView = 78
	end
end

local function finish(good: boolean)
	local n = now
	if not n then
		return
	end
	chaseView()
	now = nil
	Drive.slow = nil
	Audio.muffle(false)
	if good then
		Net.send("Landed", n.j.id)
	else
		Hud.toast(n.j.name .. (n.short and ": too short. Hit the ramp faster!" or ": land it on your wheels!"), "warn")
	end
end

local function begin(j, root: BasePart)
	now = { j = j, t = os.clock(), eye = State.setting("stuntcam", true) and side(j) or nil }
	Net.send("Takeoff", j.id)
	Drive.slow = 0.45
	Audio.muffle(true)
	Audio.play("whoosh", 1, 0.6)
	if now.eye then
		Drive.photo = true
	end
end

local function step()
	local car = State.driving
	local root = car and car.PrimaryPart
	if not root then
		finish(false)
		return
	end
	if now then
		local t = os.clock() - now.t
		local p = now.j.lip:PointToObjectSpace(root.Position)
		local hit = workspace:Raycast(root.Position, V3(0, -40, 0), see)
		local falling = root.AssemblyLinearVelocity.Y < 0
		-- back to full speed and behind the wheel before the ground comes
		if Drive.slow and (t > 3.4 or falling and hit and hit.Distance < 15 and p.Z < -60) then
			Drive.slow = nil
			Audio.muffle(false)
			chaseView()
		end
		if Drive.back then
			chaseView()
		end
		if t > 0.5 and Drive.air == 0 and not now.down then
			now.down = os.clock()
			now.far = -p.Z
			chaseView()
			Drive.slow = nil
		end
		if now.down and os.clock() - now.down > 0.35 then
			now.short = now.far <= (now.j.hidden and 30 or Jumps.least)
			finish(not now.short and root.CFrame.UpVector.Y > 0.5)
		elseif t > 11 then
			finish(false)
		end
		return
	end
	if Drive.air < 0.02 or car:FindFirstChild("Towed") then
		return
	end
	for i = State.opening and 0 or 1, #Jumps.list do
		local j = i == 0 and Jumps.getaway or Jumps.list[i]
		local p = j.lip:PointToObjectSpace(root.Position)
		if math.abs(p.X) < (j.width or Jumps.width) / 2 + 4 and p.Z < 14 and p.Z > -26 and math.abs(p.Y) < 16 and root.AssemblyLinearVelocity:Dot(j.lip.LookVector) > (j.hidden and 40 or 62) * Config.MPH then
			begin(j, root)
			return
		end
	end
end

local function look()
	if not now or not now.eye then
		return
	end
	local root = State.driving and State.driving.PrimaryPart
	if not root then
		return
	end
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	local from = now.eye.Position
	camera.CFrame = CFrame.lookAt(from, root.Position + V3(0, 1, 0))
	camera.FieldOfView = math.clamp(math.deg(2 * math.atan(23 / (root.Position - from).Magnitude)), 22, 80)
	camera.Focus = root.CFrame
end

local function mark()
	local done = State.data and State.data.jumps or {}
	for id, l in labels do
		local ok = done[id] ~= nil
		l.Text = string.upper(Jumps[id].name) .. "\n" .. (ok and "BEST " .. Util.commas(done[id]) .. " STUDS" or "STUNT JUMP  " .. Util.short(Jumps.pay))
		l.TextColor3 = ok and C.good or C.amber
	end
end

function Stunts.start()
	for _, j in Jumps.list do
		local a = Instance.new("Attachment")
		a.Name = "Stunt" .. j.id
		a.CFrame = j.base * CFrame.new(0, Jumps.height + 15, -Jumps.length + 2)
		a.Parent = workspace.Terrain
		local g = Ui.new("BillboardGui", { Adornee = a, Size = UDim2.fromScale(30, 8), MaxDistance = 520, LightInfluence = 0, ResetOnSpawn = false, Parent = me.PlayerGui })
		labels[j.id] = Ui.label("", 20, { FontFace = Ui.head, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Center, TextStrokeTransparency = 0.3, Size = UDim2.fromScale(1, 1), Parent = g })
	end
	mark()
	State.on("jumps", mark)
	State.on("ready", mark)
	Net.on("Stunt", function(d)
		local j = Jumps[d.id]
		local lines = { Util.commas(d.far) .. " studs" .. (d.first and "    +" .. Util.short(Jumps.pay) or "") }
		table.insert(lines, d.n .. " of " .. #Jumps.list .. " jumps found")
		if d.all then
			table.insert(lines, "That was all of them! " .. Util.short(Jumps.allPay) .. " and " .. Jumps.allPaint .. " paint")
		end
		Hud.banner(string.upper(j.name), lines, d.first and C.sign or nil, d.first and "win" or "good")
		mark()
	end)
	RunService.Heartbeat:Connect(function()
		local ok, err = pcall(step)
		if not ok then
			warn("[Stunts]", err)
			now, Drive.slow, Drive.photo = nil, nil, nil
		end
	end)
	RunService:BindToRenderStep("StuntCamera", Enum.RenderPriority.Camera.Value + 2, look)
end

return Stunts
