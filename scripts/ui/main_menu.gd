extends Control
## Title screen with an animated parallax scene.

var _scene: MenuScene
var _menu: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = false
	Engine.time_scale = 1.0
	_scene = MenuScene.new()
	_scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_scene)

	var logo_tex: Texture2D = load("res://assets/ui/logo.png")
	var title := TextureRect.new()
	title.texture = logo_tex
	title.position = Vector2(roundf((640 - logo_tex.get_width()) / 2.0), 46)
	title.size = logo_tex.get_size()
	add_child(title)
	var tw := create_tween().set_loops()
	tw.tween_property(title, "position:y", 50.0, 1.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(title, "position:y", 46.0, 1.6).set_trans(Tween.TRANS_SINE)
	var sub := UIKit.label("SWARM BELOW", 16, UIKit.C_ACCENT_2, HORIZONTAL_ALIGNMENT_CENTER)
	sub.position = Vector2(0, 100)
	sub.size = Vector2(640, 20)
	add_child(sub)

	_menu = UIKit.vbox(6)
	_menu.position = Vector2(260, 124)
	_menu.size = Vector2(120, 100)
	add_child(_menu)
	_menu.add_child(UIKit.button("PLAY", _play, Vector2(120, 22), 16))
	_menu.add_child(UIKit.button("TUTORIAL", _tutorial, Vector2(120, 18)))
	_menu.add_child(UIKit.button("HOW TO PLAY", _how_to, Vector2(120, 18)))
	_menu.add_child(UIKit.button("SETTINGS", _settings, Vector2(120, 18)))
	if DB.FEEDBACK_ENABLED:
		_menu.add_child(UIKit.button("GIVE FEEDBACK", func(): OS.shell_open(DB.feedback_url()), Vector2(120, 18)))
	if not OS.has_feature("web"):  # browsers can't close the tab from the game
		_menu.add_child(UIKit.button("QUIT", func(): get_tree().quit(), Vector2(120, 18)))

	var info := UIKit.label("GOLD %d   RUNS %d   STAGES CLEARED %d/%d" % [Meta.gold, Meta.stats.runs, Meta.stages_cleared.size(), DB.STAGES.size()], 8, UIKit.C_DIM, HORIZONTAL_ALIGNMENT_CENTER)
	info.position = Vector2(0, 280)
	info.size = Vector2(640, 10)
	add_child(info)
	var ver := UIKit.label("V" + DB.VERSION + "  -  MADE WITH GODOT", 8, Color(1, 1, 1, 0.4))
	ver.position = Vector2(6, 348)
	add_child(ver)
	Sfx.music("music_menu")
	UIKit.fade_in(self)


func _play() -> void:
	get_tree().change_scene_to_file("res://scenes/hub.tscn")


## Replays the first-run tutorial on stage 1.
func _tutorial() -> void:
	Meta.tutorial_done = false
	Meta.selected_stage = 0
	Meta.save_game()
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func _how_to() -> void:
	_menu.visible = false
	var h := HowToPlay.new()
	add_child(h)
	h.closed.connect(func(): _menu.visible = true)


func _settings() -> void:
	_menu.visible = false
	var s := SettingsPanel.new()
	s.allow_wipe = true
	add_child(s)
	s.closed.connect(func(): _menu.visible = true)


## Animated backdrop: parallax hills, clouds, a strip of ground and a jetpack miner fighting slimes.
class MenuScene extends Control:
	var t := 0.0
	var sky: Texture2D
	var far: Texture2D
	var near: Texture2D
	var cloud: Texture2D
	var tiles: Texture2D
	var player: Texture2D
	var slime: Texture2D
	var bat: Texture2D
	var tree: Texture2D
	var planet: Texture2D
	var moon: Texture2D

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		sky = load("res://assets/bg/sky_1.png")
		far = load("res://assets/bg/far_1.png")
		near = load("res://assets/bg/near_1.png")
		cloud = load("res://assets/bg/cloud.png")
		tiles = load("res://assets/tiles/tiles.png")
		player = DB.sprite("player")
		slime = DB.sprite("slime")
		bat = DB.sprite("bat")
		tree = DB.sprite("tree")
		planet = load("res://assets/bg/planet.png")
		moon = load("res://assets/bg/moon.png")

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		draw_texture_rect(sky, Rect2(0, 0, 640, 360), false)
		draw_texture_rect(planet, Rect2(440, 22, 144, 80), false)
		draw_texture_rect(moon, Rect2(96, 128, 24, 24), false)
		for i in 4:
			var cx := fposmod(i * 190.0 - t * (6.0 + i), 760.0) - 60.0
			draw_texture_rect(cloud, Rect2(cx, 20 + i * 18, 80, 28), false, Color(1, 1, 1, 0.8))
		var fo := fposmod(t * 6.0, 320.0)
		for k in 4:
			draw_texture_rect(far, Rect2(k * 640 - fo * 2.0, 40, 640, 360), false)
		var no := fposmod(t * 16.0, 320.0)
		for k in 4:
			draw_texture_rect(near, Rect2(k * 640 - no * 2.0, 60, 640, 360), false)
		# ground strip: grass row + dirt
		var go := fposmod(t * 40.0, 16.0)
		for x in 44:
			var px := x * 16 - go
			draw_texture_rect_region(tiles, Rect2(px, 296, 16, 16), Rect2(1 * 8, 1 * 8, 8, 8))
			for y in 3:
				draw_texture_rect_region(tiles, Rect2(px, 312 + y * 16, 16, 16), Rect2((x % 2) * 128, 0, 8, 8))
		var tx := fposmod(500.0 - t * 40.0, 900.0) - 100.0
		draw_texture_rect(tree, Rect2(tx, 296 - 112, 64, 112), false)
		# miner hovering on the jetpack
		var py := 230.0 + sin(t * 2.0) * 12.0
		var f := 8 + int(t * 12.0) % 2
		draw_texture_rect_region(player, Rect2(150, py, 32, 48), Rect2(f * 16, 0, 16, 24))
		for i in 3:
			var fy := py + 44 + i * 4 + fposmod(t * 40.0, 4.0)
			draw_rect(Rect2(152 + randi() % 4, fy, 3, 3), Color(1, 0.7 - i * 0.2, 0.2, 0.8 - i * 0.25))
		# bolts flying at slimes
		var bx := fposmod(t * 260.0, 420.0) + 190.0
		draw_rect(Rect2(bx, py + 22, 8, 3), Color("2fd5e0"))
		for i in 3:
			var sx := fposmod(380.0 + i * 90.0 - t * 30.0, 520.0) + 160.0
			var hop := absf(sin(t * 3.0 + i)) * 14.0
			var sf := 1 if hop > 4.0 else 0
			draw_texture_rect_region(slime, Rect2(sx, 296 - 32 - hop, 32, 32), Rect2(sf * 16, 0, 16, 16))
		for i in 2:
			var bxx := fposmod(560.0 + i * 140.0 - t * 50.0, 600.0) + 80.0
			var byy := 150.0 + sin(t * 4.0 + i * 2.0) * 20.0 + i * 30.0
			draw_texture_rect_region(bat, Rect2(bxx, byy, 32, 24), Rect2((int(t * 10.0) % 2) * 16, 0, 16, 12))
		draw_rect(Rect2(0, 0, 640, 360), Color(0.05, 0.05, 0.12, 0.25))
