--[[
	TexKit: paints every texture in the game from code and saves it as an image asset.
	Facades are 512 px for 48 studs (4 floors by 4 windows). Roads are 512 px across the road.
]]
local AssetService = game:GetService("AssetService")
local MaterialService = game:GetService("MaterialService")
local ServerStorage = game:GetService("ServerStorage")

local Tex = {}
local V2 = Vector2.new
local S = 512
local OVER = Enum.ImageCombineType.Overwrite
local BLEND = Enum.ImageCombineType.AlphaBlend or Enum.ImageCombineType.BlendSourceOver

local ids = ServerStorage:FindFirstChild("MeshIds")

function Tex.new(color: Color3, size: number?)
	local n = size or S
	local im = AssetService:CreateEditableImage({ Size = V2(n, n) })
	im:DrawRectangle(Vector2.zero, V2(n, n), color, 0, OVER)
	return im
end

local function grey(v)
	return Color3.new(v, v, v)
end
Tex.grey = grey

function Tex.rect(im, x, y, w, h, color, alpha)
	local x0, y0 = math.max(0, math.round(x)), math.max(0, math.round(y))
	local x1, y1 = math.min(im.Size.X, math.round(x + w)), math.min(im.Size.Y, math.round(y + h))
	if x1 <= x0 or y1 <= y0 then
		return
	end
	im:DrawRectangle(V2(x0, y0), V2(x1 - x0, y1 - y0), color, 1 - (alpha or 1), (alpha or 1) >= 1 and OVER or BLEND)
end

-- Grain: every pixel is nudged lighter or darker
function Tex.noise(im, amount: number, seed: number, coarse: number?)
	local size = im.Size
	local w, h = size.X, size.Y
	local buf = im:ReadPixelsBuffer(Vector2.zero, size)
	local rng = Random.new(seed)
	local c = coarse or 0
	for y = 0, h - 1 do
		for x = 0, w - 1 do
			local o = (y * w + x) * 4
			local d = (rng:NextNumber() - 0.5) * amount
			if c > 0 then
				-- wraps at the edge so tiles line up
				local a, b = x / w * math.pi * 2, y / h * math.pi * 2
				d += math.noise(math.cos(a) * 1.7 + seed, math.sin(a) * 1.7 + math.cos(b) * 1.7, math.sin(b) * 1.7) * c
			end
			for k = 0, 2 do
				buffer.writeu8(buf, o + k, math.clamp(buffer.readu8(buf, o + k) + d, 0, 255))
			end
		end
	end
	im:WritePixelsBuffer(Vector2.zero, size, buf)
end

-- Soft drawing also thins the image's own alpha, and a see-through road texture shows the
-- white part under it. This makes every pixel solid again.
function Tex.opaque(im)
	local size = im.Size
	local buf = im:ReadPixelsBuffer(Vector2.zero, size)
	for i = 0, size.X * size.Y - 1 do
		buffer.writeu8(buf, i * 4 + 3, 255)
	end
	im:WritePixelsBuffer(Vector2.zero, size, buf)
end

