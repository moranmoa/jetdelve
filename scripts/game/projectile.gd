class_name Projectile
extends Sprite2D
## Player projectile. kind: bolt | pick | bomb | flame

var game: Game
var kind := "bolt"
var source := ""
var vel := Vector2.ZERO
var damage := 10.0
var pierce := 0
var life := 1.0
var radius := 4.0
var knock := 60.0
var area := 1.0
var spin := 0.0
var dig_power := 0.0

# pick
var out_time := 0.4
var _returning := false
var _t := 0.0
var _hit := {}  # enemy -> time of last hit
var hit_interval := 0.5
var blast_radius := 26.0
var _tick := 0.0
var _decel := -1.0


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m
	z_index = 4


func _physics_process(delta: float) -> void:
	_t += delta
	life -= delta
	rotation += spin * delta
	match kind:
		"bolt":
			global_position += vel * delta
			rotation = vel.angle()
			_hit_enemies(false)
		"pick":
			if not _returning and _t >= out_time:
				_returning = true
				_hit.clear()
			if _returning:
				var to := game.player.global_position - global_position
				vel = vel.lerp(to.normalized() * 260.0, minf(1.0, 6.0 * delta))
				if to.length() < 10.0:
					queue_free()
					return
			else:
				if _decel < 0.0:
					_decel = vel.length() / out_time
				vel = vel.move_toward(Vector2.ZERO, _decel * delta)
			global_position += vel * delta
			_hit_enemies(true)
			_dig_here(delta)
		"bomb":
			vel.y += 420.0 * delta
			global_position += vel * delta
			if life <= 0.0:
				_explode()
				return
		"flame":
			frame = int(_t * 10.0) % 3
			modulate.a = clampf(life * 2.0, 0.0, 1.0)
			_tick -= delta
			if _tick <= 0.0:
				_tick = 0.3
				_hit_enemies(true, true)
	if life <= 0.0:
		queue_free()


func _hit_enemies(multi: bool, no_knock := false) -> void:
	var now := _t
	for e in game.query_enemies(global_position, radius * area):
		if e.dead:
			continue
		if _hit.has(e) and (not multi or now - float(_hit[e]) < hit_interval):
			continue
		_hit[e] = now
		var kdir: Vector2 = (e.global_position - global_position).normalized()
		if kind == "bolt":
			kdir = vel.normalized()
		game.damage_enemy(e, damage, source, Vector2.ZERO if no_knock else kdir * knock)
		if kind == "bolt":
			game.fx.burst(global_position, Color(0.6, 1.0, 1.0), 3, 40.0, 0.2, 0.0)
			pierce -= 1
			if pierce < 0:
				queue_free()
				return


func _dig_here(delta: float) -> void:
	if dig_power <= 0.0:
		return
	var cell := game.world.to_cell(global_position)
	var pcell := game.world.to_cell(game.player.global_position)
	# never dig the floor right under the player
	if cell.y > pcell.y and absi(cell.x - pcell.x) <= 1 and cell.y - pcell.y <= 3:
		return
	if game.world.is_solid_cell(cell):
		game.world.dig(cell, dig_power * delta, false)


func _explode() -> void:
	var r := blast_radius * area
	for e in game.query_enemies(global_position, r):
		var kdir: Vector2 = (e.global_position - global_position).normalized()
		game.damage_enemy(e, damage, source, kdir * knock)
	game.world.blast(global_position, r * 0.7, 0.7)
	game.spawn_explosion(global_position, r)
	queue_free()
