class_name PauseMenu
extends Control
## Pause screen: resume, settings, abandon; shows current build and stats.

signal closed

var game: Game
var _abandon_btn: Button
var _abandon_armed := false
var _main: Control
var _done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(UIKit.dim(0.65))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_main = center
	var panel := UIKit.panel(UIKit.C_PANEL, UIKit.C_BORDER, 10)
	center.add_child(panel)
	var h := UIKit.hbox(14)
	panel.add_child(h)

	var left := UIKit.vbox(4)
	left.custom_minimum_size = Vector2(176, 0)
	h.add_child(left)
	left.add_child(UIKit.label("PAUSED", 16, UIKit.C_ACCENT))
	left.add_child(UIKit.label(String(game.stage.name).to_upper(), 8, UIKit.C_DIM))
	left.add_child(UIKit.label("TIME  " + UIKit.fmt_time(game.time), 8))
	left.add_child(UIKit.label("GOLD  %d" % game.gold_run, 8, UIKit.C_ACCENT))
	left.add_child(UIKit.label("STATS", 8, UIKit.C_ACCENT_2))
	# every stat on its own line; scrolls if the list is taller than the panel
	var ss := ScrollContainer.new()
	ss.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ss.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ss.custom_minimum_size = Vector2(176, 150)
	left.add_child(ss)
	var stats := UIKit.vbox(1)
	stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ss.add_child(stats)
	for row in _stat_rows():
		var r := UIKit.hbox(4)
		r.add_child(UIKit.label(row[0], 8, UIKit.C_DIM))
		r.add_child(UIKit.spacer())
		r.add_child(UIKit.label(row[1], 8, UIKit.C_TEXT))
		stats.add_child(r)
	if game.auto_pick in Game.FALLBACKS:
		# the remembered level-up pick for when every item is maxed; one click turns it off
		var ar := UIKit.hbox(4)
		ar.add_child(UIKit.label("AUTO PICK: " + String(Game.fallback_info(game.auto_pick)[1]).to_upper(), 8, UIKit.C_GOOD))
		ar.add_child(UIKit.spacer())
		var stop := UIKit.button("STOP", Callable(), Vector2(36, 14))
		stop.pressed.connect(func():
			game.auto_pick = ""
			ar.queue_free()
		)
		ar.add_child(stop)
		left.add_child(ar)
	left.add_child(UIKit.button("RESUME", _close, Vector2(130, 18)))
	left.add_child(UIKit.button("SETTINGS", _settings, Vector2(130, 18)))
	_abandon_btn = UIKit.button("ABANDON RUN", _abandon, Vector2(130, 18))
	left.add_child(_abandon_btn)

	var right := UIKit.vbox(3)
	right.custom_minimum_size = Vector2(200, 0)
	h.add_child(right)
	right.add_child(UIKit.label("BUILD", 8, UIKit.C_ACCENT_2))
	for id in game.weapons:
		right.add_child(_item_row(id, game.weapons[id].level))
	for id in game.passives:
		right.add_child(_item_row(id, game.passives[id]))


## [label, value] for every run stat (skill tree + items + gear).
func _stat_rows() -> Array:
	var S := game.S
	var pct := func(v: float) -> String:
		var n := roundi(v * 100.0)
		return ("+" if n > 0 else "") + str(n) + "%"
	var less := func(v: float) -> String:
		var n := roundi(v * 100.0)
		return ("-" if n > 0 else "") + str(n) + "%"
	return [
		["MAX HEALTH", str(roundi(S.max_hp))],
		["ARMOR", "%.1f" % S.armor],
		["REGEN / SEC", "%.1f" % S.regen],
		["DAMAGE TAKEN", less.call(S.dmg_reduction)],
		["HEALTH PER KILL", "%.1f" % S.heal_kill],
		["DAMAGE", pct.call(S.might - 1.0)],
		["CRIT CHANCE", str(roundi(S.crit * 100.0)) + "%"],
		["CRIT DAMAGE", str(roundi(S.crit_dmg * 100.0)) + "%"],
		["BOSS DAMAGE", pct.call(S.boss_dmg)],
		["AREA", pct.call(S.area - 1.0)],
		["COOLDOWN", less.call(1.0 - S.cooldown)],
		["PROJECTILES", "+%d" % S.amount],
		["MOVE SPEED", pct.call(S.speed - 1.0)],
		["JETPACK FUEL", pct.call(S.fuel - 1.0)],
		["PICKUP RANGE", "%d PX" % roundi(S.magnet)],
		["EXPERIENCE", pct.call(S.xp - 1.0)],
		["GOLD", pct.call(S.gold - 1.0)],
		["DIG SPEED", pct.call(S.dig - 1.0)],
		["REVIVES LEFT", str(game.player.revives)],
		["LEVEL-UP CHOICES", str(S.choices)],
		["REROLLS LEFT", str(game.rerolls_left)],
	]


func _item_row(id: String, lvl: int) -> Control:
	var row := UIKit.hbox(4)
	row.add_child(UIKit.icon_rect(DB.icon(DB.ITEMS[id].icon), 16))
	row.add_child(UIKit.label(String(DB.ITEMS[id].name).to_upper(), 8))
	row.add_child(UIKit.spacer())
	row.add_child(UIKit.label("LV %d/%d" % [lvl, DB.ITEMS[id].max], 8, UIKit.C_DIM))
	return row


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and _main.visible:
		get_viewport().set_input_as_handled()
		_close()


func _settings() -> void:
	_main.visible = false
	var s := SettingsPanel.new()
	add_child(s)
	s.closed.connect(func(): _main.visible = true)


func _abandon() -> void:
	if not _abandon_armed:
		_abandon_armed = true
		_abandon_btn.text = "SURE? CLICK AGAIN"
		return
	_done = true
	queue_free()
	game.end_run(false, true)


func _close() -> void:
	if _done:
		return
	_done = true
	closed.emit()
	queue_free()
