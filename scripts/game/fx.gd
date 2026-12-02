class_name FX
extends Node2D
## Lightweight pixel particles + floating damage numbers drawn in one node.

const MAX_PARTICLES := 1400
const MAX_TEXTS := 90

var _p: Array = []  # [pos, vel, life, max_life, color, size, gravity]
var _t: Array = []  # [pos, text, life, color, size]
var font: Font


func _ready() -> void:
	z_index = 20
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m
	font = UIKit.font


func burst(pos: Vector2, color: Color, count := 8, speed := 60.0, life := 0.5, gravity := 200.0, size := 1.0) -> void:
	for i in count:
		if _p.size() >= MAX_PARTICLES:
			_p.pop_front()
		var a := randf() * TAU
		var v := Vector2(cos(a), sin(a)) * speed * randf_range(0.3, 1.0)
		var l := life * randf_range(0.6, 1.2)
		var c := color.lightened(randf_range(-0.15, 0.25))
		_p.append([pos, v, l, l, c, size * (2.0 if randf() < 0.3 else 1.0), gravity])


func jet(pos: Vector2, dir: Vector2, color: Color, count := 1, speed := 60.0, life := 0.3) -> void:
	for i in count:
		if _p.size() >= MAX_PARTICLES:
			_p.pop_front()
		var v := dir.rotated(randf_range(-0.35, 0.35)) * speed * randf_range(0.6, 1.0)
		var l := life * randf_range(0.6, 1.2)
		_p.append([pos + Vector2(randf_range(-1, 1), 0), v, l, l, color, 1.0, -30.0])


func text(pos: Vector2, s: String, color := Color.WHITE, size := 8) -> void:
	if not Meta.settings.numbers and size == 8 and color != UIKit.C_GOOD:
		return
	if _t.size() >= MAX_TEXTS:
		_t.pop_front()
	_t.append([pos + Vector2(randf_range(-4, 4), 0), s, 0.7, color, size])


func _process(delta: float) -> void:
	var i := 0
	while i < _p.size():
		var p: Array = _p[i]
		p[2] -= delta
		if p[2] <= 0.0:
			_p[i] = _p[_p.size() - 1]
			_p.pop_back()
			continue
		p[1].y += p[6] * delta
		p[1] *= 0.985
		p[0] += p[1] * delta
		i += 1
	i = 0
	while i < _t.size():
		var t: Array = _t[i]
		t[2] -= delta
		if t[2] <= 0.0:
			_t.remove_at(i)
			continue
		t[0].y -= 22.0 * delta
		i += 1
	queue_redraw()


func _draw() -> void:
	for p in _p:
		var c: Color = p[4]
		c.a = clampf(p[2] / p[3] * 1.5, 0.0, 1.0)
		var s: float = p[5]
		draw_rect(Rect2(p[0].round(), Vector2(s, s)), c)
	for t in _t:
		var c: Color = t[3]
		c.a = clampf(t[2] / 0.25, 0.0, 1.0)
		var pos: Vector2 = t[0].round()
		var w := font.get_string_size(t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, t[4]).x
		pos.x -= round(w / 2.0)
		draw_string(font, pos + Vector2(1, 1), t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, t[4], Color(0, 0, 0, c.a * 0.8))
		draw_string(font, pos, t[1], HORIZONTAL_ALIGNMENT_LEFT, -1, t[4], c)
