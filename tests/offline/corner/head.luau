local M = {} M.__index = function(t, k)
	if k == "Magnitude" then return math.sqrt(t.X * t.X + t.Y * t.Y + t.Z * t.Z) end
	if k == "Unit" then local m = t.Magnitude return M.new(t.X / m, t.Y / m, t.Z / m) end
	return M[k] end
function M.new(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, M) end
M.__add = function(a, b) return M.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
M.__sub = function(a, b) return M.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
M.__mul = function(a, b) if type(a) == "number" then a, b = b, a end if type(b) == "number" then return M.new(a.X * b, a.Y * b, a.Z * b) end return M.new(a.X * b.X, a.Y * b.Y, a.Z * b.Z) end
M.__div = function(a, b) return M.new(a.X / b, a.Y / b, a.Z / b) end
M.__unm = function(a) return M.new(-a.X, -a.Y, -a.Z) end
function M.Dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
function M.Cross(a, b) return M.new(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
function M.Lerp(a, b, t) return a + (b - a) * t end
Vector3 = { new = M.new, zero = M.new(0, 0, 0) }
-- turn v by the angle a around the up axis, like CFrame.fromAxisAngle(UP, a):VectorToWorldSpace(v)
function turned(v, a) local c, s = math.cos(a), math.sin(a) return M.new(v.X * c + v.Z * s, v.Y, -v.X * s + v.Z * c) end
