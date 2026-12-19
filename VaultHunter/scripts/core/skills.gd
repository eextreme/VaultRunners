extends RefCounted
## Disciplines: six skills that level up by being used (Fire, Earth, Water, Wind, Melee, Ranged).
## Every level gives a small bonus; milestone levels unlock spells (Q), weapon arts (RMB) and passives.

const MAX_LV := 30
const ORDER = ["fire", "earth", "water", "wind", "melee", "ranged"]
const ELEMENTS = ["fire", "earth", "water", "wind"]

# ability slots: id, key shown in the UI
const SLOTS = [["rmb", "RMB"], ["q", "Q"], ["e", "E"], ["r", "R"], ["t", "T"]]
const DEFAULT_BINDS = {"rmb": "weaponskill", "q": "firebolt", "e": "stoneshard", "r": "waterjet", "t": "gust"}

const SCHOOLS = {
	"fire": {"name": "Fire", "icon": "🔥", "color": Color(1.0, 0.45, 0.15),
		"desc": "Burns that keep working after the hit. Trained by fire spells and by casting through a staff or wand while a fire spell is readied.",
		"per": "+2% fire damage per level"},
	"earth": {"name": "Earth", "icon": "⛰", "color": Color(0.78, 0.6, 0.36),
		"desc": "Heavy stone that sunders, roots and stuns. Earth deals crushing (blunt) damage. Sundered foes take +20% from weapons.",
		"per": "+2% earth damage and +1% max health per level"},
	"water": {"name": "Water", "icon": "🌊", "color": Color(0.3, 0.62, 1.0),
		"desc": "Tides that soak, slow and heal. Water deals frost damage. Soaked foes are slowed and set up every elemental combo.",
		"per": "+2% water damage, +1.5% max mana and +2% mana regen per level"},
	"wind": {"name": "Wind", "icon": "🌪", "color": Color(0.7, 1.0, 0.85),
		"desc": "Gales that push, interrupt and carry storms. Wind deals lightning damage. Gusts cancel a foe's wind-up.",
		"per": "+2% wind damage and +0.5% move speed per level"},
	"melee": {"name": "Melee", "icon": "⚔", "color": Color(0.95, 0.85, 0.7),
		"desc": "Swords, axes, hammers, spears and daggers. Trained by every melee hit.",
		"per": "+2% melee damage and +0.5% attack speed (melee) per level"},
	"ranged": {"name": "Ranged", "icon": "🏹", "color": Color(0.75, 0.9, 0.55),
		"desc": "Bows, crossbows and thrown bombs. Trained by every arrow, bolt and bomb that lands.",
		"per": "+2% ranged damage and +0.3% crit chance (ranged) per level"},
}

