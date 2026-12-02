class_name Ambience
extends Node2D
## Drifting biome particles around the camera: fireflies on the surface, glowing spores in the
## caverns, embers in the molten depths.

const COUNT := 46

var game: Game
var _p: Array = []  # [pos, phase, speed]
var _color := Color.WHITE
var _rise := 0.0
var _wander := 6.0


func _ready() -> void:
	z_index = 18
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	match game.stage.gen:
		"surface":
			_color = Color(0.85, 1.0, 0.5)
			_rise = -2.0
			_wander = 10.0
		"caverns":
			_color = Color(0.4, 1.0, 0.9)
			_rise = -6.0
			_wander = 5.0
		_:
			_color = Color(1.0, 0.55, 0.2)
			_rise = -22.0
			_wander = 8.0


func _process(delta: float) -> void:
	if game.camera == null:
		return
	var view := Rect2(game.camera.get_screen_center_position() - Vector2(340, 200), Vector2(680, 400))
	while _p.size() < COUNT:
		_p.append([view.position + Vector2(randf() * view.size.x, randf() * view.size.y), randf() * TAU, randf_range(0.6, 1.4)])
	for p in _p:
		p[1] += delta * p[2]
		p[0] += Vector2(sin(p[1] * 1.3) * _wander, _rise + cos(p[1]) * _wander * 0.5) * delta * p[2]
		# wrap around the visible area so the effect follows the camera
		if p[0].x < view.position.x:
			p[0].x += view.size.x
		elif p[0].x > view.end.x:
			p[0].x -= view.size.x
		if p[0].y < view.position.y:
			p[0].y += view.size.y
		elif p[0].y > view.end.y:
			p[0].y -= view.size.y
	queue_redraw()


func _draw() -> void:
	for p in _p:
		var blink := 0.35 + 0.65 * maxf(0.0, sin(p[1] * 2.0))
		var pos: Vector2 = p[0].round()
		draw_rect(Rect2(pos - Vector2(1, 1), Vector2(3, 3)), Color(_color, 0.12 * blink))
		draw_rect(Rect2(pos, Vector2(1, 1)), Color(_color, 0.8 * blink))
