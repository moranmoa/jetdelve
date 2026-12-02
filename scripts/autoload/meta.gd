extends Node
## Persistent meta progression: gold, skill tree, unlocks, loadout, stage progress, settings.

signal gold_changed(value: int)
signal skills_changed

var save_path := "user://jetdelve_save.json"

var gold := 0
var skills := {"core": 1}
var loadout: Array = ["blaster", "iron_heart", "magnet_coil"]
var stages_cleared: Array = []
var selected_stage := 0
var best_times := {}  # stage index (string) -> seconds survived
var stats := {"runs": 0, "kills": 0, "gold_earned": 0, "blocks_dug": 0, "deaths": 0, "wins": 0}
var gear := {"items": [], "equipped": {}, "next_uid": 1, "sold": []}
var endless_mode := false
var tutorial_done := false
var endless_best := {}  # stage index (string) -> best boss wave cleared
var endless_x4 := {}  # stage index (string) -> true once an 8-boss wave was cleared there
var settings := {"master": 0.5, "music": 0.6, "sfx": 0.8, "fullscreen": false, "shake": true, "numbers": true, "volume_v2": true, "minimap": true}

## filled by Game when a run ends, read by the results screen
var last_run := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--scene="):
			save_path = "user://autotest_save.json"  # dev harness never touches the real save
	load_game()
	apply_settings()


# ------------------------------------------------------------------ skills
func skill_level(id: String) -> int:
	return int(skills.get(id, 0))


func bonus(stat: String) -> float:
	var total := 0.0
	for id in skills:
		var s: Dictionary = DB.SKILLS.get(id, {})
		if s.get("stat", "") == stat:
			total += float(s.value) * int(skills[id])
	return total


func skill_available(id: String) -> bool:
	var s: Dictionary = DB.SKILLS[id]
	if s.req.is_empty():
		return true
	for r in s.req:
		if skill_level(r) > 0:
			return true
	return false


func skill_next_cost(id: String) -> int:
	return DB.skill_cost(id, skill_level(id))


func can_buy(id: String) -> bool:
	var s: Dictionary = DB.SKILLS[id]
	return skill_available(id) and skill_level(id) < int(s.max) and gold >= skill_next_cost(id)


func buy_skill(id: String) -> bool:
	if not can_buy(id):
		return false
	gold -= skill_next_cost(id)
	skills[id] = skill_level(id) + 1
	save_game()
	gold_changed.emit(gold)
	skills_changed.emit()
	return true


func reset_skills() -> void:
	var refund := 0
	for id in skills:
		for l in int(skills[id]):
			refund += DB.skill_cost(id, l)
	gold += refund
	skills = {"core": 1}
	_validate_loadout()
	save_game()
	gold_changed.emit(gold)
	skills_changed.emit()


# ------------------------------------------------------------------ items
func is_unlocked(item_id: String) -> bool:
	if DB.ITEMS[item_id].default:
		return true
	for id in skills:
		if DB.SKILLS.get(id, {}).get("unlock", "") == item_id and int(skills[id]) > 0:
			return true
	return false


func unlocked_items() -> Array:
	var out := []
	for id in DB.WEAPON_ORDER + DB.PASSIVE_ORDER:
		if is_unlocked(id):
			out.append(id)
	return out


func toggle_loadout(item_id: String) -> void:
	if item_id in loadout:
		loadout.erase(item_id)
	elif loadout.size() < DB.LOADOUT_SIZE and is_unlocked(item_id):
		loadout.append(item_id)
	save_game()


func loadout_has_weapon() -> bool:
	for id in loadout:
		if DB.ITEMS[id].type == "weapon":
			return true
	return false


func _validate_loadout() -> void:
	var keep := []
	for id in loadout:
		if DB.ITEMS.has(id) and is_unlocked(id) and not id in keep:
			keep.append(id)
	loadout = keep.slice(0, DB.LOADOUT_SIZE)
	if not loadout_has_weapon():
		if loadout.size() >= DB.LOADOUT_SIZE:
			loadout.pop_back()
		loadout.push_front("blaster")


# ------------------------------------------------------------------ stages
func stage_unlocked(i: int) -> bool:
	return i == 0 or (i - 1) in stages_cleared


