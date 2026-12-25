# Winning, losing and the menu sounds

## The big moments

Winning and losing is played by a real band. Most of it comes from one album that studio musicians recorded for cop shows
(KPM), so the good news and the bad news have the same sound. All of it belongs to APM, whose music every game on Roblox
may use, also a game that earns money (up to 250 songs in one game). It may not be used outside of Roblox, so there is no
copy of it here. `Audio.luau` plays only the part that fits, cut on the beat:

| Moment | Piece | From, to (s) | Why |
|---|---|---|---|
| Mission passed | 69th Precinct (c), 1840354965 | 0.04 to 5.65 | five hits, a swell, a drum fill and one last big hit |
| Car delivered | 69th Precinct (d), 1840355016 | 2.86 to 5.35 | the last four hits, then a cash register opens |
| Level up | Power House (B), 1840145306 | 2.86 to 6.7 | nothing but brass |
| Medal | On The Limit (C), 1840513331 | 3.05 to 5.2 | two hits |
| New car | Cue The Action! (B), 1840372251 | 0.1 to 5.5 | the curtain goes up |
| Lost the cops | Night Wheels Rollin' (B), 1840323941 | 0.1 to 5.6 | a guitar drives off into the night |
| Mission failed | Alone In The City (D), 1840354847 | 0.05 to 7.2 | nobody is left but a saxophone |
| Busted | Alone In The City (E), 1840354898 | 0.04 to 5.2 | the same song after a cell door |
| Oof | It Was Dark Outside, 1842838957 | 0.6 to 5.2 | one deep hit that rings for a long time |
| One more star | Classic Action (C), 1840513035 | 2.13 to 3.5 | three low notes |
| A mission begins | Classic Action (C), 1840513035 | 0.24 to 2.12 | the same notes, and the hit after them |
| Trick, start of a race | I'm Out Of Here (B), 1840355172, and Cue The Action! (B) | one hit each | |

The screens move with the music (`Audio.hits`): every hit of "69th Precinct" shows one line of MISSION PASSED, the pay
counts up while the horns swell, and lands on the last hit. When you lose, whatever is on the radio slows down and dies
first, like somebody pulled the plug (`Radio.luau`).

How they were picked: a test tool played about 130 short pieces of the library without sound, wrote down what an ear
would get (64 bands, 47 times a second), and from that came pictures of every piece, the exact times of the hits, the
loudness, and what a sound recognition model hears in it (trombone, trumpet, guitar, saxophone).

## The small ones

Everything small (money, menus, checkpoints, the countdown, messages) was composed for this game and is played on
recordings of real instruments: vibraphone, glockenspiel, Rhodes, bass, guitar, drums. The same tools also hold a full set
of big moments played by a small funk band, which were in the game before (ids in `ids.json`).

`python3 songs.py` plays all of them into `out/`, `python3 make.py` turns them into what the game loads.
`studio.py` is the mixing desk (picking the right recording for a note, amp, wah, rooms, tape, master), `band.py` is who
plays and how, `songs.py` is the score. `ear.py` lets a sound recognition model say what it hears, `chroma.py` checks the
chords and the tuning.

## Where the instruments come from

All of them are recordings of real instruments that were given to the public domain (CC0 1.0): free to use in anything
that makes money, on Roblox and everywhere else, with no credit needed. Thank you anyway:

| Instruments | Library |
|---|---|
| Trumpet, trombone, French horn, tuba, upright piano, chains | Versilian Studios Chamber Orchestra 2, Community Edition (github.com/sgossner/VSCO-2-CE) |
| Tenor saxophone, vibraphone, glockenspiel, chimes, marimba, bass drum, timpani, claps, cowbell, tambourine, triangle, anvil, brake drum | Versilian Community Sample Library (github.com/sgossner/VCSL) |
| Drum kit | Virtuosity Drums (github.com/sfzinstruments/virtuosity_drums) |
| Bass and guitar | Karoryfer Black And Blue Basses, Black And Green Guitars (github.com/sfzinstruments) |
| Electric piano | jRhodes3d by Jeff Learman (github.com/sfzinstruments/jlearman.jRhodes3d) |

The cell door, the coins, the bills, the cash register, the car keys, the nitrous and the other real things are recordings
by Pro Sound Effects from Roblox's own licensed library. Their ids are in `src/client/Modules/Takes.luau`. They may be used
in games on Roblox, also in ones that earn money, but not outside of Roblox.
