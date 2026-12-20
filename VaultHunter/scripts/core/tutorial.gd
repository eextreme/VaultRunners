extends RefCounted
## New-player tutorial.
## - First Steps: teaches the controls one at a time (move, sprint, dodge, attack, cast, infuse, pack, gather,
##   hunt, quick slots, journal). Only the current step counts, so each lesson is actually done once.
## - Initiate's Tasks: short side quests, done in any order, that each show one system (cooking, smelting,
##   the market, contracts, the Deeps...). Each pays a small reward. They unlock when First Steps ends.
## Game owns one instance (Game.tut) and forwards events to it with Game.event().

const STEPS = [
	{"id": "move", "title": "Walk", "text": "Walk around with W A S D.", "need": 320.0},
	{"id": "sprint", "title": "Sprint", "text": "Hold Shift while you move to sprint. Sprinting uses stamina (the green bar).", "need": 1.2},
	{"id": "dodge", "title": "Dodge roll", "text": "Press Space to dodge roll. Nothing can hurt you mid-roll.", "need": 2.0},
	{"id": "attack", "title": "Attack", "text": "Aim with the mouse and left click to swing your sword.", "need": 3.0},
	{"id": "cast", "title": "Cast a spell", "text": "Press Q to cast Firebolt. Spells cost mana (the blue bar). E, R and T hold Stone Shard, Water Jet and Gust.", "need": 1.0},
	{"id": "infuse", "title": "Infusion", "text": "Cast two spells in a row (Q, then E), then attack. Your weapon releases an Infusion where it strikes.", "need": 1.0},
	{"id": "pack", "title": "Your pack", "text": "Press I to open your character sheet and pack. Close it with I or Esc.", "need": 1.0},
	{"id": "gather", "title": "Gather", "text": "Outside the town walls, walk up to a tree, rock or plant and press F to gather it.", "need": 1.0},
	{"id": "hunt", "title": "Hunt", "text": "Slay a creature of the Vale. Hares, boars and wolves roam beyond the walls.", "need": 1.0},
	{"id": "quick", "title": "Quick slots", "text": "Press 1 to drink a Healing Draught. Keys 1-4 use your quick slots (potions, food, bombs).", "need": 1.0},
	{"id": "journal", "title": "The Journal", "text": "Press J to open your Journal. It holds your quests, the bestiary and the full help.", "need": 1.0},
]
const STEPS_REWARD := 25
const STEPS_XP := 60

## Initiate's Tasks. "station" is the place the HUD guide arrow points at while the task is tracked.
const TASKS = [
	{"id": "sorrel", "name": "The Gate Fox", "text": "Find Sorrel the gate fox at the Gate Circle and press F to befriend her.", "station": "sorrel", "crowns": 15, "xp": 25},
	{"id": "contract", "name": "Lodge Work", "text": "Accept a contract on the board at the Vault Hunters' Lodge.", "station": "board", "crowns": 15, "xp": 25},
	{"id": "sell", "name": "Market Day", "text": "Sell anything at Marla Coin's market. Everything sells back at half its value.", "station": "market", "crowns": 15, "xp": 25},
	{"id": "cook", "name": "A Hot Meal", "text": "Cook a meal at the Last Lantern Inn's kitchen or a campfire. Well-fed hunters hit harder.", "station": "kitchen", "crowns": 20, "xp": 35},
	{"id": "smelt", "name": "Forge Row", "text": "Smelt ore into an ingot at the Forge Row furnace (2 ore + 1 Coal).", "station": "furnace", "crowns": 20, "xp": 35},
	{"id": "bind", "name": "Your Loadout", "text": "Press K to open Disciplines and bind an ability to a slot.", "station": "", "crowns": 15, "xp": 25},
	{"id": "fish", "name": "Gone Fishing", "text": "Face open water and press F to cast a line. Press F again the moment \"!\" appears.", "station": "", "crowns": 20, "xp": 35},
	{"id": "deeps", "name": "Into the Deeps", "text": "Climb down into the Coppervein Deeps through the mine entrance.", "station": "deeps", "crowns": 25, "xp": 40},
	{"id": "rest", "name": "A Night's Rest", "text": "Rest in a bed at the Last Lantern Inn (10 Crowns). It restores you fully and saves your game.", "station": "bed", "crowns": 15, "xp": 25},
	{"id": "temper", "name": "Tempered Steel", "text": "Try to upgrade a piece of gear at Orrin Vey's Tempering Hall.", "station": "temper", "crowns": 40, "xp": 60},
]
const TASKS_BONUS := 60

## event kind -> task id (events that finish a task outright)
const TASK_EVENTS = {"sorrel": "sorrel", "contract": "contract", "sell": "sell", "bind": "bind", "fish": "fish",
	"enter_mine": "deeps", "rest": "rest", "upgrade": "temper"}

var step := 0               # index into STEPS; STEPS.size() means First Steps is done
var prog := 0.0
var tasks: Dictionary = {}  # task id -> true once done
var flash_t := 0.0          # HUD pulse after a step completes

func reset() -> void:
	step = 0
	prog = 0.0
	tasks = {}
	flash_t = 0.0

func steps_done() -> bool:
	return step >= STEPS.size()

func current() -> Dictionary:
	return {} if steps_done() else STEPS[step]

func tasks_left() -> int:
	return TASKS.size() - tasks.size()

