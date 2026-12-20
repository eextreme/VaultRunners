extends RefCounted
## Attack chains: every weapon family strings its basic attacks into a combo. Keep attacking within the
## chain window and each swing or shot moves to the next step; the last step is a finisher, after which the
## chain starts over. Stopping, or switching weapons, resets it.
##
## Melee step keys (all optional, multipliers of the weapon's own profile):
##   dmg, arc, range, kb, cd (the next attack's cooldown)
##   arc_deg   fixed arc in degrees (360 = spin)
##   rev       sweep the other way (visual)
##   lunge     step forward this many px before striking
##   hits      strike again shortly after (each extra hit at 60% damage)
##   critb     extra crit chance (percentage points) for this step
##   shock     radius of a ground shockwave at the strike point
##   fx        packet extras: stun, root, sunder, soak, chill, interrupt...
## Ranged step keys: dmg, cd, kb, spread (extra shots fanned at this many degrees), shots, pierce, radius,
##   splash (multiplier), speed (multiplier), fx

const WINDOW := 0.65   # seconds after an attack's cooldown ends in which the next one still chains

const CHAINS = {
	"longsword": [
		{"name": "Slash"},
		{"name": "Backslash", "rev": true},
		{"name": "Lunging Thrust", "arc": 0.35, "range": 1.35, "dmg": 1.25, "lunge": 18.0},
		{"name": "Crescent Cleave", "arc": 1.35, "dmg": 1.7, "kb": 2.0, "cd": 1.35, "fx": {"interrupt": true}},
	],
	"greatsword": [
		{"name": "Heavy Cleave"},
		{"name": "Return Sweep", "rev": true, "dmg": 1.1},
		{"name": "Whirling Edge", "arc_deg": 360.0, "range": 1.05, "dmg": 1.55, "kb": 1.6, "cd": 1.3, "fx": {"interrupt": true}},
	],
	"greataxe": [
		{"name": "Chop"},
		{"name": "Hew", "rev": true, "dmg": 1.1},
		{"name": "Skull Splitter", "arc": 0.55, "range": 1.1, "dmg": 2.0, "lunge": 12.0, "cd": 1.35, "fx": {"sunder": 4.0, "stun": 0.3}},
	],
	"blade": [
		{"name": "Cut"},
		{"name": "Cross Cut", "rev": true},
		{"name": "Cut"},
		{"name": "Flourish", "arc_deg": 360.0, "range": 0.95, "dmg": 1.3, "cd": 1.25},
	],
	"cutlass": [
		{"name": "Cut"},
		{"name": "Cross Cut", "rev": true},
		{"name": "Hilt Bash", "arc": 0.6, "range": 0.8, "dmg": 0.8, "fx": {"stun": 0.25, "interrupt": true}},
		{"name": "Corsair's Sweep", "arc_deg": 300.0, "dmg": 1.45, "kb": 1.5, "cd": 1.25},
	],
	"crescent": [
		{"name": "Arc"},
		{"name": "Reverse Arc", "rev": true},
		{"name": "Moon Spin", "arc_deg": 360.0, "range": 1.1, "dmg": 1.45, "kb": 1.4, "cd": 1.3},
	],
	"whip-blade": [
		{"name": "Lash"},
		{"name": "Backlash", "rev": true},
		{"name": "Coil Snap", "range": 1.2, "arc": 1.6, "dmg": 1.6, "cd": 1.3, "fx": {"root": 0.9}},
	],
	"dagger": [
		{"name": "Stab"},
		{"name": "Stab", "rev": true},
		{"name": "Stab"},
		{"name": "Flurry", "dmg": 0.9, "hits": 2, "critb": 30.0, "lunge": 20.0, "cd": 1.4},
	],
	"spear": [
		{"name": "Thrust"},
		{"name": "Thrust"},
		{"name": "Haft Sweep", "arc_deg": 200.0, "range": 0.75, "dmg": 0.9, "kb": 1.8},
		{"name": "Impale", "range": 1.3, "dmg": 1.8, "lunge": 26.0, "cd": 1.35, "fx": {"stun": 0.4}},
	],
	"trident": [
		{"name": "Thrust"},
		{"name": "Thrust"},
		{"name": "Tide Sweep", "arc_deg": 200.0, "range": 0.75, "dmg": 0.9, "kb": 1.8, "fx": {"soak": 3.0}},
		{"name": "Riptide Impale", "range": 1.3, "dmg": 1.75, "lunge": 26.0, "cd": 1.35, "fx": {"stun": 0.35, "soak": 4.0}},
	],
	"hammer": [
		{"name": "Smash"},
		{"name": "Upswing", "rev": true},
		{"name": "Earthshaker", "dmg": 1.7, "shock": 80.0, "cd": 1.35, "fx": {"stun": 0.5}},
	],
	"warhammer": [
		{"name": "Smash"},
		{"name": "Upswing", "rev": true, "dmg": 1.1},
		{"name": "Groundbreaker", "dmg": 1.9, "shock": 105.0, "kb": 1.3, "cd": 1.35, "fx": {"stun": 0.7, "sunder": 3.0}},
	],
	"fists": [
		{"name": "Jab"},
		{"name": "Cross", "rev": true},
		{"name": "Hook", "arc": 1.3},
		{"name": "Uppercut", "dmg": 2.0, "kb": 2.4, "cd": 1.3, "fx": {"stun": 0.35}},
	],
	"shortbow": [
		{"name": "Shot"},
		{"name": "Shot"},
		{"name": "Split Shot", "spread": 11.0, "shots": 3, "dmg": 0.8, "cd": 1.25},
	],
	"crossbow": [
		{"name": "Bolt"},
		{"name": "Heavy Bolt", "dmg": 1.6, "pierce": 2, "kb": 2.0, "speed": 1.15, "radius": 6.0, "cd": 1.25, "fx": {"stun": 0.3}},
	],
	"wand": [
		{"name": "Bolt"},
		{"name": "Bolt"},
		{"name": "Bolt"},
		{"name": "Arcane Fan", "spread": 14.0, "shots": 3, "dmg": 0.75, "cd": 1.3},
	],
	"staff": [
		{"name": "Orb"},
		{"name": "Orb"},
		{"name": "Greater Orb", "dmg": 1.6, "radius": 12.0, "splash": 1.6, "speed": 0.85, "cd": 1.3, "fx": {"stun": 0.3}},
	],
	"bellstaff": [
		{"name": "Peal"},
		{"name": "Peal"},
		{"name": "Great Toll", "dmg": 1.6, "radius": 12.0, "splash": 1.7, "speed": 0.85, "cd": 1.3, "fx": {"interrupt": true, "stun": 0.35}},
	],
}

static func family(wid: String) -> String:
	if wid == "" or not DB.items.has(wid):
		return "fists"
	var wt: String = DB.items[wid].get("weapon_type", "longsword")
	return wt if CHAINS.has(wt) else "longsword"

static func chain_of(wid: String) -> Array:
	return CHAINS[family(wid)]

static func describe(wid: String) -> String:
	## "Slash › Backslash › Lunging Thrust › Crescent Cleave"
	var names: Array = []
	for s in chain_of(wid):
		names.append(s["name"])
	return " › ".join(names)
