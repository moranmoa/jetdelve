class_name Game
extends Node2D
## Run controller: builds the world, spawns waves, tracks xp/gold/items, handles level-ups and run end.

const GRID := 32.0
const MAX_ENEMIES := 280
const MAX_WAVE_BOSSES := 16
const WOOD_CAP := 9999
const SCALE_TIME_CAP := 900.0  # regular enemies stop getting tougher after 15 minutes

var stage_index := 0
var stage: Dictionary

var world: World
var player: Player
var camera: Camera2D
var fx: FX
var pickups: Pickups
var enemy_root: Node2D
var proj_root: Node2D
var hud: HUD
var overlay: CanvasLayer
var overlay_root: Control
var bg: Background

var S := RunStats.new()
var weapons := {}  # id -> Weapon
var passives := {}  # id -> level
var enemies: Array[Enemy] = []
var grid := {}
var boss: Boss

var time := 0.0
var kills := 0
var level := 1
var xp := 0
var xp_next := 5
var gold_run := 0
var gold_ore := 0
var blocks := 20
var wood := 0
var build_mode := "block"  # "block" (dug blocks) or "platform" (wood)
var blocks_dug := 0
var dmg_by_source := {}
var dmg_taken := {}  # enemy id -> damage dealt to the player (balance testing)
var rerolls_left := 0
var auto_pick := ""  # level-up pick taken on its own once every item is maxed (this run only)
var passives_bonus_hp := 0.0  # permanent max-hp gains from jackpot chests this run

var pending_levels := 0
var modal_open := false
var run_over := false
var boss_spawned := false
var _spawn_acc := 0.0
var _event_i := 0
var _shake := 0.0
var _relocate_side := 1
var _sep_cache := {}

# boss waves / endless mode
var endless := false
var wave := 0  # current boss wave (1 = first boss)
var waves_cleared := 0
var wave_bosses: Array[Boss] = []
var wave_count := 0
var loot_gained: Array = []  # [{"item": Dictionary, "equipped": bool}]
var speed := 1
var tutorial: Tutorial


func _ready() -> void:
	stage_index = Meta.selected_stage
	stage = DB.STAGES[stage_index]
	_show_loading()
	await get_tree().process_frame
	await get_tree().process_frame
	_build()


func _show_loading() -> void:
	var cl := CanvasLayer.new()
	cl.name = "Loading"
	cl.layer = 50
	var bgc := ColorRect.new()
	bgc.theme = UIKit.theme
	bgc.color = UIKit.C_BG
	bgc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl.add_child(bgc)
	var l := UIKit.label("GENERATING  " + String(stage.name).to_upper() + "...", 16, UIKit.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER)
	l.position = Vector2(120, 170)
	l.size = Vector2(400, 20)
	bgc.add_child(l)
	add_child(cl)


func _build() -> void:
	bg = Background.new()
	bg.stage = stage
	add_child(bg)

	var cm := CanvasModulate.new()
	cm.color = stage.ambient
	add_child(cm)

	world = World.new()
	world.setup(stage_index, randi())
	world.tile_broken.connect(_on_tile_broken)
	world.tree_chopped.connect(_on_tree_chopped)
	add_child(world)

	pickups = Pickups.new()
	pickups.game = self
	add_child(pickups)

	enemy_root = Node2D.new()
	enemy_root.z_index = 2
	add_child(enemy_root)

	player = Player.new()
	player.game = self
	player.global_position = world.spawn_point
	player.z_index = 3
	add_child(player)

	proj_root = Node2D.new()
	proj_root.z_index = 4
	add_child(proj_root)

	fx = FX.new()
	add_child(fx)

	var amb := Ambience.new()
	amb.game = self
	add_child(amb)

	camera = Camera2D.new()
	camera.limit_left = 0
	camera.limit_top = -200 if stage.gen == "surface" else 0
	var ws := world.world_size()
	camera.limit_right = int(ws.x)
	camera.limit_bottom = int(ws.y)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 9.0
	player.add_child(camera)
	camera.make_current()

	var cursor := CursorHighlight.new()
	cursor.game = self
	add_child(cursor)

	hud = HUD.new()
	hud.game = self
	add_child(hud)

	overlay = CanvasLayer.new()
	overlay.layer = 20
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(overlay)
	overlay_root = Control.new()
	overlay_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay_root.theme = UIKit.theme
	overlay.add_child(overlay_root)

	# starting loadout
	_recompute()
	player.hp = S.max_hp
	player.revives = S.revive
	rerolls_left = S.rerolls
	var start_level := (2 if S.veteran else 1) + S.start_level
	for id in Meta.loadout:
		_add_item(id, start_level)
	if weapons.is_empty():
		_add_item("blaster", start_level)
	player.fuel = player.max_fuel
	xp_next = DB.xp_to_next(level)

	Meta.stats.runs += 1
	Sfx.music(stage.music)
	get_node("Loading").queue_free()
	UIKit.fade_in(self, 0.6)
	endless = Meta.endless_mode and Meta.endless_unlocked()
	if endless:
		banner(String(stage.name).to_upper(), UIKit.C_ACCENT, "ENDLESS MODE - TAB CHANGES GAME SPEED")
	else:
		banner(String(stage.name).to_upper(), UIKit.C_ACCENT, "SURVIVE UNTIL THE BOSS ARRIVES")


