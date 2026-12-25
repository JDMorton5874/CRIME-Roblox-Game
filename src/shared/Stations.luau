--[[
	Stations: what is on the radio. Four stations, and the music of a chase.
	A song is { id, who and what, how loud the recording is to an ear, its length in seconds }. Chase songs also have the
	second where they get going, so nobody runs from the cops to a slow intro.
	Everything comes from the official accounts of Monstercat and APM, who let every game on Roblox use their music. The
	numbers were measured in Studio with an AudioAnalyzer (docs/SOUNDS.md).
]]
local rgb = Color3.fromRGB
local Stations = {}

Stations.list = {
	{
		id = "neon", name = "NEON 98", about = "Electronic, all night long", color = rgb(255, 72, 170),
		songs = {
			{ 7024220835, "Nitro Fun - Easter Egg", 0.311, 204 }, { 7028557220, "Rogue - Motion", 0.279, 238 }, { 7028548115, "Rogue - Move Me", 0.332, 230 },
			{ 5410083549, "Rogue - Let's Talk", 0.326, 230 }, { 7023680426, "Conro - All I Want", 0.322, 217 }, { 7023828725, "Grant - Color", 0.237, 213 },
			{ 5410086445, "Grant - Are We Still Young", 0.273, 216 }, { 7028957903, "Stephen Walking - Glide", 0.435, 196 }, { 5410085189, "Stephen Walking - Odin's Ghost", 0.341, 223 },
			{ 7024254685, "Notaker - From Dust & Ashes", 0.261, 340 }, { 5410084538, "Notaker - The Storm", 0.24, 294 }, { 7023598688, "Bad Computer - Clarity", 0.286, 200 },
			{ 7029024726, "Throttle - Bloom", 0.27, 293 }, { 7023861220, "Half an Orange - Video Games", 0.257, 190 }, { 7024154355, "Laszlo - Feels Like Love", 0.258, 188 },
			{ 7028919492, "SMLE - Found a Reason", 0.255, 167 }, { 5410084188, "WRLD - Hang Up", 0.35, 199 }, { 5410084870, "Dion Timmer - Internet Boy", 0.471, 198 },
			{ 7029051434, "Vindata - Good 4 Me", 0.299, 204 }, { 5410086218, "Noisestorm - Crab Rave", 0.337, 161 }, { 5410081471, "Duumu - Forward", 0.211, 224 },
			{ 5410083447, "Duumu - You Say", 0.207, 201 },
		},
	},
	{
		id = "route", name = "ROUTE 18 FM", about = "Hip hop for the long way home", color = rgb(255, 178, 46),
		songs = {
			{ 1842661542, "Hamilton Birch - Rollin Hard", 0.174, 155 }, { 1835563783, "Paul Erskine - West Coast Hop", 0.217, 180 }, { 9042530059, "Spot On - Express the Madness", 0.18, 132 },
			{ 9043888626, "Hip Hop Shop - Bad Pizza", 0.209, 145 }, { 1840018317, "Juice Music - Buzzin", 0.219, 163 }, { 1840018306, "Juice Music - About to See It", 0.175, 169 },
			{ 9047859694, "Streets of Chicago", 0.2, 82 }, { 1840007094, "Good Lookin", 0.142, 147 }, { 1840398535, "Big City", 0.109, 179 },
			{ 9043873958, "We On Top", 0.108, 119 }, { 9042104909, "Stop 'Til the Break", 0.093, 193 }, { 9040332914, "Red Line - Squad Up", 0.124, 107 },
			{ 9040327518, "Red Line - West Coast Lo Rider", 0.138, 110 }, { 9040335223, "Red Line - Double It Down", 0.149, 109 }, { 1846915608, "In the Lead", 0.151, 122 },
			{ 1848346919, "Jump", 0.07, 136 },
		},
	},
	{
		id = "palm", name = "PALM SOUL", about = "Funk and disco, live from the pier", color = rgb(48, 214, 196),
		songs = {
			{ 1836160504, "AXS - Playful Electro Funk", 0.247, 170 }, { 1836160527, "AXS - Fat Electro Funk", 0.293, 154 }, { 1841590167, "Jeremy Godfrey - Groovy Nights", 0.199, 186 },
			{ 1841590316, "Jeremy Godfrey - Shake Shake", 0.22, 189 }, { 1835974483, "Nicolas Baudino - Disco Nostalgia", 0.178, 171 }, { 1835974840, "Nicolas Baudino - Shiny Dance Floor", 0.206, 180 },
			{ 1835725225, "Disco Sapiens", 0.168, 155 }, { 1841573189, "Richard Myhill - Boogie Fever", 0.234, 175 }, { 1837430539, "Baby I'm Back", 0.203, 152 },
			{ 1837430563, "Huggy Bear", 0.214, 122 }, { 1837265466, "David Rieu - The Hit Man", 0.181, 132 }, { 1847690763, "The Funky Worm", 0.184, 188 },
			{ 1847208412, "Max Greger Jr. - Funky West Coast", 0.196, 156 }, { 1846607248, "Do It", 0.184, 172 }, { 9038367768, "Invasion From Mars - Funky Disco Beats", 0.227, 200 },
			{ 1841266468, "Hot Weather", 0.146, 129 }, { 1845739242, "The Right Groove", 0.109, 156 }, { 1845738513, "Backseat Rock", 0.094, 172 },
		},
	},
	{
		id = "dust", name = "DUST ROCK", about = "Loud guitars, open windows", color = rgb(255, 104, 58),
		songs = {
			{ 9042794312, "Kosinus - Team Spirit", 0.363, 119 }, { 9042794093, "Kosinus - Take It Home", 0.367, 122 }, { 9042791320, "Kosinus - Blow the Roof", 0.389, 121 },
			{ 9042792674, "Kosinus - Muscle Power", 0.307, 131 }, { 9042792092, "Kosinus - Energy Rush", 0.368, 132 }, { 9042791658, "Kosinus - Driving Electro Rock", 0.354, 132 },
			{ 9047437911, "Cezame - Devil Drive", 0.261, 143 }, { 9047439924, "Cezame - The Devil's Highway", 0.254, 139 }, { 9047440024, "Cezame - Wild Ride", 0.267, 173 },
			{ 9047440738, "Cezame - Time Attack", 0.258, 168 }, { 9043204604, "Franck Fossey - Rock'n'Rolla Surf", 0.308, 111 }, { 1836654145, "Livin' It Up", 0.242, 213 },
			{ 1839954239, "Fuzz and Roll", 0.204, 91 }, { 1836705964, "Chart Toppers", 0.222, 109 }, { 1842733417, "Michael Palmer - Retro High", 0.227, 163 },
			{ 1847698188, "Sonoton - Motor Bike", 0.214, 92 }, { 1847233991, "Mac Prindy - Surf Rock", 0.214, 175 }, { 1837036013, "Derek Lewars - Take It", 0.183, 170 },
			{ 9048433849, "Dream Machine", 0.098, 147 },
		},
	},
}

