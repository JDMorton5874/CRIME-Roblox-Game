"""The band: who plays, on which recordings, and how each of them plays."""
from studio import *
def nn(pat, shift=0):
    def f(name):
        m = re.search(pat, name); assert m, name; return midi(m[1]) + shift
    return f
B = "vsco/Brass/"; SX = "vcsl/Aerophones/Reed Aerophones/Tenor Saxophone/"; G = "karoryfer.black-and-green-guitars/Samples/green/"; BB = "karoryfer.black-and-blue-basses/Samples/darkblack/"; P = "vcsl/Idiophones/Struck Idiophones/"; MB = "vcsl/Membranophones/Struck Membranophones/"; D = "virtuosity_drums/Samples/{m}/"
# short and long notes of every horn
trumpet = Inst(B + "Trumpet/stac/*_v3_*", nn(r"stac_([A-G]#?\d)", 12), tight=14), Inst(B + "Trumpet/sus/*_v3_*", nn(r"sus_([A-G]#?\d)", 12), tight=20)
bone = Inst(B + "Tenor Trombone/stac/*_v4_*", nn(r"stac_([A-G]#?\d)", 12), tight=14), Inst(B + "Tenor Trombone/sus/*_v3_*", nn(r"sus_([A-G]#?\d)", 12), tight=20)
horn = Inst(B + "F Horn/stac/*_v3_*", nn(r"stac_([A-G]#?\d)", 12), tight=16), Inst(B + "F Horn/sus/*_v[34]_*", nn(r"_([A-G]#?\d)_", 12), tight=30)
tuba = Inst(B + "Tuba/stac/*_v2_*", nn(r"stac_([A-G]#?\d)", 12), tight=16), Inst(B + "Tuba/sus/*", nn(r"sus_([A-G]#?\d)", 12), tight=30)
tenor = Inst(SX + "Staccato/*_vl2_*", nn(r"Main_([A-G]#?\d)_", 12), tight=12), Inst(SX + "Non-Vibrato/*_vl3_*", nn(r"Main_([A-G]#?\d)_", 12), tight=20)
alto = (Inst("weresax/Samples/alto/*_f_*_cnd.wav", nn(r"^([a-g]b?\d)_", 12), tight=14),) * 2
bass = Inst(BB + "reg/*_f_*", nn(r"_([a-g]b?\d)_", -12)); bass_s = Inst(BB + "stac/*", nn(r"_([a-g]b?\d)_", -12))
gt_s = Inst(G + "stac/*", nn(r"_([a-g]b?\d)_", -12)); gt = Inst(G + "ord/*", nn(r"_([a-g]b?\d)_", -12))
RH = "jlearman.jRhodes3d/jRhodes3d-st/*_%d-ST.flac"; rhodes = [Inst(RH % v, nn(r"__([A-G]#?b?\d)_"), tune=False) for v in (3, 4, 5)]
piano = Inst("vsco/Keys/Upright Nr1/*_f_RR1.wav", nn(r"UR1_([A-G]#?\d)_"), tune=False)
vibes = Inst(P + "Vibraphone/Hard Mallets/Vibes_hard_*_v3_*", nn(r"hard_([A-G]#?\d)_")); vibes_s = Inst(P + "Vibraphone/Soft Mallets/Vibes_soft_*_v2_*", nn(r"soft_([A-G]#?\d)_"))
glock = Inst(P + "Glockenspiel/glock_medium_*", nn(r"medium_([A-G]#?\d)_")); chime = Inst(P + "Hand Chimes/*", nn(r"sus_([A-G]#?\d)_")); mar = Inst(P + "Marimba/*_med_*", nn(r"Outrigger_([A-G]#?\d)_")); mar_l = Inst(P + "Marimba/*_loud_*", nn(r"Outrigger_([A-G]#?\d)_"))
kal = Inst("vcsl/Idiophones/Plucked Idiophones/Kalimba, Kenya/*", nn(r"Spirit_([A-G]#?\d)_")); tube = Inst(P + "Tubular Bells 1/chimes_*_f*", nn(r"chimes_([A-G]#?\d)_"))
# the kit, four microphones
MICS = (("mid", 0), ("oh", -3), ("room", -7), ("kickmic", -5)); TOP = (("mid", 0), ("oh", -2), ("room", -9))
def kit(folder, names, mics=MICS): return Hit([D + f"{folder}/{{m}}_{folder}_{n}.flac" for n in names], mics)
kick, kick_soft = kit("kick", ("snon_vl4_rr1", "snon_vl4_rr2")), kit("kick", ("snon_vl3_rr1", "snon_vl3_rr2"))
SN = {k: kit("snare", [f"center_vl{q}" for q in v]) for k, v in {5: (36, 34), 4: (32, 30), 3: (28, 24), 2: (20, 16), 1: (12, 10)}.items()}; rim = kit("snare", ("rimshot_vl12", "rimshot_vl11")); flam = kit("snare", ("flam_vl12", "flam_vl11")); buzz = kit("snare", ("buzz_vl12", "buzz_vl9"))
hat, hat_s, hat_o = kit("hh", ("closed_vl4_rr1", "closed_vl4_rr2", "closed_vl4_rr3"), TOP), kit("hh", ("closed_vl3_rr1", "closed_vl3_rr2", "closed_vl3_rr3"), TOP), kit("hh", ("open_vl4_rr1", "open_vl4_rr2"), TOP)
crash, sizzle = kit("crash", ("crash_vl3_rr1", "crash_vl3_rr2"), TOP), kit("crash", ("sizzle_vl3_rr1", "sizzle_vl3_rr2"), TOP); tom_h, tom_l = kit("htom", ("center_vl16", "center_vl14")), kit("ltom", ("center_vl16", "center_vl14"))
ride, ride_b = kit("ride", ("ride_vl2_rr1", "ride_vl2_rr2", "ride_vl2_rr3"), TOP), kit("ride", ("bell_vl3_rr1", "bell_vl3_rr2", "bell_vl3_rr3"), TOP)
# small things
def bits(pat, gain=0):
    fs = sorted(os.path.relpath(f, LIB) for f in glob.glob(LIB + pat)); assert fs, pat; return Hit(fs, (("", 0),), gain)
