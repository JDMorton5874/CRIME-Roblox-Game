-- Multi: three players on one server, played by a script. Started with StudioTestService:ExecuteMultiplayerTestAsync(3, "multi").
local STS = game:GetService("StudioTestService")
local ok, args = pcall(function() return STS:GetTestArgs() end)
if not ok or args ~= "multi" and args ~= "hand" then return end
local Players, RS, SS = game:GetService("Players"), game:GetService("ReplicatedStorage"), game:GetService("ServerStorage")
local log = {}
local function say(...) table.insert(log, table.concat({ ... }, " ")) print("[MULTI]", ...) end
local function check(what, good, more) say(good and "ok     " or "FAILED ", what, tostring(more == nil and "" or more)) end
local go = Instance.new("RemoteFunction") go.Name = "MultiDo" go.Parent = RS
local t0 = os.clock()
while #Players:GetPlayers() < 3 and os.clock() - t0 < 90 do task.wait(0.5) end
local list = Players:GetPlayers()
check("players joined", #list == 3, #list)
local S = game:GetService("ServerScriptService").Services
local R = {} for _, m in S:GetChildren() do R[m.Name] = require(m) end
local Teams, Config = require(RS.Shared.Teams), require(RS.Shared.Config)
local tests = SS:WaitForChild("_Tests")
local helper = tests.TestServer:Clone() helper.Parent = game:GetService("ServerScriptService") helper.Enabled = true
task.wait(6)
for _, p in list do
	local keep = Instance.new("ScreenGui") -- what lies loose in PlayerGui is gone when a character goes down
	keep.Name, keep.ResetOnSpawn = "Bot", false
	keep.Parent = p.PlayerGui
	for _, n in { "TestBot", "MultiClient" } do local b = tests[n]:Clone() b.Parent = keep b.Enabled = true end
end
task.wait(5)
local function on(p, code) -- a command for the test driver on that player's device
	local r, done = "no answer", false
	task.spawn(function() local good, v = pcall(go.InvokeClient, go, p, code) r, done = good and tostring(v) or "error " .. tostring(v), true end)
	local t = os.clock() while not done and os.clock() - t < 40 do task.wait(0.05) end
	return r
end
local function all(fn) local n = 0 for i, p in list do task.spawn(function() local good, e = pcall(fn, p, i) if not good then say("ERROR", e) end n += 1 end) end while n < #list do task.wait(0.1) end end
local function level(p, team, n) local x = 0 for i = 1, n - 1 do x += Teams.need(i) end R.Data.get(p).xp[team] = x if p:GetAttribute("Team") == team then p:SetAttribute("Level", n) end end
local function own(p, id, x, z, yaw) -- a car of their own at a place
	local uid = R.Garages.addCar(p, id)
	pcall(function() p:RequestStreamAroundAsync(Vector3.new(x, 8, z), 5) end)
	local m, why = R.Vehicles.summon(p, uid, CFrame.new(x, 6.4, z) * CFrame.Angles(0, math.rad(yaw or 0), 0))
	if not m then say("FAILED  car", tostring(why)) return end
	task.wait(0.4) R.Vehicles.sit(p, m, "DriverSeat") task.wait(1.2)
	return m
end
local function done() for _, e in game:GetService("LogService"):GetLogHistory() do if e.messageType == Enum.MessageType.MessageError and not e.message:find("EditableMesh") then say("SERVER ERROR", e.message:sub(1, 200)) end end end
local A, B, C = list[1], list[2], list[3]
if args == "hand" then
	-- C rides with A, B is parked further on. Commands: ReplicatedStorage.MultiDo:InvokeClient(player, "pad 60 2 gas")
	all(function(p, i) on(p, "ask Starter " .. ({ "Pocket", "Regent", "Grit" })[i]) end)
	task.wait(3) for _, p in list do R.Opening.cancel(p) p:SetAttribute("Opening", nil) R.Heat.clear(p) R.Data.get(p).tut = 99 R.Data.touch(p, "tut") end
	task.wait(1) local a = own(A, "Vandal", 1440, 1330) own(B, "Pocket", 1455, 1100)
	R.Vehicles.eject(C) task.wait(0.4) R.Vehicles.sit(C, a, "PassengerSeat")
	workspace:SetAttribute("Hand", "ready")
	while workspace:GetAttribute("Hand") ~= "done" do task.wait(0.5) end
	STS:EndTest("by hand, done")
	return
end

-- everybody picks a car in the same second
local g = {}
all(function(p, i) say("starter", p.Name, on(p, "ask Starter " .. ({ "Pocket", "Regent", "Grit" })[i])) end)
task.wait(1)
local close = 999
for i, p in list do for j, q in list do if i < j then local a, b = R.Vehicles.position(p), R.Vehicles.position(q) if a and b then close = math.min(close, (a - b).Magnitude) end end end g[p:GetAttribute("Garage") or 0] = true end
local n = 0 for _ in g do n += 1 end
check("three different garages", n == 3 and not g[0], n)
check("nobody starts inside somebody else", close > 12, string.format("%.0f studs", close))
all(function(p) on(p, "pad 85 4 gas") end)
local w = os.clock() while os.clock() - w < 60 do local any = false for _, p in list do any = any or p:GetAttribute("Opening") end if not any then break end task.wait(0.5) end
for _, p in list do check("opening finished for " .. p.Name, R.Data.get(p).tut >= 1, "tut " .. R.Data.get(p).tut .. " cash " .. R.Data.get(p).cash) end
for _, p in list do R.Data.get(p).tut = 99 R.Data.touch(p, "tut") R.Heat.clear(p) R.Data.get(p).stats.boosted = 2 end

-- two players' cars crash
local a, b = own(A, "Vandal", 1440, 1300), own(B, "Pocket", 1440, 1180)
if a and b then
	local at = b.PrimaryPart.Position
	say("ram:", on(A, "pad 95 1.6 gas"):sub(1, 120)) task.wait(0.6)
	check("the parked player car was pushed", (b.PrimaryPart.Position - at).Magnitude > 6, string.format("%.0f studs", (b.PrimaryPart.Position - at).Magnitude))
	check("both cars took damage", a:GetAttribute("Hp") < 100 and b:GetAttribute("Hp") < 100, a:GetAttribute("Hp") .. " and " .. b:GetAttribute("Hp"))
	-- head on, both at 70
	R.Vehicles.fix(a) R.Vehicles.fix(b)
	R.Vehicles.place(a, CFrame.new(1440, 6.4, 1330)) R.Vehicles.place(b, CFrame.new(1440, 6.4, 1130) * CFrame.Angles(0, math.pi, 0)) task.wait(1.5)
	local far = 0
	task.spawn(on, A, "pad 70 1.5 gas") task.spawn(on, B, "pad 70 1.5 gas")
	local t = os.clock() while os.clock() - t < 3 do far = math.max(far, a.PrimaryPart.AssemblyLinearVelocity.Magnitude, b.PrimaryPart.AssemblyLinearVelocity.Magnitude) task.wait(0.05) end
	check("head-on: nobody passes through and nobody is shot away", a.PrimaryPart.Position.Z > b.PrimaryPart.Position.Z and far < 190, string.format("A %.0f B %.0f, fastest %.0f, damage %.0f and %.0f", a.PrimaryPart.Position.Z, b.PrimaryPart.Position.Z, far, a:GetAttribute("Hp"), b:GetAttribute("Hp")))
end
-- a friend in the passenger seat
if a then
	R.Vehicles.eject(C) task.wait(0.3)
	check("a friend can ride along", R.Vehicles.sit(C, a, "PassengerSeat"))
	task.wait(1) on(A, "pad 60 1.5 gas") task.wait(0.3)
	check("and stays in the seat while driving", a.PassengerSeat.Occupant ~= nil and R.Vehicles.position(C) and (C.Character.PrimaryPart.Position - a.PrimaryPart.Position).Magnitude < 8)
	-- the driver has a hand on the dial
	on(A, "radio palm") task.wait(1.5)
	local ra, rc = on(A, "radio"), on(C, "radio")
	check("the friend hears the driver's station", ra:sub(1, 4) == "palm" and rc:match("^[^|]+|[^|]+") == ra:match("^[^|]+|[^|]+"), ra .. "  //  " .. rc)
	on(A, "radio off") task.wait(1)
	check("and nothing when the driver turns it off", on(C, "radio"):sub(1, 3) == "off", on(C, "radio"))
	check("the way out is on the friend's screen", on(C, "shown Ride") == "true", on(C, "shown Ride"))
	-- jumping out at speed
	R.Vehicles.place(a, CFrame.new(1440, 6.4, 1330)) task.wait(1)
	task.spawn(on, A, "pad 90 2 gas") task.wait(1)
	on(C, "send Exit") task.wait(0.4)
	local far, t = 0, os.clock() while os.clock() - t < 2.5 do local r = C.Character.PrimaryPart far = math.max(far, r.AssemblyLinearVelocity.Magnitude) task.wait(0.05) end
	check("a friend can jump out while driving and lands on their feet", C.Character.Humanoid.Health > 0 and C.Character.Humanoid.SeatPart == nil and C.Character.PrimaryPart.Position.Y > 4 and C.Character.PrimaryPart.Position.Y < 14, string.format("fastest %.0f, height %.1f, health %.0f", far, C.Character.PrimaryPart.Position.Y, C.Character.Humanoid.Health))
	-- both through the windshield. Everybody wakes up somewhere else, in a car of their own
	local wall = tests.Lab and require(tests.Lab).wall(1150)
	R.Vehicles.fix(a) R.Vehicles.place(a, CFrame.new(1440, 6.4, 900) * CFrame.Angles(0, math.pi, 0)) task.wait(1)
	check("back in the passenger seat", R.Vehicles.sit(C, a, "PassengerSeat")) task.wait(1)
	local oldA, oldC = A.Character, C.Character
	R.Heat.move(B, CFrame.new(1470, 9, 1120)) task.wait(1)
	task.spawn(on, A, "pad 118 3 gas") task.wait(2.6)
	check("both go out through the windshield", oldA:GetAttribute("Out") == true and oldC:GetAttribute("Out") == true, tostring(oldA:GetAttribute("Out")) .. " " .. tostring(oldC:GetAttribute("Out")) .. ", car " .. tostring(a:GetAttribute("Hp")))
	say("bodies flying: A sees", on(A, "bodies"), "B sees", on(B, "bodies"), "C sees", on(C, "bodies"))
	t = os.clock() while os.clock() - t < 14 and (A.Character == oldA or C.Character == oldC or not R.Vehicles.of(A) or not R.Vehicles.of(C)) do task.wait(0.2) end task.wait(1.5)
	local ca, cc = R.Vehicles.of(A), R.Vehicles.of(C)
	check("both are back behind a wheel", ca ~= nil and cc ~= nil, string.format("after %.1f s", os.clock() - t))
	if ca and cc then check("and not in the same spot", (ca.PrimaryPart.Position - cc.PrimaryPart.Position).Magnitude > 18, string.format("%.0f studs apart, hp %s and %s, height %.1f and %.1f", (ca.PrimaryPart.Position - cc.PrimaryPart.Position).Magnitude, tostring(ca:GetAttribute("Hp")), tostring(cc:GetAttribute("Hp")), ca.PrimaryPart.Position.Y, cc.PrimaryPart.Position.Y)) end
	local w = workspace.Map:FindFirstChild("TestWall") if w then w:Destroy() end
	-- a car blows up with two people in it, a third one drives by
	b = own(B, "Pocket", 1462, 1300)
	a = own(A, "Vandal", 1440, 1300)
	R.Vehicles.eject(C) task.wait(0.3) R.Vehicles.sit(C, a, "PassengerSeat") task.wait(1)
	oldA, oldC = A.Character, C.Character
	local at, hp = b.PrimaryPart.Position, b:GetAttribute("Hp")
	R.Burn.light(a, 2.5) task.wait(3.4)
	check("a car blows up: both people in it go down", oldA.Humanoid.Health <= 0 and oldC.Humanoid.Health <= 0, oldA.Humanoid.Health .. " and " .. oldC.Humanoid.Health)
	check("the car next to it is pushed and lives", b.PrimaryPart and (b.PrimaryPart.Position - at).Magnitude > 2 and b:GetAttribute("Hp") > 40 and B.Character.Humanoid.Health > 0, string.format("%.0f studs, %.0f to %.0f", (b.PrimaryPart.Position - at).Magnitude, hp, b:GetAttribute("Hp")))
	t = os.clock() while os.clock() - t < 14 and (A.Character == oldA or C.Character == oldC or not R.Vehicles.of(A) or not R.Vehicles.of(C)) do task.wait(0.2) end task.wait(1)
	ca, cc = R.Vehicles.of(A), R.Vehicles.of(C)
	check("both are back in a car", ca ~= nil and cc ~= nil and (ca.PrimaryPart.Position - cc.PrimaryPart.Position).Magnitude > 18, string.format("after %.1f s", os.clock() - t))
	-- the owner takes the car away while a friend sits in it
	a = own(A, "Vandal", 1440, 1300)
	R.Vehicles.eject(C) task.wait(0.3) R.Vehicles.sit(C, a, "PassengerSeat") task.wait(1)
	R.Vehicles.remove(a) task.wait(1.5)
	check("the car is taken away: the friend stands on the road", C.Character.Humanoid.SeatPart == nil and C.Character.Humanoid.Health > 0 and not C.Character.Humanoid.Sit, "sits " .. tostring(C.Character.Humanoid.Sit) .. " state " .. tostring(C.Character.Humanoid:GetState()) .. string.format(" height %.1f", C.Character.PrimaryPart.Position.Y))
	b = R.Vehicles.out(B)
	R.Vehicles.eject(C) task.wait(0.5)
end
-- county works fixes somebody else's car
say("team", on(C, "ask Team Tow")) task.wait(1)
if b then
	R.Vehicles.place(b, CFrame.new(1470, 6.4, 1000)) task.wait(1)
	b:SetAttribute("Hp", 30) task.wait(0.3)
	R.Heat.move(C, b.PrimaryPart.CFrame * CFrame.new(8, 1, 0)) task.wait(2.5)
	local before, p = R.Data.get(C).cash, b.PrimaryPart:FindFirstChild("HelpPrompt")
	local fired = 0
	p.Triggered:Connect(function() fired += 1 end)
	-- a window that draws nothing never shows a prompt, so then the rule is tested without the key
	local function work() on(C, "hold HelpPrompt") task.wait(0.6) if fired == 0 then R.Mechanic.help(C, b) end end
	say("distance", (R.Vehicles.position(C) - b.PrimaryPart.Position).Magnitude, "prompt", on(C, "hold HelpPrompt"), "fired", fired)
	if fired == 0 then R.Mechanic.help(C, b) end
	check("County Works fixed it by hand", b:GetAttribute("Hp") == 100, b:GetAttribute("Hp"))
	check("and got paid by the county", R.Data.get(C).cash > before, R.Data.get(C).cash - before)
	b:SetAttribute("Hp", 30) task.wait(0.3) before = R.Data.get(C).cash
	work()
	check("but not twice in a row for the same driver", R.Data.get(C).cash == before, R.Data.get(C).cash - before)
	check("the owner cannot do it to his own car", on(B, "sees HelpPrompt") == "false", on(B, "sees HelpPrompt"))
end
-- a player cop
say("team", on(B, "ask Team Police")) task.wait(1.5)
level(A, "Street", 3) level(B, "Police", 3) A:SetAttribute("Level", 3)
local function chase(expect, what)
	R.Heat.clear(A) if R.Vehicles.out(A) then R.Vehicles.remove(R.Vehicles.out(A)) end task.wait(0.5)
	R.Heat.move(A, CFrame.new(1440, 9, 900)) R.Heat.move(B, CFrame.new(1446, 9, 900)) task.wait(2.5)
	local arrests, cash = R.Data.get(B).stats.busts, R.Data.get(B).cash
	R.Heat.atLeast(A, 2) task.wait(1)
	local t = os.clock() while os.clock() - t < 9 and R.Data.get(B).stats.busts == arrests and R.Heat.get(A) > 0 do B.Character:PivotTo(A.Character.PrimaryPart.CFrame * CFrame.new(6, 0, 0)) task.wait(0.4) end
	check(what, (R.Data.get(B).stats.busts > arrests) == expect, "busts +" .. R.Data.get(B).stats.busts - arrests .. " cash +" .. R.Data.get(B).cash - cash)
	task.wait(4)
end
chase(false, "a police player cannot arrest a level 3 player")
level(A, "Street", 9)
chase(true, "but can arrest a level 9 player")
R.Heat.clear(A)
-- party time for the whole server
local d0 = R.Data.get(C).cash
say("party", tostring(R.Store.receipt({ PlayerId = A.UserId, ProductId = Config.Products[5].id, PurchaseId = "M1" })))
local got = R.Economy.give(C, 1000, "Towed")
check("one player buys Party Time, another one earns double", got == 2000, got)
task.wait(1.5) for _, p in list do say("party on screen of " .. p.Name, on(p, "text CASH x2"), "pictures a second", on(p, "frames")) end
-- everybody back on the street, same mission at once, and an event for all
all(function(p) if p:GetAttribute("Team") ~= "Street" then on(p, "ask Team Street") end end) task.wait(1.5)
local Story = require(RS.Shared.Story)
local m = Story.list[1]
for i, p in { A, B } do R.Heat.clear(p) own(p, "Takt", m.pos.X + i * 14, m.pos.Z) end
all(function(p) if p ~= C then say("mission", p.Name, on(p, "ask Mission " .. m.id)) end end) task.wait(1)
local mc = {} for _, c in workspace.Vehicles:GetChildren() do if c:GetAttribute("Mission") == m.id then table.insert(mc, c) end end
check("two players on the same mission get a car each", #mc == 2 and (mc[1].PrimaryPart.Position - mc[2].PrimaryPart.Position).Magnitude > 9, #mc)
for _, p in { A, B } do on(p, "send MissionQuit") end task.wait(2)
own(A, "Takt", 1440, 1330) own(B, "Takt", 1455, 1330) own(C, "Takt", 1425, 1330)
task.spawn(R.Events.run, "speed") task.wait(13)
all(function(p, i) on(p, "pad " .. (90 + i * 20) .. " 3 gas") end) task.wait(1.5)
for _, p in list do say("event board of " .. p.Name, on(p, "text mph")) end
-- somebody leaves at full speed
task.spawn(on, C, "pad 120 5 gas") task.wait(1)
local cars = #workspace.Vehicles:GetChildren()
on(C, "leave") task.wait(3)
check("the car of somebody who left is gone", #Players:GetPlayers() == 2 and #workspace.Vehicles:GetChildren() < cars, #workspace.Vehicles:GetChildren() .. " of " .. cars)
check("their garage is free again", R.Garages.number(C) == nil)
for _, p in { A, B } do say("errors on the device of " .. p.Name .. ":", on(p, "errors")) end
done()
STS:EndTest(table.concat(log, "\n"))
