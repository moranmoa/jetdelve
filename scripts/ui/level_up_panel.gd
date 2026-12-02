class_name LevelUpPanel
extends Control
## Pauses the run and offers upgrade choices (keys 1-4 or click). Reroll and skip available.

signal closed

var game: Game
var options: Array = []
var _cards: VBoxContainer
var _reroll_btn: Button
var _skip_btn: Button
var _auto: CheckBox
var _done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(UIKit.dim(0.55))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UIKit.panel(UIKit.C_PANEL, UIKit.C_ACCENT, 8)
	center.add_child(panel)
	var v := UIKit.vbox(5)
	panel.add_child(v)
	v.add_child(UIKit.label("LEVEL UP!", 16, UIKit.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UIKit.label("LEVEL %d - CHOOSE AN UPGRADE" % game.level, 8, UIKit.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	_cards = UIKit.vbox(4)
	v.add_child(_cards)
	var row := UIKit.hbox(6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	_reroll_btn = UIKit.button("", _reroll, Vector2(110, 16))
	row.add_child(_reroll_btn)
	_skip_btn = UIKit.button("SKIP (HEAL 15)", _skip, Vector2(110, 16))
	row.add_child(_skip_btn)
	# only shown once every item is maxed: remember the pick and take it on later level-ups
	_auto = CheckBox.new()
	_auto.text = "ALWAYS TAKE THIS PICK THIS RUN"
	_auto.focus_mode = Control.FOCUS_NONE
	_auto.add_theme_font_size_override("font_size", 8)
	v.add_child(_auto)
	_fill()
	panel.scale = Vector2(0.9, 0.9)
	panel.pivot_offset = panel.size / 2.0
	var tw := create_tween()
	tw.tween_property(panel, "scale", Vector2.ONE, 0.12)


func _fill() -> void:
	for c in _cards.get_children():
		c.queue_free()
	_reroll_btn.text = "REROLL (%d)" % game.rerolls_left
	_reroll_btn.disabled = game.rerolls_left <= 0
	var maxed := options.is_empty()
	_auto.visible = maxed
	_skip_btn.visible = not maxed
	_reroll_btn.visible = not maxed
	if maxed:
		for i in Game.FALLBACKS.size():
			_cards.add_child(_card_custom(String(Game.FALLBACKS[i]), i + 1))
		return
	for i in options.size():
		_cards.add_child(_card(options[i], i + 1))


func _card(id: String, num: int) -> Button:
	var item: Dictionary = DB.ITEMS[id]
	var lvl := game.item_level(id)
	var desc: String
	if item.type == "weapon":
		desc = item.levels[lvl] if lvl < item.levels.size() else item.desc
	else:
		desc = item.desc
	var tag := "NEW!" if lvl == 0 else "LV %d > %d" % [lvl, lvl + 1]
	var b := UIKit.reward_card(DB.icon(item.icon), item.name, tag, desc, num, UIKit.C_GOOD if lvl == 0 else UIKit.C_ACCENT_2)
	b.pressed.connect(func(): _choose(id))
	return b


## Pick offered once every item is maxed (see Game.FALLBACKS).
func _card_custom(kind: String, num: int) -> Button:
	var info: Array = Game.fallback_info(kind)
	var b := UIKit.reward_card(DB.icon(info[0]), info[1], "", info[2], num, UIKit.C_ACCENT)
	b.pressed.connect(func():
		if _done:
			return
		if _auto.button_pressed:
			game.auto_pick = kind
		game.apply_fallback(kind)
		Sfx.play("buy", -6.0)
		_close()
	)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if k >= KEY_1 and k <= KEY_4:
			var i := k - KEY_1
			var cards := _cards.get_children()
			if i < cards.size():
				(cards[i] as Button).pressed.emit()
				get_viewport().set_input_as_handled()


func _choose(id: String) -> void:
	if _done:
		return
	game.upgrade_item(id)
	Sfx.play("buy", -6.0)
	_close()


func _reroll() -> void:
	if game.rerolls_left <= 0:
		return
	game.rerolls_left -= 1
	options = game.level_up_options(game.S.choices)
	_fill()


func _skip() -> void:
	game.player.heal(15.0)
	_close()


func _close() -> void:
	if _done:
		return
	_done = true
	closed.emit()
	queue_free()