func add_gold(amount: int) -> void:
	gold += amount
	stats.gold_earned += amount
	gold_changed.emit(gold)


## Endless mode opens once every stage has been cleared.
func endless_unlocked() -> bool:
	for i in DB.STAGES.size():
		if not i in stages_cleared:
			return false
	return true


# ------------------------------------------------------------------ settings
func apply_settings() -> void:
	_set_bus("Master", settings.master)
	_set_bus("Music", settings.music)
	_set_bus("SFX", settings.sfx)
	if settings.fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func _set_bus(bus_name: String, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(max(value, 0.0001)))
	AudioServer.set_bus_mute(idx, value <= 0.001)


# ------------------------------------------------------------------ persistence
func save_game() -> void:
	var data := {
		"version": 1, "gold": gold, "skills": skills, "loadout": loadout,
		"stages_cleared": stages_cleared, "selected_stage": selected_stage,
		"best_times": best_times, "stats": stats, "settings": settings,
		"gear": gear, "tutorial_done": tutorial_done, "endless_mode": endless_mode, "endless_best": endless_best, "endless_x4": endless_x4,
	}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


func load_game() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	gold = int(data.get("gold", 0))
	skills = {}
	for k in data.get("skills", {}):
		if DB.SKILLS.has(k):
			skills[k] = int(data.skills[k])
	skills["core"] = 1
	loadout = Array(data.get("loadout", loadout))
	stages_cleared = []
	for s in data.get("stages_cleared", []):
		stages_cleared.append(int(s))
	selected_stage = int(data.get("selected_stage", 0))
	best_times = data.get("best_times", {})
	for k in data.get("stats", {}):
		stats[k] = int(data.stats[k])
	for k in data.get("settings", {}):
		settings[k] = data.settings[k]
	# one-time move to the quieter 50% default volume
	if not settings.has("volume_v2"):
		settings.master = 0.5
	settings["volume_v2"] = true
	tutorial_done = bool(data.get("tutorial_done", false))
	var g = data.get("gear", {})
	if typeof(g) == TYPE_DICTIONARY:
		gear.items = []
		for it in g.get("items", []):
			if typeof(it) == TYPE_DICTIONARY and Gear.TYPES.has(it.get("type", "")):
				it.uid = int(it.uid)
				it.rarity = int(it.rarity)
				it.ilvl = int(it.ilvl)
				it.upgrade = int(it.get("upgrade", 0))
				it.rerolls = int(it.get("rerolls", 0))
				it.base = int(it.get("base", 0))
				it.implicit = float(it.get("implicit", 0.0))
				gear.items.append(it)
		gear.equipped = {}
		var eq = g.get("equipped", {})
		for slot in eq:
			gear.equipped[slot] = int(eq[slot])
		gear.next_uid = int(g.get("next_uid", 1))
		gear.sold = []
		for entry in g.get("sold", []):
			if typeof(entry) == TYPE_DICTIONARY and typeof(entry.get("item")) == TYPE_DICTIONARY:
				var it: Dictionary = entry.item
				if Gear.TYPES.has(it.get("type", "")):
					for k in ["uid", "rarity", "ilvl", "upgrade", "rerolls", "base"]:
						it[k] = int(it.get(k, 0))
					it.implicit = float(it.get("implicit", 0.0))
					gear.sold.append({"item": it, "price": int(entry.get("price", 0))})
	endless_mode = bool(data.get("endless_mode", false))
	endless_best = data.get("endless_best", {})
	endless_x4 = data.get("endless_x4", {})
	_validate_loadout()
	if not stage_unlocked(selected_stage):
		selected_stage = 0


func wipe_save() -> void:
	gold = 0
	skills = {"core": 1}
	loadout = ["blaster", "iron_heart", "magnet_coil"]
	stages_cleared = []
	selected_stage = 0
	best_times = {}
	gear = {"items": [], "equipped": {}, "next_uid": 1, "sold": []}
	tutorial_done = false
	endless_mode = false
	endless_best = {}
	endless_x4 = {}
	for k in stats:
		stats[k] = 0
	save_game()
	gold_changed.emit(gold)
	skills_changed.emit()