CLAP, SOLO = bits(P + "Claps/Clap_rr*"), bits(P + "Claps/SoloClap_vl[34]*"); COW, COWM = bits(P + "Cowbells/Cowbell1_Normal*"), bits(P + "Cowbells/Cowbell1_Muted*"); TAMB, TROLL = bits(P + "Tambourine 1/Tamb1_Hit*"), bits(P + "Tambourine 1/Tamb1_Roll*")
TREE, TREE_D = bits(P + "Mark Trees/Legacy/windchimes_fastAsc1*"), bits(P + "Mark Trees/Legacy/windchimes_desc1*"); BTREE = bits(P + "Bell Tree/Stroke/BellTree_Stroke_[134]_*"); SWELL, SWELL2 = bits(P + "Suspended Cymbal 1/susCymb1_cresc_1.5s*"), bits(P + "Suspended Cymbal 1/susCymb1_cresc_2s*")
HB, FING = bits(P + "Hand Bells*/HB_*"), bits(P + "Finger Cymbals/*"); TRI = bits(P + "Triangles/Triangle1_Hit_v2*"); GONG = bits(P + "Gong 1/gong_f.wav"); CLASH = bits(P + "Clash Cymbals 1/cymbal_crash1_ff*"); SLEIGH = bits(P + "Sleigh Bells/sleighbell2_hit_2*")
BD, BDS = bits(MB + "Bass Drum 1/*_v7_*"), bits(MB + "Bass Drum 1/*_v3_*"); TIMP = [bits(MB + f"Timpani 1/Hit/Timpani{i}_Hit_v4*") for i in range(1, 6)]; TROLLS = bits(MB + "Timpani 1/Roll/Timpani1_Roll_v5*"); SROLL = bits(MB + "Snare Drum, Modern 1/Snare2_rollSN_v5*")
METAL, CHAIN = bits("vsco/Miscellania Raw/Misc 1/metal_hit*"), bits("vsco/Miscellania Raw/Misc 1/chain_loop.wav"); BRAKE = bits(P + "Brake Drum/BrakeDrum1_Hammer_v3*"); BRAKE_S = bits(P + "Brake Drum/BrakeDrum2_Hammer1_v2*"); ANVIL = bits(P + "Anvil/Anvil_Hit*_v3*")
SHAKE = bits(P + "Shaker, Small/Mid_ShakerHighFaster_*"); SLAP = bits(P + "Slapstick/slapstick_rr*"); WOOD, WOOD_S = bits(P + "Woodblock/wood_click_f*"), bits(P + "Woodblock/wood_click_pp*"); CLAVE = bits(P + "Claves/Claves1_Hit_v3*"); COIN1, COIN2 = bits("coins/coins1.ogg"), bits("coins/coins2.ogg")

def env(n, pts): return np.interp(np.arange(n) / SR, [p[0] for p in pts], [p[1] for p in pts])[:, None].astype(np.float32)
def thump(f1=112, f2=46, secs=.16, g=1.):       # the weight under a drum
    t = np.arange(int(secs * 3 * SR)) / SR; f = f2 + (f1 - f2) * np.exp(-t / .028); y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / (secs * .5)) * np.minimum(1, t / .002); return np.stack([y, y], 1).astype(np.float32) * g
def bloom(x, e):    # blown softly a horn is dark, blown hard it is bright
    b = np.clip(e / 1.1, .0, 1) ** .7; return (lp(x, 1600) * (1 - b) + x * b) * e
