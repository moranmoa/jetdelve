class_name Boss
extends Enemy
## Stage boss: hovers near the player and cycles attack patterns. Enrages at half health.

var bdata: Dictionary
var pattern_i := 0
var state := "move"
var state_t := 0.0
var cooldown := 2.5
var enraged := false
var _t := 0.0
var _dive_dir := Vector2.ZERO
var _spiral_a := 0.0
var _emit_t := 0.0
var _rocks: Array[Sprite2D] = []
var _rock_a := 0.0
var _glow: PointLight2D
var aggression := 1.0  # attack-rate multiplier (lower when many bosses share a wave)
var hover_offset := Vector2.ZERO  # spreads multiple bosses around the player


func setup_boss(boss_id: String, hp_mult: float) -> void:
	bdata = DB.BOSSES[boss_id]
	id = boss_id
	is_boss = true
	data = {"sprite": bdata.sprite, "frames": bdata.frames, "fps": 4, "move": "boss", "radius": bdata.radius}
	max_hp = float(bdata.hp) * hp_mult
	hp = max_hp
	dmg = float(bdata.dmg) * (1.0 + 0.25 * game.stage_index)
	speed = float(bdata.speed)
	radius = float(bdata.radius)
	xp = 0
	move = "boss"
	knock_resist = 1.0


func _ready() -> void:
	super._ready()
	z_index = 3
	_glow = PointLight2D.new()
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = g
	_glow.texture = gt
	_glow.energy = 0.7
	_glow.color = Color(1.0, 0.7, 0.6)
	add_child(_glow)


func _physics_process(delta: float) -> void:
	if dead:
		return
	_t += delta
	_flash = maxf(0.0, _flash - delta)
	var player: Player = game.player
	var to := player.global_position - global_position
	if not enraged and hp < max_hp * 0.5:
		enraged = true
		if game.wave_count <= 1:
			game.banner(String(bdata.name).to_upper() + " IS ENRAGED!", UIKit.C_BAD)
			Sfx.play("boss_roar")
			game.shake(6.0)
	var rate := (1.45 if enraged else 1.0) * aggression
	state_t -= delta
	match state:
		"move":
			_hover(delta, to, 1.0)
			cooldown -= delta * rate
			if cooldown <= 0.0:
				_start_pattern()
		"telegraph":
			_hover(delta, to, 0.2)
			sprite.modulate = Color(2.0, 0.6, 0.6) if int(_t * 16.0) % 2 == 0 else Color.WHITE
			if state_t <= 0.0:
				state = "dive"
				state_t = 0.8
				_dive_dir = to.normalized()
				Sfx.play("dash", 0.0, 0.0, 0.0)
		"dive":
			global_position += _dive_dir * speed * 3.6 * delta
			game.fx.jet(global_position, -_dive_dir, Color(1, 1, 1, 0.6), 2, 40.0, 0.3)
			if state_t <= 0.0:
				_end_pattern()
		"spiral":
			_hover(delta, to, 0.3)
			_emit_t -= delta
			if _emit_t <= 0.0:
				_emit_t = 0.06 if enraged else 0.085
				_spiral_a += 0.42
				var arms := 3 if enraged else 2
				for k in arms:
					var a := _spiral_a + TAU * k / arms
					_shoot(Vector2.from_angle(a) * 75.0)
			if state_t <= 0.0:
				_end_pattern()
		"rocks":
			_hover(delta, to, 0.6)
			_rock_a += delta * (3.4 if enraged else 2.6)
			for i in _rocks.size():
				var r := _rocks[i]
				var a := _rock_a + TAU * i / _rocks.size()
				r.position = Vector2.from_angle(a) * 40.0
				r.rotation += delta * 6.0
				if r.global_position.distance_to(player.global_position) < 10.0:
					player.take_damage(dmg * 0.7)
			if state_t <= 0.0:
				for i in _rocks.size():
					var r := _rocks[i]
					var a := _rock_a + TAU * i / _rocks.size()
					game.spawn_enemy_bullet(r.global_position, Vector2.from_angle(a) * 110.0, dmg * 0.6, "rock")
					r.queue_free()
				_rocks.clear()
				_end_pattern()
	# contact
	if to.length() < radius + 8.0 and not player.dead:
		player.take_damage(dmg)
	if state != "telegraph":
		if _flash > 0.0:
			sprite.modulate = Color(3, 3, 3)
		else:
			sprite.modulate = Color(1.2, 0.8, 0.8) if enraged else Color.WHITE
	_anim += delta
	sprite.frame = int(_anim * (8.0 if state == "dive" else 4.0)) % maxi(1, _frames)
	sprite.flip_h = to.x < 0 and id != "magma"


func _hover(delta: float, to: Vector2, speed_mult: float) -> void:
	var target := to + hover_offset + Vector2(sin(_t * 0.7) * 80.0, -70.0 + sin(_t * 1.3) * 16.0)
	var desired := target.normalized() * speed * speed_mult * clampf(target.length() / 40.0, 0.0, 1.6)
	velocity = velocity.lerp(desired, minf(1.0, 2.0 * delta))
	global_position += velocity * delta


func _start_pattern() -> void:
	var patterns: Array = bdata.patterns
	var p: String = patterns[pattern_i % patterns.size()]
	pattern_i += 1
	match p:
		"dive":
			state = "telegraph"
			state_t = 0.7
		"ring":
			var n := 22 if enraged else 15
			var off := randf() * TAU
			for k in n:
				_shoot(Vector2.from_angle(off + TAU * k / n) * 70.0)
			if enraged:
				for k in n:
					_shoot(Vector2.from_angle(off + TAU * (k + 0.5) / n) * 48.0)
			Sfx.play("pulse", -2.0)
			_end_pattern()
		"spiral":
			state = "spiral"
			state_t = 2.4
		"summon":
			var n := 8 if enraged else 5
			if game.enemies.size() > Game.MAX_ENEMIES:
				n = 0
			for k in n:
				var pos := global_position + Vector2.from_angle(TAU * k / n) * 30.0
				game.spawn_enemy(bdata.minion, pos, false)
			game.fx.burst(global_position, Color(0.8, 0.6, 1.0), 20, 90.0)
			Sfx.play("boss_roar", -6.0)
			_end_pattern()
		"rocks":
			state = "rocks"
			state_t = 4.0
			for k in (8 if enraged else 6):
				var r := Sprite2D.new()
				r.texture = DB.sprite("rock")
				add_child(r)
				_rocks.append(r)


func _end_pattern() -> void:
	state = "move"
	cooldown = randf_range(1.6, 2.6)


func _shoot(vel: Vector2) -> void:
	game.spawn_enemy_bullet(global_position, vel, dmg * 0.55, bdata.bullet)
