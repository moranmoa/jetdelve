class_name Player
extends CharacterBody2D
## Jetpack miner: run, jump, jetpack, dash, dig and place blocks.

const GRAVITY := 640.0
const BASE_SPEED := 92.0
const JUMP_V := 238.0
const THRUST := 1350.0
const MAX_JET_UP := 150.0
const MAX_FALL := 330.0
const BASE_FUEL := 1.5
const COYOTE := 0.1
const STEP := 9.0
const BODY_W := 8.0
const BODY_H := 15.0  # under 16 so the hero fits through 2-block-tall tunnels

var game: Game
var sprite: Sprite2D
var lamp: PointLight2D
var jet_audio: AudioStreamPlayer

var hp := 100.0
var max_hp := 100.0
var fuel := BASE_FUEL
var max_fuel := BASE_FUEL
var facing := 1
var invuln := 0.0
var dead := false
var revives := 0

var jetting := false
var _coyote := 0.0
var _jump_hold := 0.0
var _jet_armed := false
var _anim_t := 0.0
var _dash_t := 0.0
var dash_cd := 0.0
var _dash_hit := {}
var _dig_sfx := 0.0
var _place_t := 0.0
var _lava_t := 0.0
var _drop_t := 0.0  # while > 0 the player falls through platforms
var _chop_sfx := 0.0
var _flash := 0.0
const NO_CELL := Vector2i(-99999, -99999)
var _last_place := NO_CELL  # cursor cell on the previous building frame
var _last_foot := NO_CELL  # bridge cell in front of the feet on the previous frame
var hover_cell := Vector2i(-1, -1)
var dig_cell := Vector2i(-1, -1)  # where digging will actually happen (smart target)
var hover_ok := false


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1 | World.PLATFORM_LAYER
	floor_snap_length = 3.0
	floor_max_angle = deg_to_rad(50)
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	# 2 blocks tall (fits 2-block tunnels); feet stay at +10 like the sprite
	rect.size = Vector2(BODY_W, BODY_H)
	cs.shape = rect
	cs.position = Vector2(0, 10.0 - BODY_H / 2.0)
	add_child(cs)
	sprite = Sprite2D.new()
	sprite.texture = DB.sprite("player")
	sprite.hframes = 10
	sprite.position = Vector2(0, 0)
	add_child(sprite)
	lamp = PointLight2D.new()
	var gt := GradientTexture2D.new()
	gt.width = 256
	gt.height = 256
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.55, Color(0.55, 0.55, 0.55, 1))
	gt.gradient = g
	lamp.texture = gt
	lamp.texture_scale = 0.9
	lamp.energy = 0.95
	lamp.color = Color(1.0, 0.93, 0.78)
	lamp.position = Vector2(4, -4)
	add_child(lamp)
	jet_audio = AudioStreamPlayer.new()
	jet_audio.stream = Sfx.get_stream("jetpack")
	jet_audio.bus = "SFX"
	jet_audio.volume_db = -14.0
	add_child(jet_audio)


func apply_stats() -> void:
	var S := game.S
	var old_max := max_hp
	max_hp = S.max_hp
	if max_hp > old_max:
		hp += max_hp - old_max
	hp = min(hp, max_hp)
	max_fuel = BASE_FUEL * S.fuel
	lamp.texture_scale = 0.9 + 0.1 * S.area


