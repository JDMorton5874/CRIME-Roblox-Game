--[[
	Belt: what you carry, along the bottom of the screen. Replaces Roblox's own item bar, so nothing sits on top of
	anything. Every slot shows the real 3D item and what it has left: rounds, seconds to wait, or how much a shield can
	still take. In a car only the things that work from a car are there.
]]
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Gear = require(ReplicatedStorage.Shared.Gear)
local Audio = require(script.Parent.Audio)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local new, C = Ui.new, Ui.color
local rgb = Color3.fromRGB
local V3 = Vector3.new
local me = Players.LocalPlayer
local Belt = {}

local SLOT, GAP = 68, 9
local row: Frame
local slots: { [string]: any } = {} -- by gear id
local shown: { string } = {} -- ids in the order on screen

local function tools(): { [string]: Tool }
	local t = {}
	for _, holder in { me:FindFirstChildOfClass("Backpack"), me.Character } do
		for _, c in holder and holder:GetChildren() or {} do
			local id = c:IsA("Tool") and c:GetAttribute("Gear")
			if id then
				t[id] = c
			end
		end
	end
	return t
end
local function human(): Humanoid?
	local h = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
	return h and h.Health > 0 and h or nil
end

-- the item itself, seen from the side
local function picture(id: string, parent: Instance)
	local src = ReplicatedStorage.Assets.Gear:FindFirstChild(id)
	if not src then
		return
	end
	local v = new("ViewportFrame", { Size = UDim2.new(1, -8, 1, -22), Position = UDim2.fromOffset(4, 4), Ambient = rgb(200, 204, 214), LightColor = rgb(255, 250, 240), LightDirection = V3(-0.6, -1, -0.4), Parent = parent })
	local m = src:Clone()
	m:PivotTo(CFrame.new())
	m.Parent = v
	local cf, size = m:GetBoundingBox()
	local cam = new("Camera", { FieldOfView = 20, Parent = v })
	local shield = Gear.list[id].kind == "shield"
	local side = shield and V3(0.5, 0.15, -1) or V3(1, 0.3, -0.45)
	local wide = math.max(size.Z, size.Y * 1.25, shield and size.Y * 1.1 or 0)
	cam.CFrame = CFrame.lookAt(cf.Position + side.Unit * wide * 3.15, cf.Position)
	v.CurrentCamera = cam
end

function Belt.toggle(id: string)
	local tool, hum = tools()[id], human()
	if not tool or not hum or Ui.isOpen() then
		return
	end
	if tool.Parent == me.Character then
		hum:UnequipTools()
	else
		hum:EquipTool(tool)
	end
	Audio.play("click", 0.7, 0.9)
end

-- dir is 1 or -1. Goes through the slots and past the last one to empty hands
function Belt.cycle(dir: number)
	local at = 0
	for i, id in shown do
		if slots[id].held then
			at = i
		end
	end
	local to = (at + dir) % (#shown + 1)
	if to == 0 then
		local hum = human()
		if hum then
			hum:UnequipTools()
		end
	else
		Belt.toggle(shown[to])
	end
end

local function slot(id: string): any
	local info = Gear.list[id]
	local b = new("TextButton", { Name = id, Text = "", AutoButtonColor = false, BackgroundColor3 = rgb(255, 255, 255), Size = UDim2.fromOffset(SLOT, SLOT), Parent = row }, { Ui.corner(16), Ui.shade() })
	local ring = Ui.stroke(C.line, 2, 0.35)
	ring.Parent = b
	local glow = Ui.glow(C.amber, 16, 1)
	glow.Parent = b
	picture(id, b)
	local key = Ui.label("", 12, { Name = "Key", FontFace = Ui.head, TextColor3 = C.dim, Edge = true, Position = UDim2.fromOffset(7, 3), Size = UDim2.fromOffset(18, 16), ZIndex = 3, Parent = b })
	local text = Ui.label("", 13, { FontFace = Ui.head, Edge = true, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.new(0, 0, 1, -20), Size = UDim2.new(1, 0, 0, 16), ZIndex = 3, Parent = b })
	-- fills up while something gets ready again
	local wait = new("Frame", { BackgroundColor3 = rgb(0, 0, 0), BackgroundTransparency = 0.45, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), ZIndex = 2, Parent = b }, { Ui.corner(16) })
	b.Activated:Connect(function()
		Belt.toggle(id)
	end)
	local name = Ui.label(info.name, 14, { FontFace = Ui.head, Edge = true, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.new(0.5, -80, 0, -22), Size = UDim2.fromOffset(160, 18), Visible = false, Parent = b })
	b.MouseEnter:Connect(function()
		name.Visible = true
	end)
	b.MouseLeave:Connect(function()
		name.Visible = slots[id] ~= nil and slots[id].held == true
	end)
	return { button = b, ring = ring, glow = glow, key = key, text = text, wait = wait, name = name, held = false }
