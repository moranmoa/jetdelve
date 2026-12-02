class_name Background
extends CanvasLayer
## Sky gradient + two parallax silhouette layers (+ drifting clouds on the surface stage).

var stage: Dictionary
var sky: TextureRect
var far: Sprite2D
var near: Sprite2D
var clouds: Array[Sprite2D] = []
var planet: Sprite2D
var moon: Sprite2D
var _base_y := 0.0


func _ready() -> void:
	layer = -10
	sky = TextureRect.new()
	sky.texture = load("res://assets/bg/%s.png" % stage.sky)
	sky.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky.stretch_mode = TextureRect.STRETCH_SCALE
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sky)
	var idx: int = stage.bg
	if idx == 1:
		# the ringed planet and its moon are this world's signature skyline
		planet = Sprite2D.new()
		planet.texture = load("res://assets/bg/planet.png")
		planet.position = Vector2(480, 74)
		planet.scale = Vector2(2, 2)
		add_child(planet)
		moon = Sprite2D.new()
		moon.texture = load("res://assets/bg/moon.png")
		moon.position = Vector2(150, 44)
		moon.scale = Vector2(2, 2)
		add_child(moon)
		for i in 5:
			var c := Sprite2D.new()
			c.texture = load("res://assets/bg/cloud.png")
			c.position = Vector2(randf_range(0, 640), randf_range(16, 110))
			c.modulate.a = randf_range(0.6, 0.95)
			c.scale = Vector2.ONE * (2 if i % 2 == 0 else 1)
			add_child(c)
			clouds.append(c)
	far = _make_layer("res://assets/bg/far_%d.png" % idx)
	near = _make_layer("res://assets/bg/near_%d.png" % idx)


func _make_layer(path: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(path)
	s.centered = false
	s.region_enabled = true
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_rect = Rect2(0, 0, 340, 180)
	s.scale = Vector2(2, 2)
	add_child(s)
	return s


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var c := cam.get_screen_center_position()
	if _base_y == 0.0:
		_base_y = c.y
	far.region_rect.position.x = floorf(c.x * 0.03)
	near.region_rect.position.x = floorf(c.x * 0.08)
	var dy := c.y - _base_y
	far.position.y = clampf(-dy * 0.08, -120.0, 80.0)
	if planet:
		planet.position = Vector2(480.0 - fposmod(c.x * 0.004, 40.0), 74.0 + far.position.y * 0.4)
		moon.position.y = 44.0 + far.position.y * 0.3
	near.position.y = clampf(-dy * 0.16, -200.0, 120.0)
	for cl in clouds:
		cl.position.x -= delta * (4.0 + cl.scale.x * 2.0)
		if cl.position.x < -50:
			cl.position.x = 690
