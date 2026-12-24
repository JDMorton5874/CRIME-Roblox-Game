--[[
	Story: the missions. One table per mission, one row per stage, played from top to bottom.
	Each stage starts at once when the one before is done, and every stage is a checkpoint.

	kind     what has to happen
	steal    get into the car at `at` { x, y, z, yaw }, or where the chased car stopped
	escape   lose every star
	deliver  bring the car to `to` { x, y, z, name } and stop
	points   drive through every road junction in `list` before `time` is over
	jump     land the stunt jump `id`
	bomb     stay faster than `mph` for `time` seconds
	chase    ram a car that runs away until it stops
	heat     stars that come with the start of the stage. say: what is said while you drive
	time     seconds for the stage. hp: the car must not get below this. crew: so many cars of a rival crew ram you
]]
local Story = {}
Story.medals = { "Gold", "Silver", "Bronze" }
Story.bonus = { 1.5, 1.2, 1 }
Story.slower = { 1, 1.4 } -- times the gold time: still gold, still silver
Story.replay = 0.4 -- share of the pay when it was done before
Story.paint = "Gold" -- for the last one

local DOCK = { -160, 0, 920, "Rustport Chop Dock" }
local BARN = { -640, 0, -1110, "Old Orchard Barn" }
local HANGAR = { 1330, 6, 1010, "Dustbowl Hangar" }
local BONEYARD = { 2080, 6, 1312, "Plane Boneyard" }

