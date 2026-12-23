--[[
	Prefab: turns car meshes into ready-to-drive models in ReplicatedStorage.Assets.Cars.
	Uploaded mesh ids are remembered on the MeshIds folder, so running it twice uploads nothing new.
]]
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Kit = require(script.Parent.MeshKit)
local CK = require(script.Parent.CarKit)
local Specs = require(script.Parent.CarSpecs)

local V3 = Vector3.new
local Prefab = {}

local ids = ServerStorage:FindFirstChild("MeshIds")
if not ids then
	ids = Instance.new("Folder")
	ids.Name = "MeshIds"
	ids.Parent = ServerStorage
end

local function checksum(m)
	local h = 17
	for _, p in m.v do
		h = (h * 31 + math.round(p.X * 200) + math.round(p.Y * 200) * 7 + math.round(p.Z * 200) * 13) % 2147483647
	end
	return string.format("%d_%d", #m.t, h)
end

-- Returns a MeshPart whose mesh is a saved asset. key is a readable name such as "Kitsune Body".
function Prefab.mesh(m, key, opts)
	local o = opts or {}
	local attr = key:gsub("[^%w]", "_")
	local sum = checksum(m) .. (o.tag or "")
	local saved = ids:GetAttribute(attr)
	local uri = saved and saved:sub(1, #sum + 1) == sum .. "|" and saved:sub(#sum + 2) or nil
	local lo, hi = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, t in m.t do
		for k = 1, 3 do
			lo, hi = lo:Min(m.v[t[k]]), hi:Max(m.v[t[k]])
		end
	end
	if not uri then
		local em = Kit.build(m, o.smooth)
		local tries = 0
		repeat
			tries += 1
			local ok, res = pcall(function()
				return AssetService:CreatePlatformContentAsync(em, Enum.AssetType.Mesh, { Name = "CRIME " .. key, Description = "Original model made for CRIME" })
			end)
			if ok then
				uri = res.Uri:gsub("&version=%d+", "")
			else
				task.wait(2 * tries)
				if tries >= 4 then
					error("upload failed for " .. key .. ": " .. tostring(type(res) == "table" and res.Message or res))
				end
			end
		until uri
		em:Destroy()
		ids:SetAttribute(attr, sum .. "|" .. uri)
	end
	local mp = AssetService:CreateMeshPartAsync(Content.fromUri(uri), { CollisionFidelity = o.collision or Enum.CollisionFidelity.Box, RenderFidelity = o.render or Enum.RenderFidelity.Automatic })
	mp.Name = o.name or m.name
	mp.Size = hi - lo
	mp:SetAttribute("Offset", (lo + hi) / 2)
	mp.Anchored = false
	mp.CanCollide = false
	mp.CanQuery = false
	mp.CanTouch = false
	mp.Massless = true
	mp.CastShadow = o.shadow ~= false
	for k, v in o.props or {} do
		(mp :: any)[k] = v
	end
	return mp
end

local function weld(a, b)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = a, b
	w.Parent = b
	return w
end

local wheelCache = {}
local REF_R, REF_W = 1.5, 1.2
local function wheelMeshes(style, rimRatio)
	local ratio = rimRatio or 0.72
	local key = string.format("%s %d", style, ratio * 100)
	if not wheelCache[key] then
		local tyre, rim = CK.wheel(style, REF_R, REF_W, ratio)
		wheelCache[key] = {
			Tyre = Prefab.mesh(tyre, string.format("Tyre %d", ratio * 100), { props = CK.look.Tyre, smooth = 34 }),
			Rim = Prefab.mesh(rim, "Rim " .. key, { props = CK.look.Rim, smooth = 30 }),
		}
	end
	return wheelCache[key]
end

local function attach(root, name, pos, look)
	local a = Instance.new("Attachment")
	a.Name = name
	a.CFrame = look and CFrame.lookAt(pos, pos + look) or CFrame.new(pos)
	a.Parent = root
	return a
end

local shadowLayers = { Body = true, Glass = false, Trim = false, Accent = true }

-- mass is in Roblox units. All cars share the same instance layout.
function Prefab.car(id, mass)
	local car = Specs.model(id)
	local spec = car.spec
	local model = Instance.new("Model")
	model.Name = id

	-- physics: one low box and one cabin box
	local cs = spec.cabin
	local roofY = 0
	for _, p in cs.roof do
		roofY = math.max(roofY, p[2])
	end
	local deck = car.sh(0)
	local y0, y1 = math.max(0.95, car.bot(0) + 0.25), deck
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = V3(car.W * 2 - 0.3, y1 - y0, spec.L - 0.9)
	root.CFrame = CFrame.new(0, (y0 + y1) / 2, 0)
	root.Transparency = 1
	root.CanTouch = true
	root.RootPriority = 100
	root.CanCollide = false
	local vol = root.Size.X * root.Size.Y * root.Size.Z
	root.CustomPhysicalProperties = PhysicalProperties.new(math.clamp((mass or Specs.mass[id]) / vol, 0.05, 90), 0.25, 0.12, 2, 1)
	root.Parent = model
	model.PrimaryPart = root
	local inv = root.CFrame:Inverse()

	local cabinBox = Instance.new("Part")
	cabinBox.Name = "RoofBox"
	cabinBox.Size = V3(cs.wr * 2 + 0.6, roofY - y1, (cs.z3 - cs.z0) * 0.6)
	cabinBox.CFrame = CFrame.new(0, (roofY + y1) / 2, (cs.z0 + cs.z3) / 2)
	cabinBox.Transparency = 1
	cabinBox.Massless = true
	cabinBox.CanTouch = false
	cabinBox.CustomPhysicalProperties = root.CustomPhysicalProperties
	cabinBox.Parent = model
	weld(root, cabinBox)

	-- what really bumps into things. It sits a little higher than the body, so kerbs do not catch it
	local bodyBox = Instance.new("Part")
	bodyBox.Name = "BodyBox"
	bodyBox.Size = V3(root.Size.X, root.Size.Y - 0.75, root.Size.Z)
	bodyBox.CFrame = root.CFrame * CFrame.new(0, 0.375, 0)
	bodyBox.Transparency = 1
	bodyBox.Massless = true
	bodyBox.CanTouch, bodyBox.CanQuery = false, false
	bodyBox.CustomPhysicalProperties = PhysicalProperties.new(0.1, 0.12, 0.1, 100, 1)
	bodyBox.Parent = model
	weld(root, bodyBox)

	local visual = Instance.new("Folder")
	visual.Name = "Visual"
	visual.Parent = model
	CK.sides(car)
	local tris = 0
	for name, m in car.layers do
		if #m.t > 0 then
			if not m.whole then
				Kit.mirrorX(m)
			end
			tris += #m.t
			local look = CK.look[name] or CK.look.Body
			local p = Prefab.mesh(m, id .. " " .. name, { props = look, smooth = name == "Body" and 42 or 34, shadow = shadowLayers[name] == true })
			p.CFrame = CFrame.new(p:GetAttribute("Offset"))
			if name == "Livery" then
				p.Color = Color3.fromRGB(236, 238, 242)
				p.Transparency = 1
			end
			p.Parent = visual
			local boom = spec.boom
			if boom and (name == "Boom" or name == "Boom2" or name == "Bucket") then
				-- a joint the game can turn: C0 is the pivot, C1 where the piece sits on it
				local j = Instance.new("Weld")
				j.Name = name .. "Joint"
				j.Part0, j.Part1 = root, p
				j.C0 = inv * CFrame.new(boom.pivot)
				j.C1 = p.CFrame:Inverse() * CFrame.new(boom.pivot)
				j.Parent = root
			else
				weld(root, p)
			end
		end
	end

	-- wheels: a Weld per wheel that the client moves for steering, spin and suspension
	local wh = spec.wheel
	local meshes = wheelMeshes(wh.style, wh.rim)
	local scale = V3(wh.w / REF_W, wh.r / REF_R, wh.r / REF_R)
	local x = wh.x or car.W - wh.w / 2 + (spec.flare or 0.12) * 0.5
	local wheels = Instance.new("Folder")
	wheels.Name = "Wheels"
	wheels.Parent = model
	for _, w in { { "FL", -x, wh.zf }, { "FR", x, wh.zf }, { "RL", -x, wh.zr }, { "RR", x, wh.zr } } do
		local hub = CFrame.new(w[2], car.yc, w[3])
		local turn = w[2] < 0 and CFrame.Angles(0, math.pi, 0) or CFrame.identity
		local tyre = meshes.Tyre:Clone()
		tyre.Name = w[1]
		tyre.Size *= scale
		tyre.CFrame = hub * turn
		tyre.Parent = wheels
		local rim = meshes.Rim:Clone()
		rim.Name = "Rim"
		rim.Size *= scale
		rim.CFrame = hub * turn * CFrame.new(rim:GetAttribute("Offset") * scale)
		rim.Parent = tyre
		weld(tyre, rim)
		local joint = Instance.new("Weld")
		joint.Name = "Wheel" .. w[1]
		joint.Part0, joint.Part1 = root, tyre
		joint.C0 = inv * hub * turn
		joint.Parent = root
		local a = attach(root, "Hub" .. w[1], inv * hub.Position)
		a:SetAttribute("Radius", wh.r)
	end

	-- seats
	local seatInfo = car.seat
	for i, s in { { "DriverSeat", -1 }, { "PassengerSeat", 1 } } do
		local seat = Instance.new(i == 1 and "VehicleSeat" or "Seat")
		seat.Name = s[1]
		seat.Size = V3(1.6, 0.3, 1.6)
		seat.CFrame = CFrame.new(s[2] * seatInfo.x, seatInfo.y, seatInfo.z)
		seat.Transparency = 1
		seat.CanCollide = false
		seat.CanTouch = false
		seat.CanQuery = false
		seat.Massless = true
		seat.Disabled = false
		if i == 1 then
			seat.HeadsUpDisplay = false
			seat.MaxSpeed = 0
			seat.Torque = 0
			seat.TurnSpeed = 0
		end
		seat.Parent = model
		weld(root, seat)
	end

	-- working headlights: one beam per side, plus rear, reverse and underglow lights
	local nose, tail = -car.HL, car.HL
	local hy = math.min(car.sh(nose + 0.9) - 0.35, 3.9)
	local hx = car.half(nose + 0.8) * 0.72
	for _, s in { { "L", -1 }, { "R", 1 } } do
		local a = attach(root, "Head" .. s[1], inv * V3(s[2] * hx, hy, nose + 0.35), V3(s[2] * 0.04, -0.09, -1))
		local beam = Instance.new("SpotLight")
		beam.Name = "Beam"
		beam.Angle = 62
		beam.Range = 60
		beam.Brightness = 4.5
		beam.Color = Color3.fromRGB(236, 243, 255)
		beam.Shadows = false
		beam.Enabled = false
		beam.Face = Enum.NormalId.Front
		beam.Parent = a
		local ty = math.max(car.sh(tail) - 0.6, 1.6)
		attach(root, "Tail" .. s[1], inv * V3(s[2] * car.half(tail) * 0.72, ty, tail), V3(0, 0, 1))
		attach(root, "Smoke" .. s[1], inv * V3(s[2] * (x - 0.1), 0.25, wh.zr + 0.4))
	end
	local tl = attach(root, "TailMid", inv * V3(0, 2.4, tail + 0.5), V3(0, 0, 1))
	local glow = Instance.new("PointLight")
	glow.Name = "TailGlow"
	glow.Color = Color3.fromRGB(255, 40, 30)
	glow.Range = 13
	glow.Brightness = 0.9
	glow.Enabled = false
	glow.Parent = tl
	local under = attach(root, "Underglow", inv * V3(0, 0.35, 0))
	local ul = Instance.new("PointLight")
	ul.Name = "Light"
	ul.Range = 15
	ul.Brightness = 2.2
	ul.Enabled = false
	ul.Parent = under
	attach(root, "Exhaust", inv * V3(car.half(tail) * 0.55, 1.15, tail + 0.2), V3(0, 0, 1))
	attach(root, "Mass", V3(0, -0.35, 0.1))

	-- licence plate you can write on
	local pz = CK.surfaceZ(car, "rear", 0, car.plateY or 2)
	local plate = Instance.new("Part")
	plate.Name = "Plate"
	plate.Size = V3(1.7, 0.6, 0.05)
	plate.CFrame = CFrame.new(0, car.plateY or 2, pz + 0.12)
	plate.Color = Color3.fromRGB(236, 238, 240)
	plate.Material = Enum.Material.SmoothPlastic
	plate.CanCollide, plate.CanTouch, plate.CanQuery, plate.Massless, plate.CastShadow = false, false, false, true, false
	plate.Parent = visual
	weld(root, plate)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Gui"
	gui.Face = Enum.NormalId.Back
	gui.CanvasSize = Vector2.new(340, 120)
	gui.LightInfluence = 1
	gui.MaxDistance = 90
	gui.Parent = plate
	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.BackgroundTransparency = 1
	text.Size = UDim2.new(1, -20, 0.74, 0)
	text.Position = UDim2.fromScale(0.03, 0.22)
	text.FontFace = Font.fromEnum(Enum.Font.Oswald)
	text.TextScaled = true
	text.TextColor3 = Color3.fromRGB(28, 44, 92)
	text.Text = "NEW"
	text.Parent = gui
	local top = Instance.new("Frame")
	top.Name = "Band"
	top.Size = UDim2.fromScale(1, 0.2)
	top.BorderSizePixel = 0
	top.BackgroundColor3 = Color3.fromRGB(0, 94, 60)
	top.Parent = gui

	model:SetAttribute("Tris", tris)
	model:SetAttribute("Length", spec.L)
	model:SetAttribute("HalfWidth", car.W)
	model:SetAttribute("Height", roofY)
	model:SetAttribute("RootY", root.Position.Y)
	model:SetAttribute("WheelR", wh.r)
	model:SetAttribute("HubY", car.yc)
	model:SetAttribute("WheelBase", wh.zr - wh.zf)
	local bar = spec.bar or Specs.patrol[id] and Specs.patrol[id].bar
	if bar then
		model:SetAttribute("LightBar", inv * bar)
	end
	if spec.boom then
		model:SetAttribute("Boom", inv * spec.boom.pivot)
	end

	local assets = ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
	assets.Name = "Assets"
	assets.Parent = ReplicatedStorage
	local cars = assets:FindFirstChild("Cars") or Instance.new("Folder")
	cars.Name = "Cars"
	cars.Parent = assets
	local old = cars:FindFirstChild(id)
	if old then
		old:Destroy()
	end
	model.Parent = cars
	return model
end

return Prefab
