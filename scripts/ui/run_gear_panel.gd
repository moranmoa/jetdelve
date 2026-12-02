class_name RunGearPanel
extends Control
## In-run gear screen (E): every item that dropped this run, with the stat comparison against
## what you wear and a WEAR button that applies to the run immediately. The game is paused
## while it is open. E or Esc closes it.

signal closed

var game: Game
var _list: GridContainer
var _details: VBoxContainer
var _actions: HBoxContainer
var _selected := -1
var _hover := -1
var _done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(UIKit.dim(0.6))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UIKit.panel(UIKit.C_PANEL, UIKit.C_ACCENT_2, 8)
	panel.custom_minimum_size = Vector2(480, 250)
	center.add_child(panel)
	var v := UIKit.vbox(6)
	panel.add_child(v)
	var head := UIKit.hbox(6)
	v.add_child(head)
	head.add_child(UIKit.label("GEAR FOUND THIS RUN", 16, UIKit.C_ACCENT_2))
	head.add_child(UIKit.spacer())
	head.add_child(UIKit.button("CLOSE (E)", _close, Vector2(70, 16)))
	var h := UIKit.hbox(8)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	var lp := UIKit.panel(Color("12152a"), UIKit.C_BORDER, 4)
	lp.custom_minimum_size = Vector2(150, 0)
	h.add_child(lp)
	var ls := ScrollContainer.new()
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lp.add_child(ls)
	_list = GridContainer.new()
	_list.columns = 4
	_list.add_theme_constant_override("h_separation", 4)
	_list.add_theme_constant_override("v_separation", 4)
	ls.add_child(_list)
	var rp := UIKit.panel(Color("12152a"), UIKit.C_BORDER, 5)
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(rp)
	var rv := UIKit.vbox(4)
	rp.add_child(rv)
	var ds := ScrollContainer.new()
	ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(ds)
	_details = UIKit.vbox(2)
	ds.add_child(_details)
	_actions = UIKit.hbox(4)
	rv.add_child(_actions)
	# open on the first item you are not wearing yet
	for it in _run_items():
		if not Gear.is_equipped(int(it.uid)):
			_selected = int(it.uid)
			break
	if _selected < 0 and not _run_items().is_empty():
		_selected = int(_run_items()[0].uid)
	_refresh()


## Items gained this run that still exist (not sold), newest first.
func _run_items() -> Array:
	var out := []
	for i in range(game.loot_gained.size() - 1, -1, -1):
		var it := Gear.find(int(game.loot_gained[i].item.uid))
		if not it.is_empty() and not it in out:
			out.append(it)
	return out


func _refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	var items := _run_items()
	for it in items:
		var uid := int(it.uid)
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(30, 30)
		var sl := GearUI.slot(it, 30)
		sl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		if uid == _selected:
			sl.add_theme_stylebox_override("panel", UIKit.box(Gear.rarity_color(it).darkened(0.6), Color.WHITE, 2, 2))
		b.add_child(sl)
		if Gear.is_equipped(uid):
			# worn: gold corner badge
			var badge := ColorRect.new()
			badge.color = UIKit.C_ACCENT
			badge.position = Vector2(2, 22)
			badge.size = Vector2(6, 6)
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(badge)
			b.tooltip_text = String(it.name) + " (worn)"
		elif GearUI.is_upgrade(it):
			var arrow := Polygon2D.new()
			arrow.polygon = PackedVector2Array([Vector2(26, 3), Vector2(29, 7), Vector2(23, 7)])
			arrow.color = UIKit.C_GOOD
			b.add_child(arrow)
		b.pressed.connect(func():
			_selected = uid
			Sfx.play("click", -6.0)
			_refresh()
		)
		# double-click wears it right away
		b.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.double_click and ev.button_index == MOUSE_BUTTON_LEFT:
				_wear(uid)
		)
		b.mouse_entered.connect(func():
			_hover = uid
			_show_details()
		)
		b.mouse_exited.connect(func():
			if _hover == uid:
				_hover = -1
				_show_details()
		)
		_list.add_child(b)
	_show_details()


func _show_details() -> void:
	for c in _details.get_children():
		c.queue_free()
	for c in _actions.get_children():
		c.queue_free()
	var shown := Gear.find(_hover if _hover >= 0 else _selected)
	if shown.is_empty():
		var l := UIKit.label("NO GEAR FOUND THIS RUN YET.\nBOSSES DROP GEAR WHEN THEIR WAVE IS CLEARED.", 8, UIKit.C_DIM)
		_details.add_child(l)
		return
	var top := UIKit.hbox(6)
	_details.add_child(top)
	top.add_child(GearUI.slot(shown, 22))
	var tv := UIKit.vbox(1)
	top.add_child(tv)
	var eq := Gear.is_equipped(int(shown.uid))
	if eq:
		tv.add_child(UIKit.label("YOU ARE WEARING THIS", 8, UIKit.C_ACCENT))
	else:
		tv.add_child(UIKit.label("IN STASH", 8, UIKit.C_DIM))
		var tag := GearUI.compare_tag(shown)
		tv.add_child(UIKit.label(tag[0], 8, tag[1]))
	_details.add_child(GearUI.info(shown, 270))
	if not eq:
		_details.add_child(GearUI.compare(shown, 270))
	# the WEAR button belongs to the clicked item, not the hovered one
	var sel := Gear.find(_selected)
	if sel.is_empty():
		return
	if Gear.is_equipped(_selected):
		_actions.add_child(UIKit.label("ALREADY WORN - CLICK ANOTHER ITEM (DOUBLE-CLICK TO WEAR)", 8, UIKit.C_ACCENT))
		return
	var wear := UIKit.button("WEAR " + String(sel.name).to_upper(), func(): _wear(_selected), Vector2(0, 18))
	wear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wear.add_theme_color_override("font_color", UIKit.C_GOOD)
	_actions.add_child(wear)


func _wear(uid: int) -> void:
	var it := Gear.find(uid)
	if it.is_empty() or Gear.is_equipped(uid):
		return
	Gear.equip(uid)
	game._recompute()
	Sfx.play("buy", -2.0, 0.0)
	game.banner("EQUIPPED: " + String(it.name).to_upper(), Gear.rarity_color(it))
	_selected = uid
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and (event.physical_keycode == KEY_E or event.physical_keycode == KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	if _done:
		return
	_done = true
	closed.emit()
	queue_free()
