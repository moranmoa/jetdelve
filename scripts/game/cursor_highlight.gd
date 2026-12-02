class_name CursorHighlight
extends Node2D
## Outlines the tile under the mouse: white when it can be dug/built, red when out of reach.

var game: Game


func _ready() -> void:
	z_index = 15
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if game.player == null or game.player.dead or game.ui_blocking():
		return
	if game.tutorial_active() and game.tutorial.current() == "dig":
		_draw_dig_marker()
	elif game.tutorial_active() and game.tutorial.current() == "chop":
		_draw_tree_marker()
	var cell := game.player.hover_cell
	var dc := game.player.dig_cell
	if dc.x >= 0 and dc != cell:
		# smart dig target: show which block will actually be dug
		draw_rect(Rect2(dc.x * World.TS - 0.5, dc.y * World.TS - 0.5, World.TS + 1, World.TS + 1), Color(1, 0.85, 0.4, 0.7), false, 1.0)
	var solid := game.world.can_break(cell)
	var stock := game.wood if game.build_mode == "platform" else game.blocks
	var placeable := game.world.can_place(cell) and stock > 0
	if not solid and not placeable:
		if game.world.prop_at(cell).x >= 0:
			# a tree under the cursor: show it can be chopped
			var c2 := Color(0.6, 1.0, 0.6, 0.8) if game.player.hover_ok else Color(1, 0.3, 0.3, 0.5)
			draw_rect(Rect2(cell.x * World.TS - 0.5, cell.y * World.TS - 0.5, World.TS + 1, World.TS + 1), c2, false, 1.0)
		return
	var col := Color(1, 1, 1, 0.8) if game.player.hover_ok else Color(1, 0.3, 0.3, 0.5)
	if not solid:
		col.a *= 0.5
	draw_rect(Rect2(cell.x * World.TS - 0.5, cell.y * World.TS - 0.5, World.TS + 1, World.TS + 1), col, false, 1.0)


## Tutorial: arrow over the nearest tree.
func _draw_tree_marker() -> void:
	var pp := game.player.global_position
	var best: Sprite2D = null
	var bd := 1e9
	for base in game.world.props:
		var spr: Sprite2D = game.world.props[base]
		var d := spr.position.distance_squared_to(pp)
		if d < bd:
			bd = d
			best = spr
	if best == null:
		return
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 150.0)
	var top := best.position + Vector2(best.texture.get_width() / 2.0, -4.0 - pulse * 4.0)
	draw_colored_polygon(PackedVector2Array([top, top + Vector2(-4, -6), top + Vector2(4, -6)]), UIKit.C_ACCENT)


## Tutorial: points at a block next to the player that is easy to dig.
func _draw_dig_marker() -> void:
	var pc := game.world.to_cell(game.player.global_position)
	var best := Vector2i(-1, -1)
	var best_d := 1e9
	for dy in range(-1, 4):
		for dx in range(-3, 4):
			var c := pc + Vector2i(dx, dy)
			if not game.world.can_break(c):
				continue
			var d := absf(dx - game.player.facing * 2) + absf(dy - 1) * 0.5
			if d < best_d:
				best_d = d
				best = c
	if best.x < 0:
		return
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 150.0)
	var r := Rect2(best.x * World.TS - 1, best.y * World.TS - 1, World.TS + 2, World.TS + 2)
	draw_rect(r, Color(1.0, 0.85, 0.3, 0.4 + 0.6 * pulse), false, 1.0)
	var top := Vector2(best.x * World.TS + 4, best.y * World.TS - 3 - pulse * 3.0)
	draw_colored_polygon(PackedVector2Array([top, top + Vector2(-3, -4), top + Vector2(3, -4)]), UIKit.C_ACCENT)
