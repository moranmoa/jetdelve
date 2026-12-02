class_name HowToPlay
extends Control
## Main-menu guide: goal, movement, digging & building, levelling, base camp.

signal closed

const SECTIONS := [
	["core", "THE GOAL", "Survive 8 minutes while swarms close in, then defeat the stage boss. Win or lose, you keep the gold you found."],
	["thrusters", "MOVE & FLY", "A / D to run, W or SPACE to jump. In the air, HOLD jump to fly with the jetpack. Fuel refills while you stand on the ground. S falls faster."],
	["dig_speed", "DIG", "Hold LEFT MOUSE on a block in reach (white outline) to dig it. Harder blocks take longer. Ore (copper, silver, gold, crystal, ember) drops gold. Digging speed can be upgraded in the skill tree."],
	["platform", "BUILD", "Chop trees (hold LEFT MOUSE on them) for wood. Q switches between BLOCKS (from digging) and PLATFORMS (1 wood each). RIGHT MOUSE builds. Jump up through platforms; hold S and press jump to drop down. Walls stop walkers."],
	["blaster", "FIGHT & LEVEL UP", "Weapons fire on their own. Collect the shards enemies drop to level up and choose new weapons, passives or upgrades. Elites drop treasure chests."],
	["gold", "BASE CAMP", "Spend gold in the SKILL TREE, pick 3 starting items in the ARMORY, and equip boss loot in GEAR. Beat all stages to unlock ENDLESS mode."],
]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(UIKit.dim(0.7))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UIKit.panel(UIKit.C_PANEL, UIKit.C_ACCENT, 10)
	center.add_child(panel)
	var v := UIKit.vbox(6)
	panel.add_child(v)
	v.add_child(UIKit.label("HOW TO PLAY", 16, UIKit.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for s in SECTIONS:
		var row := UIKit.hbox(6)
		row.add_child(UIKit.icon_rect(DB.icon(s[0]), 24))
		var col := UIKit.vbox(1)
		col.add_child(UIKit.label(s[1], 8, UIKit.C_ACCENT_2))
		var d := UIKit.label(String(s[2]).to_upper(), 8, UIKit.C_TEXT)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD
		d.custom_minimum_size = Vector2(240, 0)
		col.add_child(d)
		row.add_child(col)
		grid.add_child(row)
	var b := UIKit.button("GOT IT", _close, Vector2(120, 18))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(b)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	closed.emit()
	queue_free()