# ================================================================== main loop
func _physics_process(delta: float) -> void:
	if player == null or run_over:
		return
	_rebuild_grid()
	if not tutorial_active():
		# the run (timer, waves, events) only starts once the tutorial is done
		time += delta
		_spawning(delta)
		_events()
	if pending_levels > 0 and not modal_open:
		_open_level_up()


func _process(delta: float) -> void:
	if camera == null:
		return
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 12.0)
		var amt := _shake if Meta.settings.shake else 0.0
		camera.offset = Vector2(randf_range(-amt, amt), randf_range(-amt, amt)).round()
	else:
		camera.offset = Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not run_over and player != null:
		if not modal_open:
			get_viewport().set_input_as_handled()
			open_pause()
	elif not modal_open and player != null and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		get_viewport().set_input_as_handled()
		open_run_gear()
	elif endless and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_TAB:
		get_viewport().set_input_as_handled()
		cycle_speed()
	elif not modal_open and player != null and ((event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_Q) 			or (event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN])):
		toggle_build_mode()


## Q / mouse wheel: switch what right mouse builds.
func toggle_build_mode() -> void:
	build_mode = "platform" if build_mode == "block" else "block"
	Sfx.play("click", -4.0, 0.0, 0.0)
	fx.text(player.global_position + Vector2(0, -22), "PLATFORMS" if build_mode == "platform" else "BLOCKS", UIKit.C_ACCENT_2, 8)
	tutorial_event("mode_" + build_mode)


## The soft block this stage builds with.
func stage_block() -> int:
	match stage.gen:
		"caverns":
			return DB.T_MUD
		"molten":
			return DB.T_ASH
	return DB.T_DIRT


# ================================================================== game speed (endless only)
func available_speeds() -> Array:
	if not endless:
		return [1]
	if Meta.endless_x4.get(str(stage_index), false):
		return [1, 2, 4]
	return [1, 2]


func cycle_speed() -> void:
	var opts := available_speeds()
	var i := opts.find(speed)
	set_speed(opts[(i + 1) % opts.size()])
	Sfx.play("click", -2.0, 0.0, 0.0)


## Runs the whole simulation faster. Physics ticks scale too so movement stays as precise.
func set_speed(s: int) -> void:
	speed = s
	Engine.time_scale = s
	Engine.physics_ticks_per_second = 60 * s
	Engine.max_physics_steps_per_frame = 8 * s


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8


func tutorial_active() -> bool:
	return tutorial != null and is_instance_valid(tutorial) and tutorial.active()


func tutorial_event(e: String) -> void:
	if tutorial_active():
		tutorial.event(e)


## Called when the tutorial ends (finished or skipped): the real run starts now.
func start_run_after_tutorial() -> void:
	time = 0.0
	_spawn_acc = 0.0
	for e in enemies.duplicate():
		kill_enemy(e, false)
	banner("THE SWARM AWAKENS!", UIKit.C_BAD, "SURVIVE UNTIL THE BOSS ARRIVES")
	Sfx.play("warning", -2.0, 0.0)


func ui_blocking() -> bool:
	return modal_open or get_tree().paused


# ================================================================== stats & items
func _recompute() -> void:
	S.compute(passives)
	S.max_hp += passives_bonus_hp
	if player:
		player.apply_stats()


func _add_item(id: String, lvl := 1) -> void:
	var item: Dictionary = DB.ITEMS[id]
	if item.type == "weapon":
		if weapons.has(id):
			weapons[id].set_level(mini(lvl, item.max))
			return
		var w := Weapon.new()
		w.game = self
		w.id = id
		add_child(w)
		w.set_level(mini(lvl, item.max))
		weapons[id] = w
	else:
		passives[id] = mini(lvl, item.max)
		_recompute()
		for wid in weapons:
			if wid == "orbit_drills":
				weapons[wid]._rebuild_drills()


func item_level(id: String) -> int:
	if weapons.has(id):
		return weapons[id].level
	return int(passives.get(id, 0))


func upgrade_item(id: String) -> void:
	_add_item(id, item_level(id) + 1)


func level_up_options(count: int) -> Array:
	var pool := []
	for id in Meta.unlocked_items():
		var item: Dictionary = DB.ITEMS[id]
		var lvl := item_level(id)
		if lvl >= int(item.max):
			continue
		if lvl == 0:
			if item.type == "weapon" and weapons.size() >= DB.MAX_WEAPONS:
				continue
			if item.type == "passive" and passives.size() >= DB.MAX_PASSIVES:
				continue
		# owned items are a bit more likely, like the classic formula
		var weight := 3 if lvl > 0 else 2
		for k in weight:
			pool.append(id)
	pool.shuffle()
	var out := []
	for id in pool:
		if not id in out:
			out.append(id)
		if out.size() >= count:
			break
	return out


