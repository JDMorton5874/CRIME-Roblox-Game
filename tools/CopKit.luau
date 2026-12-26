--[[
	CopKit: the officers of the county. A normal Roblox body with uniform pictures of our own, and the things on it
	modelled in Blender (tools/blender/officer.py): cap, helmet, vest, belt, hair, sunglasses.
	CopKit.build() puts bodies and clothes into ReplicatedStorage.Assets.Police. The service Officers dresses them.
	CopKit.meshes(folder) uploads the shapes again after a change in Blender. It prints the lines for the table below.
]]
local AssetService = game:GetService("AssetService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.MeshKit)
local Prefab = require(script.Parent.Prefab)

local V3 = Vector3.new
local CopKit = {}
local SCALE = 4 -- how much bigger the shapes were written

-- mesh, size and middle of every shape, in studs
CopKit.shapes = {
}
-- body parts made by Roblox. The head is the one most new avatars have
local bodies = {
	Man = { Torso = 86500008, RightArm = 86500036, LeftArm = 86500054, LeftLeg = 86500064, RightLeg = 86500078 },
	Woman = { Torso = 86499666, RightArm = 86499698, LeftArm = 86499716, LeftLeg = 86499753, RightLeg = 86499793 },
}
local HEAD = 10638267973

local ABC = {}
do
	local n = 0
	for c = 33, 126 do
		if c ~= 34 and c ~= 92 and c ~= 93 then
			ABC[c] = n
			n += 1
		end
	end
end

function CopKit.meshes(data: Folder): string
	local all = {}
	for _, v in data:GetChildren() do
		local name, kind, i = v.Name:match("^(%w+)%.(%a)%.(%d+)$")
		all[name] = all[name] or { c = {}, v = {}, t = {} }
		all[name][kind][tonumber(i)] = v.Value
	end
	local out = {}
	for name, q in all do
		local paints, pts, tris = {}, table.concat(q.v), table.concat(q.t)
		for hex in q.c[1]:gmatch("%x+") do
			table.insert(paints, Color3.fromHex(hex))
		end
		local function num(s: string, i: number): number
			local a, b = s:byte(i, i + 1)
			return ABC[a] * 91 + ABC[b]
		end
		local m = Kit.new(name)
		for i = 1, #pts, 6 do
			Kit.vert(m, V3(num(pts, i) - 4000, num(pts, i + 2) - 4000, num(pts, i + 4) - 4000) / 100)
		end
		for i = 1, #tris, 7 do
			m.c = paints[ABC[tris:byte(i + 6)]]
			Kit.tri(m, num(tris, i), num(tris, i + 2), num(tris, i + 4), 1)
		end
		task.wait()
		local p = Prefab.mesh(m, "Cop " .. name, { smooth = 38, name = name })
		local s, o = p.Size / SCALE, p:GetAttribute("Offset") / SCALE
		table.insert(out, string.format('\t%s = { "%s", V3(%.4f, %.4f, %.4f), V3(%.4f, %.4f, %.4f) },', name, p.MeshId:match("%d+") or p.MeshId, s.X, s.Y, s.Z, o.X, o.Y, o.Z))
		task.wait()
	end
	table.sort(out)
	return table.concat(out, "\n")
end

function CopKit.build(): string
	local assets = ReplicatedStorage.Assets
	local old = assets:FindFirstChild("Police")
	if old then
		old:Destroy()
	end
	local f = Instance.new("Folder")
	f.Name = "Police"
	for name, parts in bodies do
		local d = Instance.new("HumanoidDescription")
		for k, id in parts do
			(d :: any)[k] = id
		end
		d.Head = HEAD
		d.HeightScale, d.WidthScale, d.DepthScale, d.HeadScale, d.BodyTypeScale, d.ProportionScale = 1, 1, 1, 1, 0, 0
		local m = Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15)
		m.Name = name
		for _, x in m:GetDescendants() do
			if x:IsA("LuaSourceContainer") then
				x:Destroy()
			elseif x:IsA("BasePart") then
				x.CollisionGroup = "Default"
			end
		end
		m.Parent = f
	end
	local wear = Instance.new("Folder")
	wear.Name = "Wear"
	for name, q in CopKit.shapes do
		local p = AssetService:CreateMeshPartAsync(Content.fromUri("rbxassetid://" .. q[1]), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Automatic })
		p.Name, p.Size = name, q[2]
		p:SetAttribute("Offset", q[3])
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, false, false, false, true
		p.Material = Enum.Material.SmoothPlastic
		p.Color = Color3.new(1, 1, 1)
		p.Parent = wear
	end
	wear.Parent = f
	f.Parent = assets
	return #f:GetDescendants() .. " things"
end

return CopKit