func tracked_task() -> Dictionary:
	## the first unfinished Initiate's Task (shown in the HUD), or {}.
	if not steps_done():
		return {}
	for t in TASKS:
		if not tasks.has(t["id"]):
			return t
	return {}

func skip_steps() -> void:
	if steps_done():
		return
	step = STEPS.size()
	prog = 0.0
	Game.msg("First Steps skipped. Initiate's Tasks are in your Journal (J) under Quests.", Color(0.7, 0.8, 0.7))
	Game.quest_changed.emit()

# ------------------------------------------------------------------ events
func on_event(kind: String, data = null) -> void:
	if not steps_done():
		_step_event(kind, data)
	# tasks count at any time, so befriending Sorrel early is not lost
	_task_event(kind, data)

func _step_event(kind: String, data) -> void:
	var s: Dictionary = STEPS[step]
	var add := 0.0
	match s["id"]:
		"move":
			if kind == "move":
				add = float(data)
		"sprint":
			if kind == "sprint":
				add = float(data)
		"dodge":
			if kind == "dodge":
				add = 1.0
		"attack":
			if kind == "attack":
				add = 1.0
		"cast":
			if kind == "cast":
				add = 1.0
		"infuse":
			if kind == "infuse":
				add = 1.0
		"pack":
			if kind == "window" and data == "inventory":
				add = 1.0
		"gather":
			if kind == "gather":
				add = 1.0
		"hunt":
			if kind == "kill":
				add = 1.0
		"quick":
			if kind == "quick":
				add = 1.0
		"journal":
			if kind == "window" and data == "journal":
				add = 1.0
	if add <= 0.0:
		return
	var before := int(prog)
	prog += add
	if prog >= float(s["need"]):
		_next_step()
	elif s["id"] in ["dodge", "attack"] and int(prog) != before:
		Game.quest_changed.emit()

func _next_step() -> void:
	var s: Dictionary = STEPS[step]
	step += 1
	prog = 0.0
	flash_t = 1.2
	if steps_done():
		Game.crowns += STEPS_REWARD
		Game.gain_xp(STEPS_XP)
		Game.msg("[🎓 FIRST STEPS COMPLETE: +%d Crowns, +%d XP]" % [STEPS_REWARD, STEPS_XP], Color(1, 0.85, 0.4))
		Game.msg("Initiate's Tasks are open: small jobs around Kindlemark, each with a reward. Your Journal (J) lists them all.", Color(0.85, 0.9, 0.75))
		if Game.main:
			Game.main.show_banner("First Steps complete", "Warden Hesk waits at the Lodge, north of the Gate Circle")
	else:
		Game.msg("[✔ %s] Next: %s" % [s["title"], STEPS[step]["text"]], Color(0.75, 0.95, 0.7))
	Game.quest_changed.emit()

func _task_event(kind: String, data) -> void:
	var id := ""
	if TASK_EVENTS.has(kind):
		id = TASK_EVENTS[kind]
	elif kind == "craft_method" and data == "cook":
		id = "cook"
	elif kind == "craft_method" and data == "smelt":
		id = "smelt"
	if id == "" or tasks.has(id):
		return
	complete_task(id)

func complete_task(id: String) -> void:
	var t: Dictionary = {}
	for x in TASKS:
		if x["id"] == id:
			t = x
	if t.is_empty() or tasks.has(id):
		return
	tasks[id] = true
	Game.crowns += int(t["crowns"])
	Game.gain_xp(int(t["xp"]))
	Game.msg("[📌 INITIATE'S TASK DONE: %s · +%d Crowns, +%d XP]" % [t["name"], t["crowns"], t["xp"]], Color(1, 0.85, 0.4))
	flash_t = 1.2
	if tasks_left() == 0:
		Game.crowns += TASKS_BONUS
		Game.msg("[🎓 EVERY INITIATE'S TASK DONE: Warden Hesk sends a purse of %d Crowns]" % TASKS_BONUS, Color(1, 0.85, 0.4))
		if Game.main:
			Game.main.show_banner("Initiate no more", "You know your way around Kindlemark")
	elif steps_done():
		var nt := tracked_task()
		if nt.size() > 0:
			Game.msg("Next task: %s. %s" % [nt["name"], nt["text"]], Color(0.85, 0.9, 0.75))
	Game.quest_changed.emit()

# ------------------------------------------------------------------ HUD / save
func progress_text() -> String:
	var s := current()
	if s.is_empty():
		return ""
	match s["id"]:
		"dodge", "attack":
			return "%d / %d" % [int(prog), int(s["need"])]
		"move", "sprint":
			return "%d%%" % int(100.0 * prog / float(s["need"]))
	return ""

func progress_k() -> float:
	var s := current()
	if s.is_empty():
		return 1.0
	return clampf(prog / float(s["need"]), 0.0, 1.0)

func to_save() -> Dictionary:
	return {"step": step, "tasks": tasks.keys()}

func from_save(d, veteran: bool) -> void:
	reset()
	if typeof(d) != TYPE_DICTIONARY:
		# a save from before the tutorial existed: skip First Steps for hunters who already started
		if veteran:
			step = STEPS.size()
		return
	step = clampi(int(d.get("step", 0)), 0, STEPS.size())
	for k in d.get("tasks", []):
		tasks[String(k)] = true