# ================================================================== xp / gold
func add_xp(amount: int) -> void:
	xp += int(round(amount * S.xp))
	while xp >= xp_next:
		xp -= xp_next
		level += 1
		xp_next = DB.xp_to_next(level)
		pending_levels += 1
		Sfx.play("level_up", -2.0, 0.0)
		_level_up_burst()


func _level_up_burst() -> void:
	var ring := Effect.new()
	ring.kind = "ring"
	ring.radius = 46.0
	ring.life = 0.45
	ring.color = UIKit.C_ACCENT
	ring.follow = player
	proj_root.add_child(ring)
	fx.text(player.global_position + Vector2(0, -22), "LEVEL UP!", UIKit.C_ACCENT, 8)
	fx.burst(player.global_position, UIKit.C_ACCENT, 16, 90.0, 0.6, 40.0)


func add_gold(amount: int, from_ore := false) -> void:
	var g := int(round(amount * S.gold * float(stage.gold_mult) * (S.ore if from_ore else 1.0)))
	g = maxi(1, g)
	gold_run += g
	if from_ore:
		gold_ore += g


func _on_tile_broken(cell: Vector2i, t: int, by_player: bool) -> void:
	var pos := world.cell_center(cell)
	if DB.TILES.has(t):
		var td: Dictionary = DB.TILES[t]
		fx.burst(pos, td.color, 6, 50.0, 0.4)
		var g := int(td.gold)
		if g > 0:
			pickups.spawn(Pickups.NUGGET, pos, g, td.get("ore", td.color), 40.0)
	if t == DB.T_PLATFORM:
		wood = mini(wood + 1, WOOD_CAP)
	elif DB.TILES.has(t) and DB.TILES[t].has("wood"):
		var gain: int = DB.TILES[t].wood
		wood = mini(wood + gain, WOOD_CAP)
		fx.text(pos + Vector2(0, -6), "+%d WOOD" % gain, UIKit.C_GOOD, 8)
	else:
		blocks = mini(blocks + 1, 999)
	blocks_dug += 1
	if by_player:
		Sfx.play("block_break", -8.0, 0.15, 0.05)


# ================================================================== enemies
func _on_tree_chopped(base: Vector2i, amount: int) -> void:
	wood = mini(wood + amount, WOOD_CAP)
	var pos := world.cell_center(base) + Vector2(0, -12)
	fx.burst(pos, Color("8a5a30"), 14, 70.0, 0.6)
	fx.text(pos, "+%d WOOD" % amount, UIKit.C_GOOD, 8)
	Sfx.play("block_break", -2.0, 0.1, 0.0)
	tutorial_event("chopped")


func _rebuild_grid() -> void:
	grid.clear()
	_sep_cache.clear()
	var i := 0
	while i < enemies.size():
		var e := enemies[i]
		if not is_instance_valid(e) or e.dead:
			enemies.remove_at(i)
			continue
		var c := Vector2i(floori(e.global_position.x / GRID), floori(e.global_position.y / GRID))
		if grid.has(c):
			grid[c].append(e)
		else:
			grid[c] = [e]
		i += 1


func query_enemies(pos: Vector2, r: float) -> Array:
	var out := []
	var c0 := Vector2i(floori((pos.x - r - 20.0) / GRID), floori((pos.y - r - 20.0) / GRID))
	var c1 := Vector2i(floori((pos.x + r + 20.0) / GRID), floori((pos.y + r + 20.0) / GRID))
	for cy in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var arr = grid.get(Vector2i(cx, cy))
			if arr == null:
				continue
			for e in arr:
				if is_instance_valid(e) and not e.dead and e.global_position.distance_to(pos) <= r + e.radius:
					out.append(e)
	return out


func nearest_enemies(pos: Vector2, n: int, max_dist: float) -> Array:
	var found := query_enemies(pos, max_dist)
	found.sort_custom(func(a, b): return a.global_position.distance_squared_to(pos) < b.global_position.distance_squared_to(pos))
	return found.slice(0, n)


func random_enemies(pos: Vector2, max_dist: float, n: int) -> Array:
	var found := query_enemies(pos, max_dist)
	found.shuffle()
	return found.slice(0, n)


## Small push away from neighbours so swarms spread out.
func separation(e: Enemy) -> Vector2:
	var c := Vector2i(floori(e.global_position.x / GRID), floori(e.global_position.y / GRID))
	var arr = grid.get(c)
	if arr == null:
		return Vector2.ZERO
	var push := Vector2.ZERO
	var checked := 0
	for o in arr:
		if o == e:
			continue
		var d: Vector2 = e.global_position - o.global_position
		var l := d.length()
		var min_d: float = e.radius + o.radius
		if l < min_d and l > 0.01:
			push += d / l * (1.0 - l / min_d)
		checked += 1
		if checked > 8:
			break
	return push


