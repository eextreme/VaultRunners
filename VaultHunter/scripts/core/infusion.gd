extends RefCounted
## Infusion: casting Fire, Earth, Water or Wind spells charges your weapon with that element (up to 3, oldest drops).
## With 2 or 3 elements charged, your next melee or ranged attack releases the ability that matches the set.
## Order does not matter. One element on its own imbues your weapon hits with it.

const MAX := 3
const LIFE := 12.0
const ELEMS = ["fire", "earth", "water", "wind"]

# key: element names sorted and joined with "+".
const RECIPES = {
	# ---- pairs
	"fire+fire": {"name": "Flare", "desc": "Flame bursts from the strike: 200% fire in a wide blast and a fierce burn."},
	"earth+earth": {"name": "Faultline", "desc": "A crack runs on from the strike: 160% earth along a line, Sundering and staggering foes."},
	"water+water": {"name": "Riptide", "desc": "A whirlpool opens at the strike, dragging foes together and Soaking them."},
	"wind+wind": {"name": "Wind Blade", "desc": "A crescent of wind flies on from the strike, piercing every foe for 150% and hurling them back."},
	"fire+water": {"name": "Scald", "desc": "A cloud of steam at the strike scalds and chills everything inside it for 3 seconds."},
	"earth+fire": {"name": "Magma Burst", "desc": "Molten rock erupts: 220% fire that Sunders and leaves the ground burning."},
	"fire+wind": {"name": "Fire Spiral", "desc": "Eight fireballs spin out from the strike in every direction."},
	"earth+water": {"name": "Quagmire", "desc": "A pool of mud spreads at the strike, rooting every foe that stands in it."},
	"earth+wind": {"name": "Sandblast", "desc": "A cone of grit tears on from the strike: 140% earth, a brief stun and a hard shove."},
	"water+wind": {"name": "Thunderhead", "desc": "A storm cloud gathers over the strike and lashes foes below with lightning. Soaked foes are stunned."},
	# ---- pure triples
	"fire+fire+fire": {"name": "Inferno", "desc": "A towering explosion: 380% fire over a huge area, then the ground burns for 4 seconds."},
	"earth+earth+earth": {"name": "Tectonic Break", "desc": "The ground ruptures in a ring of spikes: 280% earth, stuns everything for 2 seconds and Sunders."},
	"water+water+water": {"name": "Tidal Wave", "desc": "A wall of water rolls forward from the strike: 250% water that washes foes away and Soaks them."},
	"wind+wind+wind": {"name": "Hurricane", "desc": "A great storm at the strike pulls in everything around it and shreds it for 4 seconds."},
	# ---- one of each, with one element missing
	"earth+fire+wind": {"name": "Meteor Swarm", "desc": "Five meteors fall around the strike, 200% fire each."},
	"fire+water+wind": {"name": "Plasma Storm", "desc": "Lightning forks from foe to foe up to 8 times, setting each one alight."},
	"earth+water+wind": {"name": "Avalanche", "desc": "Ice and stone crash down in a line ahead: 260% that roots and Soaks."},
	"earth+fire+water": {"name": "Obsidian Eruption", "desc": "The ground erupts under the strike and cools to glass: 300% earth, stuns, and coats you in obsidian (30% less damage for 6 seconds)."},
}

const RIDER_DESC = {
	"fire": "also sets foes burning", "earth": "also Sunders", "water": "also Soaks", "wind": "also interrupts and shoves harder",
}

static func key_of(elems: Array) -> String:
	var s: Array = elems.duplicate()
	s.sort()
	return "+".join(s)

static func resolve(elems: Array) -> Dictionary:
	## the ability a set of charged elements releases, or {} if none.
	## Two of one element plus a third (fire, fire, water) releases the mixed pair (Scald) at 140%,
	## with the doubled element as a rider.
	if elems.size() < 2:
		return {}
	var key := key_of(elems)
	if RECIPES.has(key):
		var r: Dictionary = RECIPES[key].duplicate()
		r["key"] = key
		r["power"] = 1.0
		r["rider"] = ""
		return r
	if elems.size() == 3:
		var counts := {}
		for e in elems:
			counts[e] = counts.get(e, 0) + 1
		var dom := ""
		var other := ""
		for e in counts:
			if counts[e] == 2:
				dom = e
			else:
				other = e
		if dom != "" and other != "":
			var pk := key_of([dom, other])
			var r2: Dictionary = RECIPES[pk].duplicate()
			r2["key"] = key
			r2["base"] = pk
			r2["name"] = "Greater " + r2["name"]
			r2["power"] = 1.4
			r2["rider"] = dom
			r2["desc"] = "%s 140%% power; the extra %s %s." % [RECIPES[pk]["desc"], dom.capitalize(), RIDER_DESC[dom]]
			return r2
	return {}

static func all_sets() -> Array:
	## every pair and triple, for the journal.
	var out: Array = []
	for i in ELEMS.size():
		for j in range(i, ELEMS.size()):
			out.append([ELEMS[i], ELEMS[j]])
	for i in ELEMS.size():
		for j in range(i, ELEMS.size()):
			for k in range(j, ELEMS.size()):
				out.append([ELEMS[i], ELEMS[j], ELEMS[k]])
	return out