-- the first one also belongs to the very first chase of a new driver
Stations.chase = {
	{ 5410080771, "F.O.O.L - Revenger", 0.313, 222, 36 }, { 5410080475, "Pixel Terror - Machina", 0.318, 224, 44 }, { 5410084346, "Pixel Terror - Amnesia", 0.389, 225, 60 },
	{ 7023617400, "Bad Computer - Destroy Me", 0.225, 240, 70 }, { 7024332460, "Pegboard Nerds - Shaku", 0.345, 203, 46 }, { 7024132063, "Koven - Your Pain", 0.267, 196, 66 },
	{ 7024143472, "Koven - All for Nothing", 0.367, 303, 78 }, { 7028977687, "Stonebank - What Are You Waiting For", 0.407, 255, 76 }, { 7028985831, "Stonebank - Fire", 0.355, 286, 84 },
	{ 5409360995, "Dion Timmer - Shiawase", 0.406, 217, 38 }, { 7028518546, "Protostar - New Horizons", 0.289, 193, 46 }, { 7029061992, "Vindata - Union", 0.258, 237, 42 },
	{ 1842855160, "Run for Your Life", 0.241, 147, 10 }, { 9044545250, "Time Elapsed", 0.189, 185, 22 }, { 1837560230, "Classic Chase", 0.217, 101, 4 }, { 1846910402, "King's Race", 0.23, 86, 0 },
}

for i, s in Stations.list do
	Stations[s.id] = s
	s.seed = i * 977
	s.total = 0
	for _, song in s.songs do
		s.total += song[4]
	end
end

return Stations