func spawn_enemy(type: String, pos: Vector2, elite := false) -> Enemy:
	var e := Enemy.new()
	e.game = self
	var t := minf(time, SCALE_TIME_CAP)
	var t_scale := 1.0 + t / 60.0 * 0.3
	e.setup(type, float(stage.hp_mult) * t_scale, 1.0 + t / 60.0 * 0.06, elite)
	e.global_position = pos
	enemy_root.add_child(e)
	enemies.append(e)
	return e


func damage_enemy(e: Enemy, amount: float, source: String, knock: Vector2) -> void:
	if e == null or e.dead:
		return
	var crit := randf() < S.crit
	var dmg := amount * (S.crit_dmg if crit else 1.0) * randf_range(0.9, 1.1)
	if e.is_boss:
		dmg *= 1.0 + S.boss_dmg
	dmg_by_source[source] = float(dmg_by_source.get(source, 0.0)) + minf(dmg, e.hp)
	var died := e.take_damage(dmg, knock)
	fx.text(e.global_position + Vector2(0, -e.radius - 4), str(int(round(dmg))), Color(1, 0.85, 0.3) if crit else Color.WHITE)
	Sfx.play("hit", -14.0, 0.2, 0.05)
	if died:
		kill_enemy(e, true)


func kill_enemy(e: Enemy, give_rewards: bool) -> void:
	if e.dead:
		return
	e.dead = true
	var pos := e.global_position
	if give_rewards:
		kills += 1
		var col := _enemy_color(e)
		fx.burst(pos, col, 10 if not e.elite else 30, 70.0, 0.5)
		Sfx.play("enemy_die", -10.0, 0.2, 0.04)
		if S.heal_kill > 0.0 and not player.dead:
			player.hp = minf(player.max_hp, player.hp + S.heal_kill)
		if e.is_boss:
			_boss_killed(e as Boss)
		else:
			pickups.spawn(Pickups.XP, pos, e.xp)
			if randf() < (0.18 if not e.elite else 1.0):
				for k in (1 if not e.elite else 8):
					pickups.spawn(Pickups.COIN, pos, 1 + int(time / 60.0), Color.WHITE, 60.0)
			var r := randf()
			if r < 0.008:
				pickups.spawn(Pickups.HEART, pos)
			elif r < 0.010:
				pickups.spawn(Pickups.MAGNET, pos)
			elif r < 0.011:
				pickups.spawn(Pickups.DYNAMITE, pos)
			if e.elite:
				pickups.spawn(Pickups.CHEST, pos, 1)
				banner("TREASURE DROPPED!", UIKit.C_ACCENT)
			var split = e.data.get("split", "")
			if split != "":
				for k in 2:
					spawn_enemy(split, pos + Vector2(k * 6 - 3, -4))
	enemies.erase(e)
	e.queue_free()


func _enemy_color(e: Enemy) -> Color:
	match e.data.get("sprite", ""):
		"slime": return Color("4cc49a")
		"magma_slime": return Color("e8582a")
		"bat": return Color("2f8fa0")
		"eye": return Color("4ac8e8")
		"spitter": return Color("8ac040")
		"sporeling": return Color("e070b0")
		"shroom": return Color("5a8ae0")
		"imp": return Color("ffa030")
		"ghoul": return Color("88b070")
		"burrower": return Color("8a5a3a")
	return Color(0.9, 0.9, 0.9)


func relocate_enemy(e: Enemy) -> void:
	var pos = _spawn_position(e.is_ground)
	if pos == null:
		return
	e.global_position = pos
	e.velocity = Vector2.ZERO


func spawn_enemy_bullet(pos: Vector2, vel: Vector2, dmg: float, sprite_name: String) -> void:
	var b := EnemyBullet.new()
	b.game = self
	b.texture = DB.sprite(sprite_name)
	b.global_position = pos
	b.vel = vel
	b.damage = dmg
	b.radius = 4.0 if sprite_name == "rock" else 3.0
	proj_root.add_child(b)


func make_projectile(kind: String, sprite_name: String, pos: Vector2, source: String) -> Projectile:
	var p := Projectile.new()
	p.game = self
	p.kind = kind
	p.source = source
	p.texture = DB.sprite(sprite_name)
	p.global_position = pos
	proj_root.add_child(p)
	return p


func spawn_explosion(pos: Vector2, r: float) -> void:
	var s := Sprite2D.new()
	s.texture = DB.sprite("explosion")
	s.hframes = 5
	s.global_position = pos
	s.scale = Vector2.ONE * clampf(r / 16.0, 1.0, 3.0)
	s.z_index = 9
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	s.material = m
	proj_root.add_child(s)
	var tw := s.create_tween()
	tw.tween_property(s, "frame", 4, 0.35)
	tw.tween_callback(s.queue_free)
	fx.burst(pos, Color(1, 0.6, 0.2), 14, 110.0, 0.5)
	shake(2.5)
	Sfx.play("explosion", -8.0, 0.1, 0.06)


