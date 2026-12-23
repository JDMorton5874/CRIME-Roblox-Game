--[[
	GearKit: the things a player holds. Every item is one mesh with its colours baked in.
	The grip sits at the origin and the front points along -Z. Designs are made up, not copies of real products.
]]
local Kit = require(script.Parent.MeshKit)

local V2, V3 = Vector2.new, Vector3.new
local rgb = Color3.fromRGB
local Gear = {}

local black, coal, steel, tan = rgb(28, 29, 33), rgb(44, 46, 52), rgb(120, 126, 134), rgb(150, 128, 96)

local function box(m, x, y, z, sx, sy, sz, color, bevel, rot)
	m.c = color
	Kit.box(m, CFrame.new(x, y, z) * (rot or CFrame.identity), V3(sx, sy, sz), bevel or 0, 1)
end
local function rod(m, x, y, z0, z1, r, color, seg)
	m.c = color
	Kit.cylinder(m, CFrame.new(x, y, (z0 + z1) / 2) * CFrame.Angles(math.pi / 2, 0, 0), r, math.abs(z1 - z0), seg or 10, 0, nil, 2)
end
local function guard(m, y, z, color)
	m.c = color
	Kit.tube(m, { V3(0, y, z), V3(0, y - 0.24, z + 0.02), V3(0, y - 0.3, z + 0.2), V3(0, y - 0.2, z + 0.4) }, 0.035, 5, 3)
	Kit.box(m, CFrame.new(0, y - 0.12, z + 0.2) * CFrame.Angles(math.rad(18), 0, 0), V3(0.05, 0.2, 0.05), 0, 1)
end

function Gear.Pistol(m)
	box(m, 0, 0.46, -0.44, 0.27, 0.32, 1.5, coal, 0.05)
	box(m, 0, 0.26, -0.38, 0.23, 0.18, 1.3, black, 0.03)
	box(m, 0, -0.18, 0.12, 0.25, 0.86, 0.42, black, 0.07, CFrame.Angles(math.rad(12), 0, 0))
	for k = 0, 4 do
		box(m, 0, 0.47, 0.02 + k * 0.065, 0.29, 0.26, 0.025, black)
	end
	rod(m, 0, 0.47, -1.16, -1.22, 0.09, black)
	box(m, 0, 0.65, -1.08, 0.05, 0.08, 0.08, rgb(255, 190, 60))
	box(m, 0, 0.65, 0.2, 0.18, 0.08, 0.08, black)
	guard(m, 0.18, -0.36, black)
end

function Gear.SMG(m)
	box(m, 0, 0.5, -0.5, 0.34, 0.46, 2.2, coal, 0.06)
	box(m, 0, 0.78, -0.5, 0.2, 0.1, 1.9, black)
	for k = 0, 9 do
		box(m, 0, 0.84, -1.36 + k * 0.19, 0.22, 0.05, 0.09, black)
	end
	rod(m, 0, 0.5, -1.6, -2.3, 0.14, black, 12)
	rod(m, 0, 0.5, -2.3, -2.36, 0.17, steel, 12)
	box(m, 0, -0.2, 0.12, 0.26, 0.86, 0.4, black, 0.07, CFrame.Angles(math.rad(14), 0, 0))
	box(m, 0, -0.18, -0.78, 0.2, 1.1, 0.36, black, 0.03, CFrame.Angles(math.rad(-6), 0, 0))
	box(m, 0, 0.16, -1.3, 0.28, 0.24, 0.5, black, 0.05)
	m.c = steel
	for _, x in { -0.13, 0.13 } do
		Kit.tube(m, { V3(x, 0.55, 0.6), V3(x, 0.55, 1.7) }, 0.045, 5, 3)
	end
	box(m, 0, 0.36, 1.74, 0.34, 0.72, 0.1, black, 0.03)
	box(m, 0, 1.02, -0.5, 0.24, 0.3, 0.44, black, 0.05)
	box(m, 0, 1.03, -0.73, 0.16, 0.2, 0.02, rgb(255, 70, 60))
	guard(m, 0.24, -0.36, black)
end

