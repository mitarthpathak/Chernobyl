class_name TownCast
extends RefCounted
## Who lives in Chernobyl, and what a day of theirs looks like.
##
## `day` is a list of [from this hour on, stops]. The stops are taken one after
## the other, round and round; no stops means they are at home. A stop:
##
##   at     where: x and z of the map
##   face   which way: degrees, 0 south, 90 east, 180 north, -90 west
##   do     clips, one after another at random (projects/06-townsfolk/cast.json)
##   stay   seconds they stay, from and to; without it for good
##   sit    how high the seat is above the ground: they sit down at `at`
##   hold   what the hands hold there (PersonBody.HOLDS); the way there too
##   with   somebody they talk to
##   pass   do not stop, only come by
##
## What else they are made of:
##   walk      the clip of their walk        umbrella  its colour, if they own one
##   wet       rain does not drive them off  nerve     "duck", "run", "stay" or "none" at a shot
##   torch     they carry one in the dark    home      the door they go in by
##   old       hands in the pockets when it is cold
##
## life_test.gd takes everybody round the clock and checks that every place
## has room, every way can be walked and every seat is a seat.

const N14 := Vector2(1.9, 8.9)
const GARDEN_2 := Vector2(-24.9, -33.2)          # porches of the houses that are lived in
const GARDEN_6 := Vector2(-1.3, -32.9)
const GARDEN_10 := Vector2(15.5, -33.4)
const NUMBER_16 := Vector2(19.4, 0.7)
const NUMBER_15 := Vector2(-8.6, 24.1)
const REPAIR_BAY := Vector2(-61.3, 52.2)
const BAKERY := Vector2(-63.6, -9.55)
const OUT_WEST := Vector2(-79.6, 13.6)           # the road out of town
const ABREAST: Array[Vector2] = [Vector2(0, 0), Vector2(-1.5, -1.1), Vector2(-2.6, 0.2), Vector2(-4.2, -1.2), Vector2(-1.2, 1.0), Vector2(-5.0, 0.2)]      # who leaves by it, beside each other
const OUT_SOUTH := Vector2(-74.4, 42.4)