func spawn_lightning(a: Vector2, b: Vector2) -> void:
	var fxn := Effect.new()
	fxn.kind = "lightning"
	fxn.life = 0.18
	fxn.color = Color(0.5, 0.7, 1.0)
	var pts := PackedVector2Array()
	var steps := maxi(3, int(a.distance_to(b) / 12.0))
	for i in steps + 1:
		var t := float(i) / steps
		var p := a.lerp(b, t)
		if i > 0 and i < steps:
			p += (b - a).normalized().orthogonal() * randf_range(-6, 6)
		pts.append(p)
	fxn.points = pts
	proj_root.add_child(fxn)


func pulse_knockback(pos: Vector2, r: float, force: float) -> void:
	for e in query_enemies(pos, r):
		damage_enemy(e, 20.0, "second_wind", (e.global_position - pos).normalized() * force)
	var fxn := Effect.new()
	fxn.kind = "ring"
	fxn.radius = r
	fxn.life = 0.5
	fxn.color = UIKit.C_GOOD
	fxn.global_position = pos
	proj_root.add_child(fxn)


func screen_clear() -> void:
	var view := _view_rect().grow(20)
	for e in enemies.duplicate():
		if view.has_point(e.global_position) and not e.is_boss:
			damage_enemy(e, 99999.0, "dynamite", Vector2.ZERO)
		elif e.is_boss:
			damage_enemy(e, e.max_hp * 0.05, "dynamite", Vector2.ZERO)
	Sfx.play("explosion", 0.0)
	shake(8.0)
	for k in 8:
		spawn_explosion(player.global_position + Vector2(randf_range(-200, 200), randf_range(-100, 100)), 20.0)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


# ================================================================== spawning
func _view_rect() -> Rect2:
	var vs := get_viewport_rect().size
	var c := camera.get_screen_center_position()
	return Rect2(c - vs / 2.0, vs)


func _spawn_position(ground: bool) -> Variant:
	var view := _view_rect()
	var ws := world.world_size()
	for attempt in 8:
		if ground:
			_relocate_side = -_relocate_side
			var side := _relocate_side if randf() < 0.7 else -_relocate_side
			var x := player.global_position.x + side * (view.size.x / 2.0 + randf_range(12, 70))
			if x < 24 or x > ws.x - 24:
				x = player.global_position.x - side * (view.size.x / 2.0 + randf_range(12, 70))
			var cx := floori(x / World.TS)
			var spot = world.find_ground_spot(cx, world.to_cell(player.global_position).y, 26)
			if spot != null:
				return spot
		else:
			var a := randf() * TAU
			var d := view.size.length() / 2.0 + randf_range(10, 50)
			var p := player.global_position + Vector2(cos(a), sin(a) * 0.75) * d
			p.x = clampf(p.x, 8, ws.x - 8)
			p.y = clampf(p.y, -150 if stage.gen == "surface" else 24, ws.y - 24)
			if not view.has_point(p):
				return p
	return null


func _pick_enemy_type() -> String:
	var total := 0.0
	var opts := []
	for s in stage.spawns:
		if time >= float(s.from) and time <= float(s.to):
			opts.append(s)
			total += float(s.w)
	var r := randf() * total
	for s in opts:
		r -= float(s.w)
		if r <= 0.0:
			return s.enemy
	return opts[0].enemy if opts.size() > 0 else "slime"


func _spawn_one(type: String, elite := false) -> Enemy:
	var ground: bool = DB.ENEMIES[type].move in ["hopper", "walker"]
	var pos = _spawn_position(ground)
	if pos == null and ground:
		# no floor nearby (deep in a tunnel?) - fall back to a flyer
		type = "bat"
		pos = _spawn_position(false)
	if pos == null:
		return null
	return spawn_enemy(type, pos, elite)


func _spawning(delta: float) -> void:
	if boss_spawned:
		# light pressure during boss waves, a bit more each wave
		_spawn_acc += delta * (0.8 + 0.15 * mini(wave, 10))
	else:
		var rate := (0.9 + minf(time, SCALE_TIME_CAP) / 60.0 * 0.7) * float(stage.rate_mult)
		_spawn_acc += delta * rate
	while _spawn_acc >= 1.0:
		_spawn_acc -= 1.0
		if enemies.size() < MAX_ENEMIES:
			_spawn_one(_pick_enemy_type())