func _physics_process(delta: float) -> void:
	if dead:
		return
	var S := game.S
	invuln = max(invuln - delta, 0.0)
	dash_cd = max(dash_cd - delta, 0.0)
	_flash = max(_flash - delta, 0.0)
	hp = min(hp + S.regen * delta, max_hp)

	var dir := Input.get_axis("move_left", "move_right")
	var spd: float = BASE_SPEED * S.speed
	var on_floor := is_on_floor()
	if on_floor:
		_coyote = COYOTE
		_jet_armed = false
		fuel = min(max_fuel, fuel + delta * 1.4 * S.recharge)
	else:
		_coyote -= delta

	if _dash_t > 0.0:
		_dash_t -= delta
		velocity.y = 0.0
		_dash_damage()
		game.fx.jet(global_position, Vector2(-facing, 0), Color(0.5, 0.95, 1.0), 3, 40.0, 0.25)
	else:
		var accel := 1100.0 if on_floor else 700.0
		velocity.x = move_toward(velocity.x, dir * spd, accel * delta)
		var g := GRAVITY
		var max_fall := MAX_FALL
		if Input.is_action_pressed("down"):
			g *= 1.6
			max_fall *= 1.3
		velocity.y = min(velocity.y + g * delta, max_fall)

		# jump / jetpack
		jetting = false
		# S + jump while standing on a platform drops through it instead of jumping
		var drop_jump := on_floor and Input.is_action_pressed("down") and Input.is_action_just_pressed("jump") and _on_platform()
		if drop_jump:
			_drop_through()
		elif Input.is_action_just_pressed("jump"):
			if _coyote > 0.0:
				velocity.y = -JUMP_V * sqrt(S.speed)
				game.tutorial_event("jumped")
				_coyote = 0.0
				_jump_hold = 0.0
			else:
				_jet_armed = true
		if Input.is_action_pressed("jump"):
			_jump_hold += delta
			if not on_floor and (_jet_armed or _jump_hold > 0.2) and fuel > 0.0:
				jetting = true
		else:
			_jet_armed = false
			_jump_hold = 99.0  # releasing then pressing again in air arms jets
			if velocity.y < -60.0 and not on_floor:
				velocity.y = lerp(velocity.y, -60.0, 0.25)
		if jetting:
			velocity.y = max(velocity.y - THRUST * delta, -MAX_JET_UP * sqrt(S.speed))
			fuel = max(0.0, fuel - delta)
			var nozzle := global_position + Vector2(-facing * 5, 8)
			game.fx.jet(nozzle, Vector2.DOWN, Color(1.0, 0.75, 0.3), 2, 70.0, 0.25)
			game.fx.jet(nozzle, Vector2.DOWN, Color(1.0, 0.95, 0.6), 1, 50.0, 0.15)

		if Input.is_action_just_pressed("dash") and S.dash and dash_cd <= 0.0:
			_start_dash(dir)

	if dir != 0.0:
		facing = 1 if dir > 0 else -1

	_step_up(dir)
	move_and_slide()
	_update_audio()
	_handle_tools(delta)
	_check_lava(delta)
	_platform_drop(delta)
	_animate(delta)


func _step_up(dir: float) -> void:
	if dir == 0.0 or not is_on_floor():
		return
	var motion := Vector2(dir * 2.0, 0)
	if test_move(global_transform, motion):
		var up := Vector2(0, -STEP)
		if not test_move(global_transform, up) and not test_move(global_transform.translated(up), motion):
			global_position.y -= STEP
			global_position.x += dir


func _start_dash(dir: float) -> void:
	var d: float = float(facing) if dir == 0.0 else signf(dir)
	_dash_t = 0.16
	velocity = Vector2(d * 340.0, 0)
	dash_cd = 2.2 * game.S.dash_cd
	invuln = max(invuln, 0.3)
	_dash_hit.clear()
	Sfx.play("dash", -4.0)


func _dash_damage() -> void:
	if not game.S.afterburn:
		return
	for e in game.query_enemies(global_position, 14.0):
		if not _dash_hit.has(e):
			_dash_hit[e] = true
			game.damage_enemy(e, 25.0 * game.S.might, "afterburn", Vector2(signf(velocity.x), -0.5) * 120.0)
			game.fx.burst(e.global_position, Color(1, 0.6, 0.2), 6, 60.0)


func _update_audio() -> void:
	if jetting and not jet_audio.playing:
		jet_audio.play()
	elif not jetting and jet_audio.playing:
		jet_audio.stop()


