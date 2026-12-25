local a, b
local function cash(s, p) local d = s.Data.get(p) return d and d.cash end

print("-- saving")
local s1 = server()
local sam = newPlayer(1, "Sam")
s1.join(sam) pass(2)
check("a new player starts with the starting cash", cash(s1, sam) == s1.Config.StartCash, cash(s1, sam))
s1.Economy.give(sam, 5000, "Test") s1.leave(sam) pass(3)
check("leaving saves", Cloud.records.u1.data.cash == 7500 and Cloud.records.u1.lock == nil)
local s2 = server()
s2.join(sam) pass(2)
check("another server has the same cash", cash(s2, sam) == 7500, cash(s2, sam))
s2.Economy.give(sam, 1000, "Test") pass(100)
check("autosave writes without leaving", Cloud.records.u1.data.cash == 8500, Cloud.records.u1.data.cash)

print("-- two servers want the same save")
local again = newPlayer(1, "Sam")
s1.join(again) pass(3)
check("the second server waits while the first one has it", cash(s1, again) == nil)
s2.Economy.give(sam, 500, "Test") s2.leave(sam) pass(12)
check("and then gets the newest state, nothing lost", cash(s1, again) == 9000, cash(s1, again))
s1.leave(again) pass(3)

print("-- the save server is down")
local eve = newPlayer(2, "Eve")
Cloud.down = true
s1.join(eve) pass(90)
check("nobody plays on a save that did not load", eve.kicked ~= nil and cash(s1, eve) == nil)
if table.find(s1.list, eve) then s1.leave(eve) end
pass(5) Cloud.down = false
check("and it wrote nothing over it", Cloud.records.u2 == nil)
s1.join(eve) pass(2) s1.Economy.give(eve, 100, "Test")
Cloud.down = true s1.leave(eve) pass(4) Cloud.down = false pass(10)
check("leaving during a short breakdown still saves", Cloud.records.u2.data.cash == 2600, Cloud.records.u2.data.cash)

print("-- a server that crashes")
s1.join(eve) pass(2)
local s3 = server()
s1.crash()
Cloud.records.u2.lock.t -= 300 -- (the crash is five minutes ago)
s3.join(eve) pass(3)
check("the next server takes over a dead lock", cash(s3, eve) == 2600)
s3.close() pass(3)
check("closing a server saves everybody", Cloud.records.u2.lock == nil)

print("-- buying")
local s4 = server()
local ann = newPlayer(3, "Ann")
s4.join(ann) pass(2)
local start = cash(s4, ann)
check("a cash pack is paid out", s4.buy(ann, "Cash1", "A1") == "GRANTED" and cash(s4, ann) == start + 50000, cash(s4, ann))
check("and saved at once", Cloud.records.u3.data.cash == start + 50000)
check("the same receipt again pays nothing", s4.buy(ann, "Cash1", "A1") == "GRANTED" and cash(s4, ann) == start + 50000)
Cloud.down = true
check("no save, no receipt: Roblox keeps the purchase open", s4.buy(ann, "Cash2", "A2") == "NOT_YET")
Cloud.down = false
check("the retry closes it without paying twice", s4.buy(ann, "Cash2", "A2") == "GRANTED" and cash(s4, ann) == start + 250000, cash(s4, ann))
Cloud.lose = 1
s4.buy(ann, "Cash1", "A3") s4.buy(ann, "Cash1", "A3")
check("an answer that got lost does not pay twice either", cash(s4, ann) == start + 300000, cash(s4, ann))
Cloud.down = true s4.buy(ann, "Cash3", "A4") s4.crash() Cloud.down = false
Cloud.records.u3.lock.t -= 300
local s5 = server() s5.join(ann) pass(3)
check("paid, then the server crashed before the save: the retry on a new server pays", s5.buy(ann, "Cash3", "A4") == "GRANTED" and cash(s5, ann) == start + 1300000, cash(s5, ann))
local gone = newPlayer(77, "Gone")
check("somebody who left gets it later", s5.buy(gone, "Cash1", "A5") == "NOT_YET")
check("the vault", s5.buy(ann, "Cash4", "A6") == "GRANTED" and cash(s5, ann) == start + 6300000)
s5.buy(ann, "Starter", "A7")
check("the bundle brings cash and Chrome and is gone from the shop", cash(s5, ann) == start + 6550000 and s5.Data.get(ann).finishes.Chrome and s5.Data.get(ann).once.Starter)

print("-- Party Time")
local bob = newPlayer(4, "Bob")
s5.join(bob) pass(2)
local n = s5.Economy.give(bob, 1000, "Delivery")
check("a normal job", n == 1000, n)
s5.buy(ann, "Party", "A8")
check("double for everybody here", s5.Economy.give(bob, 1000, "Delivery") == 2000 and s5.Economy.give(bob, 1000, "Bust: Sam") == 2000)
check("but not on rent, sales or bought cash", s5.Economy.give(bob, 1000, "Rent") == 1000 and s5.Economy.give(bob, 1000, "Sold") == 1000 and s5.Economy.give(bob, 1000, "Bank Vault") == 1000)
s5.buy(ann, "Party", "A9")
local left = s5.need("Perks").party()
check("a second one adds up", left > 1700 and left < 1802, left)
pass(300) s5.leave(ann) pass(3)
local s6 = server() s6.join(ann) pass(3)
left = s6.need("Perks").party()
check("it follows the buyer to a new server", left > 1400 and left < 1500, left)
pass(1600)
check("and ends", s6.need("Perks").party() == 0 and s6.Economy.give(ann, 1000, "Delivery") == 1000)

