"""The sounds of winning and losing in Crime County, all played by one funk band. python3 songs.py [names] -> out/*.wav"""
import sys, warnings; warnings.filterwarnings("ignore")
from band import *
STAGE = dict(horns=[("small", -10), ("stage", -20)], drums=[("small", -12)], perc=[("small", -10), ("plate", -20)], guitar=[("small", -14)], keys=[("plate", -14)], sax=[("small", -12), ("plate", -14)], bell=[("plate", -9)], fx=[("plate", -10)], bass=[], sub=[], cell=[("cell", -5)], soft=[("small", -12)])
LEVELS = dict(drums=-14.5, sub=-26, bass=-16, horns=-18.5, guitar=-22, keys=-24, perc=-26, fx=-30, bell=-29, sax=-19, cell=-14, soft=-20)
TRIO = ((trumpet, -.3, 0), (tenor, .3, 0), (bone, .55, 0))
def trio(m, p, ns, d, vel=1, who=TRIO, **k):
    """three horns, top to bottom"""
    for (w, pn, g), n in zip(who, ns.split()):
        if n != "-": m.blow(w, p, n, d, vel, pn, g, ms=9, **k)
def wahwah(m, upto, g=1.5, end=()):
    if "guitar" not in m.bus: return
    t = [(0, 600)]
    for k in range(0, int(upto), 2): t += [(m.at(k), 480), (m.at(k + 1), 1500 if k % 4 else 1000)]
    m.bus["guitar"] = wah(amp(m.bus["guitar"], g), t + [(m.at(p), f) for p, f in end])
def groove(m, upto=16, horns=True):
    """one bar of the band, up to a position in 16ths. The hook of this game: E . . E . . G . . . A . Bb . B . and home to E"""
    on = lambda p: p < upto
    if horns:
        for p, c, d in ((3, "b5 g4 d4", 1), (6, "b5 g4 d4", 2), (10, "- a4 a3", 1), (12, "- bb4 bb3", 1), (14, "- b4 b3", 1)):
            if on(p): trio(m, p, c, d)
    for p, k, d, v in ((0, "e1", 1.7, 1), (3, "e1", .8, .8), (6, "g1", 1.4, 1), (10, "a1", 1.3, 1), (12, "bb1", 1.3, 1), (14, "b1", 1.6, 1)):
        if on(p): m.low(p, k, d, v, short=d < 1)
    for p in (4, 5, 8, 9):
        if on(p): m.dead(p)
    for p in (1, 2, 5, 7, 8, 9, 11):
        if on(p): m.chop(p, "d4 g4 b4" if p < 10 else "e4 g4 c#5", .28 if p in (1, 7, 9) else .6, .8 if p in (1, 7, 9) else 1)
    if on(6): m.keys(0, "g3 b3 d4 f#4", 5, 1)
    for p, v in ((0, 1), (3, .55), (6, .9), (10, .95), (14, .8)):
        if on(p): m.boom(p, v, v < .6)
    for p in (4, 12):
        if on(p): m.drum(p, SN[5]); m.drum(p, CLAP, .9, bus="perc", pn=.15); m.drum(p, TAMB, .7, bus="perc", pn=-.4)
    for p, q in ((2, 1), (7, 1), (9, 2), (15, 3)):
        if on(p): m.drum(p, SN[q], .8)
    for p in range(16):
        if on(p) and p != 10: m.drum(p, hat if p % 4 == 0 else hat_s, (1, .45, .8, .4)[p % 4], pn=.3)
    if on(10): m.drum(10, hat_o, .8, .22, pn=.3)
    for p in (0, 4, 8, 12):
        if on(p): m.drum(p, COW, .55, bus="perc", pn=.5)
def pickup(m, p=0):
    for q, k in ((-3, 3), (-2, 4), (-1, 5)): m.drum(p + q, SN[k], .9)
    m.low(p - 2, "b0", .8, .9, short=True); m.low(p - 1, "d1", .8, .9, short=True)
