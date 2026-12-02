class_name ResultsPanel
extends Control
## End-of-run summary: outcome, stats, gold breakdown and damage per weapon.


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var r: Dictionary = Meta.last_run
	add_child(UIKit.dim(0.75))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var victory: bool = r.victory
	var panel := UIKit.panel(UIKit.C_PANEL, UIKit.C_GOOD if victory else UIKit.C_BAD, 10)
	center.add_child(panel)
	var v := UIKit.vbox(6)
	panel.add_child(v)
	var title := "STAGE CLEARED!" if victory else ("RUN ABANDONED" if r.abandoned else "YOU FELL")
	if r.get("endless", false):
		title = "ENDLESS - WAVE %d" % int(r.get("wave", 0)) if int(r.get("wave", 0)) > 0 else title
	v.add_child(UIKit.label(title, 24, UIKit.C_GOOD if victory else UIKit.C_BAD, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.label(String(DB.STAGES[r.stage].name).to_upper(), 8, UIKit.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))

	var h := UIKit.hbox(16)
	v.add_child(h)
	var left := UIKit.vbox(3)
	left.custom_minimum_size = Vector2(160, 0)
	h.add_child(left)
	left.add_child(UIKit.label("RUN", 8, UIKit.C_ACCENT_2))
	left.add_child(_row("TIME SURVIVED", UIKit.fmt_time(r.time)))
	left.add_child(_row("LEVEL REACHED", str(r.level)))
	left.add_child(_row("ENEMIES SLAIN", str(r.kills)))
	left.add_child(_row("BLOCKS DUG", str(r.blocks)))
	left.add_child(UIKit.label("", 4))
	left.add_child(UIKit.label("GOLD", 8, UIKit.C_ACCENT_2))
	left.add_child(_row("COLLECTED", str(r.gold_run)))
	left.add_child(_row("  FROM ORE", str(r.gold_ore), UIKit.C_DIM))
	left.add_child(_row("SURVIVAL BONUS", str(r.time_bonus)))
	if victory:
		left.add_child(_row("CLEAR BONUS", str(r.clear_bonus)))
	left.add_child(_row("TOTAL", "+%d" % r.total, UIKit.C_ACCENT))

	var right := UIKit.vbox(3)
	right.custom_minimum_size = Vector2(170, 0)
	h.add_child(right)
	right.add_child(UIKit.label("DAMAGE DEALT", 8, UIKit.C_ACCENT_2))
	var dmg: Dictionary = r.damage
	var keys := dmg.keys()
	keys.sort_custom(func(a, b): return dmg[a] > dmg[b])
	for k in keys.slice(0, 8):
		var row := UIKit.hbox(4)
		var icon_name: String = DB.ITEMS[k].icon if DB.ITEMS.has(k) else ("afterburn" if k == "afterburn" else "tumble_bombs")
		row.add_child(UIKit.icon_rect(DB.icon(icon_name), 16))
		var nm: String = DB.ITEMS[k].name if DB.ITEMS.has(k) else String(k).capitalize()
		row.add_child(UIKit.label(nm.to_upper(), 8))
		row.add_child(UIKit.spacer())
		row.add_child(UIKit.label(_short(dmg[k]), 8, UIKit.C_DIM))
		right.add_child(row)

	var loot: Array = r.get("loot", [])
	if not loot.is_empty():
		v.add_child(UIKit.label("GEAR FOUND", 8, UIKit.C_ACCENT_2))
		var lr := GridContainer.new()
		lr.columns = 3
		lr.add_theme_constant_override("h_separation", 10)
		lr.add_theme_constant_override("v_separation", 4)
		v.add_child(lr)
		for entry in loot.slice(0, 6):
			var it: Dictionary = entry.item
			var cell := UIKit.hbox(4)
			cell.add_child(GearUI.slot(it, 22))
			var cv := UIKit.vbox(0)
			cv.add_child(UIKit.label(String(it.name).to_upper(), 8, Gear.rarity_color(it)))
			cv.add_child(UIKit.label(("EQUIPPED" if entry.equipped else "IN STASH") + "  LV %d" % int(it.ilvl), 8, UIKit.C_DIM))
			cell.add_child(cv)
			lr.add_child(cell)
		if loot.size() > 6:
			v.add_child(UIKit.label("+%d MORE IN YOUR STASH" % (loot.size() - 6), 8, UIKit.C_DIM))
	var btns := UIKit.hbox(8)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(btns)
	btns.add_child(UIKit.button("BACK TO BASE", _to_base, Vector2(130, 20)))
	btns.add_child(UIKit.button("RETRY", _retry, Vector2(100, 20)))
	if DB.FEEDBACK_ENABLED:
		var fb := UIKit.button("RATE THIS RUN", func(): OS.shell_open(DB.feedback_url(Meta.last_run)), Vector2(120, 20))
		fb.add_theme_color_override("font_color", UIKit.C_ACCENT_2)
		btns.add_child(fb)
	if victory and r.stage + 1 < DB.STAGES.size():
		v.add_child(UIKit.label("NEW STAGE UNLOCKED: " + String(DB.STAGES[r.stage + 1].name).to_upper(), 8, UIKit.C_GOOD, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.label("BANK: %d GOLD - SPEND IT IN THE SKILL TREE" % Meta.gold, 8, UIKit.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))


func _row(a: String, b: String, col := UIKit.C_TEXT) -> Control:
	var row := UIKit.hbox(4)
	row.add_child(UIKit.label(a, 8, col if col != UIKit.C_TEXT else UIKit.C_DIM))
	row.add_child(UIKit.spacer())
	row.add_child(UIKit.label(b, 8, col))
	return row


func _short(v: float) -> String:
	if v >= 10000.0:
		return "%.1fK" % (v / 1000.0)
	return str(int(v))


func _to_base() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://scenes/hub.tscn")


func _retry() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://scenes/game.tscn")