end

local function redraw()
	local have = tools()
	local driving = State.driving ~= nil
	local touch = Ui.isTouch()
	shown = {}
	for _, id in Gear.order do
		if have[id] and (not driving or Gear.list[id].car) then
			table.insert(shown, id)
		end
	end
	for id, s in slots do
		if not table.find(shown, id) then
			s.button:Destroy()
			slots[id] = nil
		end
	end
	for i, id in shown do
		slots[id] = slots[id] or slot(id)
		slots[id].button.LayoutOrder = i
		slots[id].key.Text = i <= 10 and tostring(i % 10) or ""
		slots[id].key.Visible = not touch
	end
end

local function update()
	local have = tools()
	local now = workspace:GetServerTimeNow()
	for id, s in slots do
		local tool, info = have[id], Gear.list[id]
		if tool then
			local held = tool.Parent == me.Character
			if held ~= s.held then
				s.held = held
				s.ring.Color = held and C.amber or C.line
				s.ring.Thickness = held and 3 or 2
				s.ring.Transparency = held and 0 or 0.35
				if s.glow:IsA("UIBase") then
					s.glow.Transparency = held and 0.35 or 1
				end
				s.name.Visible = held
			end
			local text, color, wait = "", C.text, 0
			if info.kind == "gun" then
				local n = tool:GetAttribute("Ammo") or 0
				text, color = tostring(n), n == 0 and C.red or C.text
			elseif info.kind == "shield" then
				local part = (tool:GetAttribute("Hp") or info.hp) / info.hp
				text, color = math.floor(part * 100 + 0.5) .. "%", part > 0.5 and C.good or part > 0.2 and C.amber or C.red
			elseif info.kind == "drop" then
				local left = (tool:GetAttribute("ReadyAt") or 0) - now
				if left > 0 then
					text, color, wait = math.ceil(left) .. "s", C.dim, math.clamp(left / info.wait, 0, 1)
				end
			end
			s.text.Text, s.text.TextColor3 = text, color
			s.wait.Size = UDim2.fromScale(1, wait)
		end
	end
end

local function place()
	if Ui.isTouch() then
		-- phones: next to the phone button at the top, away from the thumbs
		row.AnchorPoint, row.Position = Vector2.new(1, 0), UDim2.new(1, -88, 0, 58)
		row.UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	else
		-- the phone stands next to the dashboard while driving, so the belt goes to the middle of what is left
		row.AnchorPoint, row.Position = Vector2.new(0.5, 1), UDim2.new(0.5, State.driving and -170 or 0, 1, -18)
		row.UIListLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	end
	redraw()
end

function Belt.start()
	-- Roblox's bar goes. It can take a moment until the core scripts listen
	task.spawn(function()
		for _ = 1, 20 do
			if pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false) then
				break
			end
			task.wait(0.5)
		end
	end)
	local gui = Ui.screen("Belt", 6)
	State.on("film", function(on)
		gui.Enabled = not on
	end)
	row = new("Frame", { Name = "Belt", Size = UDim2.fromOffset(10 * (SLOT + GAP), SLOT), Parent = gui }, { Ui.list(GAP, true) })
	place()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)
	State.on("driving", place)

	local soon = false
	local function later()
		if not soon then
			soon = true
			task.defer(function()
				soon = false
				redraw()
			end)
		end
	end
	local function watch(holder: Instance?)
		if holder then
			holder.ChildAdded:Connect(later)
			holder.ChildRemoved:Connect(later)
			later()
		end
	end
	me.ChildAdded:Connect(function(c)
		if c:IsA("Backpack") then
			watch(c)
		end
	end)
	watch(me:FindFirstChildOfClass("Backpack"))
	me.CharacterAdded:Connect(watch)
	watch(me.Character)

	local keys = { One = 1, Two = 2, Three = 3, Four = 4, Five = 5, Six = 6, Seven = 7, Eight = 8, Nine = 9, Zero = 10 }
	UserInputService.InputBegan:Connect(function(i, used)
		if used or UserInputService:GetFocusedTextBox() then
			return
		end
		local n = keys[i.KeyCode.Name]
		if n and shown[n] then
			Belt.toggle(shown[n])
		elseif i.KeyCode == Enum.KeyCode.ButtonL1 and GuiService.SelectedObject == nil then
			Belt.cycle(1)
		end
	end)
	RunService.PreRender:Connect(update)
end

return Belt