def big(m, p, dur, low="e1", keys="g#3 d4 g4 b4", strum="e2 b2 g#3 d4 g4", ring=.95):
    """the rhythm section on one big chord"""
    m.low(p, low, dur, 1.05); m.boom(p, 1.05); m.drum(p, SN[5], .9); m.drum(p, crash, 1, pn=-.35)
    if strum: m.strum(p, strum, dur)
    if keys: m.keys(p, keys, dur, 2, .012)
def stab(m, p, horns="e5 b4 g#4", low="e1", chop="e3 b3 e4 g#4", choke=.3):
    trio(m, p, horns, 1); m.low(p, low, 1.2, 1.1); m.boom(p, 1.1); m.drum(p, SN[5], 1.1); m.drum(p, crash, .95, choke); m.chop(p, chop, .9, 1.2)

# ------------------------------------------------------------------ won
def passed():
    m = Band(6.6, 108, .46); pickup(m); groove(m); big(m, 16, 9); trio(m, 16, "g5 d5 g#4", 7, long=True, fall=4)
    for q, h, v, pn in ((21, SN[2], .8, 0), (22, SN[4], .9, 0), (23, SN[4], .95, 0), (24, tom_h, 1, -.3), (25, tom_l, 1, .35)): m.drum(q, h, v, pn=pn)
    stab(m, 26); wahwah(m, 16, end=((16, 2300), (18, 1900), (25, 520), (26, 1900), (30, 900))); return master(down(m, LEVELS, STAGE), -13.5, 1.5, .5)
def delivered():    # one beat of the groove, the climb, home
    m = Band(4.4, 108, .32); m.low(-2, "b0", 1.9, .9, bend=[(0, 0), (.08, 0), (.24, 9.5)]); m.drum(-1, SN[2]); m.drum(-.5, SN[3])
    for p, n in ((0, "a"), (2, "bb"), (4, "b")): m.low(p, n + "1", 1.3); m.boom(p, .95, p == 2)
    for p, c, d in ((0, "e4 g4 c#5", .5), (1, "e4 g4 c#5", .28), (2, "f4 ab4 d5", .5), (3, "f4 ab4 d5", .28), (4, "f#4 a4 d#5", .6), (5, "f#4 a4 d#5", .28)): m.chop(p, c, d, 1 if p % 2 == 0 else .75)
    trio(m, 4, "d#5 a4 f#4", 1); trio(m, 6, "e5 b4 g#4", 4.5, long=True, fall=3); m.drum(4, SN[5]); m.drum(4, CLAP, bus="perc"); m.drum(4, TAMB, .8, bus="perc", pn=-.4)
    for p in range(6): m.drum(p, hat if p % 2 == 0 else hat_s, .8, pn=.3)
    big(m, 6, 9, strum="e2 b2 g#3 d4 f#4", keys="g#3 d4 f#4 b4"); m.drum(10, SN[2], .7); m.drum(11, SN[4], .8); m.low(12, "e1", 1.2, 1, short=True); m.boom(12, .9); m.drum(12, SN[4], .9); m.chop(12, "e4 g#4 b4", .7, 1)
    wahwah(m, 6, end=((6, 2100), (9, 900), (12, 1900), (14, 800))); return master(down(m, LEVELS, STAGE), -13.5, 1.5, .4)