function Gear.Shotgun(m)
	local wood = rgb(134, 82, 48)
	box(m, 0, 0.42, -0.36, 0.34, 0.46, 1.5, coal, 0.06)
	rod(m, 0, 0.56, -1.1, -3.7, 0.11, steel, 10)
	rod(m, 0, 0.33, -1.1, -3.2, 0.1, coal, 10)
	box(m, 0, 0.32, -2.05, 0.32, 0.32, 1, wood, 0.08)
	for k = 0, 5 do
		box(m, 0, 0.32, -2.42 + k * 0.15, 0.34, 0.34, 0.04, rgb(96, 58, 34))
	end
	m.c = wood
	Kit.prism(m, CFrame.Angles(0, math.pi / 2, 0), { V2(-0.3, 0.6), V2(-0.3, 0.2), V2(-0.1, -0.24), V2(-0.42, -0.34), V2(-0.72, 0.05), V2(-2.1, -0.3), V2(-2.1, 0.42) }, 0.3, 5)
	box(m, 0, 0.06, 2.12, 0.32, 0.74, 0.08, black)
	for k = 0, 3 do
		box(m, 0.22, 0.42, -0.72 + k * 0.2, 0.12, 0.34, 0.13, rgb(206, 48, 36), 0.03)
	end
	box(m, 0, 0.7, -3.62, 0.05, 0.08, 0.08, rgb(255, 190, 60))
	guard(m, 0.2, -0.34, black)
end

function Gear.Rifle(m)
	box(m, 0, 0.5, -0.4, 0.32, 0.5, 1.8, black, 0.05)
	box(m, 0, 0.52, -2, 0.34, 0.36, 1.5, tan, 0.06)
	box(m, 0, 0.8, -1.3, 0.18, 0.08, 3, black)
	for k = 0, 13 do
		box(m, 0, 0.85, -2.68 + k * 0.2, 0.2, 0.05, 0.1, black)
	end
	rod(m, 0, 0.52, -2.7, -3.7, 0.075, steel, 8)
	rod(m, 0, 0.52, -3.7, -4, 0.12, black, 8)
	box(m, 0, -0.18, 0.12, 0.25, 0.84, 0.38, tan, 0.07, CFrame.Angles(math.rad(16), 0, 0))
	box(m, 0, -0.12, -0.72, 0.2, 0.62, 0.46, black, 0.03, CFrame.Angles(math.rad(-10), 0, 0))
	box(m, 0, -0.58, -0.84, 0.2, 0.5, 0.46, black, 0.03, CFrame.Angles(math.rad(-22), 0, 0))
	box(m, 0, 0.1, -2.1, 0.2, 0.5, 0.26, black, 0.05, CFrame.Angles(math.rad(-8), 0, 0))
	rod(m, 0, 0.52, 0.5, 1.5, 0.12, black, 8)
	box(m, 0, 0.36, 1.6, 0.26, 0.78, 0.9, tan, 0.06)
	box(m, 0, 0.36, 2.08, 0.28, 0.82, 0.08, black)
	rod(m, 0, 1.12, -0.95, 0.1, 0.17, black, 12)
	rod(m, 0, 1.12, -0.96, -1, 0.14, rgb(90, 200, 255), 12)
	box(m, 0, 0.94, -0.42, 0.16, 0.2, 0.4, black)
	guard(m, 0.24, -0.36, black)
end

function Gear.Taser(m)
	local y = rgb(250, 206, 40)
	box(m, 0, 0.4, -0.32, 0.3, 0.4, 1.1, y, 0.07)
	box(m, 0, 0.4, -1, 0.34, 0.44, 0.36, black, 0.05)
	box(m, 0, 0.4, -1.19, 0.12, 0.3, 0.03, rgb(90, 200, 255))
	box(m, 0, -0.18, 0.08, 0.25, 0.8, 0.4, y, 0.07, CFrame.Angles(math.rad(12), 0, 0))
	box(m, 0, -0.5, 0.17, 0.27, 0.16, 0.42, black, 0.04, CFrame.Angles(math.rad(12), 0, 0))
	guard(m, 0.2, -0.34, black)
end

