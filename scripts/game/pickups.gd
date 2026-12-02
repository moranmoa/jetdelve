class_name Pickups
extends Node2D
## All collectibles (xp shards, coins, ore nuggets, hearts, magnets, dynamite, chests) in one node.

enum { XP, COIN, NUGGET, HEART, MAGNET, DYNAMITE, CHEST }

const MAX_XP := 320
const SURFACE_SPEED := 22.0  # how fast buried pickups float out of the ground
const SEARCH_RADIUS := 8  # tiles searched for the nearest open space

var items: Array = []  # dict: kind, pos, vel, value, t, pull, color
var tex := {}
var game: Game


func _ready() -> void:
	z_index = 5
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m
	for n in ["gem_s", "gem_m", "gem_l", "coin", "nugget", "heart", "magnet", "dynamite", "chest"]:
		tex[n] = DB.sprite(n)


func spawn(kind: int, pos: Vector2, value := 1, color := Color.WHITE, burst := 0.0) -> void:
	var vel := Vector2.ZERO
	if burst > 0.0:
		vel = Vector2.from_angle(randf() * TAU) * burst * randf_range(0.5, 1.0)
	items.append({"kind": kind, "pos": pos, "vel": vel, "value": value, "t": randf() * 6.0, "pull": false, "color": color})
	if kind == XP:
		_merge_xp()


func _merge_xp() -> void:
	var count := 0
	for it in items:
		if it.kind == XP:
			count += 1
	if count <= MAX_XP:
		return
	# fold the 40 oldest far-away shards into one big shard
	var total := 0
	var removed := 0
	var keep: Array = []
	var anchor := Vector2.ZERO
	for it in items:
		if it.kind == XP and removed < 40 and not it.pull:
			total += int(it.value)
			anchor = it.pos
			removed += 1
		else:
			keep.append(it)
	items = keep
	if total > 0:
		items.append({"kind": XP, "pos": anchor, "vel": Vector2.ZERO, "value": total, "t": 0.0, "pull": false, "color": Color.WHITE})


func vacuum() -> void:
	for it in items:
		if it.kind == XP or it.kind == COIN or it.kind == NUGGET:
			it.pull = true


func _physics_process(delta: float) -> void:
	if game == null or game.player == null:
		return
	var pp: Vector2 = game.player.global_position
	var magnet: float = game.S.magnet
	var i := 0
	while i < items.size():
		var it: Dictionary = items[i]
		it.t += delta
		var to: Vector2 = pp - it.pos
		var d := to.length()
		if it.kind == CHEST:
			if game.world.is_solid_at(it.pos):
				_surface(it, delta)
			else:
				# chests fall to the ground
				it.erase("dig_to")
				var below: Vector2 = it.pos + Vector2(0, 6)
				if not game.world.is_solid_at(below):
					it.vel.y = min(it.vel.y + 300.0 * delta, 200.0)
				else:
					it.vel.y = 0.0
				it.pos += it.vel * delta
			if d < 14.0:
				items.remove_at(i)
				game.open_chest(it.value)
				continue
			i += 1
			continue
		if not it.pull and (d < magnet or (it.kind != XP and d < 18.0)):
			it.pull = true
		if it.pull:
			it["pull_t"] = it.get("pull_t", 0.0) + delta
			var spd: float = 60.0 + min(float(it.pull_t) * 400.0, 360.0)
			it.vel = it.vel.lerp(to.normalized() * spd, min(1.0, 10.0 * delta))
			if d < 8.0:
				items.remove_at(i)
				_collect(it)
				continue
		elif game.world.is_solid_at(it.pos):
			_surface(it, delta)
			i += 1
			continue
		else:
			it.erase("dig_to")
			it.vel *= pow(0.02, delta)
		it.pos += it.vel * delta
		i += 1
	queue_redraw()


## Slowly moves a pickup stuck inside terrain to the nearest open cell (a cave or tunnel next to it),
## or straight up when there is no open space nearby.
func _surface(it: Dictionary, delta: float) -> void:
	it.vel = Vector2.ZERO
	var target = it.get("dig_to")
	if target == null or game.world.is_solid_at(target):
		target = game.world.find_open_spot(it.pos, SEARCH_RADIUS)
		if target == null:
			target = it.pos + Vector2(0, -World.TS)
		it["dig_to"] = target
	it.pos = it.pos.move_toward(target, SURFACE_SPEED * delta)
	if it.pos.distance_to(target) < 0.5:
		it.erase("dig_to")


func _collect(it: Dictionary) -> void:
	match it.kind:
		XP:
			game.add_xp(int(it.value))
			Sfx.play("xp", -10.0, 0.15, 0.04)
		COIN, NUGGET:
			game.add_gold(int(it.value), it.kind == NUGGET)
			Sfx.play("coin", -12.0, 0.1, 0.05)
		HEART:
			game.player.heal(30.0)
			Sfx.play("heal", -4.0)
		MAGNET:
			vacuum()
			Sfx.play("pulse", -6.0)
		DYNAMITE:
			game.screen_clear()


func _draw() -> void:
	for it in items:
		var p: Vector2 = it.pos
		var bob := roundf(sin(float(it.t) * 4.0))
		match it.kind:
			XP:
				var v: int = it.value
				var t: Texture2D = tex.gem_s if v < 3 else (tex.gem_m if v < 12 else tex.gem_l)
				draw_texture(t, (p - t.get_size() / 2.0 + Vector2(0, bob)).round())
			COIN:
				var f := int(it.t * 8.0) % 4
				draw_texture_rect_region(tex.coin, Rect2((p - Vector2(4, 4) + Vector2(0, bob)).round(), Vector2(8, 8)), Rect2(f * 8, 0, 8, 8))
			NUGGET:
				draw_texture(tex.nugget, (p - Vector2(3.5, 3.5) + Vector2(0, bob)).round(), it.color)
			HEART, MAGNET, DYNAMITE:
				var t: Texture2D = tex.heart if it.kind == HEART else (tex.magnet if it.kind == MAGNET else tex.dynamite)
				draw_texture(t, (p - t.get_size() / 2.0 + Vector2(0, bob)).round())
			CHEST:
				var glow := 0.5 + 0.5 * sin(it.t * 5.0)
				draw_circle(p, 9.0 + glow * 2.0, Color(1.0, 0.85, 0.3, 0.18))
				draw_texture_rect_region(tex.chest, Rect2((p - Vector2(7, 6)).round(), Vector2(14, 12)), Rect2(0, 0, 14, 12))
