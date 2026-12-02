class_name StagesView
extends Control
## Stage select cards.

signal changed

var _row: HBoxContainer
var _endless_row: HBoxContainer
var _endless_panel: PanelContainer


func _ready() -> void:
	var v := UIKit.vbox(8)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(v)
	v.add_child(UIKit.label("CHOOSE YOUR DESCENT", 16, UIKit.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	_row = UIKit.hbox(10)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_row)
	# endless switch sits between picking a stage and START, in its own highlighted bar
	_endless_panel = UIKit.panel(Color("1e1530"), Gear.RARITIES[2].color, 4)
	_endless_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(_endless_panel)
	_endless_row = UIKit.hbox(8)
	_endless_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_endless_panel.add_child(_endless_row)
	refresh()


func refresh() -> void:
	if _row == null:
		return
	for c in _row.get_children():
		c.queue_free()
	for i in DB.STAGES.size():
		_row.add_child(_card(i))
	for c in _endless_row.get_children():
		c.queue_free()
	_endless_row.add_child(UIKit.icon_rect(DB.icon("endless"), 16))
	var on := Meta.endless_unlocked() and Meta.endless_mode
	_endless_panel.add_theme_stylebox_override("panel", UIKit.box(Color("2a1a44") if on else Color("1a1530"), Gear.RARITIES[2].color if Meta.endless_unlocked() else UIKit.C_BORDER, 2, 4))
	if Meta.endless_unlocked():
		var cb := CheckBox.new()
		cb.text = "ENDLESS MODE  (BOSS WAVES OF 1, 2, 4, 8...  FARM GEAR  -  TAB = GAME SPEED)"
		cb.button_pressed = Meta.endless_mode
		cb.focus_mode = Control.FOCUS_NONE
		cb.add_theme_color_override("font_color", Color.WHITE if on else Gear.RARITIES[2].color)
		cb.add_theme_color_override("font_hover_color", Color.WHITE)
		cb.toggled.connect(func(on: bool):
			Meta.endless_mode = on
			Meta.save_game()
			Sfx.play("click")
			refresh()
			changed.emit()
		)
		_endless_row.add_child(cb)
	else:
		_endless_row.add_child(UIKit.label("BEAT ALL 3 STAGES TO UNLOCK ENDLESS MODE", 8, UIKit.C_DIM))


func _card(i: int) -> Control:
	var st: Dictionary = DB.STAGES[i]
	var unlocked := Meta.stage_unlocked(i)
	var selected := Meta.selected_stage == i
	var cleared := i in Meta.stages_cleared
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(196, 190)
	var bg := Color("2a2410") if selected else (UIKit.C_PANEL if unlocked else Color("101224"))
	var border := UIKit.C_ACCENT if selected else (UIKit.C_BORDER if unlocked else Color("23264a"))
	b.add_theme_stylebox_override("normal", UIKit.box(bg, border, 2, 6))
	b.add_theme_stylebox_override("hover", UIKit.box(bg.lightened(0.08), Color.WHITE if unlocked else border, 2, 6))
	b.add_theme_stylebox_override("pressed", UIKit.box(bg, UIKit.C_ACCENT, 2, 6))
	var v := UIKit.vbox(3)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 8
	v.offset_right = -8
	v.offset_top = 8
	v.offset_bottom = -8
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var ic := UIKit.icon_rect(DB.icon(st.icon), 48)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if not unlocked:
		ic.modulate = Color(0.3, 0.3, 0.4)
	v.add_child(ic)
	v.add_child(UIKit.label("STAGE %d" % (i + 1), 8, UIKit.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.label(String(st.name).to_upper(), 8, Color.WHITE if unlocked else UIKit.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var d := UIKit.label(st.desc if unlocked else "CLEAR THE PREVIOUS STAGE TO UNLOCK.", 8, UIKit.C_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD
	d.custom_minimum_size = Vector2(176, 0)
	v.add_child(d)
	v.add_child(UIKit.spacer(false, true))
	if unlocked:
		v.add_child(UIKit.label("BOSS: " + String(DB.BOSSES[st.boss].name).to_upper(), 8, UIKit.C_BAD, HORIZONTAL_ALIGNMENT_CENTER))
		v.add_child(UIKit.label("GOLD x%.1f" % st.gold_mult, 8, UIKit.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
		var best := float(Meta.best_times.get(str(i), 0.0))
		var status := "CLEARED!" if cleared else ("BEST " + UIKit.fmt_time(best) if best > 0.0 else "NOT ATTEMPTED")
		v.add_child(UIKit.label(status, 8, UIKit.C_GOOD if cleared else UIKit.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
		# boss loot types as small icons
		var drops := UIKit.hbox(3)
		drops.alignment = BoxContainer.ALIGNMENT_CENTER
		drops.add_child(UIKit.label("BOSS LOOT:", 8, Gear.RARITIES[1].color))
		for t in Gear.STAGE_TYPES[i]:
			var slot := UIKit.panel(Color("0c0e1c"), Gear.RARITIES[1].color.darkened(0.3), 1)
			slot.custom_minimum_size = Vector2(18, 18)
			slot.tooltip_text = String(Gear.TYPES[t].name)
			slot.add_child(UIKit.icon_rect(DB.icon(String(Gear.TYPES[t].icon) + "_0"), 14))
			drops.add_child(slot)
		v.add_child(drops)
		if Meta.endless_unlocked():
			var bw := int(Meta.endless_best.get(str(i), 0))
			var x4 := " - X4 SPEED" if Meta.endless_x4.get(str(i), false) else ""
			v.add_child(UIKit.label(("BEST WAVE %d" % bw if bw > 0 else "NO ENDLESS RUN YET") + x4, 8, Gear.RARITIES[2].color, HORIZONTAL_ALIGNMENT_CENTER))
	else:
		var lock := UIKit.icon_rect(DB.icon("lock"), 16)
		lock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(lock)
	for c in v.get_children():
		if c is Control:
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.pressed.connect(func():
		if not unlocked:
			Sfx.play("error", -4.0)
			return
		Meta.selected_stage = i
		Meta.save_game()
		refresh()
		changed.emit()
	)
	return b
