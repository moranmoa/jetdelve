class_name Enemy
extends CharacterBody2D
## Data-driven enemy. Ground movers collide with tiles; flyers and burrowers ignore terrain.

const GRAVITY := 600.0

var game: Game
var id := ""
var data: Dictionary
var hp := 10.0
var max_hp := 10.0
var dmg := 5.0
var speed := 40.0
var radius := 6.0
var xp := 1
var move := "flyer"
var knock_resist := 0.0
var elite := false
var is_boss := false
var is_ground := false
var body_size := Vector2(10, 10)
var dead := false

var sprite: Sprite2D
var _frames := 1
var _fps := 0.0
var _anim := 0.0
var _flash := 0.0
var _timer := 0.0
var _shot_t := 0.0
var _phase := 0.0
var _stuck := 0.0
var _dig_t := 0.0
var _knock := Vector2.ZERO
var _land_t := 0.0
var _in_rock := false


func setup(enemy_id: String, hp_mult: float, dmg_mult: float, is_elite := false) -> void:
	id = enemy_id
	data = DB.ENEMIES[enemy_id]
	elite = is_elite
	max_hp = float(data.hp) * hp_mult * (12.0 if elite else 1.0)
	hp = max_hp
	dmg = float(data.dmg) * dmg_mult * (1.5 if elite else 1.0)
	speed = float(data.speed) * randf_range(0.9, 1.1) * (0.85 if elite else 1.0)
	radius = float(data.radius) * (1.6 if elite else 1.0)
	xp = int(data.xp) * (10 if elite else 1)
	move = data.move
	knock_resist = float(data.get("knock_resist", 0.0))
	if elite:
		knock_resist = maxf(knock_resist, 0.7)
	_phase = randf() * TAU
	_timer = randf_range(0.2, 1.0)
	_shot_t = randf_range(0.5, float(data.get("shot_cd", 2.0)))


func _ready() -> void:
	is_ground = move in ["hopper", "walker"]
	collision_layer = 4
	collision_mask = (1 | World.PLATFORM_LAYER) if is_ground else 0
	var scale_f: float = float(data.get("scale", 1.0)) * (1.6 if elite else 1.0)
	sprite = Sprite2D.new()
	sprite.texture = DB.sprite(data.sprite)
	sprite.hframes = int(data.frames)
	sprite.scale = Vector2(scale_f, scale_f)
	_frames = int(data.frames)
	_fps = float(data.fps)
	add_child(sprite)
	if is_ground:
		body_size = Vector2(data.get("body", Vector2(10, 10))) * scale_f
		var cs := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = body_size
		cs.shape = rect
		add_child(cs)
		# align sprite bottom with body bottom
		var tex_h := sprite.texture.get_height() * scale_f
		sprite.position.y = body_size.y / 2.0 - tex_h / 2.0 + (1.0 if move == "hopper" else 0.0) * scale_f
		floor_snap_length = 2.0
	else:
		body_size = Vector2(radius * 2.0, radius * 2.0)
	if elite:
		sprite.modulate = Color(1.35, 1.15, 0.55)


func _physics_process(delta: float) -> void:
	if dead:
		return
	var player: Player = game.player
	var to := player.global_position - global_position
	var dist := to.length()
	_flash = maxf(0.0, _flash - delta)
	_knock = _knock.move_toward(Vector2.ZERO, 600.0 * delta)
	match move:
		"hopper":
			_ai_hopper(delta, to)
		"walker":
			_ai_walker(delta, to)
		"wave":
			_ai_fly(delta, to, true)
		"flyer":
			_ai_fly(delta, to, false)
		"shooter":
			_ai_shooter(delta, to, dist)
		"burrow":
			_ai_burrow(delta, to)
		"kamikaze":
			_ai_fly(delta, to, false, 1.0 + clampf(1.0 - dist / 120.0, 0.0, 1.0))
	# contact damage
	if dist < radius + 7.0 and not player.dead:
		player.take_damage(dmg, false, id)
		if move == "kamikaze":
			game.fx.burst(global_position, Color(1, 0.5, 0.8), 14, 90.0)
			Sfx.play("explosion", -8.0)
			game.kill_enemy(self, false)
			return
	# leash: enemies left far behind are moved back near the player
	if dist > 560.0 and not is_boss:
		game.relocate_enemy(self)
	_animate(delta)


# ------------------------------------------------------------------ AI
func _ai_fly(delta: float, to: Vector2, wavy: bool, boost := 1.0) -> void:
	var dir := to.normalized()
	var desired := dir * speed * boost
	if wavy:
		_phase += delta * 5.0
		desired += dir.orthogonal() * sin(_phase) * speed * 0.8
	desired += game.separation(self) * 30.0
	velocity = velocity.lerp(desired, minf(1.0, 3.0 * delta))
	global_position += (velocity + _knock) * delta
	sprite.flip_h = to.x < 0