def back(x, secs):  # played backwards: something is coming
    k = int(secs * SR); y = x[:k][::-1].copy(); y[: SR // 100] *= np.linspace(0, 1, SR // 100)[:, None]; return y * env(len(y), [(0, 0), (secs * .5, .35), (secs, 1)])

class Band(Mix):
    """tempo, a grid of 16ths with some swing, and one function per player"""
    def __init__(s, secs, bpm, start=0., swing=.56): super().__init__(secs); s.six = 15 / bpm; s.start = start; s.swing = swing
    def at(s, p):
        k = np.floor(p / 2) * 2; r = p - k; return s.start + (k + (r * s.swing * 2 if r <= 1 else s.swing * 2 + (r - 1) * (2 - s.swing * 2))) * s.six
    def hum(s, ms=5): return float(np.clip(rng.normal(0, ms / 2000), -ms / 1000, ms / 1000))
    def blow(s, who, p, n, dur, vel=1., pn=0., g=0., long=False, scoop=0, fall=0, swell=None, bus="horns", ms=8, take=0):
        """one player, one note. dur in 16ths. fall: semitones it drops at the end"""
        short, sus = who; t = s.at(p) + s.hum(ms); d = dur * s.six; ct = float(rng.normal(0, 4)); b = [(0, -scoop), (.06, 0)] if scoop else [(0, 0)]
        if fall: b += [(d, 0), (d + .09, -fall * .22), (d + .32, -fall)]
        bend = b if scoop or fall else None
        if long:    # a held note: its own attack, a small dip, and it grows
            D_ = d + (.32 if fall else 0); x = sus.note(n, D_, vel, .22, ct, bend, take=take); e = env(len(x), swell or [(0, 1), (.12, .95), (.35, .62), (d * .9, 1.12), (d, 1.15), (D_, .5 if fall else 1.1), (D_ + .22, .3)]); s.add(bus, t, bloom(x, e), g, pn)
        else:       # a short note ends the way the player ended it
            x = short.note(n, dur=None if not bend else 1.2, vel=vel, rel=.3, cents=ct, bend=bend, take=take); s.add(bus, t, x if d > .16 else x * env(len(x), [(0, 1), (.13, 1), (.30, .35), (.6, .2)]), g, pn)
    def horns(s, p, notes, dur, vel=1., double=True, **k):
        """top to bottom: trumpet, trumpet, alto, tenor, trombone, tuba"""
        ns = notes.split() if isinstance(notes, str) else notes
        for who, n, pn, g in zip((trumpet, trumpet, tenor, tenor, bone, tuba), ns, (-.32, -.52, .15, .38, .58, .04), (0, -2, 0, 0, 1, -3)):
            if n != "-": s.blow(who, p, n, dur, vel, pn, g, **k)
        if double and ns[0] != "-": s.blow(trumpet, p, ns[0], dur, vel, -.12, -5, take=1, **k)
    def low(s, p, n, dur, vel=1., bend=None, short=False): s.add("bass", s.at(p) + s.hum(3), (bass_s if short else bass).note(n, dur * s.six, vel, .035, 0, bend))
    def dead(s, p, vel=.5): s.add("bass", s.at(p) + s.hum(3), hp(bass_s.note("e1", .035, vel, .02), 160))
    def chop(s, p, notes, dur=.55, vel=1., bus="guitar"):
        for i, n in enumerate(notes.split()): s.add(bus, s.at(p) + s.hum(3) + i * .0035, gt_s.note(n, dur * s.six, vel * rng.uniform(.9, 1.05), .018))
    def strum(s, p, notes, dur, vel=1., spread=.011, bus="guitar", bend=None):
        for i, n in enumerate(notes.split()): s.add(bus, s.at(p) + i * spread, gt.note(n, dur * s.six, vel, .12, 0, bend))
    def keys(s, p, notes, dur, vel=2, roll=0, inst=None, bus="keys", g=0., rel=.18):
        for i, n in enumerate(notes.split()): s.add(bus, s.at(p) + s.hum(3) + i * roll, (inst or rhodes[vel]).note(n, None if dur is None else dur * s.six, 1, rel, detune=False), g)
    def drum(s, p, h, vel=1., dur=None, bus="drums", pitch=1., pn=None, off=0, g=0): s.add(bus, s.at(p) + s.hum(3) + off, h.play(vel, pitch, dur), g, pn)
    def boom(s, p, vel=1., soft=False): s.drum(p, kick_soft if soft else kick, vel); s.add("sub", s.at(p), thump(g=vel))
def down(m, want, rooms=None):
    """the mix: every group to its loudness, some of it into a room"""
    out = np.zeros((m.n, 2), np.float32); r = {}
    if "bass" in m.bus and "sub" in m.bus: m.bus["bass"] = duck(m.bus["bass"], m.bus["sub"], .4)
    for b in m.bus: assert b in want, b
    for b, t in want.items():
        if b not in m.bus: continue
        x = m.bus[b]
        if b == "horns": x = shelf(peak(drive(hp(x, 95) / (np.abs(x).max() + 1e-6), .9, .5), 2700, 2, .8), 7000, 2); x = comp(x, -14, 2.5, .008, .1)
        if b == "drums": x = slam(x)
        if b == "bass": x = comp(peak(drive(x / (np.abs(x).max() + 1e-6), 1.6, .6), 800, 3, .8), -16, 4, .01, .1)
        l = loud(x); x = x * db(t - l) if l > -69 else x; out += x
        for kind, g in (rooms or {}).get(b, []): r[kind] = r.get(kind, 0) + x * db(g)
    for kind, x in r.items(): out += wet(x, kind)[: m.n]
    return out
