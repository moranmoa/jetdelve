class_name Weapon
extends Node2D
## One owned weapon. Behaviour is selected by item id; stats come from DB.ITEMS[id].stats[level-1].

var game: Game
var id := ""
var level := 1
var st: Dictionary
var _cd := 0.6

# orbit drills
var _drills: Array[Sprite2D] = []
var _drill_angle := 0.0
var _drill_active := 0.0
var _drill_rest := 0.0
var _drill_hits := {}
var _drill_t := 0.0

# ember trail
var _trail_t := 0.0

# prism laser beams: [effect, dir, time_left, tick]
var _beams: Array = []


func set_level(l: int) -> void:
	level = l
	st = DB.ITEMS[id].stats[l - 1]
	if id == "orbit_drills":
		_drill_active = float(st.duration)
		_rebuild_drills()


func _physics_process(delta: float) -> void:
	var player := game.player
	if player.dead:
		return
	global_position = player.global_position
	_cd -= delta
	match id:
		"blaster":
			if _cd <= 0.0:
				_fire_blaster()
		"boomer_pick":
			if _cd <= 0.0:
				_fire_pick()
		"orbit_drills":
			_update_drills(delta)
		"tumble_bombs":
			if _cd <= 0.0:
				_fire_bombs()
		"storm_rod":
			if _cd <= 0.0:
				_fire_storm()
		"prism_laser":
			if _cd <= 0.0:
				_fire_laser()
			_update_beams(delta)
		"ember_trail":
			_update_trail(delta)
		"pulse_core":
			if _cd <= 0.0:
				_fire_pulse()


func _count() -> int:
	return int(st.get("count", 1)) + game.S.amount


func _dmg() -> float:
	return float(st.dmg) * game.S.might


func _reset_cd() -> void:
	_cd = float(st.cd) * game.S.cooldown


# ------------------------------------------------------------------ blaster
func _fire_blaster() -> void:
	var targets := game.nearest_enemies(global_position, 5, 230.0)
	if targets.is_empty():
		_cd = 0.15
		return
	_reset_cd()
	var n := _count()
	for i in n:
		var t: Enemy = targets[i % targets.size()]
		var dir := (t.global_position - global_position).normalized()
		if i >= targets.size():
			dir = dir.rotated(randf_range(-0.25, 0.25))
		var p := game.make_projectile("bolt", "bolt", global_position + dir * 6.0, id)
		p.vel = dir * 330.0
		p.damage = _dmg()
		p.pierce = int(st.pierce)
		p.life = 1.1
		p.radius = 5.0
		p.knock = 50.0
	Sfx.play("shoot", -9.0, 0.12, 0.05)


# ------------------------------------------------------------------ boomer pick
func _fire_pick() -> void:
	_reset_cd()
	var targets := game.nearest_enemies(global_position, 6, 200.0)
	var n := _count()
	for i in n:
		var dir: Vector2
		if not targets.is_empty():
			var t: Enemy = targets[randi() % targets.size()]
			dir = (t.global_position - global_position).normalized()
		else:
			dir = Vector2(game.player.facing, -0.3).normalized()
		if n > 1:
			dir = dir.rotated((i - (n - 1) / 2.0) * 0.5)
		var p := game.make_projectile("pick", "pick", global_position, id)
		var out_time := 0.45
		p.out_time = out_time
		p.vel = dir * (2.0 * float(st.dist) * game.S.area / out_time)
		p.damage = _dmg()
		p.life = 4.0
		p.radius = 8.0
		p.area = game.S.area
		p.scale = Vector2.ONE * game.S.area
		p.spin = 18.0
		p.knock = 80.0
		p.hit_interval = 0.4
		p.dig_power = 2.0
	Sfx.play("throw", -6.0)


# ------------------------------------------------------------------ orbit drills
func _rebuild_drills() -> void:
	for d in _drills:
		d.queue_free()
	_drills.clear()
	var n := _count()
	for i in n:
		var s := Sprite2D.new()
		s.texture = DB.sprite("drill")
		var m := CanvasItemMaterial.new()
		m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		s.material = m
		s.z_index = 4
		add_child(s)
		_drills.append(s)


func _update_drills(delta: float) -> void:
	if _drills.size() != _count():
		_rebuild_drills()
	var always := float(st.duration) >= 999.0
	if not always:
		if _drill_active > 0.0:
			_drill_active -= delta
			if _drill_active <= 0.0:
				_drill_rest = float(st.cd) * game.S.cooldown
		else:
			_drill_rest -= delta
			if _drill_rest <= 0.0:
				_drill_active = float(st.duration)
	var on := always or _drill_active > 0.0
	_drill_angle += delta * 4.2
	_drill_t += delta
	var r := float(st.radius) * game.S.area
	var pcell := game.world.to_cell(global_position)
	for i in _drills.size():
		var d := _drills[i]
		d.visible = on
		if not on:
			continue
		var a := _drill_angle + TAU * i / _drills.size()
		d.position = Vector2.from_angle(a) * r
		d.rotation = a + PI / 2.0
		var dp := d.global_position
		for e in game.query_enemies(dp, 7.0 * game.S.area):
			var last: float = _drill_hits.get(e, -10.0)
			if _drill_t - last >= 0.3:
				_drill_hits[e] = _drill_t
				game.damage_enemy(e, _dmg(), id, (e.global_position - global_position).normalized() * 70.0)
		var cell := game.world.to_cell(dp)
		# like the Boomer Pick: dig the ground (never platforms) but not the floor under the player.
		# The wide orbit sweeps past each cell quickly, hence the stronger bite.
		var under_feet := cell.y > pcell.y and absi(cell.x - pcell.x) <= 1 and cell.y - pcell.y <= 3
		if game.world.is_solid_cell(cell) and not under_feet:
			if game.world.dig(cell, 2.8 * delta, false):
				pass
			elif randf() < 0.1:
				game.fx.burst(dp, Color(0.8, 0.7, 0.6), 1, 30.0, 0.3)
	if _drill_hits.size() > 400:
		_drill_hits.clear()