func _ai_shooter(delta: float, to: Vector2, dist: float) -> void:
	var rng: float = data["range"]
	var dir := to.normalized()
	var desired := Vector2.ZERO
	if dist > rng:
		desired = dir * speed
	elif dist < rng * 0.6:
		desired = -dir * speed * 0.8
	else:
		_phase += delta
		desired = dir.orthogonal() * speed * 0.6 * signf(sin(_phase * 0.7))
	desired += game.separation(self) * 30.0
	velocity = velocity.lerp(desired, minf(1.0, 3.0 * delta))
	global_position += (velocity + _knock) * delta
	sprite.flip_h = to.x < 0
	_shot_t -= delta
	if _shot_t <= 0.0 and dist < rng * 1.5:
		_shot_t = float(data.shot_cd) * randf_range(0.85, 1.15)
		game.spawn_enemy_bullet(global_position, dir * float(data.shot_speed), dmg, data.shot)


func _ai_burrow(delta: float, to: Vector2) -> void:
	var dir := to.normalized()
	velocity = velocity.lerp(dir * speed, minf(1.0, 2.0 * delta))
	global_position += (velocity + _knock * 0.3) * delta
	sprite.flip_h = to.x < 0
	var inside := game.world.is_solid_at(global_position)
	if inside and randf() < 0.25:
		var t: int = game.world.get_tile(game.world.to_cell(global_position))
		if DB.TILES.has(t):
			game.fx.burst(global_position, DB.TILES[t].color, 1, 30.0, 0.4)
	_in_rock = inside


func _ai_hopper(delta: float, to: Vector2) -> void:
	velocity.y = minf(velocity.y + GRAVITY * delta, 320.0)
	if is_on_floor():
		velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
		_timer -= delta
		if _timer <= 0.0:
			_timer = randf_range(0.5, 1.1)
			var dirx := signf(to.x) if absf(to.x) > 4.0 else (1.0 if randf() < 0.5 else -1.0)
			velocity.x = dirx * speed * 1.7
			var up := 160.0
			if to.y < -20.0 and absf(to.x) < 90.0:
				up = clampf(-to.y * 2.5, 180.0, 235.0)
			velocity.y = -up
			sprite.flip_h = dirx < 0
	velocity += _knock
	move_and_slide()
	velocity -= _knock
	if is_on_floor() and _land_t <= 0.0 and get_last_motion().y > 0.5:
		_land_t = 0.12


func _ai_walker(delta: float, to: Vector2) -> void:
	velocity.y = minf(velocity.y + GRAVITY * delta, 320.0)
	var dirx := signf(to.x) if absf(to.x) > 3.0 else 0.0
	velocity.x = move_toward(velocity.x, dirx * speed, 400.0 * delta)
	velocity.x += game.separation(self).x * 15.0
	if dirx != 0.0:
		sprite.flip_h = dirx < 0
	var blocked := is_on_floor() and dirx != 0.0 and test_move(global_transform, Vector2(dirx * 2.0, 0))
	if blocked:
		var stepv := Vector2(0, -9)
		if not test_move(global_transform, stepv) and not test_move(global_transform.translated(stepv), Vector2(dirx * 2.0, 0)):
			global_position.y -= 9.0
			global_position.x += dirx
		else:
			_stuck += delta
			if _stuck > 0.25:
				velocity.y = -220.0
	else:
		_stuck = maxf(0.0, _stuck - delta)
	# miners chew through blocks in their way
	if data.get("digs", false) and blocked and _stuck > 0.6:
		_dig_t += delta
		if _dig_t > 0.25:
			_dig_t = 0.0
			for oy in [-12, -4, 4]:
				var cell := game.world.to_cell(global_position + Vector2(dirx * (body_size.x / 2.0 + 3.0), oy))
				if game.world.is_solid_cell(cell):
					game.world.dig(cell, 0.3, false)
					game.fx.burst(game.world.cell_center(cell), Color(0.6, 0.5, 0.4), 2, 30.0, 0.3)
					break
	elif to.y < -24.0 and is_on_floor() and absf(to.x) < 24.0 and data.get("digs", false):
		# player is above: dig upward
		_dig_t += delta
		if _dig_t > 0.4:
			_dig_t = 0.0
			var cell := game.world.to_cell(global_position + Vector2(0, -body_size.y / 2.0 - 4.0))
			if game.world.is_solid_cell(cell):
				game.world.dig(cell, 0.3, false)
	velocity += _knock
	move_and_slide()
	velocity -= _knock


# ------------------------------------------------------------------ damage
func take_damage(amount: float, knock: Vector2) -> bool:
	if dead:
		return false
	hp -= amount
	_flash = 0.08
	if knock != Vector2.ZERO:
		_knock += knock * (1.0 - knock_resist)
	return hp <= 0.0


func _animate(delta: float) -> void:
	_anim += delta
	_land_t -= delta
	if move == "hopper":
		if not is_on_floor():
			sprite.frame = 1
		elif _land_t > 0.0:
			sprite.frame = 2
		else:
			sprite.frame = 0
	elif move == "walker":
		sprite.frame = int(_anim * _fps) % _frames if absf(velocity.x) > 5.0 else 0
	elif _fps > 0.0:
		sprite.frame = int(_anim * _fps) % _frames
	if _flash > 0.0:
		sprite.modulate = Color(3, 3, 3)
	elif elite:
		sprite.modulate = Color(1.35, 1.15, 0.55)
	elif _in_rock:
		sprite.modulate = Color(0.55, 0.5, 0.5, 0.85)
	else:
		sprite.modulate = Color.WHITE