-- Fire hose nozzle, first-aid case and the cartoon car opener
function Gear.Hose(m)
	local red = rgb(206, 48, 36)
	rod(m, 0, 0.35, 0.6, -0.5, 0.22, red, 12)
	m.c = rgb(236, 190, 60)
	Kit.cylinder(m, CFrame.new(0, 0.35, -0.85) * CFrame.Angles(-math.pi / 2, 0, 0), 0.24, 0.7, 12, 0, 0.36, 2)
	box(m, 0, -0.2, 0.1, 0.22, 0.8, 0.32, black, 0.07)
	box(m, 0, 0.72, 0.1, 0.12, 0.3, 0.5, black, 0.03)
	m.c = rgb(226, 206, 150)
	Kit.tube(m, { V3(0, 0.35, 0.6), V3(0, 0.2, 1.3), V3(0.2, -0.5, 1.8), V3(0.4, -1.4, 1.9) }, 0.19, 8, 3)
end
function Gear.Medkit(m)
	local green, white = rgb(34, 150, 96), rgb(244, 246, 244)
	box(m, 0, -0.9, 0, 1, 1.5, 2, green, 0.14)
	for _, x in { -0.51, 0.51 } do
		box(m, x, -0.9, 0, 0.03, 0.9, 0.28, white)
		box(m, x, -0.9, 0, 0.03, 0.28, 0.9, white)
	end
	m.c = black
	Kit.tube(m, { V3(0, -0.16, -0.45), V3(0, 0.08, -0.3), V3(0, 0.08, 0.3), V3(0, -0.16, 0.45) }, 0.07, 6, 3)
end
function Gear.Clicker(m)
	local pink = rgb(255, 92, 170)
	box(m, 0, 0.1, -0.3, 0.7, 0.34, 1.3, rgb(40, 34, 60), 0.12)
	box(m, 0, 0.29, -0.52, 0.5, 0.05, 0.56, rgb(120, 255, 220))
	m.c = pink
	Kit.cylinder(m, CFrame.new(0, 0.33, 0.06), 0.18, 0.14, 12, 0.03, nil, 2)
	Kit.tube(m, { V3(0.22, 0.2, -0.9), V3(0.22, 0.5, -1.2), V3(0.22, 1, -1.3) }, 0.03, 5, 3)
	Kit.sphere(m, CFrame.new(0.22, 1.05, -1.3), V3(0.1, 0.1, 0.1), 5, 8, 3)
end

-- Shields: the hand holds a bar behind the plate, and the plate covers the body
local function plate(m, w, y0, y1, color, curve)
	m.c = color
	for side = 1, 2 do
		local rows = {}
		for i = 0, 8 do
			local x = -w / 2 + w * i / 8
			local z = -0.95 + (x / (w / 2)) ^ 2 * curve + (side == 2 and 0.12 or 0)
			rows[i + 1] = { V3(x - 0.75, y1, z), V3(x - 0.75, y0, z) }
		end
		Kit.grid(m, rows, 10 + side, side == 1)
	end
	-- rim
	local rim = {}
	for i = 0, 8 do
		local x = -w / 2 + w * i / 8
		table.insert(rim, V3(x - 0.75, y1, -0.9 + (x / (w / 2)) ^ 2 * curve))
	end
	for i = 8, 0, -1 do
		local x = -w / 2 + w * i / 8
		table.insert(rim, V3(x - 0.75, y0, -0.9 + (x / (w / 2)) ^ 2 * curve))
	end
	table.insert(rim, rim[1])
	m.c = black
	Kit.tube(m, rim, 0.09, 6, 14)
	Kit.tube(m, { V3(-0.75, 0.7, -0.75), V3(-0.3, 0.4, -0.2), V3(0, 0.3, 0), V3(0, -0.4, 0), V3(-0.3, -0.5, -0.2), V3(-0.75, -0.8, -0.75) }, 0.09, 6, 15)
end
local function front(m, x, y, sx, sy, color, off)
	box(m, x - 0.75, y, -1.0 - (off or 0), sx, sy, 0.06, color)
end
function Gear.Shield(m)
	plate(m, 3.1, -3.0, 2.3, rgb(38, 52, 92), 0.42)
	front(m, 0, 1.1, 2.1, 0.8, rgb(126, 176, 206))
	front(m, 0, -0.35, 2.2, 0.5, rgb(240, 242, 246))
	front(m, 0, -1.0, 2.2, 0.16, rgb(255, 196, 60))