def levelup():      # up the chord with a roll under it, and everything lights up
    m = Band(4.8, 116, .12); run = "e4 g#4 b4 c#5 e5 f#5 g#5 b5".split()
    for i, n in enumerate(run):
        m.keys(i, n, 1.4, 2, g=-1 + i * .4); m.add("bell", m.at(i), vibes.note(n, .5, .45 + .07 * i, .3)); m.drum(i, SN[1 + i // 2], .55 + .06 * i); m.chop(i, n if midi(n) < 72 else n[:-1] + "4", .5, .5 + .06 * i)
    for p in (0, 4): m.boom(p, .7, True)
    m.low(0, "b0", 3.6, .8); m.low(4, "b0", 1.6, .9); m.low(6, "d#1", 1.6, 1); m.add("fx", m.at(8) - 1.02, back(crash.play(1), 1.02))
    big(m, 8, 11, strum="e2 b2 g#3 c#4 f#4", keys="g#3 b3 c#4 f#4"); trio(m, 8, "g#5 c#5 f#4", 5, long=True); m.drum(8, TREE, 1, bus="fx")
    for i, n in enumerate(("e6", "b6")): m.add("bell", m.at(8) + i * .075, glock.note(n, None, .8))
    m.drum(14, tom_h, .8, pn=-.3); m.drum(15, tom_l, .85, pn=.3); m.low(16, "e1", 2, .9); m.boom(16, .9); m.drum(16, SN[4], .9); m.chop(16, "e4 g#4 b4", .9, 1); trio(m, 16, "e5 b4 g#4", 1, .9)
    m.bus["guitar"] = wah(amp(m.bus["guitar"], 1.), [(0, 700), (m.at(8), 2200), (m.at(12), 1300), (m.at(16), 1700)]); return master(down(m, dict(LEVELS, bell=-24, fx=-27, keys=-22), STAGE), -13.5, 1.5, .5)
def medal():        # ba-DAP, and two claps
    m = Band(3.2, 112, .22); m.drum(-1, flam, .9); trio(m, 0, "d#5 a4 b3", 1); m.low(0, "b0", 1.2); m.boom(0, .9); m.chop(1, "d#4 a4", .4, .7)
    big(m, 2, 6, strum="e2 b2 g#3 d4 f#4", keys="g#3 d4 f#4 b4"); trio(m, 2, "e5 b4 g#4", 3.4, long=True, fall=3)
    for p in (6, 7, 9): m.drum(p, CLAP, 1, bus="perc"); m.drum(p, rim, .5)
    m.drum(8, kick_soft, .7); m.low(9, "e1", 1, .8, short=True); m.add("bell", m.at(2), glock.note("e6", None, 1)); wahwah(m, 2, end=((2, 2200), (6, 800), (9, 1500))); return master(down(m, dict(LEVELS, perc=-19), STAGE), -14, 1.5, .4)
def yours():        # two chords like a curtain going up
    m = Band(4.6, 100, .62); m.add("fx", m.at(0) - .6, back(crash.play(1), .6)); m.drum(-1, SN[3]); m.drum(-.5, SN[4])
    trio(m, 0, "f#5 d5 a4", 1); m.strum(0, "d3 a3 d4 f#4", 2, 1); m.low(0, "d1", 2); m.boom(0); m.drum(0, SN[4]); m.drum(0, crash, .7, .4, pn=.3); m.drum(2, kick_soft, .7)
    big(m, 3, 11, strum="e2 b2 e3 g#3 b3 e4", keys="e3 g#3 b3 f#4"); trio(m, 3, "g#5 e5 b4", 6, long=True); m.drum(3, TROLL, .5, 1.1, bus="perc"); m.add("bell", m.at(3), glock.note("e6", None, .7)); m.add("bell", m.at(3) + .08, glock.note("b6", None, .6))
    for p, h in ((9, SN[3]), (10, SN[4]), (11, SN[5])): m.drum(p, h, .85)
    m.low(12, "e1", 2, 1); m.boom(12, 1); m.chop(12, "e3 b3 e4 g#4", .9, 1.1); trio(m, 12, "e5 b4 g#4", 1); m.drum(12, SN[4]); m.drum(12, crash, .8, .35); m.bus["guitar"] = amp(m.bus["guitar"], 2.2); return master(down(m, dict(LEVELS, bell=-29, fx=-27, guitar=-20, perc=-30), STAGE), -13.5, 1.5, .5)
def escaped(high=False, wet_=True):      # nobody behind you. Cool, not loud
    m = Band(4.8, 92, .36, .62); k = 0 if high else -12
    m.keys(0, "g3 b3 d4 f#4", 7, 1, .014); m.keys(8, "g3 c#4 f#4 b4", 12, 1, .02); m.low(0, "e1", 5, .9); m.low(6, "g1", 1.6, .8); m.low(8, "a1", 9, .95, bend=[(0, -2), (.07, 0)])
    for p in (0, 4, 7, 8, 12): m.drum(p, ride, .8 if p % 8 else 1, pn=.35)
    for p in (4, 12): m.drum(p, SOLO, .9, bus="perc"); m.drum(p, rim, .25)
    for p in (0, 7, 8): m.boom(p, .6, True)
    for p in range(0, 12, 2): m.drum(p + 1, SHAKE, .5, bus="perc", pn=-.4)
    for p, n, d in ((-2, "d5", 1), (-1, "e5", 1), (0, "g5", 1), (1, "e5", 1), (2, "d5", 1), (3, "b4", 1.4), (6, "b4", 1.4)): m.blow(tenor, p, midi(n) + k, d, .8 if p < 6 else .7, .1, bus="sax", ms=12)
    m.blow(tenor, 8, midi("c#5") + k, 7, .85, .1, bus="sax", long=True, scoop=1.2, swell=[(0, .75), (.3, .95), (.9, .9), (1.5, .6), (2., .12)])
    return master(down(m, dict(LEVELS, drums=-20, bass=-18, keys=-18, sax=-17.5, perc=-26), STAGE), -15, 1, .8, glue=False)
# ----------------------------------------------------------------- lost
def failed():       # the same band, and somebody pulls the plug
    m = Band(4.2, 108, .02); groove(m, 8); wahwah(m, 8); x = down(m, LEVELS, STAGE); cut = m.at(7.3); n = int(cut * SR); d = int(.62 * SR); r = np.concatenate([np.ones(n), np.linspace(1, 0, d) ** 1.35]); y = speed(x, r); y = y[: n + d]
    y[n:] = lp(y, 2600)[n: len(y)] * np.linspace(1, .5, len(y) - n)[:, None]; y[-600:] *= np.linspace(1, 0, 600)[:, None]; q = Band(5, 120, cut + .86)
    for i, k in enumerate(("e1", "e2", "bb2")): q.add("keys", q.start + i * .012, piano.note(k, 2.4, 1, .9, detune=False), (0, -2, -6)[i])
    q.keys(0, "bb3 d4 g4", 18, 0, .02, g=-3); q.low(0, "e1", 14, .8); q.add("cell", q.start, lp(BD.play(1, .8), 500)); q.add("fx", q.start - .5, back(crash.play(1), .5), -6)
    z = down(q, dict(LEVELS, keys=-17, bass=-20, cell=-19, fx=-30), dict(STAGE, keys=[("plate", -9)])); k = min(len(z), int(4.9 * SR)); out = np.zeros((k, 2), np.float32); out[: len(y)] += y[:k] * db(-1); out += z[:k] * db(-1); return master(out, -15, .5, 1.1, glue=False)
def busted():       # comes right after the cell door: two low notes that mean it
    m = Band(3.9, 120, .03)
    for at_, up, dn, d, v in ((0, "e3", "e2", .34, .95), (.52, "bb2", "bb1", 2.0, 1.1)):
        p = (at_) / m.six; sw = [(0, 1), (.2, .9), (1.2, .6), (1.8, .25), (2.2, .05)] if d > 1 else None
        for who, n, pn, vv in ((bone, up, -.35, 1), (horn, up, .35, .8), (bone, midi(dn), .2, .9), (tuba, dn, 0, 1)):
            if midi(n) >= 34: m.blow(who, p, n, d / m.six, v * vv, pn, long=d > 1, swell=sw)
        m.add("keys", m.at(p), piano.note(midi(up) - 24, d, 1, .5, detune=False)); m.add("keys", m.at(p), piano.note(midi(up) - 12, d, .8, .5, detune=False)); m.drum(p, tom_l, v, pitch=.8 if d > 1 else .9); m.add("cell", m.at(p), lp(BD.play(v, .8), 900)); m.add("sub", m.at(p), thump(80, 38, .28, v)); m.low(p, midi(up) - 12, d / m.six, .9)
    m.add("cell", m.at(.52 / m.six) + .02, CHAIN.play(.5, .9, .9, .5), -8)
    return master(down(m, dict(LEVELS, cell=-20, horns=-15.5, keys=-18, drums=-21, sub=-23, bass=-21), dict(STAGE, horns=[("stage", -10)], keys=[("stage", -12)], drums=[("stage", -10)])), -14, .5, 1.1, glue=False)
def oof():          # a heart that takes it slower and slower, and a chord a long way off
    m = Band(4.3, 120, .02)
    for t, v in ((.02, 1), (.92, .85), (2.02, .65)):
        for d, k, f in ((0, 1, 1.), (.27, .72, 1.12)): m.add("cell", t + d, lp(BD.play(v * k, .62 * f), 170)); m.add("sub", t + d, thump(66 * f, 36 * f, .17, v * k))
    m.keys(.12 / m.six, "e2 b2 g3 bb3", 24, 0, .05); m.low(.12 / m.six, "e1", 22, .5); m.add("bell", .92, vibes_s.note("bb4", None, .5)); m.add("bell", 2.02, vibes_s.note("g4", None, .4))
    return master(lp(down(m, dict(LEVELS, cell=-16, sub=-17, keys=-23, bell=-31, bass=-26), STAGE), 5200), -16, 0, 1.2, glue=False)
def wanted():       # one more star
    m = Band(2.4, 116, .03)
    for p, v in ((0, 1), (1.5, .8)):
        trio(m, p, "bb3 e3 bb2", 1, v); m.blow(tuba, p, "e2", 1.2, v, 0); m.boom(p, v); m.drum(p, rim, .8 * v); m.drum(p, tom_l, .8 * v, pn=.2); m.low(p, "e1", 1, v, short=True); m.chop(p, "e2 bb2 e3", .7, v)
    m.bus["guitar"] = amp(m.bus["guitar"], 3); return master(down(m, dict(LEVELS, horns=-15.5, guitar=-20), dict(STAGE, horns=[("small", -10), ("stage", -15)])), -15, 1, .5)
def title():        # a job begins
    m = Band(4.2, 100, .03, .6); m.boom(0, 1); m.keys(0, "e2 b2 g3 d4 f#4", 20, 1, .016); m.add("cell", m.start, lp(BD.play(1, .8), 900)); m.low(0, "e1", 5.2, 1); m.drum(0, sizzle, .5, pn=-.3)
    for p, h in ((4, .35), (5, .8), (6, .35)): m.chop(p, "d4 g4 b4", h, .9)
    for p in range(0, 14, 2): m.drum(p, hat_s, .8, pn=.3)
    for p, n, d in ((7, "g1", .8), (8, "a1", 1.4), (10, "bb1", 1.2), (11, "b1", .8), (12, "e1", 6)): m.low(p, n, d, 1, short=d < 1)
    m.boom(8, .7, True); m.drum(4, rim, .5); m.drum(12, SN[4], .9); m.boom(12, 1); m.drum(12, CLAP, .8, bus="perc"); m.chop(12, "e3 b3 d4 g4", .8, 1); wahwah(m, 12, end=((12, 1800), (14, 700))); return master(down(m, dict(LEVELS, keys=-20, cell=-22), STAGE), -15, 1, .8)

# ---------------------------------------------------------------- small
def small(m, lufs, want, rooms=None, air=1.): return trim(master(down(m, want, rooms or STAGE), lufs, air, .12, glue=False), -52)
def cash():         # sits on top of real coins
    m = Mix(1.6); m.add("bell", 0, vibes.note("b5", .06, .5, .1)); m.add("bell", .055, vibes.note("e6", None, 1)); m.add("bell", .055, glock.note("e6", None, .35)); return small(m, -21, dict(bell=-20))
def ching():        # the bell of a cash register, on top of a real drawer
    m = Mix(2.2); m.add("bell", 0, FING.play(1, 1.12)); m.add("bell", .0, TRI.play(.5, 1.05, .5, .5)); m.add("bell", 0, glock.note("b6", None, .8)); m.add("bell", 0, vibes.note("e6", None, .4)); return small(m, -19, dict(bell=-18))
def good(): m = Band(1.6, 108, .0); m.add("bell", 0, vibes_s.note("b4", .5, .8, .4)); m.add("bell", .085, vibes_s.note("e5", None, 1)); m.add("keys", 0, rhodes[1].note("b3", .4, .8, .3)); m.add("keys", .085, rhodes[1].note("e4", .7, 1, .4)); return small(m, -21, dict(bell=-20, keys=-22))
def wrong():
    m = Band(1.2, 108, 0)
    for t, n, v in ((0, "g1", .9), (.135, "e1", 1)): m.add("bass", t, bass_s.note(n, .10, v, .04)); m.add("guitar", t, gt_s.note(midi(n) + 12, .08, .6 * v, .03)); m.add("sub", t, thump(90, 50, .06, .6 * v))
    m.bus["guitar"] = amp(m.bus["guitar"], .8); return small(m, -20, dict(bass=-19, guitar=-26, sub=-28))
def objective(): m = Band(1.8, 108, 0); [(m.add("bell", t, vibes.note(n, .7, v, .5)), m.chop(t / m.six, n[:-1] + "4", .7, v)) for t, n, v in ((0, "e5", .8), (.11, "g5", .8), (.22, "b5", 1))]; m.drum(.22 / m.six, rim, .4); m.bus["guitar"] = amp(m.bus["guitar"], .8); return small(m, -20, dict(bell=-22, guitar=-21, drums=-30))
def checkpoint(): m = Band(1.6, 108, 0); [m.add("bell", 0, vibes.note(n, None, v)) for n, v in (("b5", 1), ("e6", .7))]; m.drum(0, SOLO, .8, bus="perc"); m.drum(0, SN[2], .6); return small(m, -18, dict(bell=-19, perc=-24, drums=-27))
def count(): m = Band(1.2, 108, 0); m.boom(0, .9); m.drum(0, tom_l, 1); m.drum(0, COWM, .8, bus="perc"); m.low(0, "e1", 1.2, 1, short=True); m.chop(0, "e3 b3 e4", .5, 1); m.bus["guitar"] = amp(m.bus["guitar"], 1); return small(m, -17, dict(drums=-18, perc=-25, bass=-19, sub=-28, guitar=-22))
def go(): m = Band(2.4, 108, .0); stab(m, 0, "g5 d5 g#4", chop="e3 g#3 d4 g4", choke=.8); m.drum(0, CLAP, 1, bus="perc"); m.bus["guitar"] = wah(amp(m.bus["guitar"], 1.5), [(0, 1900), (.4, 700)]); return small(m, -14, LEVELS, air=1.5)
def dap(): m = Band(1.8, 108, 0); trio(m, 0, "e5 b4 g#4", 1, scoop=1); m.boom(0, .9); m.drum(0, SN[4], .9); m.drum(0, CLAP, 1, bus="perc"); m.chop(0, "e4 g#4 b4", .7, 1); m.low(0, "e1", 1, 1, short=True); m.bus["guitar"] = wah(amp(m.bus["guitar"], 1.2), [(0, 2000), (.3, 800)]); return small(m, -16, dict(LEVELS, horns=-17), air=1.5)
def note(): m = Mix(1.2); m.add("bell", 0, vibes.note("b4", None, 1)); m.add("bell", 0, rhodes[1].note("b4", .6, .5, .3)); return small(m, -20, dict(bell=-19))[: int(.9 * SR)] * env(int(.9 * SR), [(0, 1), (.6, 1), (.9, 0)])
def plate(): m = Mix(1.2); m.add("fx", 0, ANVIL.play(1, 1.55, .5, .3, which=1)); m.add("fx", 0, BRAKE_S.play(.5, 1.9, .3, .2)); return small(m, -18, dict(fx=-17), dict(fx=[("stage", -18)]))
def message():      # a phone that hums on a table, and two soft notes
    m = Mix(1.8); t = np.arange(int(.13 * SR)) / SR; r = rng.normal(size=len(t))
    for at in (0, .19): w = 2 * np.pi * np.cumsum(160 + 25 * np.minimum(1, t / .03)) / SR; y = (np.sin(w) + .45 * np.sin(2 * w + .4) + .3 * np.sin(3 * w + 1) + .22 * r * (np.sin(w) > .55)) * np.minimum(1, t / .02) * np.minimum(1, (.13 - t) / .03); m.add("soft", at, lp(hp(np.stack([y, y], 1).astype(np.float32) * .3, 110), 2600))
    m.add("bell", .02, chime.note("e5", .5, .8, .4)); m.add("bell", .20, chime.note("b5", None, 1)); return small(m, -22, dict(soft=-25, bell=-22), dict(soft=[], bell=[("small", -12)]))
def click(): m = Mix(.4); m.add("a", 0, hp(WOOD_S.play(1, 1.9, .03), 500)); m.add("a", .001, hp(CLAVE.play(1, 1.35, .02), 1500), -16); x = m.get("a")[: int(.09 * SR)]; return x / np.abs(x).max() * .35
def alarm():        # a real alarm bell is a small hammer that never stops hitting a big bell. Goes round and round
    n = int(2.4 * SR); q = Mix(5.4); rate = 14.2
    for i in range(int(5.3 * rate)): q.add("a", i / rate + rng.normal(0, .0012), ANVIL.play(rng.uniform(.75, 1), 1.18 * rng.uniform(.998, 1.002), .35, .2, which=2), 0, .1); q.add("a", i / rate, FING.play(rng.uniform(.3, .5), .82, .2, .1))
    x = q.get("a")[n: 2 * n + 2000]; x = peak(hp(x, 600), 2600, 5, 1.2); y = x[:n].copy(); f = np.linspace(0, 1, 2000)[:, None]; y[:2000] = y[:2000] * f + x[n: n + 2000] * (1 - f); return y / np.abs(y).max() * .8

ALL = {f.__name__: f for f in (passed, delivered, levelup, medal, yours, escaped, failed, busted, oof, wanted, title, cash, ching, good, wrong, objective, checkpoint, count, go, dap, note, plate, message, click, alarm)}
def picture(x, f):
    import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
    fig, a = plt.subplots(2, 1, figsize=(11, 5.6), height_ratios=(1, 2.4)); t = np.arange(len(x)) / SR; a[0].plot(t[::20], x[::20, 0], lw=.5); a[0].set_xlim(0, t[-1]); a[0].set_ylim(-1, 1); a[1].specgram(x.mean(1), NFFT=2048, Fs=SR, noverlap=1536, cmap="magma", vmin=-130, vmax=-30); a[1].set_yscale("symlog", linthresh=500); a[1].set_ylim(30, 18000); fig.tight_layout(); fig.savefig(f, dpi=70); plt.close(fig)
def stats(x):
    X = np.abs(np.fft.rfft(x.mean(1))) ** 2; f = np.fft.rfftfreq(len(x), 1 / SR); tot = X.sum(); return f"{len(x) / SR:5.2f}s loud {loud(x):6.1f} peak {20 * np.log10(np.abs(x).max()):5.1f}  bands " + " ".join(f"{10 * np.log10(X[(f >= a) & (f < b)].sum() / tot):6.1f}" for a, b in ((30, 120), (120, 400), (400, 1500), (1500, 5000), (5000, 16000)))
if __name__ == "__main__":
    os.makedirs("out", exist_ok=True)
    for k in (sys.argv[1].split(",") if len(sys.argv) > 1 else ALL):
        x = trim(ALL[k]()); sf.write(f"out/{k}.wav", x, SR); picture(x, f"out/{k}.png"); print(f"{k:14s}", stats(x), flush=True)
