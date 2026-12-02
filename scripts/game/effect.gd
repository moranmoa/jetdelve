class_name Effect
extends Node2D
## Short-lived drawn effect: lightning bolt, laser beam, shockwave ring or explosion flash.

var kind := "ring"
var life := 0.3
var max_life := 0.3
var points := PackedVector2Array()
var radius := 40.0
var width := 3.0
var color := Color.WHITE
var follow: Node2D
var follow_offset := Vector2.ZERO


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m
	z_index = 8
	max_life = life


func _process(delta: float) -> void:
	life -= delta
	if follow and is_instance_valid(follow):
		global_position = follow.global_position + follow_offset
	if life <= 0.0:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var t := clampf(life / max_life, 0.0, 1.0)
	match kind:
		"lightning":
			var c := color
			c.a = t
			draw_polyline(points, Color(1, 1, 1, t), 1.0)
			for i in points.size() - 1:
				draw_line(points[i] + Vector2(1, 0), points[i + 1] + Vector2(1, 0), c, 1.0)
		"laser":
			var a := points[0]
			var b := points[1]
			var flick := 0.8 + 0.2 * sin(life * 60.0)
			draw_line(a, b, Color(color.r, color.g, color.b, 0.35 * flick), width + 4.0)
			draw_line(a, b, Color(color.r, color.g, color.b, 0.9 * flick), width)
			draw_line(a, b, Color(1, 1, 1, flick), maxf(1.0, width - 2.0))
		"beam":
			# loot beacon: a pulsing golden pillar of light rising from the drop point
			var pulse := 0.75 + 0.25 * sin(life * 10.0)
			var a := clampf(t * 3.0, 0.0, 1.0) * pulse
			draw_rect(Rect2(-7, -150, 14, 150), Color(color.r, color.g, color.b, 0.18 * a))
			draw_rect(Rect2(-3, -150, 6, 150), Color(color.r, color.g, color.b, 0.45 * a))
			draw_rect(Rect2(-1, -150, 2, 150), Color(1, 1, 1, 0.8 * a))
			draw_circle(Vector2.ZERO, 6.0 + 2.0 * pulse, Color(color.r, color.g, color.b, 0.6 * a))
		"ring":
			var r := radius * (1.0 - t * t * 0.7)
			draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(color.r, color.g, color.b, t), 2.0)
			draw_arc(Vector2.ZERO, r * 0.85, 0.0, TAU, 48, Color(1, 1, 1, t * 0.5), 1.0)