# Spells, cast with Q. "school" spells unlock by discipline level; "lore" spells by character level.
const SPELLS = [
	{"id": "firebolt", "name": "Firebolt", "school": "fire", "elem": "fire", "lvl": 1, "cost": 8.0, "cd": 0.55, "mult": 1.2, "desc": "A fast bolt of flame that bursts and sets foes burning."},
	{"id": "stoneshard", "name": "Stone Shard", "school": "earth", "elem": "earth", "lvl": 1, "cost": 9.0, "cd": 0.8, "mult": 1.45, "desc": "A heavy, slow rock that smashes through one foe, knocks hard and Sunders."},
	{"id": "waterjet", "name": "Water Jet", "school": "water", "elem": "water", "lvl": 1, "cost": 7.0, "cd": 0.5, "mult": 0.5, "desc": "Three quick jets that Soak whatever they hit."},
	{"id": "gust", "name": "Gust", "school": "wind", "elem": "wind", "lvl": 1, "cost": 8.0, "cd": 1.0, "mult": 0.6, "desc": "A cone of wind that hurls foes back and cancels their wind-ups."},
	{"id": "frostnova", "name": "Frost Nova", "school": "water", "elem": "frost", "lvl": 5, "cost": 18.0, "cd": 4.0, "mult": 1.0, "desc": "A ring of freezing water that chills and Soaks everything nearby."},
	{"id": "chain", "name": "Chain Lightning", "school": "wind", "elem": "lightning", "lvl": 5, "cost": 16.0, "cd": 1.4, "mult": 1.1, "desc": "Storm-lightning that arcs from foe to foe."},
	{"id": "firewall", "name": "Fire Wall", "school": "fire", "elem": "fire", "lvl": 10, "cost": 22.0, "cd": 6.0, "mult": 0.35, "desc": "Raises a wall of flame across the cursor. Anything crossing it burns."},
	{"id": "spikes", "name": "Earthen Spikes", "school": "earth", "elem": "earth", "lvl": 10, "cost": 20.0, "cd": 4.5, "mult": 0.95, "desc": "Spikes rip out of the ground toward the cursor, rooting every foe they catch."},
	{"id": "healtide", "name": "Healing Tide", "school": "water", "elem": "water", "lvl": 10, "cost": 28.0, "cd": 14.0, "mult": 0.0, "support": true, "desc": "Restore 30% of your health over 5 seconds (more with Water level)."},
	{"id": "tailwind", "name": "Tailwind", "school": "wind", "elem": "wind", "lvl": 10, "cost": 20.0, "cd": 16.0, "mult": 0.0, "support": true, "desc": "For 6 seconds: +35% move speed and +25% attack speed."},
	{"id": "meteor", "name": "Meteor", "school": "fire", "elem": "fire", "lvl": 20, "cost": 40.0, "cd": 9.0, "mult": 3.2, "desc": "Call down a meteor on the cursor. It lands after a second and leaves the ground burning."},
	{"id": "quake", "name": "Quake", "school": "earth", "elem": "earth", "lvl": 20, "cost": 34.0, "cd": 10.0, "mult": 1.3, "desc": "Split the ground around you, stunning every foe nearby (bosses briefly)."},
	{"id": "maelstrom", "name": "Maelstrom", "school": "water", "elem": "water", "lvl": 20, "cost": 34.0, "cd": 9.0, "mult": 0.3, "desc": "A whirlpool at the cursor drags foes into its centre and Soaks them for 4 seconds."},
	{"id": "cyclone", "name": "Cyclone", "school": "wind", "elem": "wind", "lvl": 20, "cost": 32.0, "cd": 8.0, "mult": 0.35, "desc": "Loose a tornado that drifts toward the cursor, sucking foes in and shredding them."},
	{"id": "smite", "name": "Holy Smite", "school": "", "elem": "holy", "lvl": 14, "cost": 24.0, "cd": 3.0, "mult": 2.4, "desc": "Lore spell. A pillar of light falls at the cursor after a moment."},
	{"id": "venom", "name": "Venom Spray", "school": "", "elem": "poison", "lvl": 18, "cost": 20.0, "cd": 2.5, "mult": 0.55, "desc": "Lore spell. A cone of poison darts."},
	{"id": "voidrift", "name": "Void Rift", "school": "", "elem": "void", "lvl": 24, "cost": 30.0, "cd": 6.0, "mult": 0.45, "desc": "Lore spell. Tears open a rift that grinds foes for several seconds."},
	{"id": "shadowstep", "name": "Shadow Step", "school": "", "elem": "shadow", "lvl": 30, "cost": 22.0, "cd": 5.0, "mult": 1.6, "desc": "Lore spell. Blink to the cursor and burst shadow where you land."},
	{"id": "arcane", "name": "Arcane Barrage", "school": "", "elem": "arcane", "lvl": 36, "cost": 26.0, "cd": 2.2, "mult": 0.7, "desc": "Lore spell. Seven homing-ish arcane missiles."},
]

# Weapon arts, bound to any ability slot. Melee arts need a melee weapon; ranged arts a bow or crossbow.
const ARTS = [
	{"id": "weaponskill", "name": "Weapon Skill", "school": "", "lvl": 1, "sta": 30.0, "cd": 1.2, "desc": "Your weapon's own move: Whirlwind with melee weapons, Volley with bows and crossbows, Arcane Burst (15 mana) with staves and wands."},
	{"id": "whirlwind", "name": "Whirlwind", "school": "melee", "lvl": 1, "sta": 30.0, "cd": 1.2, "desc": "Spin and strike everything around you for 140%."},
	{"id": "dashstrike", "name": "Dash Strike", "school": "melee", "lvl": 10, "sta": 28.0, "cd": 2.5, "desc": "Dash toward the cursor, untouchable, cutting every foe in your path for 160%."},
	{"id": "sunder", "name": "Sundering Blow", "school": "melee", "lvl": 20, "sta": 35.0, "cd": 4.0, "desc": "A crushing overhead strike for 280% that stuns and Sunders."},
	{"id": "volley", "name": "Volley", "school": "ranged", "lvl": 1, "sta": 30.0, "cd": 1.5, "desc": "Loose a fan of five shots for 80% each."},
	{"id": "rain", "name": "Rain of Arrows", "school": "ranged", "lvl": 10, "sta": 30.0, "cd": 5.0, "desc": "Arrows fall on the cursor for 2.4 seconds, hitting everything below."},
	{"id": "pierceshot", "name": "Piercing Shot", "school": "ranged", "lvl": 20, "sta": 35.0, "cd": 3.5, "desc": "A shot for 350% that passes through every foe in a line."},
]

