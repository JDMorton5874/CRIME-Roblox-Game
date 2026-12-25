--[[
	Bays: the places a car is driven into. Each one is a box on the ground, 17 wide and 28 long, and the car goes in along
	the LookVector of at. gate: how far in front of the middle of the box the way into the building is, how wide and how
	high it is, how far it is to the side walls (half) and to the back wall. A bay without a gate is out in the open.
]]
local V3 = Vector3.new
local Bays = {}

Bays.size = V3(17, 0, 28)
Bays.slow = 28 -- mph. Slower than this counts as parked
Bays.scene = 3.4 -- seconds from the moment you stop until you are back on the street
Bays.pay = 1.2 -- the good news comes this long after you stopped

local function bay(id: string, name: string, x: number, y: number, z: number, way: Vector3, gate: any?)
	local at = V3(x, y, z)
	return { id = id, name = name, at = CFrame.lookAt(at, at + way), gate = gate }
end
Bays.list = {
	bay("Dock", "Rustport Chop Dock", -160, 0.92, 918, V3(0, 0, 1), { far = 42, wide = 34, high = 17, half = 37, back = 34 }),
	bay("Barn", "Old Orchard Barn", -640, 0.82, -1119, V3(0, 0, -1), { far = 31, wide = 30, high = 15.4, half = 23, back = 25 }),
	bay("Hangar", "Dustbowl Hangar", 1325, 6.24, 1010, V3(-1, 0, 0), { far = 39, wide = 40, high = 20, half = 37, back = 29 }),
	bay("Boneyard", "Plane Boneyard", 2080, 6.44, 1312, V3(0, 0, 1)),
	bay("Atelier", "Behind the Atelier", -1082, 0.52, 314, V3(-1, 0, 0)),
}

-- The bay that belongs to a place, or nil when it is just a place
function Bays.near(x: number, z: number): any
	for _, b in Bays.list do
		local p = b.at.Position
		if math.abs(p.X - x) < 30 and math.abs(p.Z - z) < 30 then
			return b
		end
	end
	return nil
end

-- Where something is, seen from the box: X to the side, Z is how far it still has to go in
function Bays.seen(b: any, pos: Vector3): Vector3
	return b.at:PointToObjectSpace(pos)
end
-- more: how many studs outside of the lines still count
function Bays.holds(b: any, pos: Vector3, more: number?): boolean
	local p, m = Bays.seen(b, pos), more or 0
	return math.abs(p.X) < Bays.size.X / 2 + m and math.abs(p.Z) < Bays.size.Z / 2 + m and math.abs(p.Y) < 14
end
-- close enough to be told that the cops are too close
function Bays.close(b: any, pos: Vector3): boolean
	return Bays.seen(b, pos).Magnitude < 130
end
-- somewhere under the roof
function Bays.indoors(b: any, pos: Vector3): boolean
	local g, p = b.gate, Bays.seen(b, pos)
	return g ~= nil and math.abs(p.X) < g.half and p.Z > -g.back and p.Z < g.far - 8 and math.abs(p.Y) < 14
end
-- Is this car delivered? In the box it only has to be slow, and anywhere else under the roof it has to stand still
function Bays.parked(b: any, pos: Vector3, mph: number): boolean
	return mph < Bays.slow and Bays.holds(b, pos, 3) or mph < 5 and Bays.indoors(b, pos)
end
-- where a car should line up before it goes in
function Bays.front(b: any): Vector3
	return (b.at * CFrame.new(0, 0, (b.gate and b.gate.far or Bays.size.Z / 2) + 27)).Position
end

return Bays
