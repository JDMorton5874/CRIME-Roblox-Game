--[[
	Util: small helpers used on both sides.
]]
local Util = {}

-- 1234567 -> 1,234,567
function Util.commas(n: number): string
	local s = tostring(math.floor(math.abs(n) + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
	return (n < 0 and "-" or "") .. out
end

-- 1250000 -> $1.25M. Rounds first, so 999,950 becomes 1M and never 1000K.
function Util.short(n: number): string
	local a = math.abs(n)
	local sign = n < 0 and "-" or ""
	if a < 100000 then
		return sign .. "$" .. Util.commas(a)
	end
	for _, u in { { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } } do
		local v = math.floor(a / u[1] * 100 + 0.5) / 100
		if v >= 1 then
			local text = v >= 100 and string.format("%.0f", v) or v >= 10 and string.format("%.1f", v) or string.format("%.2f", v)
			if text:find("%.") then
				text = text:gsub("0+$", ""):gsub("%.$", "")
			end
			return sign .. "$" .. text .. u[2]
		end
	end
	return sign .. "$" .. Util.commas(a)
end

function Util.clock(s: number): string
	local t = math.max(0, math.floor(s + 0.5))
	return string.format("%d:%02d", t // 60, t % 60)
end

function Util.lap(s: number): string
	return string.format("%d:%05.2f", s // 60, s % 60)
end

function Util.flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

function Util.dist2(a: Vector3, b: Vector3): number
	local x, z = a.X - b.X, a.Z - b.Z
	return math.sqrt(x * x + z * z)
end

-- moves a towards b by at most step
function Util.approach(a: number, b: number, step: number): number
	if a < b then
		return math.min(a + step, b)
	end
	return math.max(a - step, b)
end

function Util.lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- which way traffic may go right now, the same on every machine
local CYCLE = 26
function Util.signal(axis: string, now: number): string
	local t = now % CYCLE
	if axis == "EW" then
		t = (t + CYCLE / 2) % CYCLE
	end
	if t < 9.5 then
		return "green"
	elseif t < 12 then
		return "amber"
	end
	return "red"
end

return Util