# Passives: always on once unlocked.
const PERKS = [
	{"id": "kindling", "name": "Kindling", "school": "fire", "lvl": 5, "desc": "Your burns last 50% longer and deal 25% more."},
	{"id": "wildfire", "name": "Wildfire", "school": "fire", "lvl": 15, "desc": "Foes that die while burning explode, setting their neighbours alight. Chains."},
	{"id": "phoenix", "name": "Phoenix Heart", "school": "fire", "lvl": 25, "desc": "Once every 3 minutes, a killing blow instead leaves you at 40% health in a burst of flame."},
	{"id": "bedrock", "name": "Bedrock", "school": "earth", "lvl": 5, "desc": "Take 10% less damage from everything."},
	{"id": "aftershock", "name": "Aftershock", "school": "earth", "lvl": 15, "desc": "Earth hits on rooted or stunned foes deal 50% more."},
	{"id": "stoneskin", "name": "Stoneskin", "school": "earth", "lvl": 25, "desc": "Dropping below 30% health hardens your skin: half damage for 6 seconds (once a minute)."},
	{"id": "undertow", "name": "Undertow", "school": "water", "lvl": 15, "desc": "Soaked foes take 15% more damage from everything."},
	{"id": "wellspring", "name": "Wellspring", "school": "water", "lvl": 25, "desc": "Killing a Soaked foe restores 5% of your health and mana."},
	{"id": "eyestorm", "name": "Eye of the Storm", "school": "wind", "lvl": 15, "desc": "Every dodge roll releases a gust around you that throws foes back."},
	{"id": "zephyr", "name": "Zephyr", "school": "wind", "lvl": 25, "desc": "Dodge rolls cost half stamina and carry you 30% farther."},
	{"id": "momentum", "name": "Momentum", "school": "melee", "lvl": 5, "desc": "Each melee hit within 2 seconds of the last adds +3% melee damage, up to +30%."},
	{"id": "bloodthirst", "name": "Bloodthirst", "school": "melee", "lvl": 15, "desc": "Melee kills restore 4% of your health."},
	{"id": "executioner", "name": "Executioner", "school": "melee", "lvl": 25, "desc": "Melee hits on foes below 25% health deal double damage."},
	{"id": "steadyaim", "name": "Steady Aim", "school": "ranged", "lvl": 5, "desc": "Every 4th shot is a guaranteed critical that pierces two extra foes."},
	{"id": "ricochet", "name": "Ricochet", "school": "ranged", "lvl": 15, "desc": "Arrows and bolts bounce to a second foe for 60% damage."},
	{"id": "huntersmark", "name": "Hunter's Mark", "school": "ranged", "lvl": 25, "desc": "Ranged crits Mark the foe: it takes 20% more damage from everything for 5 seconds."},
]

const COMBOS = [
	["Steam", "Fire on a Soaked foe", "boils the water off in a scalding burst that hits everything nearby."],
	["Conduct", "Wind on a Soaked foe", "deals 30% more and stuns it for a moment."],
	["Mudlock", "Earth on a Soaked foe", "roots it in place."],
	["Firestorm", "Wind on a Burning foe", "spreads the flames to foes around it."],
	["Magma", "Fire on a Sundered foe", "deals 30% more and the burn runs hotter."],
]

static func xp_next(lv: int) -> int:
	return int(25.0 * pow(lv, 1.5) + 25.0)

static func school_name(s: String) -> String:
	return SCHOOLS[s]["name"] if SCHOOLS.has(s) else "Lore"

static func color(s: String) -> Color:
	return SCHOOLS[s]["color"] if SCHOOLS.has(s) else Color(0.85, 0.75, 1.0)

static func spell(id: String) -> Dictionary:
	for s in SPELLS:
		if s["id"] == id:
			return s
	return {}

static func art(id: String) -> Dictionary:
	for a in ARTS:
		if a["id"] == id:
			return a
	return {}

static func ability(id: String) -> Dictionary:
	## a spell or art, tagged with "kind".
	var s := spell(id)
	if s.size() > 0:
		var d: Dictionary = s.duplicate()
		d["kind"] = "spell"
		return d
	var a := art(id)
	if a.size() > 0:
		var d2: Dictionary = a.duplicate()
		d2["kind"] = "art"
		return d2
	return {}

static func perk(id: String) -> Dictionary:
	for p in PERKS:
		if p["id"] == id:
			return p
	return {}

static func unlocks(school: String) -> Array:
	## every spell, art and passive of a school, sorted by level, tagged with "kind".
	var out: Array = []
	for s in SPELLS:
		if s["school"] == school:
			var d: Dictionary = s.duplicate()
			d["kind"] = "spell"
			out.append(d)
	for a in ARTS:
		if a["school"] == school:
			var d: Dictionary = a.duplicate()
			d["kind"] = "art"
			out.append(d)
	for p in PERKS:
		if p["school"] == school:
			var d: Dictionary = p.duplicate()
			d["kind"] = "passive"
			out.append(d)
	out.sort_custom(func(a, b): return a["lvl"] < b["lvl"])
	return out

static func unlocks_at(school: String, lv: int) -> Array:
	var out: Array = []
	for u in unlocks(school):
		if u["lvl"] == lv:
			out.append(u)
	return out
