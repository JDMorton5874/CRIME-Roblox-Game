--[[
	PropsIn: furniture for the buildings you can walk into. Same rules as Props: one mesh each,
	base at the origin, front along -Z.
]]
local Kit = require(script.Parent.MeshKit)
local Gear = require(script.Parent.GearKit)

local V2, V3 = Vector2.new, Vector3.new
local rgb = Color3.fromRGB

return function(box, cyl)
	local make = {}
	local wood, pale = rgb(118, 82, 54), rgb(186, 148, 106)
	local dark, steel, white = rgb(38, 40, 46), rgb(142, 148, 156), rgb(236, 238, 240)
	local navy, teal = rgb(30, 50, 96), rgb(36, 142, 132)

	local function gear(m, name, cf)
		local g = Kit.new(name)
		Gear[name](g)
		Kit.append(m, g, cf)
	end

	local function desk(m, main)
		box(m, 0, 2, 0, 22, 4, 2.6, main, 0.14)
		box(m, 0, 4.12, -0.3, 23, 0.36, 3.6, pale, 0.1)
		box(m, 0, 0.3, -1.4, 21.6, 0.6, 0.3, dark)
		box(m, 0, 3, 2.4, 20, 0.24, 2.6, pale, 0.06)
		for _, x in { -6, 5 } do
			box(m, x, 4.5, 2.6, 2.6, 1.7, 0.16, dark, 0.05)
			box(m, x, 4.5, 2.7, 2.36, 1.46, 0.04, rgb(90, 180, 230))
			box(m, x, 3.4, 2.6, 0.24, 0.7, 0.2, dark)
			box(m, x, 3.16, 3.2, 1.9, 0.08, 0.6, dark)
		end
		cyl(m, -9.6, 4.4, -0.4, 0.3, 0.26, rgb(232, 186, 76), 10)
		box(m, 9, 4.6, -0.2, 1.2, 0.7, 0.9, white, 0.06)
	end
	function make.DeskPolice(m)
		desk(m, navy)
		cyl(m, 0, 2.2, -1.36, 1.3, 0.12, rgb(236, 192, 84), 20, nil, CFrame.Angles(math.pi / 2, 0, 0))
		cyl(m, 0, 2.2, -1.44, 0.9, 0.1, navy, 20, nil, CFrame.Angles(math.pi / 2, 0, 0))
	end
	function make.DeskHospital(m)
		desk(m, teal)
		box(m, 0, 2.2, -1.36, 21.6, 0.5, 0.08, white)
	end

	function make.WaitSeats(m)
		box(m, 0, 1.2, 0, 9.4, 0.24, 0.3, steel)
		for k = -1.5, 1.5 do
			box(m, k * 2.4, 1.6, 0, 2.1, 0.26, 2, rgb(52, 84, 140), 0.08)
			box(m, k * 2.4, 2.9, 1.04, 2.1, 2.3, 0.26, rgb(52, 84, 140), 0.1, CFrame.Angles(math.rad(10), 0, 0))
		end
		for _, x in { -3.8, 3.8 } do
			box(m, x, 0.6, 0, 0.2, 1.2, 0.2, steel)
			box(m, x, 0.08, 0, 0.3, 0.16, 2, steel)
		end
	end

	function make.MeetChair(m)
		box(m, 0, 1.7, 0, 1.9, 0.22, 1.8, dark, 0.06)
		box(m, 0, 2.9, 0.9, 1.9, 1.5, 0.18, dark, 0.06, CFrame.Angles(math.rad(8), 0, 0))
		for _, x in { -0.8, 0.8 } do
			for _, z in { -0.8, 0.8 } do
				box(m, x, 0.85, z, 0.12, 1.7, 0.12, steel)
			end
		end
	end

	function make.Lockers(m)
		for k = 0, 5 do
			local x = -5 + k * 2
			box(m, x, 3.9, 0, 1.94, 7.5, 1.9, k % 2 == 0 and rgb(74, 100, 146) or rgb(66, 90, 134), 0.05)
			for v = 0, 3 do
				box(m, x, 6.9 - v * 0.24, -0.97, 1.1, 0.08, 0.04, dark)
			end
			box(m, x + 0.66, 3.9, -1, 0.14, 0.5, 0.1, steel)
		end
		box(m, 0, 0.1, 0, 12, 0.2, 2, dark)
	end

	function make.GunRack(m)
		box(m, 0, 4.4, 0.3, 12, 7.6, 0.3, rgb(62, 66, 74), 0.06)
		for _, y in { 2.4, 6 } do
			box(m, 0, y, -0.2, 11.6, 0.3, 0.8, dark)
		end
		for k = 0, 3 do
			gear(m, k % 2 == 0 and "Rifle" or "Shotgun", CFrame.new(-4.8 + k * 1.7, 3.6, -0.3) * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.Angles(0, 0, math.pi / 2))
		end
		for k = 0, 2 do
			gear(m, k == 1 and "Taser" or "Pistol", CFrame.new(3.6, 3.2 + k * 1.5, -0.1) * CFrame.Angles(0, math.pi / 2, 0))
		end
	end

	function make.VestRack(m)
		for _, x in { -4.4, 4.4 } do
			box(m, x, 3.6, 0, 0.3, 7.2, 1.6, dark)
		end
		box(m, 0, 7, 0, 9, 0.24, 1.8, dark)
		box(m, 0, 5.4, 0, 8.8, 0.18, 0.18, steel)
		for k = -1.5, 1.5 do
			box(m, k * 2.1, 4, 0, 1.6, 2.2, 0.8, rgb(28, 34, 48), 0.18)
			box(m, k * 2.1, 3.4, -0.46, 1.2, 0.6, 0.2, rgb(40, 48, 64), 0.05)
			box(m, k * 2.1, 4.4, -0.42, 1, 0.3, 0.06, white)
			m.c = rgb(30, 36, 50)
			Kit.sphere(m, CFrame.new(k * 2.1, 7.6, 0), V3(0.75, 0.65, 0.85), 6, 10, 4)
		end
	end

	function make.Bars(m)
		for k = 0, 9 do
			cyl(m, -3.6 + k * 0.8, 6.5, 0, 0.12, 13, rgb(96, 102, 112), 6)
		end
		for _, y in { 0.3, 5, 9.4, 12.7 } do
			box(m, 0, y, 0, 8, 0.34, 0.4, rgb(84, 90, 100))
		end
	end

	function make.CellBunk(m)
		box(m, 0, 1.8, 0, 7, 0.3, 3, rgb(108, 114, 124), 0.05)
		box(m, 0, 2.2, 0, 6.8, 0.5, 2.8, rgb(84, 104, 130), 0.14)
		box(m, -2.7, 2.6, 0, 1.2, 0.4, 2, white, 0.14)
		for _, x in { -3, 3 } do
			box(m, x, 0.9, -1.2, 0.2, 1.8, 0.2, steel)
		end
	end

	function make.InterviewTable(m)
		box(m, 0, 3, 0, 7, 0.24, 3.6, rgb(170, 174, 180), 0.05)
		for _, x in { -3, 3 } do
			box(m, x, 1.5, 0, 0.3, 3, 2.6, dark)
		end
		box(m, -1, 3.16, -0.4, 1.4, 0.06, 1.8, rgb(230, 204, 140), 0, CFrame.Angles(0, 0.3, 0))
		cyl(m, 1.6, 3.5, 0.6, 0.28, 0.7, white, 10)
		cyl(m, 0, 10.6, 0, 0.05, 5, dark, 5)
		cyl(m, 0, 7.9, 0, 1.5, 1, dark, 14, 0.4)
		cyl(m, 0, 7.42, 0, 1.2, 0.06, rgb(255, 238, 200), 14)
	end

	function make.Podium(m)
		box(m, 0, 1.9, 0, 2.6, 3.8, 1.8, navy, 0.1)
		box(m, 0, 4, 0, 3, 0.24, 2.4, pale, 0.05, CFrame.Angles(math.rad(-16), 0, 0))
		cyl(m, 0, 2.4, -0.94, 0.8, 0.08, rgb(236, 192, 84), 16, nil, CFrame.Angles(math.pi / 2, 0, 0))
	end

	function make.HospBed(m)
		box(m, 0, 2.1, 0, 3.6, 0.3, 7.6, steel, 0.05)
		box(m, 0, 2.55, 0, 3.4, 0.6, 7.3, white, 0.18)
		box(m, 0, 2.7, -1, 3.5, 0.6, 4.8, rgb(96, 190, 206), 0.18)
		box(m, 0, 3, 2.9, 2.4, 0.5, 1.3, white, 0.2)
		box(m, 0, 3, 3.85, 3.7, 2.4, 0.2, rgb(214, 220, 224), 0.06)
		box(m, 0, 2.6, -3.85, 3.7, 1.6, 0.2, rgb(214, 220, 224), 0.06)
		for _, x in { -1.8, 1.8 } do
			box(m, x, 3.3, 1, 0.12, 0.14, 3, steel)
			for _, z in { -3.2, 3.2 } do
				cyl(m, x * 0.86, 0.35, z, 0.34, 0.24, dark, 8, nil, CFrame.Angles(0, 0, math.pi / 2))
				box(m, x * 0.86, 1.3, z, 0.16, 1.6, 0.16, steel)
			end
		end
		cyl(m, 2.9, 3.6, 3, 0.07, 7.2, steel, 6)
		box(m, 2.9, 0.1, 3, 1.4, 0.14, 1.4, steel)
		box(m, 2.6, 6.6, 3, 0.5, 1, 0.24, rgb(210, 236, 246), 0.08)
		box(m, -2.9, 5, 3.4, 1.9, 1.4, 0.24, dark, 0.06)
		box(m, -2.9, 5, 3.26, 1.6, 1.1, 0.04, rgb(20, 60, 50))
		m.c = rgb(110, 255, 170)
		Kit.tube(m, { V3(-3.6, 5, 3.22), V3(-3.2, 5, 3.22), V3(-3, 5.4, 3.22), V3(-2.8, 4.6, 3.22), V3(-2.6, 5, 3.22), V3(-2.2, 5, 3.22) }, 0.03, 4, 5)
		cyl(m, -2.9, 2.2, 3.5, 0.08, 4.4, steel, 6)
	end

	function make.Curtain(m)
		cyl(m, 0, 8, 0, 0.07, 9, steel, 6, nil, CFrame.Angles(math.pi / 2, 0, 0))
		local rows = {}
		for k = 0, 26 do
			local z = -4.4 + k * 0.24
			local x = math.sin(k * 1.4) * 0.22
			rows[k + 1] = { V3(x, 7.9, z), V3(x * 1.2, 4, z), V3(x * 1.3, 0.9, z) }
		end
		m.c = rgb(122, 204, 196)
		Kit.grid(m, rows, 6, false)
		Kit.grid(m, rows, 7, true)
	end

	function make.OpLamp(m)
		cyl(m, 0, 11.4, 0, 0.12, 3.6, steel, 8)
		m.c = steel
		Kit.tube(m, { V3(0, 9.8, 0), V3(1.6, 9.4, 0), V3(2, 8.6, 0) }, 0.12, 6, 3)
		cyl(m, 2, 8.3, 0, 1.9, 0.5, white, 18, 1.5)
		for k = 0, 5 do
			local a = k * 1.047
			cyl(m, 2 + math.cos(a) * 1.1, 8.03, math.sin(a) * 1.1, 0.36, 0.06, rgb(255, 250, 226), 10)
		end
	end

	function make.MedCabinet(m)
		box(m, 0, 3.6, 0, 6, 7.2, 1.6, white, 0.08)
		for _, x in { -1.45, 1.45 } do
			box(m, x, 5, -0.82, 2.6, 3.6, 0.06, rgb(170, 214, 224))
			box(m, x, 1.7, -0.82, 2.6, 2.4, 0.08, rgb(214, 220, 224))
		end
		local cols = { rgb(230, 96, 84), rgb(240, 184, 70), rgb(96, 170, 226), rgb(120, 200, 130) }
		for r = 0, 2 do
			for k = 0, 7 do
				box(m, -2.5 + k * 0.7, 3.9 + r * 1.1, -0.88, 0.4, 0.6, 0.06, cols[(k * 3 + r) % 4 + 1])
			end
		end
		box(m, 0, 7.7, -0.4, 1.8, 1, 0.5, teal, 0.08)
		box(m, 0, 7.7, -0.68, 0.7, 0.2, 0.06, white)
		box(m, 0, 7.7, -0.68, 0.2, 0.7, 0.06, white)
	end

	function make.Sofa(m)
		local c = rgb(120, 62, 52)
		box(m, 0, 1.2, 0, 8, 1.2, 3.2, c, 0.2)
		box(m, 0, 2.6, 1.3, 8, 2.4, 0.9, c, 0.24)
		for _, x in { -3.8, 3.8 } do
			box(m, x, 1.8, 0, 0.9, 1.8, 3.3, c, 0.24)
		end
		for _, x in { -1.7, 1.7 } do
			box(m, x, 1.95, -0.3, 3.2, 0.5, 2.4, rgb(140, 76, 64), 0.16)
		end
	end

	function make.Bunks(m)
		for _, x in { -3.6, 3.6 } do
			for _, z in { -1.7, 1.7 } do
				box(m, x, 3.6, z, 0.24, 7.2, 0.24, dark)
			end
		end
		for _, y in { 1.8, 5.4 } do
			box(m, 0, y, 0, 7.2, 0.24, 3.5, dark)
			box(m, 0, y + 0.4, 0, 7, 0.6, 3.3, white, 0.16)
			box(m, 0.9, y + 0.56, 0, 5, 0.56, 3.4, rgb(160, 40, 36), 0.16)
			box(m, -2.7, y + 0.86, 0, 1.2, 0.4, 2.2, white, 0.16)
		end
		for k = 0, 4 do
			box(m, 3.75, 1 + k * 1.2, 0, 0.14, 0.14, 1.4, steel)
		end
	end

	function make.Kitchen(m)
		box(m, -1.6, 1.8, 0, 11, 3.6, 2.4, rgb(210, 206, 198), 0.06)
		box(m, -1.6, 3.7, -0.1, 11.2, 0.24, 2.7, dark, 0.04)
		box(m, -1.6, 7.6, 0.5, 11, 2.4, 1.4, rgb(210, 206, 198), 0.06)
		for k = 0, 4 do
			box(m, -5.9 + k * 2.15, 1.9, -1.23, 1.9, 2.8, 0.06, rgb(184, 178, 168))
			box(m, -5.9 + k * 2.15, 7.6, -0.23, 1.9, 2, 0.06, rgb(184, 178, 168))
		end
		box(m, 5.4, 3.6, 0, 3, 7.2, 2.6, rgb(190, 196, 202), 0.1)
		box(m, 5.4, 4.6, -1.32, 2.8, 0.06, 0.04, dark)
		box(m, 4.3, 5.8, -1.4, 0.12, 1.4, 0.12, dark)
		box(m, -4, 3.84, -0.1, 2, 0.1, 1.4, steel)
		box(m, 1.6, 4.4, 0.1, 1.2, 1.3, 1.1, rgb(196, 48, 40), 0.08)
		for _, x in { -1.4, -0.5 } do
			cyl(m, x, 3.86, 0, 0.4, 0.06, rgb(70, 72, 78), 12)
		end
	end

	function make.TableSet(m)
		cyl(m, 0, 2.9, 0, 2.7, 0.24, pale, 20)
		cyl(m, 0, 1.4, 0, 0.24, 2.8, dark, 8)
		cyl(m, 0, 0.1, 0, 1.3, 0.2, dark, 14)
		for k = 0, 3 do
			local a = k * math.pi / 2 + 0.5
			local x, z = math.cos(a) * 3.7, math.sin(a) * 3.7
			cyl(m, x, 1.75, z, 0.9, 0.26, rgb(176, 44, 38), 14)
			cyl(m, x, 0.85, z, 0.14, 1.7, steel, 6)
			cyl(m, x, 0.06, z, 0.7, 0.12, steel, 10)
		end
		box(m, 0.5, 3.1, -0.4, 1.5, 0.2, 1.5, rgb(214, 160, 84), 0.04)
		cyl(m, -0.9, 3.3, 0.6, 0.24, 0.6, white, 8)
	end

	function make.TurnoutRack(m)
		box(m, 0, 7, 0.6, 14, 0.24, 1.6, dark)
		box(m, 0, 5.8, 0.6, 14, 0.18, 0.18, steel)
		for _, x in { -6.9, 6.9 } do
			box(m, x, 3.6, 0.6, 0.24, 7.2, 1.6, dark)
		end
		for k = -2.5, 2.5 do
			local x = k * 2.2
			box(m, x, 4.4, 0.4, 1.6, 2.4, 0.8, rgb(196, 164, 106), 0.14)
			for _, y in { 3.5, 4.5 } do
				box(m, x, y, 0.4, 1.66, 0.26, 0.86, rgb(226, 240, 60), 0.05)
			end
			for _, s in { -1, 1 } do
				box(m, x + s * 1, 4.2, 0.4, 0.42, 1.9, 0.5, rgb(186, 154, 98), 0.1)
				box(m, x + s * 0.4, 2.3, 0.4, 0.62, 1.8, 0.6, rgb(186, 154, 98), 0.08)
				box(m, x + s * 0.4, 0.5, 0.2, 0.6, 1, 1.1, dark, 0.1)
			end
			m.c = k < 0 and rgb(206, 44, 34) or rgb(236, 184, 40)
			Kit.sphere(m, CFrame.new(x, 7.5, 0.5), V3(0.72, 0.6, 0.86), 6, 10, 4)
			box(m, x, 7.3, 0.5, 1.8, 0.1, 2.2, m.c, 0.04)
		end
	end

	function make.HoseRack(m)
		for _, x in { -4.8, 4.8 } do
			box(m, x, 3.2, 0, 0.24, 6.4, 2, dark)
		end
		for r = 0, 1 do
			box(m, 0, 0.4 + r * 3.1, 0, 9.6, 0.2, 2, dark)
			for k = -1, 1 do
				local cy = 1.86 + r * 3.1
				for q = 0, 2 do
					local ring, rr = {}, 0.5 + q * 0.38
					for a = 0, 14 do
						local t = a / 14 * math.pi * 2
						ring[a + 1] = V3(k * 3.1 + math.cos(t) * rr, cy + math.sin(t) * rr, 0)
					end
					m.c = r == 0 and rgb(226, 206, 150) or rgb(206, 60, 44)
					Kit.tube(m, ring, 0.2, 5, 3)
				end
			end
		end
	end

	function make.WallLadder(m)
		for _, y in { 0, 1.6 } do
			box(m, 0, y, 0, 20, 0.22, 0.24, rgb(214, 218, 222))
		end
		for k = 0, 12 do
			box(m, -9.6 + k * 1.6, 0.8, 0, 0.16, 1.6, 0.16, rgb(214, 218, 222))
		end
		for _, x in { -6, 6 } do
			box(m, x, 0.8, 0.3, 0.3, 2.4, 0.4, rgb(206, 48, 36))
		end
	end

	function make.Workbench(m)
		box(m, 0, 3, 0, 10, 0.3, 3, wood, 0.05)
		for _, x in { -4.6, 4.6 } do
			box(m, x, 1.5, 0, 0.4, 3, 2.6, dark)
		end
		box(m, 2.4, 1.6, 0, 3.6, 2.4, 2.4, rgb(196, 44, 36), 0.06)
		for k = 0, 2 do
			box(m, 2.4, 0.9 + k * 0.76, -1.22, 3.3, 0.6, 0.06, rgb(160, 34, 28))
		end
		box(m, 0, 6, 1.4, 10, 4.4, 0.2, rgb(70, 76, 86))
		for k = 0, 6 do
			box(m, -4 + k * 1.3, 6.4 - (k % 2) * 0.8, 1.24, 0.22, 1.5, 0.12, k % 3 == 0 and rgb(236, 184, 40) or steel, 0, CFrame.Angles(0, 0, k * 0.1))
		end
		box(m, -3, 3.6, -0.4, 1.2, 0.9, 1.4, rgb(60, 110, 160), 0.08)
	end

	function make.FirePole(m)
		cyl(m, 0, 9, 0, 0.22, 18, rgb(236, 192, 84), 12)
		cyl(m, 0, 0.2, 0, 2.6, 0.4, rgb(196, 44, 36), 20)
		cyl(m, 0, 17.8, 0, 2.8, 0.3, rgb(236, 192, 84), 20)
		cyl(m, 0, 17.6, 0, 2.3, 0.2, rgb(16, 16, 20), 20)
	end

	function make.GlassCounter(m)
		box(m, 0, 1.1, 0, 12, 2.2, 2.8, rgb(58, 46, 40), 0.06)
		box(m, 0, 3, 0.2, 11.8, 1.4, 2.2, rgb(150, 196, 210), 0.03)
		box(m, 0, 3.8, 0, 12.1, 0.16, 2.9, rgb(190, 214, 222), 0.03)
		for k = -2, 2 do
			gear(m, k % 2 == 0 and "Pistol" or "Taser", CFrame.new(k * 2.2 + 0.4, 3.1, -1) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(0, 0, 0))
		end
	end

	function make.Register(m)
		box(m, 0, 0.4, 0, 1.8, 0.8, 1.6, dark, 0.08)
		box(m, 0, 1.2, 0.4, 1.6, 0.9, 0.2, dark, 0.04, CFrame.Angles(math.rad(-16), 0, 0))
		box(m, 0, 1.2, 0.52, 1.36, 0.7, 0.04, rgb(110, 255, 170), 0, CFrame.Angles(math.rad(-16), 0, 0))
	end

	function make.GunWall(m)
		box(m, 0, 5.4, 0.3, 24, 9.4, 0.3, rgb(74, 58, 46))
		for k = 0, 11 do
			box(m, 0, 1.2 + k * 0.78, 0.12, 24, 0.08, 0.06, rgb(48, 38, 32))
		end
		for r = 0, 1 do
			for k = 0, 2 do
				local name = ({ "Rifle", "Shotgun", "SMG" })[(k + r) % 3 + 1]
				gear(m, name, CFrame.new(-7.4 + k * 7.4, 7.6 - r * 2.4, -0.2) * CFrame.Angles(0, math.pi / 2, 0))
			end
		end
		for k = 0, 6 do
			gear(m, k % 3 == 2 and "SMG" or "Pistol", CFrame.new(-9.4 + k * 3.2, 2.7, -0.2) * CFrame.Angles(0, math.pi / 2, 0))
		end
	end

	function make.AmmoShelf(m)
		for _, x in { -4, 4 } do
			box(m, x, 3.4, 0, 0.24, 6.8, 1.8, dark)
		end
		local cols = { rgb(206, 60, 44), rgb(58, 110, 74), rgb(226, 176, 60), rgb(66, 96, 140) }
		local rng = Random.new(4)
		for r = 0, 3 do
			box(m, 0, 0.5 + r * 1.7, 0, 8, 0.16, 1.8, dark)
			for k = 0, 6 do
				if rng:NextNumber() < 0.86 then
					local h = rng:NextNumber(0.6, 1.2)
					box(m, -3.3 + k * 1.1, 0.58 + r * 1.7 + h / 2, 0, 0.94, h, 1.3, cols[rng:NextInteger(1, 4)], 0.04)
				end
			end
		end
	end

	function make.Target(m)
		box(m, 0, 4.6, 0, 3.4, 4.6, 0.1, rgb(240, 236, 224))
		local rings = { rgb(30, 32, 36), rgb(240, 236, 224), rgb(66, 130, 206), rgb(214, 60, 48), rgb(246, 206, 60) }
		for k, c in rings do
			cyl(m, 0, 4.7, -0.05 - k * 0.012, 1.6 - (k - 1) * 0.33, 0.03, c, 20, nil, CFrame.Angles(math.pi / 2, 0, 0))
		end
		box(m, 0, 7.3, 0, 0.12, 1, 0.12, steel)
	end

	function make.Plant(m)
		cyl(m, 0, 0.8, 0, 0.8, 1.6, rgb(214, 208, 198), 12, 1.05)
		for k = 0, 8 do
			local a = k * 0.7
			local d = V3(math.cos(a), 0, math.sin(a))
			local s = V3(-d.Z, 0, d.X)
			local rows = {}
			for i = 0, 4 do
				local t = i / 4
				local c = V3(0, 1.5, 0) + d * (t * 1.9) + V3(0, math.sin(t * 2) * (2.2 + k % 3 * 0.5), 0)
				local w = math.sin(t * math.pi) * 0.42 + 0.03
				rows[i + 1] = { c - s * w, c + s * w }
			end
			m.c = k % 2 == 0 and rgb(70, 132, 70) or rgb(90, 154, 80)
			Kit.grid(m, rows, 10 + k, false)
			Kit.grid(m, rows, 40 + k, true)
		end
	end

	function make.Printer(m)
		box(m, 0, 1.4, 0, 2.4, 2.8, 2, rgb(206, 210, 214), 0.1)
		box(m, 0, 3, 0, 2.6, 0.5, 2.2, dark, 0.1)
	end

	-- red and blue bar for the police, amber for tow trucks. Lenses are separate parts.
	function make.LightBarBase(m)
		box(m, 0, 0.14, 0, 5, 0.28, 0.9, dark, 0.08)
		box(m, 0, 0.46, 0, 0.7, 0.4, 0.86, rgb(210, 214, 220), 0.06)
		for _, x in { -1.8, 1.8 } do
			box(m, x, -0.1, 0, 0.3, 0.3, 0.6, dark)
		end
	end

	return make
end
