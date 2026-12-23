--[[
	Sky: the look of the day. Colours, street lamps, lit windows, traffic lights and the big things that turn.
	The server only sets the clock. Everything else happens here, on each device.
]]
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Util = require(ReplicatedStorage.Shared.Util)

local V3 = Vector3.new
local rgb = Color3.fromRGB
local NEON, PLAIN = Enum.Material.Neon, Enum.Material.SmoothPlastic
local Sky = {}

-- ------------------------------------------------------------ colours

-- the air stays close to grey at low sun: a warm air colour turns far towers bright cyan
local night = { light = 1.6, out = rgb(104, 116, 158), inside = rgb(84, 86, 100), tint = rgb(220, 228, 255), air = rgb(52, 64, 108), decay = rgb(26, 34, 62), haze = 0, glare = 0, thick = 0.26, expose = 0.5, cloud = rgb(80, 92, 130), bloom = 0.8 }
local dawn = { light = 2, out = rgb(164, 148, 150), inside = rgb(92, 88, 92), tint = rgb(255, 238, 224), air = rgb(206, 198, 200), decay = rgb(118, 112, 126), haze = 0.4, glare = 0, thick = 0.3, expose = 0.35, cloud = rgb(255, 214, 196), bloom = 0.55 }
local day = { light = 2.35, out = rgb(116, 122, 138), inside = rgb(88, 88, 92), tint = rgb(255, 251, 244), air = rgb(190, 208, 230), decay = rgb(98, 120, 152), haze = 0.9, glare = 0.12, thick = 0.28, expose = 0, cloud = rgb(255, 255, 255), bloom = 0.4 }
local dusk = { light = 2.2, out = rgb(176, 150, 146), inside = rgb(94, 86, 88), tint = rgb(255, 234, 212), air = rgb(204, 196, 196), decay = rgb(122, 108, 118), haze = 0.4, glare = 0, thick = 0.3, expose = 0.4, cloud = rgb(255, 200, 168), bloom = 0.6 }
local keys = { { 0, night }, { 5.1, night }, { 6.4, dawn }, { 8, day }, { 15.8, day }, { 17.7, dusk }, { 19, night }, { 24, night } }

function Sky.mood(clock: number): any
	for i = 1, #keys - 1 do
		local a, b = keys[i], keys[i + 1]
		if clock <= b[1] then
			local t = math.clamp((clock - a[1]) / (b[1] - a[1]), 0, 1)
			t = t * t * (3 - 2 * t)
			local out = {}
			for k, v in a[2] do
				local w = (b[2] :: any)[k]
				out[k] = typeof(v) == "Color3" and v:Lerp(w, t) or v + (w - v) * t
			end
			return out
		end
	end
	return table.clone(night)
end

-- 0 by day, 1 at night
function Sky.dark(clock: number): number
	if clock < 12 then
		return 1 - math.clamp((clock - 5.7) / 0.9, 0, 1)
	end
	return math.clamp((clock - 17.7) / 0.9, 0, 1)
end

local lit: { MaterialVariant } = {}
function Sky.apply(clock: number)
	local m = Sky.mood(clock)
	Lighting.Brightness = m.light
	Lighting.OutdoorAmbient = m.out
	Lighting.Ambient = m.inside
	Lighting.ExposureCompensation = m.expose
	local air = Lighting:FindFirstChildOfClass("Atmosphere")
	if air then
		air.Color, air.Decay, air.Haze, air.Glare, air.Density = m.air, m.decay, m.haze, m.glare, m.thick
	end
	local grade = Lighting:FindFirstChild("Grade")
	if grade then
		grade.TintColor = m.tint
	end
	local bloom = Lighting:FindFirstChild("Bloom")
	if bloom then
		bloom.Intensity = m.bloom
	end
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then
		clouds.Color = m.cloud
	end
	-- windows light up in the evening
	local d = Sky.dark(clock)
	if #lit == 0 then
		for _, v in MaterialService:GetChildren() do
			if v:IsA("MaterialVariant") and (v.Name:match("^Facade") or v.Name == "ShopGlass") then
				table.insert(lit, v)
			end
		end
	end
	for _, v in lit do
		local want = v.Name == "ShopGlass" and 0.5 + 1.7 * d or 2.2 * d
		if math.abs(v.EmissiveStrength - want) > 0.02 then
			v.EmissiveStrength = want
		end
	end
end

-- -------------------------------------------------------------- lamps

local lampsOn: boolean? = nil
local glow = {} -- neon colour of a part before it was switched off

