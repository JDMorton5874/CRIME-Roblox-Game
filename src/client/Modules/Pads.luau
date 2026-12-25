--[[
	Pads: the places that open a window once you stand on them: dealers, paint, guns, clocking in and gear.
	Each is a box painted on the floor with a picture of what you get there, turned so that you can read it from where you
	are, with a light that runs around its edge. A small sign hangs over it until you are close.
]]
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Hud = require(script.Parent.Hud)
local Menus = require(script.Parent.Menus)
local State = require(script.Parent.State)
local Ui = require(script.Parent.Ui)

local new, C = Ui.new, Ui.color
local open = Hud.open
local me = Players.LocalPlayer
local WHITE = Color3.new(1, 1, 1)
local Pads = {}

local kinds = {
	DealerPad = { "BUY A CAR", "Key" }, TunePad = { "PAINT AND TUNE", "Mechanic" }, GunPad = { "GUNS", "Target" }, TeamPad = { "CLOCK IN", "Teams" }, GearPad = { "GEAR", "Kit" },
}
local SEEN = 170 -- studs
local DOT = 20 -- pixels in a stud

type Pad = { part: BasePart, kind: string, w: number, h: number, turn: number, box: Frame, icon: ImageLabel, text: TextLabel, list: UIListLayout, light: UIGradient, sign: BillboardGui, over: TextLabel }
local pads: { [BasePart]: Pad } = {}

-- picture and word: next to each other on a wide pad, below each other on the rest
local function arrange(q: Pad)
	local w, h = q.w, q.h
	if q.turn % 2 == 1 then
		w, h = h, w
	end
	q.box.Size, q.box.Rotation = UDim2.fromOffset(w, h), q.turn * 90
	local wide = w > h * 1.7
	local pic = math.floor(wide and h * 0.68 or math.min(w * 0.56, h * 0.5))
	local room = wide and w * 0.86 - pic or w * 0.84
	q.icon.Size = UDim2.fromOffset(pic, pic)
	q.text.TextSize = math.floor(math.min(h * (wide and 0.36 or 0.2), room / (#q.text.Text * 0.74), 100))
	q.list.FillDirection = wide and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical
end

local function name(q: Pad)
	local team = q.part:GetAttribute("Team")
	local text = q.kind == "TeamPad" and State.team() == team and "GET A RIDE" or kinds[q.kind][1]
	if q.text.Text ~= text then
		q.text.Text, q.over.Text = text, text
		arrange(q)
	end
end

local function dress(part: BasePart, kind: string)
	if pads[part] then
		return
	end
	local icon = kind == "TeamPad" and part:GetAttribute("Team") == "Rescue" and "Engine" or kinds[kind][2]
	local color = part.Color
	part.Transparency = 1
	local face = new("SurfaceGui", { Name = "Pad", Adornee = part, Face = Enum.NormalId.Top, SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud, PixelsPerStud = DOT, LightInfluence = 0, Brightness = 1.5, MaxDistance = SEEN, ResetOnSpawn = false, Parent = me.PlayerGui })
	local light = new("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.4, 0.45), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.6, 0.45), NumberSequenceKeypoint.new(1, 0.45) }) })
	local edge = Ui.stroke(color, 8)
	light.Parent = edge
	new("Frame", { BackgroundColor3 = color, BackgroundTransparency = 0.76, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -16, 1, -16), Parent = face }, { Ui.corner(20), edge })
	new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, -42, 1, -42), Parent = face }, { Ui.corner(10), Ui.stroke(color:Lerp(WHITE, 0.55), 2, 0.45) })
	local list = Ui.list(6, false, { HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center })
	local box = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Parent = face }, { list })
	local sign, over = Ui.floating(part, kinds[kind][1], WHITE, 10, 1.7, 5.4, SEEN, icon)
	local q: Pad = {
		part = part, kind = kind, w = part.Size.Z * DOT, h = part.Size.X * DOT, turn = 0, box = box, list = list, light = light, sign = sign, over = over,
		icon = Ui.icon(icon, 60, { LayoutOrder = 1, Parent = box }),
		text = Ui.label(kinds[kind][1], 30, { FontFace = Ui.title, Edge = true, AutomaticSize = Enum.AutomaticSize.XY, Size = UDim2.fromOffset(0, 0), LayoutOrder = 2, Parent = box }),
	}
	pads[part] = q
	arrange(q)
	name(q)
	part.Destroying:Connect(function()
		pads[part] = nil
		face:Destroy()
		sign:Destroy()
	end)
end

-- the writing faces the one who looks at it, in quarter turns
local function look()
	local cam = workspace.CurrentCamera
	local eye, ahead = cam.CFrame.Position, cam.CFrame.LookVector
	local pos = State.position() or eye
	for part, q in pads do
		local far = (part.Position - eye).Magnitude
		if far < SEEN + 20 then
			local d = part.CFrame:VectorToObjectSpace(ahead)
			local a = math.deg(math.atan2(d.X, -d.Z)) + 90 -- up on this face is where -X is
			local off = (a - q.turn * 90 + 540) % 360 - 180
			if math.abs(off) > 56 then
				q.turn = math.round(a / 90) % 4
				arrange(q)
			end
			q.sign.Enabled = (part.Position - pos).Magnitude > math.max(part.Size.X, part.Size.Z) / 2 + 9 and not Ui.isOpen()
		end
	end
end

-- -------------------------------------------------------- stepping on

local function on(part: BasePart, pos: Vector3): boolean
	local p = part.CFrame:PointToObjectSpace(pos)
	return math.abs(p.X) < part.Size.X / 2 + 1 and math.abs(p.Z) < part.Size.Z / 2 + 1 and math.abs(p.Y) < 9
end

local function step(q: Pad)
	local team = q.part:GetAttribute("Team")
	if q.kind == "DealerPad" then
		Menus.dealer(q.part:GetAttribute("Dealer"))
	elseif q.kind == "TunePad" then
		local uid = State.driving and State.driving:GetAttribute("Uid") or State.data.current
		if uid and State.data.cars[uid] then
			Menus.paint(uid)
		end
	elseif q.kind == "GunPad" then
		Menus.guns()
	elseif q.kind == "TeamPad" then
		if State.team() == team then
			open.cars()
		else
			open.team()
		end
	elseif State.team() ~= team then
		Hud.toast("Staff only.")
	else
		Hud.toast("Your gear is in your bag. New gear unlocks with your level.")
	end
end

local function watch()
	local inside: Pad? = nil
	while true do
		task.wait(0.25)
		look()
		local pos = State.position()
		if pos and State.ready then
			local found = nil
			for part, q in pads do
				if on(part, pos) then
					found = q
				end
			end
			if found and found ~= inside and not Ui.isOpen() and State.heat() == 0 then
				step(found)
			end
			inside = found
		end
	end
end

function Pads.start()
	for kind in kinds do
		for _, p in CollectionService:GetTagged(kind) do
			dress(p, kind)
		end
		CollectionService:GetInstanceAddedSignal(kind):Connect(function(p)
			dress(p, kind)
		end)
	end
	State.on("team", function()
		for _, q in pads do
			name(q)
		end
	end)
	RunService.PreRender:Connect(function()
		local r = os.clock() * 80 % 360
		for _, q in pads do
			q.light.Rotation = r
		end
	end)
	task.spawn(watch)
end

return Pads
