--[[
	Main: starts every service in order. Data comes last so nobody's save loads before the game is ready for it.
]]
local Services = script.Parent.Services

local order = { "Groups", "Store", "Economy", "Vehicles", "Garages", "Away", "Mastery", "Mechanic", "Npc", "Heat", "Dailies", "HotList", "Crews", "Kits", "Officers", "Combat", "Oof", "Burn", "Calls", "FieldWork", "Extras", "Stunts", "Missions", "Opening", "Events", "World", "Data" }
for _, name in order do
	local ok, err = pcall(function()
		require(Services[name]).start()
	end)
	if not ok then
		warn("[Main] " .. name .. " did not start:", err)
	end
end
