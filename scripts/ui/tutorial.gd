class_name Tutorial
extends PanelContainer
## One-time first-run tutorial on stage 1. The run is frozen (no timer, no swarm) until it ends:
## move, jump, jetpack, dig, chop a tree, build platforms, drop through, place a block, then a
## short practice fight. ENTER skips it. Replay it from the main menu (TUTORIAL).

const STEPS := [
	{"id": "move", "icon": "spring_boots", "text": "A / D TO RUN LEFT AND RIGHT."},
	{"id": "jump", "icon": "spring_boots", "text": "PRESS W OR SPACE TO JUMP."},
	{"id": "jet", "icon": "thrusters", "text": "JUMP, THEN KEEP HOLDING IT TO FLY WITH YOUR JETPACK.\nFUEL REFILLS ON THE GROUND."},
	{"id": "dig", "icon": "dig_speed", "text": "HOLD LEFT MOUSE ON A BLOCK TO DIG IT (TRY THE MARKED ONE).\nDUG BLOCKS GO IN YOUR POCKET. ORE DROPS GOLD!"},
	{"id": "chop", "icon": "wood", "text": "HOLD LEFT MOUSE ON A TREE TO CHOP IT DOWN FOR WOOD."},
	{"id": "platform", "icon": "platform", "text": "PRESS Q TO SWITCH TO PLATFORMS, THEN RIGHT MOUSE TO BUILD 3.\nEACH PLATFORM COSTS 1 WOOD. BUILD THEM IN A ROW IN THE AIR!"},
	{"id": "drop", "icon": "platform", "text": "JUMP UP THROUGH A PLATFORM FROM BELOW AND STAND ON IT.\nTHEN HOLD S AND PRESS JUMP TO DROP DOWN THROUGH IT."},
	{"id": "block", "icon": "block", "text": "PRESS Q AGAIN FOR BLOCKS AND RIGHT MOUSE TO PLACE ONE.\nWALLS STOP WALKING ENEMIES."},
	{"id": "fight", "icon": "blaster", "text": "YOUR WEAPONS FIRE ON THEIR OWN.\nDEFEAT THE 3 PRACTICE MOSSBACKS AND GRAB THEIR SHARDS!"},
]

var game: Game
var step := 0
var _icon: TextureRect
var _text: Label
var _count: Label
var _progress := 0.0
var _start_x := 0.0
var _counter := 0
var _kills_at_start := 0
var _done := false


func _ready() -> void:
	add_theme_stylebox_override("panel", UIKit.box(Color(0.06, 0.07, 0.14, 0.92), UIKit.C_ACCENT, 2, 6))
	position = Vector2(140, 34)
	custom_minimum_size = Vector2(360, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := UIKit.hbox(8)
	add_child(h)
	_icon = UIKit.icon_rect(null, 32)
	h.add_child(_icon)
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var top := UIKit.hbox(4)
	v.add_child(top)
	top.add_child(UIKit.label("TUTORIAL - THE SWARM WAITS UNTIL YOU'RE READY", 8, UIKit.C_ACCENT))
	top.add_child(UIKit.spacer())
	_count = UIKit.label("", 8, UIKit.C_DIM)
	top.add_child(_count)
	_text = UIKit.label("", 8, UIKit.C_TEXT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	_text.custom_minimum_size = Vector2(306, 0)
	v.add_child(_text)
	v.add_child(UIKit.label("ENTER = SKIP TUTORIAL", 8, Color(1, 1, 1, 0.35)))
	_show()


func active() -> bool:
	return not _done


func current() -> String:
	return "" if _done else String(STEPS[step].id)


func _show() -> void:
	var s: Dictionary = STEPS[step]
	_icon.texture = DB.icon(s.icon)
	_text.text = s.text
	_count.text = "%d/%d" % [step + 1, STEPS.size()]
	_progress = 0.0
	_counter = 0
	if game.player:
		_start_x = game.player.global_position.x
	match current():
		"platform":
			game.wood = maxi(game.wood, 3)  # never get stuck without wood
		"block":
			game.blocks = maxi(game.blocks, 1)
		"fight":
			_spawn_practice()
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.3)


func _spawn_practice() -> void:
	_kills_at_start = game.kills
	var pc := game.world.to_cell(game.player.global_position)
	for dx in [-9, 10, 13]:
		var spot = game.world.find_ground_spot(pc.x + dx, pc.y, 12)
		var pos: Vector2 = spot if spot != null else game.player.global_position + Vector2(dx * 8, -30)
		var e := game.spawn_enemy("slime", pos)
		e.dmg = 2.0


func _process(delta: float) -> void:
	if _done or game.player == null or game.ui_blocking():
		return
	var p := game.player
	match current():
		"move":
			if absf(p.global_position.x - _start_x) > 48.0:
				_next()
		"jet":
			if p.jetting:
				_progress += delta
			if _progress > 0.6:
				_next()
		"fight":
			if game.kills - _kills_at_start >= 3:
				_next()


func _unhandled_input(event: InputEvent) -> void:
	if not _done and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ENTER:
		get_viewport().set_input_as_handled()
		_finish()


## Actions the game reports (jumping, digging, chopping, building...).
func event(e: String) -> void:
	if _done:
		return
	match current():
		"jump":
			if e == "jumped":
				_next()
		"dig":
			if e == "dug":
				_counter += 1
				if _counter >= 3:
					_next()
		"chop":
			if e == "chopped":
				_next()
		"platform":
			if e == "platform":
				_counter += 1
				if _counter >= 3:
					_next()
		"drop":
			if e == "dropped":
				_next()
		"block":
			if e == "block":
				_next()


func _next() -> void:
	Sfx.play("coin", -4.0, 0.0, 0.0)
	step += 1
	if step >= STEPS.size():
		_finish()
	else:
		_show()


func _finish() -> void:
	_done = true
	Meta.tutorial_done = true
	Meta.save_game()
	game.start_run_after_tutorial()
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.4)
	tw.tween_callback(queue_free)