-- Uploads once and remembers the id under key
function Tex.save(im, key: string, version: number?): string
	local attr = "tex_" .. key
	local tag = tostring(version or 1) .. "|"
	local saved = ids:GetAttribute(attr)
	if saved and saved:sub(1, #tag) == tag then
		im:Destroy()
		return saved:sub(#tag + 1)
	end
	local uri
	for try = 1, 4 do
		local ok, res = pcall(function()
			return AssetService:CreatePlatformContentAsync(im, Enum.AssetType.Image, { Name = "CRIME " .. key, Description = "Original texture made for CRIME" })
		end)
		if ok then
			uri = res.Uri:gsub("&version=%d+", "")
			break
		end
		task.wait(2 * try)
	end
	assert(uri, "image upload failed: " .. key)
	im:Destroy()
	ids:SetAttribute(attr, tag .. uri)
	return uri
end

function Tex.saved(key: string, version: number?): string?
	local saved = ids:GetAttribute("tex_" .. key)
	local tag = tostring(version or 1) .. "|"
	return saved and saved:sub(1, #tag) == tag and saved:sub(#tag + 1) or nil
end

function Tex.material(name, base, maps, tile, emissive)
	local mv = MaterialService:FindFirstChild(name) or Instance.new("MaterialVariant")
	mv.Name = name
	mv.BaseMaterial = base
	for k, prop in { color = "ColorMapContent", rough = "RoughnessMapContent", metal = "MetalnessMapContent", normal = "NormalMapContent", glow = "EmissiveMaskContent" } do
		if maps[k] then
			(mv :: any)[prop] = Content.fromUri(maps[k])
		end
	end
	mv.StudsPerTile = tile
	if emissive then
		mv.EmissiveStrength = emissive
	end
	mv.Parent = MaterialService
	return mv
end

-- --------------------------------------------------------------- facades

local FLAT = Color3.fromRGB(127, 127, 255)

-- A sunk rectangle in a normal map
local function sunk(im, x, y, w, h, t)
	Tex.rect(im, x, y, w, t, Color3.fromRGB(127, 60, 215))
	Tex.rect(im, x, y + h - t, w, t, Color3.fromRGB(127, 195, 215))
	Tex.rect(im, x, y, t, h, Color3.fromRGB(195, 127, 215))
	Tex.rect(im, x + w - t, y, t, h, Color3.fromRGB(60, 127, 215))
end

local warm = { Color3.fromRGB(255, 214, 150), Color3.fromRGB(255, 196, 120), Color3.fromRGB(255, 232, 190), Color3.fromRGB(214, 232, 255), Color3.fromRGB(255, 180, 96) }

-- spec: wall, rough, metal, windows(list of {x,y,w,h} in a 128 px cell), glass, frame, lit (0..1), extra(function)
function Tex.facade(name, spec, version)
	local v = version or 1
	local keys = { "color", "rough", "normal", "glow", "metal" }
	local maps, missing = {}, false
	for _, k in keys do
		maps[k] = Tex.saved(name .. "_" .. k, v)
		if not maps[k] then
			missing = true
		end
	end
	if missing then
		local rng = Random.new(#name * 97 + name:byte(#name))
		-- towers use 8 x 8 windows a tile so the lit pattern does not read as a stamp
		local cells = spec.cells or 4
		local px = cells * 128
		local c, r, n, g, m = Tex.new(spec.wall, px), Tex.new(grey(spec.rough or 0.8), px), Tex.new(FLAT, px), Tex.new(grey(0), px), Tex.new(grey(spec.metal or 0), px)
		if spec.under then
			spec.under(c, r, n, g, m, rng)
		end
		if spec.grain then
			Tex.noise(c, spec.grain, 7, spec.stain or 10)
		end
		for fy = 0, cells - 1 do
			for fx = 0, cells - 1 do
				local lit = rng:NextNumber() < spec.lit
				local tone = warm[rng:NextInteger(1, #warm)]
				for _, w in spec.windows do
					local x, y, ww, hh = fx * 128 + w[1], fy * 128 + w[2], w[3], w[4]
					local glass = spec.glass:Lerp(Color3.new(1, 1, 1), rng:NextNumber() * (spec.vary or 0.06))
					if spec.frame then
						Tex.rect(c, x - 4, y - 4, ww + 8, hh + 8, spec.frame)
					end
					if lit then
						local litNow = spec.each and rng:NextNumber() < 0.7 or not spec.each
						if litNow then
							Tex.rect(c, x, y, ww, hh, tone:Lerp(glass, 0.35))
							local b = 0.55 + rng:NextNumber() * 0.45
							Tex.rect(g, x, y, ww, hh, grey(b))
							-- blind or furniture shadow
							local cut = rng:NextNumber()
							if cut < 0.35 then
								Tex.rect(g, x, y, ww, hh * rng:NextNumber(0.2, 0.6), grey(b * 0.35))
							elseif cut < 0.6 then
								Tex.rect(g, x + ww * rng:NextNumber(0, 0.5), y + hh * 0.55, ww * 0.4, hh * 0.45, grey(b * 0.2))
							end
						else
							Tex.rect(c, x, y, ww, hh, glass)
						end
					else
						Tex.rect(c, x, y, ww, hh, glass)
						Tex.rect(c, x, y, ww, hh * 0.35, Color3.new(1, 1, 1), 0.05)
					end
					Tex.rect(r, x, y, ww, hh, grey(spec.glassRough or 0.1))
					Tex.rect(m, x, y, ww, hh, grey(spec.glassMetal or 0.35))
					if spec.depth then
						sunk(n, x - 3, y - 3, ww + 6, hh + 6, spec.depth)
					end
					if w.bars then
						for b = 1, w.bars do
							local bx = x + ww * b / (w.bars + 1)
							Tex.rect(c, bx - 1.5, y, 3, hh, spec.frame or grey(0.2))
							Tex.rect(g, bx - 1.5, y, 3, hh, grey(0))
						end
					end
					if w.sash then
						Tex.rect(c, x, y + hh * 0.5 - 2, ww, 4, spec.frame or grey(0.2))
						Tex.rect(g, x, y + hh * 0.5 - 2, ww, 4, grey(0))
					end
				end
			end
		end
		if spec.over then
			spec.over(c, r, n, g, m, rng)
		end
		maps.color = Tex.save(c, name .. "_color", v)
		maps.rough = Tex.save(r, name .. "_rough", v)
		maps.normal = Tex.save(n, name .. "_normal", v)
		maps.glow = Tex.save(g, name .. "_glow", v)
		maps.metal = Tex.save(m, name .. "_metal", v)
	end
	return Tex.material(name, spec.base or Enum.Material.Concrete, maps, spec.tile or (spec.cells or 4) * 12, 0)
end

local function rgb(r, g, b)
	return Color3.fromRGB(r, g, b)
end

function Tex.facades(which)
	local list = {
		FacadeGlass = function()
			return Tex.facade("FacadeGlass", {
				wall = rgb(46, 56, 66), rough = 0.4, metal = 0.6, glass = rgb(38, 74, 96), vary = 0.16, lit = 0.34, each = true, glassMetal = 0.55, glassRough = 0.08, cells = 8,
				windows = { { 4, 4, 58, 92 }, { 66, 4, 58, 92 } },
				over = function(c, r)
					for f = 0, 7 do
						Tex.rect(c, 0, f * 128 + 100, 1024, 24, rgb(26, 50, 68))
						Tex.rect(r, 0, f * 128 + 100, 1024, 24, grey(0.2))
					end
				end,
			}, 2)
		end,
		FacadeBronze = function()
			return Tex.facade("FacadeBronze", {
				wall = rgb(58, 46, 38), rough = 0.35, metal = 0.7, glass = rgb(44, 34, 30), vary = 0.1, lit = 0.34, each = true, glassMetal = 0.5, glassRough = 0.1, cells = 8,
				windows = { { 0, 26, 40, 80 }, { 44, 26, 40, 80 }, { 88, 26, 40, 80 } },
				over = function(c, r)
					for f = 0, 7 do
						Tex.rect(c, 0, f * 128 + 108, 1024, 8, rgb(168, 124, 74))
						Tex.rect(r, 0, f * 128 + 108, 1024, 8, grey(0.25))
					end
				end,
			}, 2)
		end,
		FacadeOffice = function()
			return Tex.facade("FacadeOffice", {
				wall = rgb(204, 200, 192), rough = 0.85, glass = rgb(40, 52, 62), vary = 0.1, lit = 0.42, grain = 14, stain = 14, depth = 6,
				windows = { { 16, 22, 96, 76, bars = 2 } },
				over = function(c)
					for f = 0, 3 do
						Tex.rect(c, 0, f * 128, 512, 4, rgb(150, 146, 140))
						Tex.rect(c, 0, f * 128 + 104, 512, 3, rgb(120, 116, 110), 0.5)
					end
				end,
			})
		end,
		FacadeBrick = function()
			return Tex.facade("FacadeBrick", {
				wall = rgb(196, 188, 182), rough = 0.9, glass = rgb(44, 52, 58), vary = 0.1, lit = 0.36, depth = 5, frame = rgb(228, 222, 210),
				windows = { { 14, 26, 40, 74, sash = true }, { 74, 26, 40, 74, sash = true } },
				under = function(c, _, n)
					-- brick courses, light so the part colour tints them
					local rng = Random.new(5)
					for row = 0, 63 do
						for k = -1, 15 do
							local t = rng:NextNumber(0.82, 1.08)
							Tex.rect(c, k * 32 + (row % 2) * 16 + 1, row * 8 + 1, 30, 6, rgb(214 * t, 206 * t, 200 * t))
						end
						Tex.rect(n, 0, row * 8, 512, 1, rgb(127, 170, 235))
						Tex.rect(n, 0, row * 8 + 7, 512, 1, rgb(127, 84, 235))
					end
				end,
				over = function(c)
					for f = 0, 3 do
						for x = 0, 3 do
							Tex.rect(c, x * 128 + 6, f * 128 + 104, 56, 7, rgb(236, 230, 220))
							Tex.rect(c, x * 128 + 66, f * 128 + 104, 56, 7, rgb(236, 230, 220))
						end
					end
				end,
			})
		end,
		FacadeStucco = function()
			return Tex.facade("FacadeStucco", {
				wall = rgb(238, 234, 226), rough = 0.92, glass = rgb(46, 62, 72), vary = 0.12, lit = 0.36, grain = 10, stain = 8, depth = 5, frame = rgb(250, 248, 242),
				windows = { { 34, 24, 60, 72, bars = 1 } },
				over = function(c)
					-- shutters
					for f = 0, 3 do
						for x = 0, 3 do
							for _, sx in { 10, 100 } do
								Tex.rect(c, x * 128 + sx, f * 128 + 22, 18, 76, rgb(120, 140, 138))
								for l = 0, 9 do
									Tex.rect(c, x * 128 + sx + 2, f * 128 + 26 + l * 7, 14, 2, rgb(88, 106, 104))
								end
							end
						end
					end
				end,
			})
		end,
		FacadeDeco = function()
			return Tex.facade("FacadeDeco", {
				wall = rgb(214, 200, 176), rough = 0.75, glass = rgb(36, 44, 54), vary = 0.08, lit = 0.42, each = true, grain = 8, depth = 4,
				windows = { { 12, 18, 30, 84 }, { 50, 18, 30, 84 }, { 88, 18, 30, 84 } },
				over = function(c, _, n)
					for x = 0, 3 do
						for _, sx in { 0, 44, 82, 122 } do
							Tex.rect(c, x * 128 + sx, 0, 5, 512, rgb(236, 224, 200))
							Tex.rect(n, x * 128 + sx, 0, 2, 512, rgb(60, 127, 215))
							Tex.rect(n, x * 128 + sx + 3, 0, 2, 512, rgb(195, 127, 215))
						end
					end
					for f = 0, 3 do
						Tex.rect(c, 0, f * 128 + 108, 512, 10, rgb(176, 140, 78))
					end
				end,
			})
		end,
		FacadeMetal = function()
			return Tex.facade("FacadeMetal", {
				wall = rgb(206, 210, 212), rough = 0.55, metal = 0.4, glass = rgb(60, 74, 80), vary = 0.2, lit = 0.3, base = Enum.Material.Metal,
				windows = {},
				under = function(c, _, n)
					for i = 0, 63 do
						Tex.rect(c, i * 8, 0, 3, 512, rgb(170, 174, 178))
						Tex.rect(n, i * 8, 0, 3, 512, rgb(70, 127, 220))
						Tex.rect(n, i * 8 + 4, 0, 3, 512, rgb(184, 127, 220))
					end
				end,
				grain = 10,
				stain = 26,
			})
		end,
		ShopGlass = function()
			return Tex.facade("ShopGlass", {
				wall = rgb(42, 44, 48), rough = 0.4, metal = 0.3, glass = rgb(70, 74, 72), vary = 0.1, lit = 0.94, glassRough = 0.08, glassMetal = 0.2, tile = 48,
				windows = { { 5, 10, 57, 88 }, { 66, 10, 57, 88 } },
			})
		end,
	}
	local out = {}
	for name, f in list do
		if not which or table.find(which, name) then
			f()
			table.insert(out, name)
			task.wait()
		end
	end
	return out
end

-- ----------------------------------------------------------------- roads

-- u is across the road. One tile is 48 studs long, so a 12 on / 12 off dash repeats twice.
function Tex.road(name, width, lines, version, o)
	local v = version or 1
	local opt = o or {}
	local bare = opt.bare and "_bare" or ""
	local color, rough = Tex.saved(name .. bare .. "_color", v), Tex.saved(name .. bare .. "_rough", v)
	if not (color and rough) then
		local px = S / width
		local c = Tex.new(opt.base or rgb(52, 54, 60))
		local r = Tex.new(grey(opt.rough or 0.7))
		local rng = Random.new(#name * 31 + width)
		-- worn wheel tracks and repairs
		for _, t in opt.tracks or {} do
			Tex.rect(c, (width / 2 + t) * px - 1.3 * px, 0, 2.6 * px, S, rgb(40, 41, 46), 0.22)
			Tex.rect(r, (width / 2 + t) * px - 1.3 * px, 0, 2.6 * px, S, grey(0.6), 0.5)
		end
		for _ = 1, opt.patches or 4 do
			local w, h = rng:NextInteger(20, 70), rng:NextInteger(30, 110)
			local x, y = rng:NextInteger(0, S - w), rng:NextInteger(0, S - h)
			Tex.rect(c, x, y, w, h, rgb(40, 41, 46), 0.3)
			Tex.rect(r, x, y, w, h, grey(0.66), 0.5)
		end
		-- thin sealed cracks
		for _ = 1, 7 do
			local x, y = rng:NextNumber(20, S - 20), rng:NextNumber(0, S - 120)
			for _ = 1, rng:NextInteger(6, 16) do
				local h = rng:NextInteger(5, 9)
				Tex.rect(c, x, y, 2, h, rgb(30, 31, 35), 0.7)
				y += h - 1
				x += rng:NextNumber(-2.4, 2.4)
			end
		end
		Tex.noise(c, 16, 3, 10)
		Tex.noise(r, 18, 4, 26)
		for _, l in opt.bare and {} or lines do
			local x = (width / 2 + l.x) * px
			local w = math.max((l.w or 0.5) * px, 2)
			local col = l.color or rgb(226, 226, 220)
			if l.dash then
				for k = 0, 1 do
					Tex.rect(c, x - w / 2, k * 256 + 40, w, 128, col, l.fade or 0.92)
					Tex.rect(r, x - w / 2, k * 256 + 40, w, 128, grey(0.5))
				end
			else
				Tex.rect(c, x - w / 2, 0, w, S, col, l.fade or 0.92)
				Tex.rect(r, x - w / 2, 0, w, S, grey(0.5))
			end
		end
		Tex.opaque(c)
		Tex.opaque(r)
		color = Tex.save(c, name .. bare .. "_color", v)
		rough = Tex.save(r, name .. bare .. "_rough", v)
	end
	return color, rough
end

local yellow = rgb(238, 184, 44)
function Tex.roads()
	local out = {}
	local function add(kind, width, lines, o)
		local c, r = Tex.road("Road_" .. kind, width, lines, 3, o)
		out[kind] = { color = c, rough = r }
		-- the same picture without paint, for junctions
		local plain = table.clone(o)
		plain.bare = true
		Tex.road("Road_" .. kind, width, lines, 3, plain)
		task.wait()
	end
	add("highway", 84, { { x = -3, w = 0.6, color = yellow }, { x = 3, w = 0.6, color = yellow }, { x = -39, w = 0.6 }, { x = 39, w = 0.6 }, { x = -15, dash = true }, { x = -27, dash = true }, { x = 15, dash = true }, { x = 27, dash = true } }, { tracks = { -36, -30, -24, -18, -12, -6, 6, 12, 18, 24, 30, 36 } })
	add("avenue", 52, { { x = -0.5, w = 0.4, color = yellow }, { x = 0.5, w = 0.4, color = yellow }, { x = -12.5, dash = true, w = 0.45 }, { x = 12.5, dash = true, w = 0.45 }, { x = -24.6, w = 0.4 }, { x = 24.6, w = 0.4 } }, { tracks = { -21, -15.5, -9.5, -3.5, 3.5, 9.5, 15.5, 21 } })
	add("street", 40, { { x = 0, dash = true, w = 0.45, color = yellow }, { x = -13.6, w = 0.35, fade = 0.7 }, { x = 13.6, w = 0.35, fade = 0.7 } }, { tracks = { -9.5, -4, 4, 9.5 }, patches = 8 })
	add("mountain", 34, { { x = -0.45, w = 0.35, color = yellow }, { x = 0.45, w = 0.35, color = yellow }, { x = -14.5, w = 0.4 }, { x = 14.5, w = 0.4 } }, { tracks = { -10, -4.5, 4.5, 10 }, base = rgb(60, 62, 68) })
	add("desert", 36, { { x = 0, dash = true, w = 0.45, color = yellow, fade = 0.7 }, { x = -15, w = 0.4, fade = 0.5 }, { x = 15, w = 0.4, fade = 0.5 } }, { tracks = { -10.5, -4.5, 4.5, 10.5 }, base = rgb(86, 80, 74), rough = 0.8 })
	add("runway", 92, { { x = 0, dash = true, w = 1.4 }, { x = -44, w = 0.8 }, { x = 44, w = 0.8 }, { x = -22, dash = true, w = 0.5 }, { x = 22, dash = true, w = 0.5 } }, { base = rgb(70, 71, 76), tracks = { -14, -8, 8, 14 } })
	return out
end

-- Plain asphalt for junctions and car parks, zebra crossings, pavement slabs
function Tex.ground()
	local out = {}
	if not Tex.saved("Asphalt_color", 2) or not Tex.saved("Asphalt_rough", 2) then
		-- fine grain only: soft blotches showed up as swirls on big car parks
		local c = Tex.new(rgb(58, 60, 67))
		Tex.noise(c, 18, 9)
		Tex.save(c, "Asphalt_color", 2)
		local r = Tex.new(grey(0.72))
		Tex.noise(r, 16, 10)
		Tex.save(r, "Asphalt_rough", 2)
	end
	Tex.material("RoadPlain", Enum.Material.Asphalt, { color = Tex.saved("Asphalt_color", 2), rough = Tex.saved("Asphalt_rough", 2) }, 48)
	if not Tex.saved("Pavement_color") then
		local c = Tex.new(rgb(178, 176, 172))
		local n = Tex.new(FLAT)
		local rng = Random.new(3)
		for i = 0, 7 do
			for j = 0, 7 do
				local t = rng:NextNumber(0.9, 1.05)
				Tex.rect(c, i * 64 + 1, j * 64 + 1, 62, 62, rgb(176 * t, 174 * t, 170 * t))
			end
		end
		for i = 0, 7 do
			Tex.rect(c, i * 64, 0, 2, 512, rgb(120, 118, 114))
			Tex.rect(c, 0, i * 64, 512, 2, rgb(120, 118, 114))
			Tex.rect(n, i * 64 - 1, 0, 2, 512, rgb(190, 127, 220))
			Tex.rect(n, i * 64 + 1, 0, 2, 512, rgb(64, 127, 220))
			Tex.rect(n, 0, i * 64 - 1, 512, 2, rgb(127, 64, 220))
			Tex.rect(n, 0, i * 64 + 1, 512, 2, rgb(127, 190, 220))
		end
		Tex.noise(c, 12, 21, 12)
		Tex.save(c, "Pavement_color")
		Tex.save(n, "Pavement_normal")
	end
	Tex.material("Pavement", Enum.Material.Concrete, { color = Tex.saved("Pavement_color"), normal = Tex.saved("Pavement_normal") }, 32)
	if not Tex.saved("Zebra") then
		local im = AssetService:CreateEditableImage({ Size = V2(256, 256) })
		im:DrawRectangle(Vector2.zero, V2(256, 256), Color3.new(1, 1, 1), 1, OVER)
		for i = 0, 3 do
			im:DrawRectangle(V2(i * 64 + 14, 0), V2(36, 256), rgb(224, 224, 218), 0.08, OVER)
		end
		Tex.save(im, "Zebra")
	end
	out.zebra = Tex.saved("Zebra")
	return out
end

return Tex