local function part(p: BasePart, on: boolean, off: number)
	if not glow[p] then
		glow[p] = p.Color
	end
	p.Material = on and NEON or PLAIN
	p.Color = on and glow[p] or glow[p]:Lerp(rgb(70, 72, 78), off)
end
local switches: { [string]: (any, boolean) -> () } = {
	NightLight = function(l, on)
		l.Enabled = on
	end,
	LampGlass = function(p, on)
		part(p, on, 0.1)
	end,
	NightNeon = function(p, on)
		part(p, on, 0.45)
	end,
}

local function switchAll(on: boolean)
	lampsOn = on
	for tag, fn in switches do
		task.spawn(function()
			for i, o in CollectionService:GetTagged(tag) do
				if lampsOn ~= on then
					return
				end
				fn(o, on)
				if i % 24 == 0 then
					task.wait() -- the city lights up street by street
				end
			end
		end)
	end
end

-- ----------------------------------------------------------- signals

local bulbColor = { rgb(255, 58, 48), rgb(255, 176, 40), rgb(60, 255, 120) }
local bulbIndex = { red = 1, amber = 2, green = 3 }
local shown = { NS = 0, EW = 0 }

local broken: { [Instance]: boolean } = {} -- stoplights that need County Works: they only flash red
local function bulb(p: BasePart)
	local i = p:GetAttribute("Bulb")
	local on = shown[p:GetAttribute("Axis") or "NS"] == i
	if broken[p.Parent :: Instance] then
		on = i == 1 and os.clock() % 1.1 < 0.55
	end
	p.Material = on and NEON or PLAIN
	p.Color = on and bulbColor[i] or bulbColor[i]:Lerp(rgb(14, 15, 18), 0.8)
end
local function signals()
	local now = workspace:GetServerTimeNow()
	local changed = false
	for _, axis in { "NS", "EW" } do
		local i = bulbIndex[Util.signal(axis, now)]
		if shown[axis] ~= i then
			shown[axis] = i
			changed = true
		end
	end
	if changed then
		for _, p in CollectionService:GetTagged("SignalBulb") do
			bulb(p)
		end
	end
end

local function brokenSignals()
	local f = workspace.Map:FindFirstChild("Signals")
	for _, m in f and f:GetChildren() or {} do
		local out = m:GetAttribute("Broken") == true
		if out or broken[m] then
			broken[m] = out or nil
			for _, p in m:GetChildren() do
				if p:GetAttribute("Bulb") then
					bulb(p)
				end
			end
		end
	end
end

-- The start lights at the drag strip follow the countdown: { race at time } set by the race code
Sky.dragStart = nil :: number?
local function dragLights()
	local left = Sky.dragStart and Sky.dragStart - workspace:GetServerTimeNow() or nil
	if left and left < -4 then
		Sky.dragStart = nil
	end
	for _, p in CollectionService:GetTagged("DragBulb") do
		local i = p:GetAttribute("Order")
		local on = left ~= nil and (i == 4 and left <= 0 or i < 4 and left <= 4 - i and left > 0)
		local c = i == 4 and rgb(60, 255, 110) or rgb(255, 176, 40)
		p.Material = on and NEON or PLAIN
		p.Color = on and c or c:Lerp(rgb(14, 15, 18), 0.8)
	end
end

-- ----------------------------------------------------- moving scenery

local wheels: { [Instance]: any } = {}
local function wheelOf(model: Model): any
	local hub = model:GetAttribute("Hub")
	if not hub then
		return nil
	end
	local w = { hub = hub, parts = {}, base = {}, hang = {} }
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			table.insert(w.parts, p)
			local angle = p:GetAttribute("Angle")
			if p.Name == "Cabin" then
				w.hang[p] = { math.rad(angle), p:GetAttribute("Offset") }
			else
				w.base[p] = hub:ToObjectSpace(p.CFrame)
			end
		end
	end
	return w
end

local function turnWheel(w: any, a: number)
	local list, cfs = {}, {}
	local spin = CFrame.Angles(0, 0, a)
	for i, p in w.parts do
		list[i] = p
		local h = w.hang[p]
		if h then
			cfs[i] = w.hub * CFrame.new(math.cos(h[1] + a) * 40, math.sin(h[1] + a) * 40, 0) * CFrame.new(h[2])
		else
			cfs[i] = w.hub * spin * w.base[p]
		end
	end
	workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

