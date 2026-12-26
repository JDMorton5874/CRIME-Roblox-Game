--[[
	KnobKit: the rubber of the off-road tires, one shape for every car. KnobKit.build() puts it into
	ReplicatedStorage.Assets.Knobs. Cars.knobs lays it over the wheels of a car and gives it their size.
]]
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.MeshKit)
local Prefab = require(script.Parent.Prefab)

local V3 = Vector3.new
local KnobKit = {}
local R, W = 1.5, 1.2 -- the wheel it is drawn around, see REF_R and REF_W in Prefab
local ROWS = 17

function KnobKit.build(): string
	local m = Kit.new("Knobs")
	local h = W / 2
	Kit.lathe(m, CFrame.Angles(0, 0, -math.pi / 2), { { R * 0.86, -h * 1.07 }, { R * 0.97, -h * 1.05 }, { R * 1.005, -h * 0.8 }, { R * 1.005, h * 0.8 }, { R * 0.97, h * 1.05 }, { R * 0.86, h * 1.07 } }, 34, 1)
	-- x across the tire, a around it, rad out from the axle
	local function block(x: number, a: number, rad: number, size: Vector3, twist: number, tip: number)
		Kit.box(m, CFrame.Angles(a, 0, 0) * CFrame.new(x, rad, 0) * CFrame.Angles(0, twist, tip), size, nil, 2)
	end
	local step = math.pi * 2 / ROWS
	for i = 0, ROWS - 1 do
		local a = i * step
		for s = -1, 1, 2 do
			local b = a + (s > 0 and step / 2 or 0) -- the two sides take turns
			block(s * h * 0.27, b, R * 1.02, V3(W * 0.3, 0.13, 0.3), s * 0.35, 0)
			block(s * h * 0.8, b + step * 0.22, R * 1.0, V3(W * 0.27, 0.17, 0.27), 0, s * -0.22)
			-- the claws that reach down the side
			block(s * h * 1.06, b + step * 0.22, R * 0.89, V3(0.09, 0.3, 0.2), 0, 0)
		end
	end
	local assets = ReplicatedStorage.Assets
	local old = assets:FindFirstChild("Knobs")
	if old then
		old:Destroy()
	end
	local p = Prefab.mesh(m, "Knobs", { props = { Color = Color3.fromRGB(24, 24, 26), Material = Enum.Material.Rubber }, smooth = 30, name = "Knobs" })
	p:SetAttribute("Offset", nil)
	p:SetAttribute("Fit", p.Size / V3(W * 1.04, R * 2, R * 2)) -- how much bigger than the tire it goes over
	p.Parent = assets
	return #m.t .. " triangles, " .. tostring(p.Size)
end

return KnobKit
