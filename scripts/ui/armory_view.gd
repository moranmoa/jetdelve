class_name ArmoryView
extends Control
## Choose the 3 items you start each run with. Locked items show which skill unlocks them.

signal changed

var _slots: Array[PanelContainer] = []
var _grid: GridContainer
var _info_title: Label
var _info_type: Label
var _info_desc: Label
var _info_extra: Label


func _ready() -> void:
	var h := UIKit.hbox(8)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(h)

	var left := UIKit.panel()
	left.custom_minimum_size = Vector2(230, 0)
	h.add_child(left)
	var lv := UIKit.vbox(6)
	left.add_child(lv)
	lv.add_child(UIKit.label("STARTING LOADOUT", 16, UIKit.C_ACCENT))
	lv.add_child(UIKit.label("PICK %d ITEMS. AT LEAST ONE WEAPON." % DB.LOADOUT_SIZE, 8, UIKit.C_DIM))
	var sh := UIKit.hbox(8)
	lv.add_child(sh)
	for i in DB.LOADOUT_SIZE:
		var p := UIKit.panel(Color("0c0e1c"), UIKit.C_BORDER, 4)
		p.custom_minimum_size = Vector2(56, 56)
		sh.add_child(p)
		_slots.append(p)
	lv.add_child(UIKit.label("", 4))
	var info := UIKit.panel(Color("12152a"), UIKit.C_BORDER, 6)
	info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lv.add_child(info)
	var iv := UIKit.vbox(3)
	info.add_child(iv)
	_info_title = UIKit.label("", 8, UIKit.C_ACCENT)
	iv.add_child(_info_title)
	_info_type = UIKit.label("", 8, UIKit.C_ACCENT_2)
	iv.add_child(_info_type)
	_info_desc = UIKit.label("HOVER AN ITEM TO SEE WHAT IT DOES.", 8)
	_info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	_info_desc.custom_minimum_size = Vector2(200, 0)
	iv.add_child(_info_desc)
	_info_extra = UIKit.label("", 8, UIKit.C_DIM)
	_info_extra.autowrap_mode = TextServer.AUTOWRAP_WORD
	_info_extra.custom_minimum_size = Vector2(200, 0)
	iv.add_child(_info_extra)

	var right := UIKit.panel()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	var rv := UIKit.vbox(6)
	right.add_child(rv)
	rv.add_child(UIKit.label("COLLECTION  %d/%d UNLOCKED" % [Meta.unlocked_items().size(), DB.ITEMS.size()], 8, UIKit.C_TEXT))
	rv.add_child(UIKit.label("WEAPONS", 8, UIKit.C_ACCENT_2))
	_grid = GridContainer.new()
	_grid.columns = 8
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	rv.add_child(_grid)
	refresh()


func refresh() -> void:
	if _grid == null:
		return
	for c in _grid.get_children():
		c.queue_free()
	var parent := _grid.get_parent()
	# rebuild: weapons grid then passives grid
	for c in parent.get_children():
		if c is GridContainer and c != _grid:
			c.queue_free()
		elif c is Label and c.text == "PASSIVES":
			c.queue_free()
	for id in DB.WEAPON_ORDER:
		_grid.add_child(_cell(id))
	var pl := UIKit.label("PASSIVES", 8, UIKit.C_ACCENT_2)
	parent.add_child(pl)
	var g2 := GridContainer.new()
	g2.columns = 8
	g2.add_theme_constant_override("h_separation", 6)
	g2.add_theme_constant_override("v_separation", 6)
	parent.add_child(g2)
	for id in DB.PASSIVE_ORDER:
		g2.add_child(_cell(id))
	# loadout slots
	for i in _slots.size():
		var p := _slots[i]
		for c in p.get_children():
			c.queue_free()
		if i < Meta.loadout.size():
			var id: String = Meta.loadout[i]
			var b := Button.new()
			b.flat = true
			b.focus_mode = Control.FOCUS_NONE
			b.icon = DB.icon(DB.ITEMS[id].icon)
			b.expand_icon = true
			b.custom_minimum_size = Vector2(48, 48)
			b.tooltip_text = String(DB.ITEMS[id].name)
			b.pressed.connect(func(): _toggle(id))
			b.mouse_entered.connect(func(): _show(id))
			p.add_child(b)
			p.add_theme_stylebox_override("panel", UIKit.box(Color("1a2a20") if DB.ITEMS[id].type == "weapon" else Color("1a1f3a"), UIKit.C_ACCENT, 2, 4))
		else:
			p.add_theme_stylebox_override("panel", UIKit.box(Color("0c0e1c"), UIKit.C_BORDER, 2, 4))
			p.add_child(UIKit.label("EMPTY", 8, Color(0.4, 0.4, 0.55), HORIZONTAL_ALIGNMENT_CENTER))


func _cell(id: String) -> Control:
	var item: Dictionary = DB.ITEMS[id]
	var unlocked := Meta.is_unlocked(id)
	var selected := id in Meta.loadout
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(30, 30)
	b.icon = DB.icon(item.icon) if unlocked else DB.icon("lock")
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var border := UIKit.C_ACCENT if selected else (UIKit.C_BORDER if unlocked else Color("2a2d48"))
	var bg := Color("2a2410") if selected else (UIKit.C_PANEL_2 if unlocked else Color("12142a"))
	b.add_theme_stylebox_override("normal", UIKit.box(bg, border, 2, 4))
	b.add_theme_stylebox_override("hover", UIKit.box(bg.lightened(0.1), Color.WHITE, 2, 4))
	b.add_theme_stylebox_override("pressed", UIKit.box(bg, UIKit.C_ACCENT, 2, 4))
	if not unlocked:
		b.modulate = Color(0.7, 0.7, 0.8)
	b.pressed.connect(func(): _toggle(id))
	b.mouse_entered.connect(func(): _show(id))
	return b


func _toggle(id: String) -> void:
	if not Meta.is_unlocked(id):
		Sfx.play("error", -4.0)
		_show(id)
		return
	if not id in Meta.loadout and Meta.loadout.size() >= DB.LOADOUT_SIZE:
		Sfx.play("error", -4.0)
		_info_extra.text = "LOADOUT FULL - CLICK A SELECTED ITEM TO REMOVE IT."
		return
	Meta.toggle_loadout(id)
	Sfx.play("click", -2.0)
	refresh()
	_show(id)
	changed.emit()


func _show(id: String) -> void:
	var item: Dictionary = DB.ITEMS[id]
	_info_title.text = String(item.name).to_upper()
	_info_type.text = ("WEAPON" if item.type == "weapon" else "PASSIVE") + "  -  MAX LV %d" % item.max
	_info_desc.text = item.desc
	if not Meta.is_unlocked(id):
		var src := ""
		for sid in DB.SKILLS:
			if DB.SKILLS[sid].get("unlock", "") == id:
				src = DB.SKILLS[sid].name
		_info_extra.text = "LOCKED. UNLOCK IN THE SKILL TREE: " + src.to_upper()
		_info_extra.add_theme_color_override("font_color", UIKit.C_BAD)
	elif id in Meta.loadout:
		_info_extra.text = "IN YOUR LOADOUT. CLICK TO REMOVE."
		_info_extra.add_theme_color_override("font_color", UIKit.C_GOOD)
	else:
		_info_extra.text = "CLICK TO ADD TO YOUR LOADOUT."
		_info_extra.add_theme_color_override("font_color", UIKit.C_DIM)