local function beamAt(lamp: BasePart): any
	local a0 = Instance.new("Attachment")
	a0.Parent = lamp
	local list = {}
	for i = 1, 2 do
		local a1 = Instance.new("Attachment")
		a1.Parent = lamp
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1 = a0, a1
		b.Width0, b.Width1 = 3, 46
		b.FaceCamera = true
		b.LightEmission = 1
		b.LightInfluence = 0
		b.Color = ColorSequence.new(rgb(255, 244, 214))
		b.Transparency = NumberSequence.new(0.72, 1)
		b.Segments = 1
		b.Parent = lamp
		list[i] = { a1, b, (i - 1) * math.pi }
	end
	return list
end

-- Under a roof the blue light of the open sky is turned down
local open = 0.6
local up = RaycastParams.new()
up.FilterType = Enum.RaycastFilterType.Include
local function indoors(dt: number, eye: Vector3)
	up.FilterDescendantsInstances = { workspace.Map }
	local roof = workspace:Raycast(eye, V3(0, 34, 0), up)
	open += ((roof and 0.38 or 0.6) - open) * math.min(1, dt * 3)
	if math.abs(Lighting.EnvironmentDiffuseScale - open) > 0.012 then
		Lighting.EnvironmentDiffuseScale = open
	end
end

local lampBeams: { [Instance]: any } = {}
local function scenery(now: number, eye: Vector3)
	for _, model in CollectionService:GetTagged("FerrisWheel") do
		wheels[model] = wheels[model] or wheelOf(model)
		local w = wheels[model]
		if w and (w.hub.Position - eye).Magnitude < 1100 then
			turnWheel(w, now * 0.1)
		end
	end
	for i, p in CollectionService:GetTagged("Turbine") do
		local hub = p:GetAttribute("Hub")
		if (hub.Position - eye).Magnitude < 1500 then
			p.CFrame = hub * CFrame.Angles(0, 0, now * 0.7 + i) * CFrame.new(p:GetAttribute("Offset"))
		end
	end
	-- oil pumps nod
	for i, p in CollectionService:GetTagged("PumpBeam") do
		local hub = p:GetAttribute("Hub")
		if (hub.Position - eye).Magnitude < 900 then
			p.CFrame = hub * CFrame.Angles(math.sin(now * 1.15 + i * 1.7) * 0.3, 0, 0) * CFrame.new(p:GetAttribute("Offset"))
		end
	end
	for _, p in CollectionService:GetTagged("Lighthouse") do
		lampBeams[p] = lampBeams[p] or beamAt(p)
		for _, b in lampBeams[p] do
			local a = now * 0.5 + b[3]
			b[1].Position = V3(math.cos(a) * 330, -14, math.sin(a) * 330)
			b[2].Enabled = lampsOn == true
		end
	end
end

function Sky.start()
	for tag, fn in switches do
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(o)
			fn(o, lampsOn == true)
		end)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(o)
			glow[o] = nil
		end)
	end
	CollectionService:GetInstanceAddedSignal("SignalBulb"):Connect(bulb)
	CollectionService:GetInstanceRemovedSignal("FerrisWheel"):Connect(function(m)
		wheels[m] = nil
	end)
	CollectionService:GetInstanceRemovedSignal("Lighthouse"):Connect(function(p)
		lampBeams[p] = nil
	end)
	for _, tag in { "Blink" } do
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(p)
			p.Material = NEON
		end)
	end

	task.spawn(function()
		local tick = 0
		while true do
			local clock = Lighting.ClockTime
			local ok, err = pcall(function()
				if tick % 4 == 0 then
					Sky.apply(clock)
					local on = Sky.dark(clock) > 0.4
					if on ~= lampsOn then
						switchAll(on)
					end
				end
				signals()
				brokenSignals()
				dragLights()
				local blink = os.clock() % 1.6 < 0.8
				for _, p in CollectionService:GetTagged("Blink") do
					p.Transparency = blink and 0 or 0.85
				end
			end)
			if not ok then
				warn("[Sky]", err)
				task.wait(5)
			end
			tick += 1
			task.wait(0.12)
		end
	end)
	RunService.PreRender:Connect(function(dt)
		local now = workspace:GetServerTimeNow() % 10000
		local eye = workspace.CurrentCamera.CFrame.Position
		scenery(now, eye)
		indoors(dt, eye)
		if lampsOn then
			for i, p in CollectionService:GetTagged("StageLight") do
				local c = Color3.fromHSV((now * 0.09 + i * 0.25) % 1, 0.75, 1)
				p.Color = c
				local s = p:FindFirstChildOfClass("SpotLight")
				if s then
					s.Color = c
				end
			end
		end
	end)
end

return Sky
