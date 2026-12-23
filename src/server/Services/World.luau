--[[
	World: the clock and the wanted boards. Lamps, signals and the sky follow the clock on each device.
]]
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local World = {}
local DAY = 14 * 60 -- seconds from sunrise to sunset
local NIGHT = 7 * 60

local function clockAt(t: number): number
	local x = t % (DAY + NIGHT)
	if x < DAY then
		return 6 + x / DAY * 12.6
	end
	return (18.6 + (x - DAY) / NIGHT * 11.4) % 24
end

local function boards()
	local list = {}
	for _, p in Players:GetPlayers() do
		local h = p:GetAttribute("Heat") or 0
		if h > 0 then
			table.insert(list, { p.DisplayName, h })
		end
	end
	table.sort(list, function(a, b)
		return a[2] > b[2]
	end)
	local text = "WANTED"
	if #list == 0 then
		text ..= "\nNobody. Enjoy the coffee."
	end
	for i = 1, math.min(3, #list) do
		text ..= "\n" .. list[i][1] .. "  " .. string.rep("*", list[i][2])
	end
	for _, b in CollectionService:GetTagged("WantedBoard") do
		local label = b:FindFirstChildWhichIsA("TextLabel", true)
		if label and label.Text ~= text then
			label.Text = text
		end
	end
end

function World.start()
	local began = os.clock() - DAY * 0.42 -- servers open in the late morning
	task.spawn(function()
		local n = 0
		while true do
			if not workspace:GetAttribute("FreezeClock") then
				Lighting.ClockTime = clockAt(os.clock() - began)
			end
			n += 1
			if n % 6 == 0 then
				pcall(boards)
			end
			task.wait(0.5)
		end
	end)
end

return World