print("-- passes")
local vip = s6.Config.Passes.Vip.id
s6.Market.PromptGamePassPurchaseFinished:Fire(ann, vip, true) pass(40)
check("a faked purchase message gives nothing", ann:GetAttribute("PassVip") == nil)
s6.owned["3:" .. vip] = true
s6.Market.PromptGamePassPurchaseFinished:Fire(ann, vip, true) pass(3)
check("a real one works right away", ann:GetAttribute("PassVip") == true and s6.Economy.give(ann, 1000, "Delivery") == 1250)
s6.leave(ann) ann.attr = {} pass(2) s6.join(ann) pass(3)
check("and is there after joining again", ann:GetAttribute("PassVip") == true and ann:GetAttribute("CheckedVip"))
s6.owned["3:" .. s6.Config.Passes.Mastery.id] = true ann:SetAttribute("PassMastery", true)
check("Double Mastery doubles experience", s6.Economy.xp(ann, "Street", 100) == 200)

print("-- Offline Rent")
local HOURS = 3600
local pass_ = s6.Config.Passes.Offline.id
local function away(s, p, secs) s.leave(p) p.attr = {} pass(3) pass(secs) s.join(p) pass(4) end
local kim = newPlayer(20, "Kim")
Cloud.records.u20 = { data = { cash = 0, tut = 99, cars = { c1 = { id = "Pocket" } }, display = { ["1"] = "c1" } } }
s6.join(kim) pass(3)
local rent = s6.need("Mastery").rents(s6.Data.get(kim))
check("a car on show earns rent", rent > 0, rent)
away(s6, kim, 3 * HOURS)
check("without the pass nobody earns anything while they are gone", cash(s6, kim) == 0, cash(s6, kim))
s6.owned["20:" .. pass_] = true
s6.Market.PromptGamePassPurchaseFinished:Fire(kim, pass_, true) pass(3)
check("buying it does not pay for the time before", kim:GetAttribute("PassOffline") == true and cash(s6, kim) == 0, cash(s6, kim))
away(s6, kim, 3 * HOURS)
local got = cash(s6, kim)
check("with the pass: the full rent for three hours", got >= 180 * rent and got <= 181 * rent, got / rent)
local told = s6.sent[#s6.sent]
for _, m in s6.sent do if m[2] == "Away" then told = m end end
check("and the screen says so", told[2] == "Away" and told[3] == got and told[4] == 180, told[4])
away(s6, kim, 30 * HOURS)
check("never more than eight hours", cash(s6, kim) == got + 480 * rent, (cash(s6, kim) - got) / rent)
got = cash(s6, kim)
s6.leave(kim) kim.attr = {} pass(10) s6.join(kim) pass(4)
check("straight back in pays nothing twice", cash(s6, kim) == got, cash(s6, kim) - got)
s6.leave(kim) kim.attr = {} pass(2 * HOURS)
s6.noPasses = true s6.join(kim) pass(60)
check("Roblox does not answer: nothing is paid yet", cash(s6, kim) == got)
s6.leave(kim) kim.attr = {} pass(5)
check("who leaves meanwhile keeps the time in the save", math.abs(Cloud.records.u20.data.away - 2 * HOURS) < 30, Cloud.records.u20.data.away)
s6.join(kim) pass(20) s6.noPasses = false pass(70)
check("and gets it as soon as Roblox answers", kim:GetAttribute("PassOffline") == true and cash(s6, kim) >= got + 120 * rent and cash(s6, kim) <= got + 123 * rent, (cash(s6, kim) - got) / rent)
got = cash(s6, kim)
s6.leave(kim) pass(5)
local s8 = server({ owned = s6.owned }) kim.attr = {} s8.join(kim) pass(4)
check("on another server it is not paid again", cash(s8, kim) == got, cash(s8, kim) - got)
s8.owned["20:" .. s8.Config.Passes.Vip.id] = true
away(s8, kim, 60 * 60)
check("VIP adds nothing to rent", kim:GetAttribute("PassVip") and cash(s8, kim) >= got + 60 * rent and cash(s8, kim) <= got + 61 * rent, (cash(s8, kim) - got) / rent)
s8.leave(kim)

print("-- odd things")
check("nobody spends what they do not have", s6.Economy.spend(ann, 1e12) == false and s6.Economy.spend(ann, -5) == false)
local old = newPlayer(9, "Old")
Cloud.records.u9 = { data = { cash = 10, cars = { c1 = { id = "Pocket" } }, stats = { boosted = 3 } } } -- a save from an old version
s6.join(old) pass(3)
local d = s6.Data.get(old)
check("an old save gets the new fields and keeps its own", d.cash == 10 and d.stats.boosted == 3 and d.mastery and d.party == 0 and d.stats.vipMissed == 0 and d.cars.c1.id == "Pocket")
Cloud.gone = true
local s7 = server() local zed = newPlayer(10, "Zed") s7.join(zed) pass(60)
check("no save server at all: nobody plays or pays for nothing", zed.kicked ~= nil)
Cloud.gone = false
print(good .. " passed, " .. bad .. " failed")
