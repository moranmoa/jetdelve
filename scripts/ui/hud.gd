class_name HUD
extends CanvasLayer
## In-run HUD: xp, health, fuel, items, timer, gold/kills/blocks, boss bar, minimap, banners.

var game: Game

var xp_bar: ProgressBar
var lv_label: Label
var hp_bar: ProgressBar
var hp_label: Label
var fuel_bar: ProgressBar
var timer_label: Label
var gold_label: Label
var kill_label: Label
var block_label: Label
var boss_box: VBoxContainer
var boss_name: Label
var boss_bar: ProgressBar
var items_view: ItemsView
var minimap: MiniMap
var map_frame: PanelContainer
var map_btn: Button
var banner_box: VBoxContainer
var banner_label: Label
var banner_sub: Label
var dash_label: Label
var hint: Label
var wave_label: Label
var speed_btn: Button
var wood_label: Label
var mode_label: Label
var _banner_tw: Tween


func _ready() -> void:
	layer = 10
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UIKit.theme
	add_child(root)

	xp_bar = UIKit.bar(Color("4a8cff"), 640, 5)
	xp_bar.position = Vector2(0, 0)
	xp_bar.size = Vector2(640, 5)
	root.add_child(xp_bar)
	lv_label = UIKit.label("LV 1", 8, UIKit.C_ACCENT_2, HORIZONTAL_ALIGNMENT_RIGHT)
	lv_label.position = Vector2(560, 6)
	lv_label.size = Vector2(76, 10)
	root.add_child(lv_label)

	var heart := UIKit.icon_rect(DB.sprite("heart"), 9)
	heart.position = Vector2(4, 9)
	root.add_child(heart)
	hp_bar = UIKit.bar(UIKit.C_BAD, 90, 9)
	hp_bar.position = Vector2(16, 9)
	hp_bar.size = Vector2(90, 9)
	root.add_child(hp_bar)
	hp_label = UIKit.label("100/100", 8, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	hp_label.position = Vector2(16, 9)
	hp_label.size = Vector2(90, 9)
	root.add_child(hp_label)
	fuel_bar = UIKit.bar(Color("ffb040"), 90, 4)
	fuel_bar.position = Vector2(16, 20)
	fuel_bar.size = Vector2(90, 4)
	root.add_child(fuel_bar)
	var fl := UIKit.label("JET", 8, Color("ffb040"))
	fl.position = Vector2(110, 17)
	root.add_child(fl)
	dash_label = UIKit.label("", 8, UIKit.C_ACCENT_2)
	dash_label.position = Vector2(130, 17)
	root.add_child(dash_label)

	items_view = ItemsView.new()
	items_view.game = game
	items_view.position = Vector2(4, 28)
	items_view.size = Vector2(110, 40)
	root.add_child(items_view)

	timer_label = UIKit.label("00:00", 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	timer_label.position = Vector2(270, 7)
	timer_label.size = Vector2(100, 20)
	root.add_child(timer_label)

	wave_label = UIKit.label("", 8, Gear.RARITIES[2].color, HORIZONTAL_ALIGNMENT_CENTER)
	wave_label.position = Vector2(220, 24)
	wave_label.size = Vector2(200, 9)
	root.add_child(wave_label)
	speed_btn = UIKit.button("X1", func(): game.cycle_speed(), Vector2(34, 14))
	speed_btn.position = Vector2(600, 78)
	speed_btn.tooltip_text = "Game speed (TAB)"
	speed_btn.visible = false
	root.add_child(speed_btn)

	gold_label = _stat_row(root, "gold", Vector2(560, 18))
	kill_label = _stat_row(root, "skull", Vector2(560, 30))
	block_label = _stat_row(root, "block", Vector2(560, 42))
	wood_label = _stat_row(root, "wood", Vector2(560, 54))
	mode_label = UIKit.label("", 8, UIKit.C_ACCENT_2, HORIZONTAL_ALIGNMENT_RIGHT)
	mode_label.position = Vector2(500, 66)
	mode_label.size = Vector2(136, 9)
	root.add_child(mode_label)

	boss_box = UIKit.vbox(2)
	boss_box.position = Vector2(170, 36)
	boss_box.size = Vector2(300, 20)
	boss_box.visible = false
	root.add_child(boss_box)
	boss_name = UIKit.label("BOSS", 8, UIKit.C_BAD, HORIZONTAL_ALIGNMENT_CENTER)
	boss_box.add_child(boss_name)
	boss_bar = UIKit.bar(Color("e03a5a"), 300, 7)
	boss_box.add_child(boss_bar)

	var mm_frame := UIKit.panel(Color(0, 0, 0, 0.5), UIKit.C_BORDER, 2)
	mm_frame.position = Vector2(512, 268)
	root.add_child(mm_frame)
	map_frame = mm_frame
	map_btn = UIKit.button("", toggle_map, Vector2(44, 12))
	# fixed in the bottom-right corner so opening/closing the map never moves it
	map_btn.position = Vector2(592, 345)
	map_btn.tooltip_text = "Show / hide the map (M)"
	root.add_child(map_btn)
	minimap = MiniMap.new()
	minimap.game = game
	minimap.custom_minimum_size = Vector2(120, 70)
	mm_frame.add_child(minimap)

	banner_box = UIKit.vbox(2)
	banner_box.position = Vector2(0, 92)
	banner_box.size = Vector2(640, 40)
	banner_box.modulate.a = 0.0
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(banner_box)
	banner_label = UIKit.label("", 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	banner_box.add_child(banner_label)
	banner_sub = UIKit.label("", 8, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	banner_box.add_child(banner_sub)

	if not Meta.tutorial_done and game.stage_index == 0:
		var tut := Tutorial.new()
		tut.game = game
		root.add_child(tut)
		game.tutorial = tut

	_apply_map()

	hint = UIKit.label("A/D MOVE  W JUMP/JET  LMB DIG  RMB BUILD  Q SWITCH  E GEAR  M MAP  ESC PAUSE", 8, UIKit.C_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	hint.position = Vector2(0, 346)
	hint.size = Vector2(640, 10)
	root.add_child(hint)


## Map button / M key: show or hide the minimap. Remembered between runs.
func toggle_map() -> void:
	Meta.settings["minimap"] = not bool(Meta.settings.get("minimap", true))
	Meta.save_game()
	_apply_map()


func _apply_map() -> void:
	var on := bool(Meta.settings.get("minimap", true))
	map_frame.visible = on
	map_btn.text = "MAP: ON" if on else "MAP: OFF"


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_M 			and not game.ui_blocking():
		get_viewport().set_input_as_handled()
		toggle_map()
		Sfx.play("click", -4.0, 0.0, 0.0)


## True while the mouse is over a clickable HUD button (so clicks don't also dig/build).
func mouse_over_ui() -> bool:
	var m := map_btn.get_viewport().get_mouse_position()
	if map_btn.get_global_rect().has_point(m):
		return true
	return speed_btn.visible and speed_btn.get_global_rect().has_point(m)


func _stat_row(root: Control, icon_name: String, pos: Vector2) -> Label:
	var ic := UIKit.icon_rect(DB.icon(icon_name), 8)
	ic.position = pos + Vector2(36, 0)
	ic.size = Vector2(8, 8)
	root.add_child(ic)
	var l := UIKit.label("0", 8, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	l.position = pos + Vector2(-20, 0)
	l.size = Vector2(54, 9)
	root.add_child(l)
	return l


func _process(_delta: float) -> void:
	if game == null or game.player == null:
		return
	var p := game.player
	xp_bar.max_value = game.xp_next
	xp_bar.value = game.xp
	lv_label.text = "LV %d" % game.level
	hp_bar.max_value = p.max_hp
	hp_bar.value = p.hp
	hp_label.text = "%d/%d" % [mini(ceili(p.hp), ceili(p.max_hp)), ceili(p.max_hp)]
	fuel_bar.max_value = p.max_fuel
	fuel_bar.value = p.fuel
	if game.S.dash:
		dash_label.text = "DASH" if p.dash_cd <= 0.0 else "%.1f" % p.dash_cd
	var t := game.time
	if game.boss_spawned:
		timer_label.text = UIKit.fmt_time(t)
		timer_label.add_theme_color_override("font_color", UIKit.C_BAD)
	else:
		timer_label.text = UIKit.fmt_time(maxf(0.0, DB.RUN_LENGTH - t))
	gold_label.text = str(game.gold_run)
	kill_label.text = str(game.kills)
	block_label.text = str(game.blocks)
	wood_label.text = str(game.wood)
	var plat := game.build_mode == "platform"
	block_label.add_theme_color_override("font_color", Color.WHITE if not plat else UIKit.C_DIM)
	wood_label.add_theme_color_override("font_color", Color.WHITE if plat else UIKit.C_DIM)
	mode_label.text = ("BUILD: PLATFORM" if plat else "BUILD: BLOCK") + "  (Q)"
	# combined health of every boss alive in the current wave
	var hp := 0.0
	var mx := 0.0
	var alive := 0
	var bname := ""
	for b in game.wave_bosses:
		if is_instance_valid(b) and not b.dead:
			hp += b.hp
			mx += b.max_hp
			alive += 1
			bname = String(b.bdata.name).to_upper()
	boss_box.visible = alive > 0
	if boss_box.visible:
		boss_name.text = bname + ((" x%d" % alive) if alive > 1 else "")
		boss_bar.max_value = mx
		boss_bar.value = hp
	if game.endless:
		speed_btn.visible = true
		speed_btn.text = "X%d" % game.speed
		wave_label.text = ("ENDLESS - WAVE %d" % game.wave) if game.wave > 0 else "ENDLESS MODE"
	if game.tutorial_active():
		hint.visible = false
	elif t > 18.0 and hint.visible:
		hint.modulate.a = maxf(0.0, hint.modulate.a - _delta * 0.5)
		if hint.modulate.a <= 0.0:
			hint.visible = false


func banner(text: String, color: Color, sub := "") -> void:
	banner_label.text = text
	banner_label.add_theme_color_override("font_color", color)
	banner_sub.text = sub
	if _banner_tw:
		_banner_tw.kill()
	banner_box.modulate.a = 0.0
	banner_box.position.y = 100
	_banner_tw = create_tween()
	_banner_tw.tween_property(banner_box, "modulate:a", 1.0, 0.25)
	_banner_tw.parallel().tween_property(banner_box, "position:y", 92.0, 0.25)
	_banner_tw.tween_interval(2.0)
	_banner_tw.tween_property(banner_box, "modulate:a", 0.0, 0.5)


# ------------------------------------------------------------------ items row
class ItemsView extends Control:
	var game: Game
	var _sig := ""
	var _slots: Array = []  # [pos, id, level]

	func _process(_d: float) -> void:
		var sig := ""
		for id in game.weapons:
			sig += "%s%d," % [id, game.weapons[id].level]
		for id in game.passives:
			sig += "%s%d," % [id, game.passives[id]]
		if sig != _sig:
			_sig = sig
			_rebuild()

	func _rebuild() -> void:
		for c in get_children():
			c.queue_free()
		_slots.clear()
		var x := 0
		for id in game.weapons:
			_add(Vector2(x, 0), id, game.weapons[id].level)
			x += 18
		x = 0
		for id in game.passives:
			_add(Vector2(x, 20), id, game.passives[id])
			x += 18
		queue_redraw()

	func _add(pos: Vector2, id: String, lvl: int) -> void:
		var r := TextureRect.new()
		r.texture = DB.icon(DB.ITEMS[id].icon)
		r.position = pos
		r.size = Vector2(16, 16)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(r)
		_slots.append([pos, id, lvl])

	func _draw() -> void:
		for s in _slots:
			var pos: Vector2 = s[0]
			draw_rect(Rect2(pos - Vector2(1, 1), Vector2(18, 18)), Color(0, 0, 0, 0.45))
			var mx: int = DB.ITEMS[s[1]].max
			for i in mx:
				var c := UIKit.C_ACCENT if i < int(s[2]) else Color(0.2, 0.2, 0.3)
				draw_rect(Rect2(pos + Vector2(i * 3 - 1, 16), Vector2(2, 2)), c)


# ------------------------------------------------------------------ minimap
class MiniMap extends Control:
	var game: Game

	func _ready() -> void:
		clip_contents = true

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var w := game.world
		var pc := Vector2(game.player.global_position / World.TS)
		var half := size / 2.0
		var origin := (pc - half).round()
		origin.x = clampf(origin.x, 0, maxf(0.0, w.w - size.x))
		origin.y = clampf(origin.y, 0, maxf(0.0, w.h - size.y))
		draw_texture_rect_region(w.map_tex, Rect2(Vector2.ZERO, size), Rect2(origin, size))
		for e in game.enemies:
			if not is_instance_valid(e):
				continue
			var ep: Vector2 = e.global_position / World.TS - origin
			if ep.x >= 0 and ep.y >= 0 and ep.x < size.x and ep.y < size.y:
				if e.is_boss:
					draw_rect(Rect2(ep - Vector2(2, 2), Vector2(4, 4)), Color(1, 0.2, 0.3))
				else:
					draw_rect(Rect2(ep.floor(), Vector2(1, 1)), Color(1, 0.3, 0.3))
		var me := pc - origin
		draw_rect(Rect2(me - Vector2(1, 1), Vector2(3, 3)), Color.WHITE)
