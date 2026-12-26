--[[
	Client: starts every part of the game on the player's device, in order.
]]
local Modules = script:WaitForChild("Modules")

local order = { "State", "Audio", "Ui", "Radio", "Sky", "CarFx", "Drive", "Crash", "Cabin", "Limp", "Blast", "Smash", "Bodies", "Gps", "Hud", "Menus", "Pads", "Boost", "Stunts", "Belt", "Stance", "Patrol", "Hurt", "Guns", "Scenes", "Puzzle", "Phone", "Missions", "Events", "Arrest", "Parking", "Opening", "Welcome" }
for _, name in order do
	local m = Modules:WaitForChild(name)
	local ok, err = pcall(function()
		local mod = require(m)
		if mod.start then
			mod.start()
		end
	end)
	if not ok then
		warn("[Client] " .. name .. " did not start:", err)
	end
end