end
function Gear.HeavyShield(m)
	plate(m, 3.7, -3.4, 2.7, rgb(28, 30, 36), 0.5)
	front(m, 0, 1.5, 1.7, 0.6, rgb(110, 150, 170))
	front(m, 0, 1.5, 2.0, 0.9, rgb(74, 78, 86), -0.03)
	front(m, 0, -0.3, 2.6, 0.5, rgb(232, 60, 48))
	for _, x in { -1.3, 1.3 } do
		for _, y in { -2.7, -1.2, 2.2 } do
			front(m, x, y, 0.22, 0.22, steel, 0.02)
		end
	end
end
-- A car door off some unlucky sedan
function Gear.Door(m)
	local red = rgb(176, 44, 38)
	plate(m, 3.6, -2.6, 0.7, red, 0.16)
	m.c = black
	Kit.tube(m, { V3(-2.5, 0.7, -0.8), V3(-1.9, 2.3, -0.75), V3(0.9, 2.3, -0.75), V3(1.05, 0.7, -0.8) }, 0.11, 6, 16)
	box(m, -0.5, 1.5, -0.8, 2.6, 1.5, 0.05, rgb(70, 92, 108))
	front(m, 1.1, 0.1, 0.6, 0.16, black, 0.06)
	front(m, 0, -1.5, 3.4, 0.16, rgb(214, 218, 224), 0.03)
	front(m, -0.6, -0.6, 0.9, 0.7, rgb(150, 34, 30), 0.0)
	box(m, -2.7, 0.9, -1.2, 0.5, 0.36, 0.3, red, 0.1)
end
function Gear.Spikes(m)
	box(m, 0, 0, -0.2, 0.9, 0.5, 2.2, rgb(34, 36, 40), 0.06)
	for k = 0, 5 do
		m.c = rgb(206, 210, 216)
		Kit.cylinder(m, CFrame.new(0, 0.42, -1.1 + k * 0.36), 0.08, 0.4, 5, 0, 0.01, 3)
	end
	box(m, 0, -0.3, -0.2, 0.96, 0.14, 2.26, rgb(250, 190, 40))
end
function Gear.Smoke(m)
	m.c = rgb(86, 96, 78)
	Kit.cylinder(m, CFrame.new(0, 0.1, -0.1), 0.32, 1.3, 14, 0.05, nil, 2)
	m.c = rgb(236, 238, 240)
	Kit.cylinder(m, CFrame.new(0, 0.1, -0.1), 0.33, 0.24, 14, 0, nil, 3)
	m.c = steel
	Kit.cylinder(m, CFrame.new(0, 0.86, -0.1), 0.16, 0.24, 10, 0, nil, 3)
	box(m, 0, 0.7, 0.2, 0.12, 0.7, 0.05, steel)
end
function Gear.Flare(m)
	m.c = rgb(214, 44, 38)
	Kit.cylinder(m, CFrame.new(0, 0.3, -0.1), 0.15, 1.7, 10, 0.03, nil, 2)
	m.c = rgb(255, 214, 120)
	Kit.cylinder(m, CFrame.new(0, 1.24, -0.1), 0.13, 0.2, 10, 0, 0.06, 3)
	m.c = rgb(240, 240, 236)
	Kit.cylinder(m, CFrame.new(0, 0.3, -0.1), 0.156, 0.4, 10, 0, nil, 3)
end
function Gear.Toolkit(m)
	local y = rgb(246, 176, 36)
	box(m, 0, -0.95, 0, 1.1, 1.1, 2.4, y, 0.1)
	box(m, 0, -0.45, 0, 1.16, 0.14, 2.46, black)
	for _, z in { -0.7, 0.7 } do
		box(m, 0.57, -0.55, z, 0.06, 0.34, 0.26, steel)
		box(m, -0.57, -0.55, z, 0.06, 0.34, 0.26, steel)
	end
	m.c = black
	Kit.tube(m, { V3(0, -0.4, -0.55), V3(0, 0.05, -0.4), V3(0, 0.05, 0.4), V3(0, -0.4, 0.55) }, 0.08, 6, 3)