const PEOPLE := [
	# --- in front of number 14 -----------------------------------------------------
	{"who": "walter", "sex": "m", "walk": "walk", "umbrella": Color(0.16, 0.17, 0.20), "home": GARDEN_2, "nerve": "duck", "day": [
		[4.5, []],
		[6.5, [
			{"at": Vector2(-11.0, 9.5), "face": 160.0, "do": ["look", "breathe", "idle_b"], "stay": [8, 16]},
			{"at": Vector2(10.4, 9.8), "face": 0.0, "do": ["breathe", "look_b", "cough"], "stay": [8, 18]},
		]],
		[10.0, [{"at": Vector2(-62.2, 6.53), "face": 0.0, "sit": 0.48, "do": ["sit", "sit_b", "sit_look", "sit_think"]}]],
		[15.0, [
			{"at": Vector2(-11.0, 9.5), "face": 160.0, "do": ["look", "breathe", "idle_b"], "stay": [8, 16]},
			{"at": Vector2(10.4, 9.8), "face": 0.0, "do": ["breathe", "look_b"], "stay": [8, 18]},
		]],
		[20.0, []],
		[23.0, [                                                       # he cannot sleep: to the bus stop and back
			{"at": Vector2(-11.0, 9.5), "face": 160.0, "do": ["look", "breathe", "cough"], "stay": [6, 14]},
			{"at": Vector2(10.3, 9.75), "face": 105.0, "do": ["nod", "breathe", "talk_b", "listen"], "stay": [12, 26]},
		]],
	]},
	{"who": "danny", "sex": "m", "walk": "walk_cool", "home": GARDEN_2, "nerve": "run", "wet": true, "cold": true, "day": [
		[5.0, []],
		[12.0, [
			{"at": Vector2(-1.55, 19.0), "face": 50.0, "do": ["idle_b", "wait", "look", "scratch", "look_b"], "stay": [90, 160]},
			{"at": Vector2(-37.4, 8.8), "face": -60.0, "do": ["wait", "look", "stretch"], "stay": [30, 60]},
		]],
		[17.0, [{"at": Vector2(-1.55, 19.0), "face": 50.0, "do": ["idle_b", "wait", "look", "scratch", "look_b", "breathe"]}]],
	]},
	{"who": "marcus", "sex": "m", "walk": "walk_b", "torch": true, "umbrella": Color(0.05, 0.05, 0.06), "home": OUT_WEST, "nerve": "run", "cold": true, "day": [
		[5.0, []],
		[13.0, [
			{"at": Vector2(-51.6, 3.35), "face": 200.0, "do": ["idle", "look", "sip"], "hold": "cup", "stay": [60, 110]},
			{"at": Vector2(-60.4, -3.6), "face": 90.0, "do": ["idle_c", "look_b"], "hold": "cup", "stay": [30, 70]},
		]],
		[18.0, []],
		[21.0, [
			{"at": Vector2(-36.5, 18.5), "face": 150.0, "do": ["look", "breathe"], "stay": [3, 7]},
			{"at": Vector2(-9.6, 18.4), "face": 60.0, "do": ["look_b", "breathe", "yawn"], "stay": [3, 8]},
		]],
	]},
	{"who": "lloyd", "sex": "m", "walk": "walk_slow", "umbrella": Color(0.07, 0.08, 0.13), "home": OUT_WEST, "nerve": "none", "day": [
		[9.0, [{"at": Vector2(-47.62, -3.3), "face": -90.0, "sit": 0.48, "hold": "paper_open", "do": ["read"]}]],
		[17.0, [{"at": Vector2(12.45, 9.02), "face": 0.0, "sit": 0.45, "do": ["sit", "sit_wait", "sit_look", "sit_b"]}]],
	]},
	{"who": "dale", "sex": "m", "walk": "walk", "torch": true, "home": OUT_WEST, "nerve": "stay", "wet": true, "day": [
		[7.0, []],
		[9.0, [
			{"at": Vector2(-49.0, 9.2), "face": 200.0, "do": ["look", "idle", "look_b"], "stay": [40, 80]},
			{"at": Vector2(-66.8, 3.9), "face": 80.0, "do": ["idle_b", "look"], "stay": [40, 80]},
			{"at": Vector2(-59.2, -6.6), "face": -70.0, "do": ["idle", "sip"], "hold": "cup", "stay": [50, 90]},
		]],
		[18.0, []],
		[19.0, [
			{"at": Vector2(19.9, 9.75), "face": 10.0, "do": ["idle", "sip", "look", "look_b", "breathe"], "hold": "cup", "stay": [70, 120]},
			{"at": Vector2(-14.75, 1.15), "face": 180.0, "do": ["try_door", "listen_door"], "stay": [9, 12]},      # number 12
			{"at": Vector2(-14.9, 9.5), "face": 170.0, "do": ["look", "look_b"], "stay": [8, 14]},
		]],
	]},
	{"who": "beth", "sex": "f", "walk": "walk", "umbrella": Color(0.36, 0.10, 0.09), "home": NUMBER_16, "nerve": "run", "day": [
		[0.0, []],
		[7.5, [
			{"at": Vector2(19.5, 5.7), "face": -15.0, "do": ["sweep"], "hold": "broom", "stay": [60, 120]},
			{"at": Vector2(20.7, 9.7), "face": -20.0, "do": ["idle_b", "look", "face"], "stay": [20, 40]},
			{"at": Vector2(16.4, 3.3), "face": 170.0, "do": ["dust", "idle", "work_table"], "stay": [20, 40]},
		]],
		[13.0, []],
		[16.0, [
			{"at": Vector2(16.4, 3.4), "face": 170.0, "do": ["work_table", "idle_b"], "stay": [20, 40]},          # the candles
			{"at": Vector2(21.4, 3.4), "face": 190.0, "do": ["work_table", "idle"], "stay": [20, 40]},
			{"at": Vector2(19.4, 8.9), "face": 180.0, "do": ["idle_b", "look", "breathe"], "stay": [20, 50]},
		]],
		[20.0, []],
	]},
	{"who": "peter", "sex": "m", "walk": "walk_b", "home": NUMBER_16, "nerve": "duck", "day": [
		[0.0, []],
		[9.0, [{"at": Vector2(23.3, 6.4), "face": 120.0, "do": ["rake", "rake", "rake", "breathe", "look"], "hold": "rake"}]],
		[17.0, []],
	]},
	# --- the corner of Mill Road, and down to the station -------------------------------
	{"who": "ruth", "sex": "f", "umbrella": Color(0.12, 0.16, 0.13), "home": GARDEN_10, "nerve": "duck", "day": [
		[7.0, [{"at": Vector2(-6.2, 18.85), "with": "carol", "face": -83.0}]],
		[18.0, []],
	]},
	{"who": "carol", "sex": "f", "umbrella": Color(0.30, 0.22, 0.12), "home": GARDEN_10, "nerve": "duck", "day": [
		[7.0, [{"at": Vector2(-7.35, 18.7), "with": "ruth", "face": 97.0}]],
		[18.0, []],
	], "toby": [                                                              # once she knows where he is
		[7.0, [{"at": Vector2(-54.7, 6.53), "face": 0.0, "sit": 0.48, "do": ["sit", "sit_b", "sit_look"]}]],
		[19.0, []],
	]},
	{"who": "lou", "sex": "m", "walk": "walk", "home": OUT_SOUTH, "nerve": "duck", "wet": true, "day": [
		[5.5, []],
		[9.0, [
			{"at": Vector2(0.28, 36.0), "face": -90.0, "do": ["work", "work", "look"], "stay": [60, 110]},
			{"at": Vector2(0.2, 39.4), "face": 120.0, "do": ["clipboard", "writing"], "hold": "clipboard", "stay": [18, 30]},
		]],
		[17.0, []],
		[18.5, [
			{"at": Vector2(0.28, 36.0), "face": -90.0, "do": ["work", "work", "scratch"], "stay": [60, 110]},
			{"at": Vector2(0.2, 39.4), "face": 120.0, "do": ["clipboard", "writing"], "hold": "clipboard", "stay": [18, 30]},
			{"at": Vector2(0.1, 33.6), "face": 175.0, "do": ["look", "idle_b"], "stay": [10, 18]},              # is it on now?
		]],
	]},
	{"who": "erin", "sex": "f", "walk": "walk_b", "umbrella": Color(0.09, 0.12, 0.22), "home": NUMBER_15, "nerve": "duck", "cold": true, "day": [
		[7.0, []],
		[11.0, [
			{"at": Vector2(-0.6, 18.6), "face": 140.0, "do": ["nervous", "look", "idle_c"], "stay": [40, 70]},
			{"at": Vector2(22.4, 18.9), "face": 10.0, "do": ["look_b", "think", "idle_c"], "stay": [40, 70]},
			{"at": Vector2(-15.4, 18.9), "face": 200.0, "do": ["look", "idle_c", "face"], "stay": [30, 60]},
		]],
		[18.0, [
			{"at": Vector2(15.66, 56.0), "face": 90.0, "do": ["phone"], "hold": "handset", "stay": [100, 170]},
			{"at": Vector2(13.2, 56.2), "face": -100.0, "do": ["nervous", "look", "look_b"], "stay": [16, 30]},
		]],
	]},
	{"who": "tony", "sex": "m", "walk": "walk_cool", "home": OUT_SOUTH, "nerve": "run", "day": [
		[8.0, []],
		[10.0, [
			{"at": Vector2(9.95, 50.72), "face": 2.0, "do": ["work_table", "work_table", "think", "shrug"], "stay": [60, 120]},
			{"at": Vector2(11.4, 52.2), "face": -90.0, "do": ["idle_c", "scratch", "look"], "stay": [16, 30]},
		]],
	]},
	# --- the hospital -------------------------------------------------------------------
	{"who": "grace", "sex": "f", "walk": "walk_b", "umbrella": Color(0.55, 0.56, 0.58), "home": OUT_WEST, "nerve": "duck", "day": [
		[0.0, []],
		[7.0, [
			{"at": Vector2(23.6, 18.8), "face": 0.0, "do": ["look_b", "idle", "breathe"], "hold": "shopping_bag", "stay": [40, 70]},
			{"at": Vector2(-19.5, 18.7), "face": 150.0, "do": ["idle_c", "look"], "hold": "shopping_bag", "stay": [15, 30]},
			{"at": Vector2(-63.9, -2.9), "face": 180.0, "do": ["idle", "look_b", "face"], "hold": "shopping_bag", "stay": [40, 80]},
		]],
		[17.5, []],
	]},
	{"who": "nora", "sex": "f", "walk": "walk_b", "umbrella": Color(0.05, 0.05, 0.06), "home": OUT_WEST, "nerve": "run", "day": [
		[0.0, []],
		[10.0, [
			{"at": Vector2(-14.7, 9.6), "face": 180.0, "do": ["clipboard", "writing"], "hold": "clipboard", "stay": [24, 40]},
			{"at": Vector2(3.9, 9.75), "face": 190.0, "do": ["clipboard", "writing"], "hold": "clipboard", "stay": [24, 40]},
			{"at": Vector2(17.4, 9.8), "face": 160.0, "do": ["picture"], "hold": "camera", "stay": [10, 16]},
			{"at": Vector2(-11.4, 18.7), "face": 20.0, "do": ["clipboard", "writing"], "hold": "clipboard", "stay": [24, 40]},
			{"at": Vector2(-23.2, 18.6), "face": 0.0, "do": ["picture"], "hold": "camera", "stay": [10, 16]},
			{"at": Vector2(-21.3, 9.7), "face": 180.0, "do": ["clipboard", "writing"], "hold": "clipboard", "stay": [24, 40]},
		]],
		[16.5, []],
	]},
	{"who": "sam", "sex": "m", "walk": "jog", "home": OUT_WEST, "nerve": "run", "wet": true, "day": [
		[0.0, []],
		[7.0, [
			{"at": Vector2(-43.7, 9.3), "face": 90.0, "do": ["stretch", "breathe", "stretch"], "stay": [14, 24]},
			{"at": Vector2(-73.0, 9.2), "pass": true},
			{"at": Vector2(-73.2, -23.0), "pass": true},
			{"at": Vector2(-43.9, -22.8), "pass": true},
			{"at": Vector2(22.0, -22.8), "pass": true},
			{"at": Vector2(22.4, -28.6), "pass": true},
			{"at": Vector2(-37.9, -22.8), "pass": true},
			{"at": Vector2(-37.9, 9.0), "pass": true},
			{"at": Vector2(11.0, 9.8), "pass": true},
			{"at": Vector2(-37.9, 9.9), "pass": true},
		]],
		[11.0, []],
	]},
	# --- the market square ----------------------------------------------------------------
	{"who": "diane", "sex": "f", "walk": "stroll", "umbrella": Color(0.42, 0.05, 0.06), "home": GARDEN_10, "nerve": "run", "day": [
		[0.0, []],
		[8.0, [{"at": Vector2(-57.4, 3.6), "with": "ray", "face": 108.0}]],
		[18.0, []],
	]},
	{"who": "ray", "sex": "m", "walk": "walk", "home": GARDEN_10, "nerve": "duck", "wet": true, "day": [
		[0.0, []],
		[8.0, [{"at": Vector2(-56.2, 3.2), "with": "diane", "face": -72.0}]],
		[18.0, []],
	]},
	{"who": "frank", "sex": "m", "walk": "stroll", "umbrella": Color(0.05, 0.05, 0.06), "home": GARDEN_6, "nerve": "duck", "cold": true, "day": [
		[6.0, []],
		[9.0, [
			{"at": Vector2(-58.6, 9.3), "face": 20.0, "do": ["clipboard", "idle", "look"], "hold": "clipboard", "stay": [60, 110]},
			{"at": Vector2(-55.8, -6.9), "face": 10.0, "do": ["clipboard", "talk_c", "look_b"], "hold": "clipboard", "stay": [40, 80]},
		]],
		[17.0, [
			{"at": Vector2(-62.3, 9.4), "face": 20.0, "do": ["smoke"], "hold": "cigarette", "stay": [20, 45]},
			{"at": Vector2(-48.0, 9.4), "face": -10.0, "do": ["smoke", "look"], "hold": "cigarette", "stay": [20, 45]},
		]],
	]},
	{"who": "dot", "sex": "f", "walk": "walk", "home": BAKERY, "nerve": "duck", "wet": true, "day": [
		[0.0, []],
		[2.0, [
			{"at": Vector2(-63.6, -9.2), "face": 0.0, "do": ["look", "idle", "stretch", "yawn"], "stay": [25, 45]},
			{"at": Vector2(-64.3, -3.35), "face": 180.0, "do": ["tray", "idle"], "hold": "bread_tray", "stay": [14, 22]},
			{"at": Vector2(-65.3, -8.6), "face": 60.0, "do": ["sweep"], "hold": "broom", "stay": [40, 70]},
		]],
		[18.0, []],
	]},
	# --- the fire in the garage court --------------------------------------------------------
	{"who": "earl", "sex": "m", "walk": "walk_slow", "home": REPAIR_BAY, "nerve": "duck", "day": [
		[9.0, [
			{"at": Vector2(-61.5, 50.6), "face": 100.0, "do": ["work", "work_table", "scratch"], "stay": [60, 120]},
			{"at": Vector2(-60.2, 47.2), "face": 10.0, "do": ["idle_b", "stretch", "look"], "stay": [20, 40]},
		]],
		[16.5, [{"at": Vector2(-57.2, 45.72), "face": 0.0, "sit": 0.46, "hold": "fire", "do": ["sit", "sit_b", "sit_look"]}]],
	]},
	{"who": "andre", "sex": "m", "walk": "walk_b", "home": REPAIR_BAY, "nerve": "run", "cold": true, "day": [
		[9.0, [
			{"at": Vector2(-68.2, 9.0), "face": 30.0, "do": ["sip", "look", "idle"], "hold": "cup", "stay": [60, 110]},
			{"at": Vector2(-44.6, 7.4), "face": 60.0, "do": ["look", "idle_c", "yawn"], "stay": [40, 80]},
		]],
		[16.5, [{"at": Vector2(-58.35, 47.15), "face": 100.0, "do": ["warm"], "hold": "fire"}]],
	]},
	# --- Garden Lane and the allotments --------------------------------------------------------
	{"who": "hank", "sex": "m", "walk": "walk_drunk", "home": GARDEN_6, "nerve": "duck", "wet": true, "day": [
		[9.0, []],
		[16.0, [
			{"at": Vector2(-7.2, -28.95), "face": 20.0, "do": ["drunk", "drunk", "look"], "stay": [60, 120]},
			{"at": Vector2(-2.6, -28.9), "face": -30.0, "do": ["drunk", "cough"], "stay": [30, 60]},
		]],
	]},
	{"who": "gus", "sex": "m", "walk": "walk_slow", "home": GARDEN_2, "nerve": "duck", "wet": true, "day": [
		[0.0, []],
		[6.5, [
			{"at": Vector2(-61.6, -33.4), "face": 200.0, "do": ["rake", "rake", "look", "stretch"], "hold": "rake", "stay": [90, 150]},
			{"at": Vector2(-64.6, -35.0), "face": 160.0, "do": ["idle_b", "work_table", "scratch"], "stay": [30, 60]},
			{"at": Vector2(-59.9, -30.0), "face": 0.0, "do": ["look", "breathe", "dust"], "stay": [20, 40]},
		]],
		[18.0, []],
	]},
]

## Things that stand about because of somebody: [what, x, z, degrees, height above the ground].
const THINGS := [
	["suitcase", 13.42, 9.60, 0.0, 0.0],                        # Lloyd's
	["pole_box", -0.72, 36.0, 90.0, 0.0],                       # Lou's work
	["cone", 1.35, 34.2, 10.0, 0.0],
	["cone", 1.45, 37.6, 40.0, 0.0],
	["work_lamp", 0.35, 37.9, 150.0, 0.0],
	["toolbox", 0.05, 35.15, 60.0, 0.0],
	["toolbox", 9.0, 48.9, 20.0, 0.0],                          # Tony's
	["crate", -57.2, 45.66, 90.0, 0.0],                         # Earl sits on that one
	["leaf_heap", 24.6, 5.6, 30.0, 0.0],                        # Peter's work
]
const FIRE := Vector2(-57.2, 46.95)