# ------------------------------------------------------------------ tumble bombs
func _fire_bombs() -> void:
	var near := game.random_enemies(global_position, 200.0, _count())
	_reset_cd()
	var n := _count()
	var T := 0.75
	for i in n:
		var target: Vector2
		if i < near.size():
			target = near[i].global_position
		else:
			target = global_position + Vector2(game.player.facing * randf_range(40, 110), randf_range(-30, 20))
		var d := target - global_position
		var p := game.make_projectile("bomb", "bomb", global_position + Vector2(0, -6), id)
		p.vel = Vector2(d.x / T, (d.y - 0.5 * 420.0 * T * T) / T)
		p.life = T
		p.damage = _dmg()
		p.area = game.S.area
		p.blast_radius = float(st.radius)
		p.spin = 8.0
		p.knock = 120.0
	Sfx.play("throw", -6.0)


# ------------------------------------------------------------------ storm rod
func _fire_storm() -> void:
	var targets := game.random_enemies(global_position, 230.0, _count())
	if targets.is_empty():
		_cd = 0.3
		return
	_reset_cd()
	for t in targets:
		var hit := {}
		var cur: Enemy = t
		var from := cur.global_position + Vector2(randf_range(-30, 30), -150)
		for c in int(st.chain) + 1:
			if cur == null:
				break
			hit[cur] = true
			game.spawn_lightning(from, cur.global_position)
			game.damage_enemy(cur, _dmg(), id, Vector2.ZERO)
			from = cur.global_position
			var nxt: Enemy = null
			var best := 75.0 * game.S.area
			for e in game.query_enemies(from, best):
				if not hit.has(e) and not e.dead:
					var dd: float = e.global_position.distance_to(from)
					if dd < best:
						best = dd
						nxt = e
			cur = nxt
	Sfx.play("lightning", -6.0)


# ------------------------------------------------------------------ prism laser
func _fire_laser() -> void:
	var targets := game.nearest_enemies(global_position, _count(), 220.0)
	if targets.is_empty():
		_cd = 0.3
		return
	_reset_cd()
	for t in targets:
		var dir: Vector2 = (t.global_position - global_position).normalized()
		var fx := Effect.new()
		fx.kind = "laser"
		fx.life = float(st.duration)
		fx.width = float(st.width) * game.S.area
		fx.color = Color(1.0, 0.3, 0.55)
		fx.points = PackedVector2Array([Vector2.ZERO, dir * 260.0])
		fx.follow = game.player
		game.proj_root.add_child(fx)
		_beams.append([fx, dir, float(st.duration), 0.0])
	Sfx.play("laser", -6.0)


func _update_beams(delta: float) -> void:
	var i := 0
	while i < _beams.size():
		var b: Array = _beams[i]
		b[2] -= delta
		b[3] -= delta
		if b[2] <= 0.0:
			_beams.remove_at(i)
			continue
		if b[3] <= 0.0:
			b[3] = 0.1
			var a := global_position
			var dir: Vector2 = b[1]
			var w := float(st.width) * game.S.area * 0.5 + 4.0
			for e in game.enemies.duplicate():
				if e.dead:
					continue
				var rel: Vector2 = e.global_position - a
				var along := rel.dot(dir)
				if along < 0.0 or along > 260.0:
					continue
				if absf(rel.cross(dir)) <= w + e.radius:
					game.damage_enemy(e, _dmg(), id, Vector2.ZERO)
		i += 1


# ------------------------------------------------------------------ ember trail
func _update_trail(delta: float) -> void:
	_trail_t -= delta
	var player := game.player
	if _trail_t > 0.0:
		return
	if player.velocity.length() < 20.0 and not player.jetting:
		return
	_trail_t = float(st.interval) * game.S.cooldown
	var p := game.make_projectile("flame", "flame", player.global_position + Vector2(-player.facing * 4, 8), id)
	p.hframes = 3
	p.life = float(st.life)
	p.damage = _dmg()
	var size := float(st.size) * game.S.area
	p.scale = Vector2.ONE * size
	p.radius = 7.0 * size
	p.knock = 0.0


# ------------------------------------------------------------------ pulse core
func _fire_pulse() -> void:
	_reset_cd()
	var r := float(st.radius) * game.S.area
	for e in game.query_enemies(global_position, r):
		var kdir: Vector2 = (e.global_position - global_position).normalized()
		game.damage_enemy(e, _dmg(), id, kdir * float(st.knock))
	var fx := Effect.new()
	fx.kind = "ring"
	fx.radius = r
	fx.life = 0.35
	fx.color = Color(0.3, 0.9, 1.0)
	fx.follow = game.player
	game.proj_root.add_child(fx)
	Sfx.play("pulse", -6.0)