# ------------------------------------------------------------------ dig / place
func _handle_tools(delta: float) -> void:
	var mouse := get_global_mouse_position()
	var cell := game.world.to_cell(mouse)
	var reach := (game.S.reach + 0.5) * World.TS
	var in_reach := game.world.cell_center(cell).distance_to(global_position) <= reach
	hover_cell = cell
	hover_ok = in_reach
	# aimed at something diggable: dig exactly that. Aimed at a tree: chop it. Aimed at empty
	# space: dig the nearest block in that direction, so holding the button clears the area
	# without pointing at each block.
	if in_reach and game.world.can_break(cell):
		dig_cell = cell
	elif in_reach and game.world.prop_at(cell).x >= 0:
		dig_cell = NO_CELL
	else:
		dig_cell = _smart_dig_target(mouse, reach)
	_dig_sfx -= delta
	_place_t -= delta
	if game.ui_blocking() or game.hud.mouse_over_ui():
		return
	if Input.is_action_pressed("dig") and dig_cell.x >= 0:
		cell = dig_cell
		var broke := game.world.dig(cell, delta * game.S.dig, true)
		if broke:
			game.tutorial_event("dug")
			if game.S.wide_bore:
				# Wide Bore: clear the blocks above and below too, leaving a walk-through tunnel
				for off in [Vector2i.UP, Vector2i.DOWN]:
					if game.world.can_break(cell + off) and not game.world.is_platform_cell(cell + off) 							and game.world.to_cell(global_position + Vector2(0, 11)) != cell + off:
						game.world.break_tile(cell + off, true)
		if _dig_sfx <= 0.0 or broke:
			_dig_sfx = 0.16
			Sfx.play("dig", -8.0, 0.15, 0.05)
			var t: int = game.world.get_tile(cell)
			if DB.TILES.has(t):
				game.fx.burst(game.world.cell_center(cell), DB.TILES[t].color, 3, 40.0, 0.3)
	elif Input.is_action_pressed("dig") and in_reach:
		# chop trees / giant mushrooms / burnt trees for wood
		var base := game.world.prop_at(cell)
		if base.x >= 0:
			_chop_sfx -= delta
			if _chop_sfx <= 0.0:
				_chop_sfx = 0.2
				Sfx.play("dig", -6.0, 0.2, 0.05)
				game.fx.burst(game.world.cell_center(cell), Color("8a5a30"), 3, 40.0, 0.3)
			game.world.chop(base, delta * game.S.dig)
	elif Input.is_action_pressed("place"):
		_build_continuous(cell, in_reach, reach)
	if not Input.is_action_pressed("place"):
		_last_place = NO_CELL
		_last_foot = NO_CELL


## Holding right mouse builds fast and without gaps: every cell the cursor swept over since the
## last block is filled, and while walking or falling with the cursor aimed low the cell under
## your front foot is secured first, so you build a bridge instead of dropping into the hole.
func _build_continuous(cell: Vector2i, in_reach: bool, reach: float) -> void:
	var mouse := get_global_mouse_position()
	var feet_y := global_position.y + 10.0
	# bridge helper: aiming low and ahead while walking/falling secures the floor in front.
	# It ignores the build cooldown, fills every cell since last frame and looks further ahead
	# the faster you move, so speed upgrades, dash and 2x/4x game speed still get a floor.
	var ahead := signf(mouse.x - global_position.x) == float(facing)
	if mouse.y > feet_y - 2.0 and ahead and (absf(velocity.x) > 10.0 or not is_on_floor()):
		var look := BODY_W / 2.0 + 1.0 + absf(velocity.x) * 0.06
		var front := game.world.to_cell(global_position + Vector2(facing * look, 11.0))
		var under := game.world.to_cell(global_position + Vector2(0, 11.0))
		var foot_cells: Array[Vector2i] = [under]
		if _last_foot != NO_CELL and _last_foot.y == front.y:
			foot_cells.append_array(_line_cells(_last_foot, front))
		foot_cells.append(front)
		_last_foot = front
		var placed_foot := 0
		for c in foot_cells:
			if _place(c):
				placed_foot += 1
		if placed_foot > 0:
			Sfx.play("place", -6.0, 0.08, 0.04)
	else:
		_last_foot = NO_CELL
	if _place_t > 0.0:
		return
	var targets: Array[Vector2i] = []
	# fill the cells the cursor swept over since last frame, so fast drags leave no gaps
	if _last_place != NO_CELL and in_reach:
		targets.append_array(_line_cells(_last_place, cell))
	if in_reach:
		targets.append(cell)
	_last_place = cell if in_reach else NO_CELL
	var placed := 0
	for c in targets:
		if placed >= 4:
			break
		if game.world.cell_center(c).distance_to(global_position) > reach:
			continue
		if _place(c):
			placed += 1
	if placed > 0:
		_place_t = 0.03
		Sfx.play("place", -6.0, 0.08, 0.04)