end
function Gear.Cones(m)
	for k = 0, 2 do
		m.c = rgb(255, 106, 30)
		Kit.cylinder(m, CFrame.new(0, -0.6 + k * 0.32, -0.5), 0.5, 1.3, 12, 0, 0.1, 2)
	end
	m.c = rgb(244, 244, 240)
	Kit.cylinder(m, CFrame.new(0, 0.14, -0.5), 0.34, 0.24, 12, 0, 0.27, 3)
	box(m, 0, -1.26, -0.5, 1.4, 0.12, 1.4, rgb(255, 106, 30), 0.03)
end
function Gear.Marksman(m)
	box(m, 0, 0.5, -0.5, 0.3, 0.44, 2.2, rgb(52, 58, 48), 0.06)
	rod(m, 0, 0.56, -1.5, -4.7, 0.1, black, 10)
	rod(m, 0, 0.56, -4.7, -5.2, 0.17, black, 10)
	box(m, 0, 0.36, -1.9, 0.34, 0.34, 1.8, rgb(66, 74, 58), 0.08)
	box(m, 0, -0.16, 0.14, 0.25, 0.84, 0.38, black, 0.07, CFrame.Angles(math.rad(16), 0, 0))
	box(m, 0, 0.0, -0.9, 0.2, 0.6, 0.6, black, 0.03)
	m.c = rgb(66, 74, 58)
	Kit.prism(m, CFrame.Angles(0, math.pi / 2, 0), { V2(-0.5, 0.7), V2(-0.5, 0.3), V2(-2.2, -0.3), V2(-2.4, -0.3), V2(-2.4, 0.66) }, 0.28, 5)
	rod(m, 0, 1.06, 0.4, -1.5, 0.16, black, 12)
	rod(m, 0, 1.06, -1.5, -1.8, 0.23, black, 12)
	rod(m, 0, 1.06, -1.8, -1.82, 0.19, rgb(120, 210, 255), 12)
	for _, z in { -0.1, -1.1 } do
		box(m, 0, 0.84, z, 0.14, 0.24, 0.16, steel)
	end
	m.c = black
	for _, x in { -1, 1 } do
		Kit.tube(m, { V3(0, 0.24, -2.7), V3(x * 0.5, -0.9, -2.9) }, 0.05, 5, 3)
	end
	guard(m, 0.24, -0.36, black)
end

-- where the muzzle of each new thing sits
Gear.muzzles = { Marksman = V3(0, 0.56, -5.2), Shield = V3(-0.75, 0, -1.2), HeavyShield = V3(-0.75, 0, -1.2), Door = V3(-0.75, 0, -1.2), Spikes = V3(0, 0, -1.4), Smoke = V3(0, 0.9, -0.1), Flare = V3(0, 1.36, -0.1), Toolkit = V3(0, -0.5, -1.2), Cones = V3(0, 0, -1) }

-- Puts one item into Assets.Gear, ready to be handed out as a Tool
function Gear.export(id: string)
	local Prefab = require(script.Parent.Prefab)
	local assets = game:GetService("ReplicatedStorage").Assets.Gear
	local m = Kit.new(id)
	Gear[id](m)
	local shape = Prefab.mesh(m, "Gear " .. id, { smooth = 40, name = "Shape", props = { Color = Color3.new(1, 1, 1), Material = Enum.Material.SmoothPlastic } })
	local old = assets:FindFirstChild(id)
	if old then
		old:Destroy()
	end
	local model = Instance.new("Model")
	model.Name = id
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = V3(0.3, 0.8, 0.4)
	handle.Transparency = 1
	handle.CanCollide, handle.CanTouch, handle.CanQuery, handle.Massless = false, false, false, true
	handle.CFrame = CFrame.identity
	handle.Parent = model
	shape.CFrame = CFrame.new(shape:GetAttribute("Offset"))
	shape.Parent = model
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = handle, shape
	w.Parent = shape
	local at = Instance.new("Attachment")
	at.Name = "Muzzle"
	at.Position = Gear.muzzles[id]
	at.Parent = handle
	model.PrimaryPart = handle
	model.Parent = assets
	return #m.t
end

return Gear
