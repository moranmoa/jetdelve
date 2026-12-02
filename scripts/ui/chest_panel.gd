class_name ChestPanel
extends Control
## Treasure chest from an elite: pick one of three rewards (keys 1-3 or click).
## A jackpot chest doubles whichever reward is picked.

signal closed

var game: Game
var options: Array = []  # dicts from Game.chest_options()
var jackpot := false
var _cards: VBoxContainer
var _done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(UIKit.dim(0.55))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UIKit.panel(Color("2a1f12"), UIKit.C_ACCENT, 8)
	center.add_child(panel)
	var v := UIKit.vbox(5)
	panel.add_child(v)
	var chest := UIKit.icon_rect(AtlasTexture.new(), 42)
	(chest.texture as AtlasTexture).atlas = DB.sprite("chest")
	(chest.texture as AtlasTexture).region = Rect2(14, 0, 14, 12)
	chest.custom_minimum_size = Vector2(42, 36)
	v.add_child(chest)
	v.add_child(UIKit.label("TREASURE!", 16, UIKit.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	if jackpot:
		var jp := UIKit.label("JACKPOT! YOUR PICK COUNTS TWICE", 8, UIKit.C_GOOD, HORIZONTAL_ALIGNMENT_CENTER)
		v.add_child(jp)
		var tw := create_tween().set_loops()
		tw.tween_property(jp, "modulate:a", 0.4, 0.4)
		tw.tween_property(jp, "modulate:a", 1.0, 0.4)
	v.add_child(UIKit.label("CHOOSE ONE REWARD", 8, UIKit.C_DIM, HORIZONTAL_ALIGNMENT_CENTER))
	_cards = UIKit.vbox(4)
	v.add_child(_cards)
	for i in options.size():
		var b := _card(options[i], i + 1)
		b.modulate.a = 0.0
		_cards.add_child(b)
		var tw := create_tween()
		tw.tween_interval(0.1 + i * 0.12)
		tw.tween_property(b, "modulate:a", 1.0, 0.15)
		var idx := i
		b.pressed.connect(func(): _choose(idx))


func _card(opt: Dictionary, num: int) -> Button:
	var mult := 2 if jackpot else 1
	match opt.kind:
		"upgrade", "new":
			var item: Dictionary = DB.ITEMS[opt.id]
			var lvl := game.item_level(opt.id)
			var to := mini(lvl + mult, int(item.max))
			var desc: String = item.desc
			if item.type == "weapon" and lvl < item.levels.size():
				desc = item.levels[lvl]
			var tag := "NEW!" if lvl == 0 else "LV %d > %d" % [lvl, to]
			if lvl == 0 and to > 1:
				tag = "NEW! LV %d" % to
			return UIKit.reward_card(DB.icon(item.icon), item.name, tag, desc, num, UIKit.C_GOOD if lvl == 0 else UIKit.C_ACCENT_2)
		"heal":
			return UIKit.reward_card(DB.icon("vitality"), "Full Repair", "", "Restore all health." + (" Max health +20." if jackpot else ""), num, UIKit.C_GOOD)
		"gold":
			return UIKit.reward_card(DB.icon("gold_rush"), "Gold Hoard", "+%d" % (int(opt.amount) * mult), "A pile of gold to spend in the skill tree.", num, UIKit.C_ACCENT)
		"reroll":
			return UIKit.reward_card(DB.icon("reroll"), "Lucky Dice", "+%d" % mult, "Extra rerolls for level-up choices this run.", num, UIKit.C_ACCENT_2)
	return UIKit.reward_card(DB.icon("core"), "???", "", "", num, UIKit.C_DIM)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if k >= KEY_1 and k <= KEY_3:
			var i := k - KEY_1
			if i < options.size():
				get_viewport().set_input_as_handled()
				_choose(i)


func _choose(i: int) -> void:
	if _done:
		return
	_done = true
	game.apply_chest_choice(options[i], jackpot)
	Sfx.play("buy", -4.0, 0.0)
	closed.emit()
	queue_free()