Story.list = {
	{
		id = "cold", name = "Cold Start", from = "MARLOW", at = { -612, 0.7, 150, "Old Town Lot" }, pay = 15000, gold = 100,
		hook = "Real work this time. Old Town, come and see me.",
		stages = {
			{ kind = "steal", text = "Steal the Takt from the shop car park", car = "Takt", at = { -675.5, 0.7, -378, 0 }, say = {
				{ "MARLOW", "You drive like you mean it. Good." }, { "MARLOW", "There's a blue Takt at the shops. The owner is at lunch." }, { "MARLOW", "Long lunch." } } },
			{ kind = "escape", text = "Lose the cops", heat = 2, say = { { "MARLOW", "And there goes the alarm. Told you it was a nice car." } } },
			{ kind = "deliver", text = "Bring the Takt to Rustport in one piece", to = DOCK, time = 60, hp = 55, say = { { "MARLOW", "Clean. Take it to the Chop Dock, the buyer leaves soon." }, { "MARLOW", "And don't scratch it. I already sold it." } } },
		},
	},
	{
		id = "leap", name = "Leap of Faith", from = "DEX", at = { 430, 0.6, 300, "Redline Park" }, pay = 18000, gold = 90,
		hook = "I film cars that shouldn't fly. You in? Redline Park.",
		stages = {
			{ kind = "jump", text = "Jump the river", id = "river", time = 60, say = {
				{ "DEX", "You're the driver? You look taller on the phone." }, { "DEX", "First shot: over the river. Ninety or more, and don't lift." } } },
			{ kind = "jump", text = "Jump off Garage Row", id = "row", time = 75, say = { { "DEX", "YES! Got it! Back up the hill, Garage Row." }, { "DEX", "Same thing, just higher." } } },
			{ kind = "jump", text = "Jump into the Dustbowl", id = "dust", time = 85, heat = 2, say = { { "DEX", "Last one. Dustbowl. Oh, and the cops watch my channel. If you've got a barrel roll in you, now's the time." } } },
		},
	},
	{
		id = "fifty", name = "Fifty-Five", from = "MARLOW", at = { -400, 0.6, 183, "Eighteen Plaza" }, pay = 25000, gold = 115,
		hook = "Easy one. In and out. Meet me at the Plaza.",
		stages = {
			{ kind = "steal", text = "Steal the Vandal behind the hospital", car = "Vandal", at = { 80, 0.6, -354, 90 }, say = {
				{ "MARLOW", "Black Vandal, alley behind the hospital. Keys are in it." }, { "MARLOW", "Now that I say it out loud, that is a bit strange." } } },
			{ kind = "bomb", text = "Stay above 55 mph", mph = 55, time = 55, crew = 2, crewTop = 116, say = {
				{ "MARLOW", "Okay. Don't panic. Somebody wired that car." }, { "MARLOW", "Under fifty-five it goes off. And whoever wired it is right behind you." },
				{ "MARLOW", "Red wire... no. The other red wire." }, { "MARLOW", "Stay on the big roads. Turn early." } } },
			{ kind = "deliver", text = "Hide the car at the orchard", to = BARN, time = 60, say = { { "MARLOW", "It's off! It's off. You can breathe." }, { "MARLOW", "The barn. North, behind Maple Heights. Slow down if you like." } } },
		},
	},
	{
		id = "repo", name = "Repo", from = "MRS. CALLOWAY", at = { -1077, 0.6, 359, "Beach car park" }, pay = 30000, gold = 130,
		hook = "A young man has my car. I'd like it back. The beach car park, please.",
		stages = {
			{ kind = "chase", text = "Ram him or stay on his tail", car = "Raiju", top = 118, say = {
				{ "MRS. CALLOWAY", "He borrowed it in spring. It is no longer spring." }, { "MRS. CALLOWAY", "Dents are fine. Losing him is not." } } },
			{ kind = "steal", text = "Get into the Raiju", car = "Raiju", say = { { "MRS. CALLOWAY", "Lovely. Now drive it home." } } },
			{ kind = "escape", text = "Lose the cops", heat = 3, say = { { "MRS. CALLOWAY", "Ah. He called the police. On me, in my own car." } } },
			{ kind = "deliver", text = "Bring her car back", to = { -1080, 0.6, 336, "Behind the Atelier" }, hp = 35, crew = 1, say = { { "MRS. CALLOWAY", "Behind the Atelier. Mind the hedge." }, { "MRS. CALLOWAY", "Is that one of his friends? How rude." } } },
		},
	},
	{
		id = "down", name = "Downhill", from = "DEX", at = { 405, 30, -960, "Switchback Pass" }, pay = 40000, gold = 120,
		hook = "Mountain. Sunset. Somebody else's Tangent. Bottom of Switchback Pass.",
		stages = {
			{ kind = "points", text = "Race up the mountain", list = { "M1", "M2", "M3", "M4", "M5" }, time = 50, say = {
				{ "DEX", "The light's perfect for one minute. Go go go." }, { "DEX", "Hit nitro on the straights. Handbrake in the hairpins." } } },
			{ kind = "steal", text = "Steal the Tangent at the tower", car = "Tangent", at = { 1282, 261.8, -1196, 40 }, say = { { "DEX", "There she is. Two hundred miles an hour, parked." } } },
			{ kind = "points", text = "Down the back side", list = { "M6", "M7", "M8", "M9", "M10", "R11" }, time = 48, heat = 3, say = { { "DEX", "Cops! That's not in the script. Keep rolling!" }, { "DEX", "Down the back side. Brakes are for people with time." } } },
			{ kind = "escape", text = "Lose the cops", say = { { "DEX", "Shake them. I'll cut around it." } } },
			{ kind = "deliver", text = "Bring the Tangent to the airstrip", to = HANGAR, hp = 40, crew = 2, crewTop = 128, say = { { "DEX", "Hangar at the airstrip. Uh, who are those guys?" }, { "DEX", "Keep rolling, keep rolling! That's a wrap." } } },
		},
	},
	{
		id = "pier", name = "Pier Pressure", from = "DEX", at = { -1240, 0.8, 176, "Palm Pier" }, pay = 50000, gold = 125,
		hook = "Beach day! Bring nothing. Palm Pier.",
		stages = {
			{ kind = "steal", text = "Take the Falce at the end of the pier", car = "Falce", at = { -1410, 2.9, 120, 90 }, say = {
				{ "DEX", "See the red one by the big wheel? Not ours. Yet." }, { "DEX", "The owner rides the wheel. He can see everything. Everything!" } } },
			{ kind = "points", text = "Off the pier and through the city", list = { "C13", "C23", "C33", "C43", "C53", "C54" }, time = 42, heat = 2, crew = 2, crewTop = 126, say = {
				{ "DEX", "He called his friends. AND the cops. Who does that?" }, { "DEX", "They'll come at you from the sides. Brake, let them miss." } } },
			{ kind = "jump", text = "Shake them over the river", id = "river", time = 70, say = { { "DEX", "The river! They won't follow you over the river!" } } },
			{ kind = "escape", text = "Lose the cops", heat = 3, say = { { "DEX", "Best beach day ever." } } },
			{ kind = "deliver", text = "Bring the Falce to Rustport", to = DOCK, time = 65, hp = 40, say = { { "DEX", "Marlow's dock. He'll act like he's not impressed." } } },
		},
	},
	{
		id = "rush", name = "Rush Hour", from = "MARLOW", at = { -560, 0.6, -60, "Downtown" }, pay = 60000, gold = 110,
		hook = "Nine drops, one minute, no questions. Downtown.",
		stages = {
			{ kind = "steal", text = "Steal the Hush next to the bank", car = "Hush", at = { -474, 0.6, -83, 0 }, say = { { "MARLOW", "It's electric. Nobody hears you coming." }, { "MARLOW", "They'll hear you leaving, though." } } },
			{ kind = "points", text = "Drive through every drop", list = { "C43", "C44", "C54", "C53", "C52", "C42", "C32", "C33", "C23" }, time = 58, heat = 3, say = {
				{ "MARLOW", "Nine corners. Don't stop, just drive through." }, { "MARLOW", "My people are quick. Be quicker." } } },
			{ kind = "escape", text = "Lose the cops", heat = 4, say = { { "MARLOW", "That woke up the whole department." }, { "MARLOW", "A paint shop would help. Just saying." } } },
			{ kind = "deliver", text = "Drop the Hush at the dock", to = DOCK, time = 65, hp = 40, say = { { "MARLOW", "Dock. I'm buying dinner. Not a big dinner." } } },
		},
	},
	{
		id = "sand", name = "Sandstorm", from = "MRS. CALLOWAY", at = { 1818, 6.4, 1147, "Dry Creek" }, pay = 90000, gold = 140,
		hook = "I have found something in the desert. Dry Creek. Bring sunglasses.",
		stages = {
			{ kind = "steal", text = "Take the Dune", car = "Dune", at = { 1822, 6.5, 1178, 0 }, say = { { "MRS. CALLOWAY", "Take the Dune. Yours would only sulk in the sand." } } },
			{ kind = "points", text = "Around the canyon", list = { "B8", "B7", "B6", "B5" }, time = 50, crew = 2, crewCar = "Dune", crewTop = 104, say = { { "MRS. CALLOWAY", "I used to race here, you know." }, { "MRS. CALLOWAY", "I won." } } },
			{ kind = "jump", text = "Jump Rattlesnake Ridge", id = "ridge", time = 60, say = { { "MRS. CALLOWAY", "Now the ridge. Close your eyes if you must." } } },
			{ kind = "escape", text = "Lose the cops", heat = 4, say = { { "MRS. CALLOWAY", "Goodness, a road block. How flattering." } } },
			{ kind = "deliver", text = "Bring the Dune to the boneyard", to = BONEYARD, say = { { "MRS. CALLOWAY", "The plane boneyard. My plane is the one with wings." } } },
		},
	},
	{
		id = "fort", name = "Eighteen", from = "MARLOW", at = { 1130, 5.8, 262, "Dustbowl" }, pay = 250000, gold = 170,
		hook = "This is it. The big one. Everybody is waiting in the Dustbowl.",
		stages = {
			{ kind = "steal", text = "Steal the Bulwark out of Fort 18", car = "Bulwark", at = { 1530, 5.3, 262, 90 }, say = {
				{ "MARLOW", "Fort 18. One armoured truck. Zero ideas how you get out." }, { "DEX", "I'm filming either way." }, { "MRS. CALLOWAY", "Do be careful with the paint, dear." } } },
			{ kind = "points", text = "Smash your way to the highway", list = { "E1", "R13", "R12", "G2" }, time = 60, heat = 5, say = {
				{ "MARLOW", "FIVE stars! Go! Don't steer around them, steer through them!" }, { "DEX", "This is the best day of my life." } } },
			{ kind = "bomb", text = "Outrun the helicopter", mph = 60, time = 35, crew = 2, crewTop = 120, say = { { "MARLOW", "They're tracking you. Keep it above sixty, I'm jamming the signal!" }, { "MARLOW", "Almost... almost..." } } },
			{ kind = "escape", text = "Lose every last star", say = { { "MARLOW", "Signal's dead. Now disappear." } } },
			{ kind = "deliver", text = "Bring it home to Rustport", to = DOCK, say = { { "MRS. CALLOWAY", "Splendid. Truly splendid." }, { "MARLOW", "Remember the first day? One little Kitsune." }, { "MARLOW", "Come home, driver." } } },
		},
	},
}
for i, m in Story.list do
	Story[m.id] = m
	m.n = i
	m.pos = Vector3.new(m.at[1], m.at[2], m.at[3])
	m.place = m.at[4]
end

-- the mission that comes next for this save, or nothing when all are done
function Story.next(story: any): any
	return Story.list[(story and story.at or 0) + 1]
end

function Story.medal(m: any, t: number): number
	return t <= m.gold * Story.slower[1] and 1 or t <= m.gold * Story.slower[2] and 2 or 3
end

return Story