func _events() -> void:
	if not boss_spawned and time >= DB.RUN_LENGTH:
		_spawn_boss()
	if _event_i >= DB.EVENTS.size():
		return
	var ev: Dictionary = DB.EVENTS[_event_i]
	if time < float(ev.t):
		return
	_event_i += 1
	match ev.type:
		"swarm":
			banner("SWARM INCOMING!", UIKit.C_BAD)
			Sfx.play("warning", -4.0)
			var flyer := "bat"
			for s in stage.spawns:
				if DB.ENEMIES[s.enemy].move in ["wave", "kamikaze"]:
					flyer = s.enemy
					break
			var n := int(ev.count)
			for k in n:
				var a := TAU * k / n
				var p := player.global_position + Vector2(cos(a) * 230.0, sin(a) * 150.0)
				spawn_enemy(flyer, p)
		"rush":
			banner("HORDE RUSH!", UIKit.C_BAD)
			Sfx.play("warning", -4.0)
			for k in int(ev.count):
				var tp := _pick_enemy_type()
				_spawn_one(tp)
		"elite":
			banner("AN ELITE APPROACHES", UIKit.C_ACCENT)
			Sfx.play("warning", -4.0)
			var tp := _pick_enemy_type()
			_spawn_one(tp, true)


func _spawn_boss() -> void:
	boss_spawned = true
	Sfx.music("music_boss")
	_start_wave(1)


## Boss wave w spawns 1, 2, 4, 8... bosses (capped at 16). Health and damage rise quickly at
## first, then +5% per wave keeps every new wave harder than the last.
func _start_wave(w: int) -> void:
	if run_over:
		return
	wave = w
	wave_count = mini(int(pow(2, w - 1)), MAX_WAVE_BOSSES)
	var d := 1.0 - exp(-float(w - 1) / 5.0)
	var player_power := maxf(1.0, 1.0 + (level - 10) * 0.03)
	# each wave adds a growing % of health and damage (compounding), see wave_step_percent().
	# Each boss in a big wave keeps full health (area damage would make the boss count alone too easy).
	var wave_growth := wave_growth_mult(w)
	var hp_mult := float(stage.hp_mult) * player_power * (1.0 + 9.0 * d) * wave_growth
	var dmg_mult := (1.0 + 1.5 * d) * wave_growth
	# more bosses = each one attacks a bit less often, so bullet density stays readable
	var aggression := (1.0 + 0.6 * d) / maxf(1.0, sqrt(wave_count / 4.0))
	var bid: String = stage.boss
	wave_bosses.clear()
	for i in wave_count:
		var b := Boss.new()
		b.game = self
		b.setup_boss(bid, hp_mult)
		b.dmg *= dmg_mult
		b.aggression = aggression
		# bosses enter from above the top of the screen, spread out in a row, then dive in
		var view := _view_rect()
		var spacing := minf(64.0, (view.size.x - 40.0) / maxf(1.0, wave_count - 1))
		var off := (i - (wave_count - 1) / 2.0) * spacing
		var ws := world.world_size()
		b.global_position = Vector2(clampf(player.global_position.x + off, 20.0, ws.x - 20.0),
			view.position.y - 40.0 - (i % 3) * 18.0)
		if wave_count > 1:
			b.hover_offset = Vector2(off * 0.8, -float(i % 2) * 24.0)
		enemy_root.add_child(b)
		enemies.append(b)
		wave_bosses.append(b)
	boss = wave_bosses[0]
	var title := String(DB.BOSSES[bid].name).to_upper()
	if wave_count > 1:
		title += " x%d" % wave_count
	banner(title, UIKit.C_BAD, ("WAVE %d" % w) if endless else "BEAT THE BOSS!")
	Sfx.play("boss_roar", 0.0, 0.0)
	shake(6.0)


## Extra health/damage % a boss wave adds on top of the previous one:
## +0.5% per wave up to 5% at wave 11, then 6% at 12, 7% at 13, and +0.5% per wave after that.
static func wave_step_percent(w: int) -> float:
	if w <= 1:
		return 0.0
	if w <= 11:
		return 0.5 * (w - 1)
	if w == 12:
		return 6.0
	return 7.0 + (w - 13) * 0.5


## Compounded multiplier of all wave steps up to wave w.
static func wave_growth_mult(w: int) -> float:
	var m := 1.0
	for k in range(2, w + 1):
		m *= 1.0 + wave_step_percent(k) / 100.0
	return m


func _boss_killed(e: Boss) -> void:
	shake(8.0)
	for k in 4:
		spawn_explosion(e.global_position + Vector2(randf_range(-20, 20), randf_range(-20, 20)), 24.0)
	var coins := maxi(6, int(30.0 / sqrt(float(wave_count))))
	for k in coins:
		pickups.spawn(Pickups.COIN, e.global_position, 3 + stage_index * 2 + wave, Color.WHITE, 120.0)
	wave_bosses.erase(e)
	if boss == e:
		boss = wave_bosses[0] if not wave_bosses.is_empty() else null
	if wave_bosses.is_empty():
		_loot_beacon(e.global_position)
		_wave_cleared()


