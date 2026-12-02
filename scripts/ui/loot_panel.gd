class_name LootPanel
extends Control
## Boss loot: choose one of three gear items (keys 1-3 or click). Better items equip right away.

signal closed

var game: Game
var options: Array = []  # gear item dictionaries
var _done := false
var _compare_box: PanelContainer
var _hover := 0
var _cards: Array[Button] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(UIKit.dim(0.6))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UIKit.panel(Color("1e1530"), Gear.RARITIES[2].color, 8)
	center.add_child(panel)
	var v := UIKit.vbox(5)
	panel.add_child(v)
	v.add_child(UIKit.label("BOSS LOOT!", 16, UIKit.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.label("CHOOSE ONE ITEM - ITEM LEVEL %d" % int(options[0].ilvl) if not options.is_empty() else "", 8, UIKit.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	var row := UIKit.hbox(6)
	v.add_child(row)
	_cards.clear()
	for i in options.size():
		var b := _card(options[i], i + 1)
		_cards.append(b)
		b.modulate.a = 0.0
		row.add_child(b)
		var tw := create_tween()
		tw.tween_interval(0.1 + i * 0.15)
		tw.tween_property(b, "modulate:a", 1.0, 0.2)
		var idx := i
		b.pressed.connect(func(): _choose(idx))
		b.mouse_entered.connect(func(): _show_compare(idx))
	# WEAR buttons line up under the cards: take the item and put it on right away
	var wear_row := UIKit.hbox(6)
	v.add_child(wear_row)
	for i in options.size():
		var idx := i
		var wb := UIKit.button("WEAR", func(): _choose(idx, true), Vector2(176, 16))
		wb.add_theme_color_override("font_color", UIKit.C_GOOD)
		wb.mouse_entered.connect(func(): _show_compare(idx))
		wear_row.add_child(wb)
	_compare_box = UIKit.panel(Color("120e1e"), UIKit.C_BORDER, 5)
	_compare_box.custom_minimum_size = Vector2(0, 70)
	v.add_child(_compare_box)
	if not options.is_empty():
		_show_compare(0)
	_fit_cards.call_deferred()
	v.add_child(UIKit.label("CLICK A CARD (1-3) = TAKE TO STASH   -   WEAR = PUT IT ON NOW   -   E IN THE RUN = SWAP GEAR", 8, UIKit.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))


func _card(item: Dictionary, num: int) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(176, 110)
	var col := Gear.rarity_color(item)
	b.add_theme_stylebox_override("normal", UIKit.box(col.darkened(0.82), col.darkened(0.2), 2, 6))
	b.add_theme_stylebox_override("hover", UIKit.box(col.darkened(0.7), Color.WHITE, 2, 6))
	b.add_theme_stylebox_override("pressed", UIKit.box(col.darkened(0.7), UIKit.C_ACCENT, 2, 6))
	var v := UIKit.vbox(4)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 7
	v.offset_right = -7
	v.offset_top = 7
	v.offset_bottom = -7
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var top := UIKit.hbox(6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	top.add_child(GearUI.slot(item, 32))
	var tv := UIKit.vbox(2)
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(tv)
	tv.add_child(UIKit.label("%d." % num, 8, Color.WHITE))
	var tag := GearUI.compare_tag(item)
	tv.add_child(UIKit.label(tag[0], 8, tag[1]))
	for c in tv.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(GearUI.info(item, 158))
	b.mouse_entered.connect(func(): Sfx.play("click", -14.0, 0.1, 0.0))
	return b


## Every card gets the height of the tallest one, so long items (epic / legendary) never spill
## out of their frame.
func _fit_cards() -> void:
	var need := 0.0
	for b in _cards:
		if b.get_child_count() > 0:
			need = maxf(need, (b.get_child(0) as Control).get_combined_minimum_size().y + 16.0)
	for b in _cards:
		b.custom_minimum_size.y = maxf(110.0, need)


## Hovering a card shows each stat's gain/loss against what is worn in that slot.
func _show_compare(i: int) -> void:
	_hover = i
	for c in _compare_box.get_children():
		c.queue_free()
	var item: Dictionary = options[i]
	var h := UIKit.hbox(8)
	_compare_box.add_child(h)
	h.add_child(GearUI.slot(item, 24))
	var v := UIKit.vbox(1)
	h.add_child(v)
	v.add_child(UIKit.label("%d. %s" % [i + 1, String(item.name).to_upper()], 8, Gear.rarity_color(item)))
	v.add_child(GearUI.compare(item, 470))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if k >= KEY_1 and k <= KEY_3 and k - KEY_1 < options.size():
			get_viewport().set_input_as_handled()
			_choose(k - KEY_1)


func _choose(i: int, wear := false) -> void:
	if _done:
		return
	_done = true
	var item: Dictionary = options[i]
	var equipped := game.take_loot(item, wear)
	Sfx.play("buy", -2.0, 0.0)
	game.banner(("EQUIPPED: " if equipped else "TO STASH: ") + String(item.name).to_upper(), Gear.rarity_color(item))
	closed.emit()
	queue_free()
