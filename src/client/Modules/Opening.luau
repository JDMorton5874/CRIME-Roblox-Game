--[[
	Opening: the first minute. The title falls away, you are already rolling down Route 18 with two cruisers behind you, the
	sea on your right and a ramp at the end of the beach. The car drives itself until you touch a key, and even then it
	follows the road for as long as you don't steer, so holding the gas is enough to make the jump.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage.Shared
local Jumps = require(Shared.StuntJumps)
local Net = require(Shared.Net)
local Roads = require(Shared.Roads)
local Util = require(Shared.Util)
local Drive = require(script.Parent.Drive)
local Hud = require(script.Parent.Hud)
local Missions = require(script.Parent.Missions)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local new, C = Ui.new, Ui.color
local V3 = Vector3.new
local rgb = Color3.fromRGB
local Opening = {}
local SELF = 5.5 -- seconds the car drives on its own at most
local keysOf = { [Enum.KeyCode.W] = true, [Enum.KeyCode.A] = true, [Enum.KeyCode.S] = true, [Enum.KeyCode.D] = true, [Enum.KeyCode.Up] = true, [Enum.KeyCode.Down] = true, [Enum.KeyCode.Left] = true, [Enum.KeyCode.Right] = true, [Enum.KeyCode.Space] = true }

local running = false

local function bars(gui): (Frame, Frame)
	local a = new("Frame", { BackgroundColor3 = rgb(0, 0, 0), Size = UDim2.new(1.4, 0, 0, 70), Position = UDim2.new(-0.2, 0, 0, 0), Parent = gui })
	local b = new("Frame", { BackgroundColor3 = rgb(0, 0, 0), Size = UDim2.new(1.4, 0, 0, 70), Position = UDim2.new(-0.2, 0, 1, 0), AnchorPoint = Vector2.new(0, 1), Parent = gui })
	return a, b
end

-- the ramp across the lanes. Only this device knows about it
local function build(j): Model
	local m = Instance.new("Model")
	m.Name = "Getaway"
	local w, len, h = j.width, Jumps.length, Jumps.height
	local function part(cf, size, color, mat)
		local p = Instance.new("Part")
		p.Anchored = true
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.CFrame, p.Size, p.Color, p.Material = cf, size, color, mat
		p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
		p.Parent = m
	end
	local wedge = Instance.new("WedgePart")
	wedge.Name = "Ramp"
	wedge.Anchored = true
	wedge.Size = V3(w, h + 1, len + 3.4)
	wedge.CFrame = j.base * CFrame.new(0, (h - 1) / 2, -(len - 3.4) / 2) * CFrame.Angles(0, math.pi, 0)
	wedge.Color, wedge.Material = rgb(44, 47, 54), Enum.Material.Metal
	wedge.CanTouch = false
	wedge.Parent = m
	local slope = math.sqrt(h * h + len * len)
	local top = j.base * CFrame.new(0, h / 2, -len / 2) * CFrame.Angles(math.atan2(h, len), 0, 0)
	for k = 0, 11 do
		part(top * CFrame.new(0, 0.06, slope / 2 - (k + 0.5) * slope / 12), V3(w - 3, 0.12, slope / 12 - 0.35), k % 2 == 0 and rgb(178, 122, 72) or rgb(164, 110, 64), Enum.Material.WoodPlanks)
	end
	for _, s in { -1, 1 } do
		part(top * CFrame.new(s * (w / 2 - 0.75), 0.12, 0), V3(1.1, 0.3, slope), rgb(255, 176, 32), Enum.Material.Neon)
		for _, x in { 0, 11 } do
			for _, k in { -0.3, 0, 0.3 } do
				part(top * CFrame.new(x * s + s * 3.1, 0.16, k * slope) * CFrame.Angles(0, s * math.rad(48), 0), V3(1.1, 0.12, 9), rgb(255, 246, 226), Enum.Material.Neon)
			end
		end
	end
	m.Parent = workspace.Map -- the wheels only know what is in there
	return m
end

-- a point on the road further down, for the car that drives itself
local function ahead(line: { Vector3 }, pos: Vector3, dist: number): Vector3
	local best, bd = 1, math.huge
	for i, p in line do
		local d = Util.dist2(p, pos)
		if d < bd then
			best, bd = i, d
		end
	end
	local left = dist
	for i = best, #line - 1 do
		local d = Util.dist2(line[i], line[i + 1])
		if left <= d then
			return line[i]:Lerp(line[i + 1], left / d)
		end
		left -= d
	end
	return line[#line]
end

local function run(ramp: string)
	if running then
		return
	end
	running = true
	Opening.on = true
	local j = Jumps[ramp]
	local foot = (j.base * CFrame.new(0, 0, 20)).Position
	local wood = build(j)
	State.set("opening", { title = "Outrun the cops", detail = "Full gas, over the ramp!", pos = foot, color = C.orange, icon = "Backup" })
	local gui = Ui.screen("Opening", 30)
	local top, bottom = bars(gui)
	local t0 = os.clock()
	while not State.driving and os.clock() - t0 < 5 do
		task.wait()
	end
	local car = State.driving
	local root = car and car.PrimaryPart
	if not root then
		gui:Destroy()
		wood:Destroy()
		State.set("opening", nil)
		running, Opening.on = false, false
		return
	end

	-- already moving
	local cf = root.CFrame
	root.AssemblyLinearVelocity = cf.LookVector * 84
	Drive.shove(16)
	local line = Roads.route(root.Position, foot)
	local taken = false
	local conns = {}
	table.insert(conns, UserInputService.InputBegan:Connect(function(i)
		if keysOf[i.KeyCode] or i.UserInputType == Enum.UserInputType.Touch or i.KeyCode == Enum.KeyCode.ButtonR2 or i.KeyCode == Enum.KeyCode.ButtonL2 then
			taken = true
		end
	end))
	local pedals = Drive.touch
	local camera = workspace.CurrentCamera
	Drive.photo = true
	Missions.say({
		{ "MARLOW", "You're the new driver? Good. Bad news: the cops like you already." },
		{ "MARLOW", "Somebody left a ramp on the highway. You're welcome." },
		{ "MARLOW", "Full gas. And whatever you do, do NOT lift." },
	})
	local born = os.clock()
	local handed = false
	local hint: any = nil
	local wooden, told = nil, false
	-- the ramp helps: whoever rolls onto it flies, however carefully they drive
	table.insert(conns, RunService.PreSimulation:Connect(function(dt)
		if root.Parent then
			local p = j.base:PointToObjectSpace(root.Position)
			local v = root.AssemblyLinearVelocity
			if math.abs(p.X) < j.width / 2 and p.Z < 6 and p.Z > -Jumps.length + 4 and v.Magnitude < 128 then
				-- and it points the car down the road
				local look = root.CFrame.LookVector
				local turn = look:Cross(j.base.LookVector).Y
				root.AssemblyLinearVelocity = v + look * dt * 190 - j.base.RightVector * v:Dot(j.base.RightVector) * math.min(1, dt * 5)
				root.AssemblyAngularVelocity += V3(0, turn * dt * 26, 0)
			end
			-- on the wood, and a moment later on the ground again: that is a jump, wherever it came down
			if math.abs(p.X) < j.width / 2 + 2 and p.Z < -14 and p.Z > -Jumps.length - 6 and p.Y > 4 then
				wooden = os.clock()
			elseif wooden and not told and Drive.air == 0 and os.clock() - wooden > 0.5 then
				told = true
				Net.send("OpeningLand")
			end
		end
	end))
	table.insert(conns, RunService.PreRender:Connect(function()
		if not root.Parent then
			return
		end
		local t = os.clock() - born
		-- one sweep: low in front of the bumper, along the side, up behind the car
		if t < 3.4 and not handed then
			camera.CameraType = Enum.CameraType.Scriptable
			local k = t / 3.4
			local e = k * k * (3 - 2 * k)
			local a = math.rad(Util.lerp(158, 0, e))
			local dist = Util.lerp(17, 24, e)
			local flat = CFrame.lookAt(root.Position, root.Position + Util.flat(root.CFrame.LookVector))
			local at = flat * CFrame.new(math.sin(a) * dist, Util.lerp(0.8, 7, e), math.cos(a) * dist)
			camera.CFrame = CFrame.lookAt(at.Position, root.Position + V3(0, Util.lerp(1.4, 3, e), 0) + flat.LookVector * Util.lerp(0, 14, e))
			camera.FieldOfView = Util.lerp(52, 76, e)
		elseif Drive.photo then
			Drive.photo = false
		end
		-- along the right lane, then up the middle of the ramp and straight on
		local far = math.clamp(root.AssemblyLinearVelocity.Magnitude * 0.55, 40, 90)
		local before = j.base:PointToObjectSpace(root.Position).Z
		local lane = 11 * math.clamp((before - 90) / 160, 0, 1)
		local goal = before < 90 and (j.base * CFrame.new(0, 0, before - far)).Position or ahead(line, root.Position, far)
		local rel = root.CFrame:PointToObjectSpace(goal)
		Drive.guide = Drive.air > 0 and 0 or math.clamp(math.atan2(rel.X + lane, -rel.Z) * 3.4, -1, 1)
		if not handed then
			pedals.gas = true
			if taken and t > 0.6 or t > SELF then
				handed = true
				Drive.photo = false
				pedals.gas = false
				Ui.tween(top, { Position = UDim2.new(-0.2, 0, 0, -80) })
				Ui.tween(bottom, { Position = UDim2.new(-0.2, 0, 1, 80) })
				if not Ui.isTouch() then
					hint = Ui.label("YOU DRIVE.   W A S D", 32, { FontFace = Ui.title, TextColor3 = C.amber, Edge = true, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 44), Position = UDim2.new(0.5, 0, 0.26, 0), AnchorPoint = Vector2.new(0.5, 0.5), Parent = gui })
				else
					hint = Ui.label("YOU DRIVE", 32, { FontFace = Ui.title, TextColor3 = C.amber, Edge = true, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.new(1, 0, 0, 44), Position = UDim2.new(0.5, 0, 0.26, 0), AnchorPoint = Vector2.new(0.5, 0.5), Parent = gui })
				end
				task.delay(3, function()
					if hint then
						Ui.vanish(hint)
					end
				end)
			end
		end
	end))
	Opening.stop = function(landed: boolean)
		for _, c in conns do
			c:Disconnect()
		end
		if not handed then
			pedals.gas = false
		end
		Drive.photo, Drive.guide = false, nil
		State.set("opening", nil)
		gui:Destroy()
		task.delay(6, function()
			wood:Destroy()
		end)
		running, Opening.on = false, false
		Hud.banner(landed and "CLEAN GETAWAY" or "YOU LOST THEM", { landed and "Welcome to Crime County, driver." or "Not pretty, but it counts." }, C.orange, landed and "passed" or "escaped", "Garage")
		Missions.say({
			{ "MARLOW", landed and "HA! Did you see their faces? You're hired." or "Well. You're not in a cell. You're hired." },
			{ "MARLOW", "There's a Kitsune in Old Town with nobody watching it. Go get it." },
		}, landed and 4.2 or 2.4) -- after the last big hit
	end
end

function Opening.start()
	Net.on("Opening", run)
	Net.on("OpeningDone", function(landed)
		if Opening.stop then
			Opening.stop(landed)
			Opening.stop = nil
		end
	end)
end

return Opening