## The last boss of a wave (or of the stage) leaves a beam of light where its loot dropped.
func _loot_beacon(pos: Vector2) -> void:
	var beam := Effect.new()
	beam.kind = "beam"
	beam.life = 3.5
	beam.color = Color(1.0, 0.8, 0.3)
	beam.global_position = pos
	proj_root.add_child(beam)
	fx.burst(pos, Color(1.0, 0.85, 0.35), 40, 120.0, 1.2, -20.0)
	fx.text(pos + Vector2(0, -20), "LOOT!", UIKit.C_ACCENT, 16)
	Sfx.play("chest", 0.0, 0.0)


func _wave_cleared() -> void:
	waves_cleared = wave
	pickups.vacuum()
	add_gold(int(100.0 * wave * (1 + stage_index)))
	if endless:
		var key := str(stage_index)
		if wave > int(Meta.endless_best.get(key, 0)):
			Meta.endless_best[key] = wave
		var unlocked_x4 := false
		if wave_count >= 8 and not Meta.endless_x4.get(key, false):
			Meta.endless_x4[key] = true
			unlocked_x4 = true
		Meta.save_game()
		banner("WAVE %d CLEARED!" % wave, UIKit.C_GOOD, "QUAD SPEED UNLOCKED - PRESS TAB" if unlocked_x4 else "BOSS LOOT!")
		await get_tree().create_timer(1.5, false).timeout
		await open_loot(wave)
		await get_tree().create_timer(2.0, false).timeout
		_start_wave(wave + 1)
	else:
		banner("VICTORY!", UIKit.C_GOOD, String(DB.BOSSES[stage.boss].name).to_upper() + " DEFEATED")
		for o in enemies.duplicate():
			kill_enemy(o, false)
		await get_tree().create_timer(2.0, false).timeout
		await open_loot(wave)
		end_run(true)


## Pick one of three gear drops from this stage's boss (one of each item type it drops).
## Returns once the choice is made.
func open_loot(from_wave: int) -> void:
	while modal_open and not run_over:
		await get_tree().process_frame
	if run_over:
		return
	var opts := []
	for t in Gear.STAGE_TYPES[stage_index]:
		opts.append(Gear.roll_item(stage_index, from_wave, t))
	opts.shuffle()
	Sfx.play("chest", 0.0, 0.0)
	modal_open = true
	get_tree().paused = true
	var p := LootPanel.new()
	p.game = self
	p.options = opts
	overlay_root.add_child(p)
	await p.closed
	modal_open = false
	get_tree().paused = false


## Adds a gear drop to the stash (equipping it if better) and applies it to this run right away.
func take_loot(item: Dictionary, wear := false) -> bool:
	var equipped := Gear.add_item(item)
	if wear and not equipped:
		Gear.equip(int(item.uid))
		equipped = true
	loot_gained.append({"item": item, "equipped": equipped})
	if equipped:
		_recompute()
	return equipped


# ================================================================== UI hooks
func banner(text: String, color := Color.WHITE, sub := "") -> void:
	if hud:
		hud.banner(text, color, sub)


## Level-up picks offered once every item is maxed.
const FALLBACKS := ["maxhp", "heal", "gold"]


## [icon, title, description] for a FALLBACKS pick.
static func fallback_info(kind: String) -> Array:
	match kind:
		"maxhp":
			return ["vitality", "Vital Spark", "+15 max health (this run)."]
		"heal":
			return ["regen_moss", "Field Rations", "Restore 30 health."]
	return ["gold", "Gold Pouch", "+30 gold."]


func apply_fallback(kind: String) -> void:
	match kind:
		"maxhp":
			passives_bonus_hp += 15.0
			_recompute()
		"heal":
			player.heal(30.0)
		"gold":
			add_gold(30)


func _open_level_up() -> void:
	pending_levels -= 1
	var opts := level_up_options(S.choices)
	# everything maxed and a pick is remembered: take it without stopping the game
	if opts.is_empty() and auto_pick in FALLBACKS:
		apply_fallback(auto_pick)
		var info: Array = fallback_info(auto_pick)
		hud.banner("LEVEL %d: %s" % [level, String(info[1]).to_upper()], UIKit.C_GOOD, String(info[2]).to_upper())
		Sfx.play("buy", -8.0)
		return
	modal_open = true
	get_tree().paused = true
	var p := LevelUpPanel.new()
	p.game = self
	p.options = opts
	overlay_root.add_child(p)
	p.closed.connect(func():
		modal_open = false
		get_tree().paused = false
	)


func open_chest(_tier: int) -> void:
	# a modal is already showing (e.g. level-up): try again next frame
	if modal_open:
		await get_tree().process_frame
		open_chest(_tier)
		return
	Sfx.play("chest", 0.0, 0.0)
	modal_open = true
	get_tree().paused = true
	var p := ChestPanel.new()
	p.game = self
	p.options = chest_options()
	p.jackpot = randf() < 0.1 + S.crit * 0.5
	overlay_root.add_child(p)
	p.closed.connect(func():
		modal_open = false
		get_tree().paused = false
	)