## Cells on the line from a (exclusive) to b (inclusive).
func _line_cells(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var d := b - a
	var n := maxi(absi(d.x), absi(d.y))
	if n == 0 or n > 8:
		return out
	for i in range(1, n + 1):
		var t := float(i) / n
		out.append(Vector2i(roundi(a.x + d.x * t), roundi(a.y + d.y * t)))
	return out


## The nearest diggable block (not a platform) on the line from the player toward the mouse,
## within reach. When the line finds none, the block next to the body in the aimed direction.
func _smart_dig_target(mouse: Vector2, reach: float) -> Vector2i:
	var w := game.world
	var p := global_position
	var from := p + Vector2(0, 10.0 - BODY_H / 2.0)
	var dir := (mouse - from).normalized()
	if dir != Vector2.ZERO:
		var dist := 2.0
		while dist <= reach:
			var c := w.to_cell(from + dir * dist)
			if w.can_break(c) and not w.is_platform_cell(c) 					and w.cell_center(c).distance_to(p) <= reach:
				return c
			dist += 2.0
	var left := p.x - BODY_W / 2.0
	var right := p.x + BODY_W / 2.0 - 0.1
	var top := p.y + 10.0 - BODY_H
	var bottom := p.y + 9.9
	var c0 := floori(left / World.TS)
	var c1 := floori(right / World.TS)
	var r0 := floori(top / World.TS)
	var r1 := floori(bottom / World.TS)
	var d := mouse - p
	var cands: Array[Vector2i] = []
	if absf(d.y) > absf(d.x):
		var row := floori((bottom + 1.0) / World.TS) if d.y > 0.0 else floori((top - 1.0) / World.TS)
		# every column the body covers (it can straddle three), starting from the mouse's side
		var cols := []
		for col in range(c0, c1 + 1):
			cols.append(col)
		if d.x >= 0.0:
			cols.reverse()
		for col in cols:
			cands.append(Vector2i(col, row))
	else:
		var col := floori((right + 1.0) / World.TS) if d.x > 0.0 else floori((left - 1.0) / World.TS)
		var rows := []
		for r in range(r0, r1 + 1):
			rows.append(r)
		rows.sort_custom(func(a, b): return absf((a + 0.5) * World.TS - mouse.y) < absf((b + 0.5) * World.TS - mouse.y))
		for r in rows:
			cands.append(Vector2i(col, r))
	for c in cands:
		if w.can_break(c) and not w.is_platform_cell(c):
			return c
	return Vector2i(-1, -1)


## Right mouse: places a block (from dug blocks) or a one-way platform (costs 1 wood).
## Returns true when something was built.
func _place(cell: Vector2i) -> bool:
	if not game.world.can_place(cell):
		return false
	if game.build_mode == "platform":
		if game.wood <= 0:
			return false
		if game.world.place(cell, DB.T_PLATFORM):
			game.wood -= 1
			game.tutorial_event("platform")
			return true
	else:
		if game.blocks <= 0 or _cell_occupied(cell):
			return false
		if game.world.place(cell, game.stage_block()):
			game.blocks -= 1
			game.tutorial_event("block")
			return true
	return false


## S (or S + jump) while standing on a platform drops through it.
func _platform_drop(delta: float) -> void:
	if _drop_t > 0.0:
		_drop_t -= delta
		if _drop_t <= 0.0:
			collision_mask = 1 | World.PLATFORM_LAYER
		return
	if is_on_floor() and Input.is_action_just_pressed("down") and _on_platform():
		_drop_through()


func _on_platform() -> bool:
	return game.world.is_platform_cell(game.world.to_cell(global_position + Vector2(0, 11)))


func _drop_through() -> void:
	_drop_t = 0.25
	collision_mask = 1
	global_position.y += 2.0
	velocity.y = maxf(velocity.y, 40.0)
	_coyote = 0.0
	# the jump press that triggered the drop must not also light the jetpack
	_jet_armed = false
	_jump_hold = -999.0
	game.tutorial_event("dropped")


func _cell_occupied(cell: Vector2i) -> bool:
	var r := Rect2(cell.x * World.TS, cell.y * World.TS, World.TS, World.TS)
	var me := Rect2(global_position + Vector2(-BODY_W / 2.0, 10.0 - BODY_H), Vector2(BODY_W, BODY_H))
	if r.intersects(me):
		return true
	for e in game.query_enemies(r.get_center(), 14.0):
		if e.is_ground and Rect2(e.global_position - e.body_size / 2.0, e.body_size).intersects(r):
			return true
	return false


func _check_lava(delta: float) -> void:
	_lava_t -= delta
	if game.S.lava_ward >= 1.0:
		return  # fully lava-proof
	if _lava_t <= 0.0 and (game.world.is_lava_at(global_position + Vector2(0, 8)) or game.world.is_lava_at(global_position)):
		_lava_t = 0.35
		take_damage(9.0 * (1.0 - game.S.lava_ward), true, "lava")
		velocity.y = min(velocity.y, -160.0)
		game.fx.burst(global_position + Vector2(0, 8), Color(1, 0.5, 0.1), 8, 60.0)


# ------------------------------------------------------------------ health
func take_damage(amount: float, ignore_armor := false, source := "") -> void:
	if dead or invuln > 0.0:
		return
	var dmg: float = amount if ignore_armor else maxf(1.0, amount - game.S.armor)
	dmg = maxf(1.0, dmg * (1.0 - game.S.dmg_reduction))
	hp -= dmg
	if source != "":
		game.dmg_taken[source] = float(game.dmg_taken.get(source, 0.0)) + dmg
	invuln = 0.55
	_flash = 0.2
	Sfx.play("hurt", -2.0)
	game.shake(3.0)
	game.fx.text(global_position + Vector2(0, -14), str(int(round(dmg))), UIKit.C_BAD)
	game.fx.burst(global_position, Color(1, 0.3, 0.3), 6, 50.0)
	if hp <= 0.0:
		if revives > 0:
			revives -= 1
			hp = max_hp * 0.5
			invuln = 2.5
			game.banner("SECOND WIND!", UIKit.C_GOOD)
			game.pulse_knockback(global_position, 120.0, 400.0)
			Sfx.play("heal")
		else:
			hp = 0.0
			dead = true
			jet_audio.stop()
			game.on_player_died()


func heal(amount: float) -> void:
	hp = min(max_hp, hp + amount)
	game.fx.text(global_position + Vector2(0, -14), "+" + str(int(amount)), UIKit.C_GOOD)


# ------------------------------------------------------------------ animation
func _animate(delta: float) -> void:
	_anim_t += delta
	sprite.flip_h = facing < 0
	var f := 0
	if is_on_floor():
		if abs(velocity.x) > 12.0:
			f = 2 + int(_anim_t * 11.0) % 4
		else:
			f = int(_anim_t * 2.0) % 2
	elif jetting:
		f = 8 + int(_anim_t * 14.0) % 2
	elif velocity.y < 0.0:
		f = 6
	else:
		f = 7
	sprite.frame = f
	lamp.position.x = 4 * facing
	if _flash > 0.0:
		sprite.modulate = Color(3, 1.2, 1.2)
	elif invuln > 0.0:
		sprite.modulate = Color(1, 1, 1, 0.45 if int(invuln * 20.0) % 2 == 0 else 1.0)
	else:
		sprite.modulate = Color.WHITE