## Three distinct chest rewards: mostly upgrades for items you own, sometimes a brand-new item,
## padded with heal / gold / reroll when the build has little left to upgrade.
func chest_options() -> Array:
	var owned := []
	for id in weapons.keys() + passives.keys():
		if item_level(id) < int(DB.ITEMS[id].max):
			owned.append(id)
	owned.shuffle()
	var fresh := []
	for id in Meta.unlocked_items():
		var item: Dictionary = DB.ITEMS[id]
		if item_level(id) > 0:
			continue
		if item.type == "weapon" and weapons.size() >= DB.MAX_WEAPONS:
			continue
		if item.type == "passive" and passives.size() >= DB.MAX_PASSIVES:
			continue
		fresh.append(id)
	fresh.shuffle()
	var out := []
	for id in owned.slice(0, 2):
		out.append({"kind": "upgrade", "id": id})
	if not fresh.is_empty():
		out.append({"kind": "new", "id": fresh[0]})
	for id in owned.slice(2):
		if out.size() >= 3:
			break
		out.append({"kind": "upgrade", "id": id})
	var extras := [
		{"kind": "heal"},
		{"kind": "gold", "amount": 50 + stage_index * 40 + int(time / 60.0) * 10},
		{"kind": "reroll"},
	]
	extras.shuffle()
	while out.size() < 3:
		out.append(extras.pop_back())
	return out.slice(0, 3)


func apply_chest_choice(opt: Dictionary, jackpot: bool) -> void:
	var times := 2 if jackpot else 1
	match opt.kind:
		"upgrade", "new":
			for k in times:
				if item_level(opt.id) < int(DB.ITEMS[opt.id].max):
					upgrade_item(opt.id)
		"heal":
			if jackpot:
				passives_bonus_hp += 20.0
				_recompute()
			player.heal(player.max_hp)
		"gold":
			add_gold(int(opt.amount) * times)
		"reroll":
			rerolls_left += times


## E during a run: swap in gear that dropped this run.
func open_run_gear() -> void:
	modal_open = true
	get_tree().paused = true
	var p := RunGearPanel.new()
	p.game = self
	overlay_root.add_child(p)
	p.closed.connect(func():
		modal_open = false
		get_tree().paused = false
	)
	Sfx.play("click", -2.0, 0.0, 0.0)


func open_pause() -> void:
	modal_open = true
	get_tree().paused = true
	var p := PauseMenu.new()
	p.game = self
	overlay_root.add_child(p)
	p.closed.connect(func():
		modal_open = false
		get_tree().paused = false
	)


func on_player_died() -> void:
	if run_over:
		return
	Sfx.play("game_over", 0.0, 0.0)
	Sfx.stop_music()
	fx.burst(player.global_position, Color(1, 0.5, 0.2), 40, 120.0, 1.0)
	player.sprite.visible = false
	# falling during the boss fight still earns one random piece of gear (no choice)
	if boss_spawned:
		take_loot(Gear.roll_item(stage_index, maxi(1, wave)))
	set_speed(1)
	Engine.time_scale = 0.35
	await get_tree().create_timer(0.8).timeout
	set_speed(1)
	end_run(false)


func end_run(victory: bool, abandoned := false) -> void:
	if run_over:
		return
	run_over = true
	set_speed(1)
	get_tree().paused = false
	modal_open = true
	var time_bonus := int(time / 60.0 * 20.0 * float(stage.gold_mult))
	var clear_bonus := (400 + 400 * stage_index) if victory else 0
	var total := gold_run + time_bonus + clear_bonus
	Meta.add_gold(total)
	Meta.stats.kills += kills
	Meta.stats.blocks_dug += blocks_dug
	if victory:
		Meta.stats.wins += 1
		if not stage_index in Meta.stages_cleared:
			Meta.stages_cleared.append(stage_index)
	elif not abandoned:
		Meta.stats.deaths += 1
	var key := str(stage_index)
	if time > float(Meta.best_times.get(key, 0.0)):
		Meta.best_times[key] = time
	Meta.save_game()
	Meta.last_run = {
		"victory": victory, "abandoned": abandoned, "stage": stage_index, "time": time, "level": level,
		"kills": kills, "blocks": blocks_dug, "gold_run": gold_run, "gold_ore": gold_ore,
		"time_bonus": time_bonus, "clear_bonus": clear_bonus, "total": total,
		"damage": dmg_by_source.duplicate(), "weapons": weapons.keys(), "passives": passives.duplicate(),
		"taken": dmg_taken.duplicate(), "endless": endless, "wave": wave, "waves_cleared": waves_cleared, "loot": loot_gained.duplicate(),
	}
	if victory:
		Sfx.stop_music()
		Sfx.play("victory", 0.0, 0.0)
	get_tree().paused = true
	var p := ResultsPanel.new()
	overlay_root.add_child(p)
