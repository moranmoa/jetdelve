class_name World
extends Node2D
## Destructible tile world: generation, tile access, digging, block placing, tile lighting and minimap.

signal tile_broken(cell: Vector2i, tile_id: int, by_player: bool)
signal tree_chopped(base: Vector2i, wood: int)

const TS := 8
const SKY_LIGHT := 0.92
const AIR_DECAY := 0.075
const SOLID_DECAY := 0.24

var w := 360
var h := 200
var stage: Dictionary
var stage_index := 0

var tiles := PackedByteArray()
var walls := PackedByteArray()
var decor := {}  # Vector2i -> decor index
var surface := PackedInt32Array()
var props := {}  # base cell (the solid tile the prop stands on) -> Sprite2D
var chop_progress := {}  # base cell -> 0..1

## choppable props: wood gained and seconds to chop at base dig speed
const CHOPPABLE := {"tree": [200, 1.2], "giant_shroom": [200, 1.0], "burnt_tree": [200, 1.0]}
const ATLAS_ROWS := 18  # tiles.png rows: ids 1..17, then roots
const ROOT_ROW := 17
const PLATFORM_LAYER := 8  # physics layer bit for one-way platforms
var spawn_point := Vector2.ZERO

var tile_layer: TileMapLayer
var platform_layer: TileMapLayer
var wall_layer: TileMapLayer
var decor_layer: TileMapLayer
var prop_root: Node2D
var crack_drawer: Node2D

var dig_progress := {}  # Vector2i -> [progress 0..1, last_time]

# lighting
var light_r := PackedFloat32Array()
var light_g := PackedFloat32Array()
var light_b := PackedFloat32Array()
var light_img: Image
var light_tex: ImageTexture
var light_node: PointLight2D
var _light_dirty := Rect2i()
var _light_has_dirty := false
var _light_timer := 0.0

# minimap
var map_img: Image
var map_tex: ImageTexture
var _map_dirty := false

var _rng := RandomNumberGenerator.new()

# flowing lava: only cells near a recent change are simulated
const LAVA_STEP := 0.12  # seconds between flow steps (lava is thick)
const LAVA_MOVES := 40  # max cells moved per step
const LAVA_SEEK := 10  # how far sideways lava looks for a drop
var _lava_active := {}
var _lava_t := 0.0
var _light_grow := 14  # how far a tile change refreshes lighting
var _crack_tex: Texture2D

const DECOR_GLOW := {5: Color(0.15, 0.6, 0.55), 6: Color(0.6, 0.2, 0.5), 8: Color(0.15, 0.55, 0.5), 9: Color(0.8, 0.4, 0.1)}
const HANGING := [7, 8]


func setup(stage_idx: int, seed_value: int) -> void:
	stage_index = stage_idx
	stage = DB.STAGES[stage_idx]
	_rng.seed = seed_value
	match stage.gen:
		"surface":
			w = 360
			h = 200
		_:
			w = 300
			h = 190
	tiles.resize(w * h)
	walls.resize(w * h)
	surface.resize(w)
	tiles.fill(0)
	walls.fill(0)
	match stage.gen:
		"surface":
			_gen_surface(seed_value)
		"caverns":
			_gen_caverns(seed_value)
		"molten":
			_gen_molten(seed_value)
	_build_layers()
	_build_bounds()
	_init_light()
	_init_minimap()
	_wake_all_lava()


# ================================================================== generation
func _noise(seed_value: int, freq: float, octaves := 3) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_octaves = octaves
	return n


func _gen_surface(sd: int) -> void:
	var hill := _noise(sd, 0.012, 3)
	var dirt_n := _noise(sd + 1, 0.05, 2)
	var cave := _noise(sd + 2, 0.045, 3)
	var tunnel := _noise(sd + 3, 0.018, 2)
	var ore := _noise(sd + 4, 0.16, 1)
	var ore_type := _noise(sd + 5, 0.04, 1)
	var pocket := _noise(sd + 6, 0.08, 2)
	var cx := w / 2
	for x in w:
		var s := 64.0 + hill.get_noise_1d(x) * 18.0
		var d: float = abs(x - cx)
		if d < 14:
			s = lerp(64.0 + hill.get_noise_1d(cx) * 18.0, s, d / 14.0)
		surface[x] = int(s)
	for x in w:
		var sy := surface[x]
		var dirt_depth := 6 + int((dirt_n.get_noise_1d(x * 3.0) + 1.0) * 3.0)
		for y in h:
			var t := DB.T_AIR
			if y == sy:
				t = DB.T_GRASS
			elif y > sy:
				var depth := y - sy
				if depth < dirt_depth:
					t = DB.T_DIRT if pocket.get_noise_2d(x, y) < 0.45 else DB.T_STONE
				else:
					t = DB.T_STONE if pocket.get_noise_2d(x, y) > -0.5 else DB.T_DIRT
				# caves
				if depth > 9 and cave.get_noise_2d(x, y) > 0.38:
					t = DB.T_AIR
				elif depth > 3 and abs(tunnel.get_noise_2d(x, y)) < 0.035 + depth * 0.0002:
					t = DB.T_AIR
				# ores
				if t != DB.T_AIR and depth > 4 and ore.get_noise_2d(x, y) > 0.52:
					t = _pick_ore(depth, ore_type.get_noise_2d(x, y))
				# walls behind everything underground
				if depth >= 1:
					_set_wall(x, y, DB.W_DIRT if depth < dirt_depth + 2 else DB.W_STONE)
			if y >= h - 3 or (y >= h - 7 and _rng.randf() < float(y - (h - 7)) / 5.0):
				t = DB.T_BEDROCK
			_set_raw(x, y, t)
	# grass on dirt that ended up exposed at the surface line only; decor and trees
	var next_tree := 6
	for x in range(2, w - 2):
		var sy := surface[x]
		if _tile_at(x, sy) != DB.T_GRASS or _tile_at(x, sy - 1) != DB.T_AIR:
			continue
		next_tree -= 1
		if next_tree <= 0 and abs(x - cx) > 6 and _tile_at(x - 1, sy) == DB.T_GRASS and _tile_at(x + 1, sy) == DB.T_GRASS:
			_add_prop(Vector2i(x, sy), "tree", Vector2(0, 0))
			next_tree = _rng.randi_range(7, 16)
			continue
		var r := _rng.randf()
		if r < 0.35:
			decor[Vector2i(x, sy - 1)] = _rng.randi_range(0, 1)
		elif r < 0.45:
			decor[Vector2i(x, sy - 1)] = _rng.randi_range(2, 3)
		elif r < 0.5:
			decor[Vector2i(x, sy - 1)] = 4
	spawn_point = Vector2(cx * TS + 4, (surface[cx] - 2) * TS)
	_root_veins(sd, [DB.T_DIRT])
	_cave_decor(DB.T_STONE, [4, 12], [7], 0.06)


func _pick_ore(depth: int, tn: float) -> int:
	var r := (tn + 1.0) * 0.5
	if depth > 90 and r > 0.78:
		return DB.T_CRYSTAL
	if depth > 50 and r > 0.6:
		return DB.T_GOLD
	if depth > 22 and r > 0.38:
		return DB.T_SILVER
	return DB.T_COPPER


func _gen_caverns(sd: int) -> void:
	var big := _noise(sd, 0.022, 3)
	var tunnel := _noise(sd + 1, 0.02, 2)
	var mud := _noise(sd + 2, 0.05, 2)
	var ore := _noise(sd + 3, 0.15, 1)
	var glow := _noise(sd + 4, 0.09, 1)
	var center := Vector2(w / 2.0, h * 0.45)
	for x in w:
		surface[x] = 0
		for y in h:
			var t := DB.T_MOSS
			var wall := DB.W_MOSS
			if mud.get_noise_2d(x, y) > 0.25:
				t = DB.T_MUD
				wall = DB.W_MUD
			var air := big.get_noise_2d(x, y * 1.4) > 0.08 or absf(tunnel.get_noise_2d(x, y)) < 0.04
			var e := Vector2((x - center.x) / 42.0, (y - center.y) / 17.0)
			if e.length() < 1.0:
				air = true
			if air:
				t = DB.T_AIR
			elif ore.get_noise_2d(x, y) > 0.55:
				var r := _rng.randf()
				t = DB.T_CRYSTAL if r < 0.3 else (DB.T_SILVER if r < 0.65 else DB.T_GOLD)
			if y < 3 or y >= h - 3 or x < 1 or x >= w - 1:
				t = DB.T_BEDROCK
			_set_raw(x, y, t)
			_set_wall(x, y, wall)
	# glowshroom blocks on cave surfaces
	for x in range(1, w - 1):
		for y in range(3, h - 3):
			var t := _tile_at(x, y)
			if (t == DB.T_MOSS or t == DB.T_MUD) and _exposed(x, y) and glow.get_noise_2d(x, y) > 0.35:
				_set_raw(x, y, DB.T_GLOWSHROOM)
	_floor_spawn(center)
	_cave_decor(DB.T_MOSS, [5, 6, 5, 4], [8, 7], 0.22)
	_cave_props("giant_shroom", [DB.T_MOSS, DB.T_MUD], 0.035)
	_props_near_spawn("giant_shroom")
	_root_veins(sd, [DB.T_MUD, DB.T_MOSS])


func _gen_molten(sd: int) -> void:
	var big := _noise(sd, 0.024, 3)
	var tunnel := _noise(sd + 1, 0.02, 2)
	var ash := _noise(sd + 2, 0.05, 2)
	var ore := _noise(sd + 3, 0.15, 1)
	var vein := _noise(sd + 4, 0.03, 2)
	var lava_n := _noise(sd + 5, 0.02, 2)
	var center := Vector2(w / 2.0, h * 0.42)
	for x in w:
		surface[x] = 0
		var lava_line := int(h * 0.7 + lava_n.get_noise_1d(x) * 10.0)
		for y in h:
			var t := DB.T_BASALT
			var wall := DB.W_BASALT
			if ash.get_noise_2d(x, y) > 0.3:
				t = DB.T_ASH
				wall = DB.W_ASH
			if abs(vein.get_noise_2d(x, y)) < 0.03:
				t = DB.T_OBSIDIAN
			var air := big.get_noise_2d(x, y * 1.4) > 0.1 or absf(tunnel.get_noise_2d(x, y)) < 0.04
			var e := Vector2((x - center.x) / 40.0, (y - center.y) / 16.0)
			if e.length() < 1.0:
				air = true
			if air:
				t = DB.T_LAVA if y > lava_line else DB.T_AIR
			elif ore.get_noise_2d(x, y) > 0.55:
				t = DB.T_EMBER if _rng.randf() < 0.6 else DB.T_GOLD
			if y < 3 or y >= h - 3 or x < 1 or x >= w - 1:
				t = DB.T_BEDROCK
			_set_raw(x, y, t)
			_set_wall(x, y, wall)
	_floor_spawn(center)
	_cave_decor(DB.T_BASALT, [9, 10, 11, 9], [], 0.16)
	_cave_props("burnt_tree", [DB.T_BASALT, DB.T_ASH], 0.03)
	_props_near_spawn("burnt_tree")
	_root_veins(sd, [DB.T_ASH])


func _floor_spawn(center: Vector2) -> void:
	var cx := int(center.x)
	var y := int(center.y)
	while y < h - 4 and not _solid(cx, y + 1):
		y += 1
	# make a small flat platform under the spawn point
	for x in range(cx - 4, cx + 5):
		_set_raw(x, y + 1, tiles[(y + 1) * w + cx] if _solid(cx, y + 1) else DB.T_MOSS)
		for k in range(0, 4):
			_set_raw(x, y - k, DB.T_AIR)
	spawn_point = Vector2(cx * TS + 4, (y - 1) * TS)


func _cave_decor(_base: int, floor_set: Array, hang_set: Array, chance: float) -> void:
	for x in range(1, w - 1):
		for y in range(4, h - 4):
			if _tile_at(x, y) != DB.T_AIR or y <= surface[x] + 2 or decor.has(Vector2i(x, y)):
				continue
			if _solid(x, y + 1) and _rng.randf() < chance and floor_set.size() > 0:
				decor[Vector2i(x, y)] = floor_set[_rng.randi() % floor_set.size()]
			elif _solid(x, y - 1) and _rng.randf() < chance * 0.8 and hang_set.size() > 0:
				decor[Vector2i(x, y)] = hang_set[_rng.randi() % hang_set.size()]


func _cave_props(prop: String, on_tiles: Array, chance: float) -> void:
	for x in range(3, w - 3, 2):
		for y in range(6, h - 4):
			if _tile_at(x, y) in on_tiles and _tile_at(x, y - 1) == DB.T_AIR and _tile_at(x, y - 2) == DB.T_AIR \
					and _tile_at(x, y - 3) == DB.T_AIR and _rng.randf() < chance:
				decor.erase(Vector2i(x, y - 1))
				_add_prop(Vector2i(x, y), prop, Vector2.ZERO)


## Makes sure there is wood to chop close to where the player starts.
func _props_near_spawn(prop: String) -> void:
	var sc := to_cell(spawn_point)
	var placed := 0
	for dx in [8, -8, 12, -12, 16, -16, 20, -20]:
		if placed >= 2:
			return
		var x: int = sc.x + dx
		for y in range(sc.y - 6, sc.y + 10):
			if _solid(x, y) and not _solid(x, y - 1) and not _solid(x, y - 2) and not _solid(x, y - 3) \
					and _tile_at(x, y - 1) != DB.T_LAVA and not props.has(Vector2i(x, y)):
				decor.erase(Vector2i(x, y - 1))
				_add_prop(Vector2i(x, y), prop, Vector2.ZERO)
				placed += 1
				break


func _add_prop(base: Vector2i, prop: String, _ofs: Vector2) -> void:
	if prop_root == null:
		prop_root = Node2D.new()
		prop_root.z_index = -1
		add_child(prop_root)
	var s := Sprite2D.new()
	s.texture = DB.sprite(prop)
	s.centered = false
	var sz := s.texture.get_size()
	s.position = Vector2(base.x * TS + 4 - sz.x / 2.0, base.y * TS - sz.y + 1)
	if _rng.randf() < 0.5:
		s.flip_h = true
	s.set_meta("kind", prop)
	prop_root.add_child(s)
	props[base] = s
	if CHOPPABLE.has(prop):
		_grow_roots(base)


const SOFT_SOIL := [1, 2, 12, 13, 10, 3, 14]  # dirt, grass, mud, ash, moss, stone, basalt


## Roots spread down and sideways from a tree's base through the soil.
func _grow_roots(base: Vector2i) -> void:
	for branch in 4:
		var c := base + Vector2i(0, 1)
		var steps := _rng.randi_range(4, 8)
		var drift: int = [-1, 0, 1][branch % 3]
		for k in steps:
			if _in(c.x, c.y) and tiles[c.y * w + c.x] in SOFT_SOIL:
				tiles[c.y * w + c.x] = DB.T_ROOT
			c += Vector2i(drift if _rng.randf() < 0.55 else 0, 1 if _rng.randf() < 0.7 else 0)


## Scattered root veins in the soil layer: more wood to build with.
func _root_veins(sd: int, soil: Array) -> void:
	var n := _noise(sd + 77, 0.09, 2)
	for y in range(3, h - 3):
		for x in range(1, w - 1):
			var i := y * w + x
			if tiles[i] in soil and n.get_noise_2d(x, y) > 0.6:
				tiles[i] = DB.T_ROOT


# ================================================================== raw access
func _idx(x: int, y: int) -> int:
	return y * w + x


func _in(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < w and y < h


func _tile_at(x: int, y: int) -> int:
	if not _in(x, y):
		return DB.T_BEDROCK
	return tiles[y * w + x]


func _set_raw(x: int, y: int, t: int) -> void:
	if _in(x, y):
		tiles[y * w + x] = t


func _set_wall(x: int, y: int, wl: int) -> void:
	if _in(x, y):
		walls[y * w + x] = wl


func _solid(x: int, y: int) -> bool:
	var t := _tile_at(x, y)
	return t != DB.T_AIR and t != DB.T_LAVA and t != DB.T_PLATFORM


func _exposed(x: int, y: int) -> bool:
	return not _solid(x, y - 1) or not _solid(x + 1, y) or not _solid(x, y + 1) or not _solid(x - 1, y)


func get_tile(cell: Vector2i) -> int:
	return _tile_at(cell.x, cell.y)


func is_solid_cell(cell: Vector2i) -> bool:
	return _solid(cell.x, cell.y)


func is_solid_at(p: Vector2) -> bool:
	return _solid(floori(p.x / TS), floori(p.y / TS))


func is_lava_at(p: Vector2) -> bool:
	return _tile_at(floori(p.x / TS), floori(p.y / TS)) == DB.T_LAVA


func to_cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / TS), floori(p.y / TS))


func cell_center(c: Vector2i) -> Vector2:
	return Vector2(c.x * TS + 4, c.y * TS + 4)


func world_size() -> Vector2:
	return Vector2(w * TS, h * TS)


# ================================================================== tilemap layers
func _build_layers() -> void:
	wall_layer = TileMapLayer.new()
	wall_layer.tile_set = _make_simple_tileset("res://assets/tiles/walls.png", Vector2i(2, 7))
	wall_layer.z_index = -3
	wall_layer.modulate = Color(0.6, 0.6, 0.68)
	add_child(wall_layer)
	tile_layer = TileMapLayer.new()
	tile_layer.tile_set = _make_tile_tileset()
	tile_layer.z_index = -2
	add_child(tile_layer)
	platform_layer = TileMapLayer.new()
	platform_layer.tile_set = _make_platform_tileset()
	platform_layer.z_index = -2
	add_child(platform_layer)
	decor_layer = TileMapLayer.new()
	decor_layer.tile_set = _make_simple_tileset("res://assets/tiles/decor.png", Vector2i(13, 1))
	decor_layer.z_index = -1
	add_child(decor_layer)
	if prop_root:
		move_child(prop_root, get_child_count() - 1)
	for y in h:
		for x in w:
			var i := y * w + x
			if walls[i] != 0:
				wall_layer.set_cell(Vector2i(x, y), 0, Vector2i((x * 7 + y * 13) % 2, walls[i] - 1))
			if tiles[i] != 0:
				_refresh_cell(x, y)
	for c in decor:
		decor_layer.set_cell(c, 0, Vector2i(decor[c], 0))
	crack_drawer = Node2D.new()
	crack_drawer.z_index = 1
	crack_drawer.draw.connect(_draw_cracks)
	add_child(crack_drawer)
	_crack_tex = load("res://assets/tiles/cracks.png")


func _make_tile_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TS, TS)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)
	var src := TileSetAtlasSource.new()
	src.texture = load("res://assets/tiles/tiles.png")
	src.texture_region_size = Vector2i(TS, TS)
	ts.add_source(src, 0)
	var half := TS / 2.0
	var poly := PackedVector2Array([Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)])
	for row in ATLAS_ROWS:
		var solid := row + 1 != DB.T_LAVA
		for col in 32:
			var ac := Vector2i(col, row)
			src.create_tile(ac)
			if solid:
				var td := src.get_tile_data(ac, 0)
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, poly)
	return ts


## One-way wooden platforms: solid only from above, on their own physics layer so the
## player can drop through them.
func _make_platform_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TS, TS)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, PLATFORM_LAYER)
	ts.set_physics_layer_collision_mask(0, 0)
	var src := TileSetAtlasSource.new()
	src.texture = load("res://assets/tiles/platform.png")
	src.texture_region_size = Vector2i(TS, TS)
	ts.add_source(src, 0)
	var half := TS / 2.0
	var poly := PackedVector2Array([Vector2(-half, -half), Vector2(half, -half), Vector2(half, -half + 3), Vector2(-half, -half + 3)])
	for v in 3:
		var ac := Vector2i(v, 0)
		src.create_tile(ac)
		var td := src.get_tile_data(ac, 0)
		td.add_collision_polygon(0)
		td.set_collision_polygon_points(0, 0, poly)
		td.set_collision_polygon_one_way(0, 0, true)
	return ts


func _make_simple_tileset(path: String, grid: Vector2i) -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TS, TS)
	var src := TileSetAtlasSource.new()
	src.texture = load(path)
	src.texture_region_size = Vector2i(TS, TS)
	ts.add_source(src, 0)
	for y in grid.y:
		for x in grid.x:
			src.create_tile(Vector2i(x, y))
	return ts


func _refresh_cell(x: int, y: int) -> void:
	if not _in(x, y):
		return
	var t := tiles[y * w + x]
	var c := Vector2i(x, y)
	if t == DB.T_PLATFORM:
		tile_layer.erase_cell(c)
		var left := _tile_at(x - 1, y) == DB.T_PLATFORM or _solid(x - 1, y)
		var right := _tile_at(x + 1, y) == DB.T_PLATFORM or _solid(x + 1, y)
		platform_layer.set_cell(c, 0, Vector2i(1 if (left and right) else (2 if left else (0 if right else 1)), 0))
		return
	platform_layer.erase_cell(c)
	if t == 0:
		tile_layer.erase_cell(c)
		return
	var mask := 0
	if t == DB.T_LAVA:
		if _tile_at(x, y - 1) == DB.T_AIR:
			mask = 1
	else:
		if not _solid(x, y - 1):
			mask |= 1
		if not _solid(x + 1, y):
			mask |= 2
		if not _solid(x, y + 1):
			mask |= 4
		if not _solid(x - 1, y):
			mask |= 8
	var variant := ((x * 73856093) ^ (y * 19349663)) & 1
	tile_layer.set_cell(c, 0, Vector2i(mask + 16 * variant, ROOT_ROW if t == DB.T_ROOT else t - 1))


func _set_tile(x: int, y: int, t: int) -> void:
	tiles[y * w + x] = t
	for d in [Vector2i.ZERO, Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		_refresh_cell(x + d.x, y + d.y)
	_mark_light(Rect2i(x, y, 1, 1))
	_map_set(x, y)
	_wake_lava_near(x, y)


# ================================================================== flowing lava
func _wake_lava_near(x: int, y: int) -> void:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if _tile_at(x + dx, y + dy) == DB.T_LAVA:
				_lava_active[Vector2i(x + dx, y + dy)] = true


func _wake_all_lava() -> void:
	for y in h:
		for x in w:
			if tiles[y * w + x] == DB.T_LAVA and (_tile_at(x, y + 1) == DB.T_AIR or _tile_at(x - 1, y) == DB.T_AIR or _tile_at(x + 1, y) == DB.T_AIR):
				_lava_active[Vector2i(x, y)] = true


func _step_lava() -> void:
	if _lava_active.is_empty():
		return
	var cells: Array = _lava_active.keys()
	_lava_active.clear()
	var moves := 0
	for c in cells:
		if moves >= LAVA_MOVES:
			_lava_active[c] = true  # keep for the next step
			continue
		if _tile_at(c.x, c.y) != DB.T_LAVA:
			continue
		var dest := _lava_dest(c)
		if dest.x < 0:
			continue  # settled
		# take the lava from the top of this column and drop it straight to the lowest
		# open cell, instead of shifting the whole column down one row at a time
		var src := _lava_top(c)
		if src.y >= dest.y:
			continue
		_move_lava(src, dest)
		moves += 1
		_lava_active[c] = true  # it may keep draining next step


## The lowest open cell this lava can reach: straight below, diagonally below, or over the
## nearest ledge on its row. (-1, -1) when it has nowhere lower to go.
func _lava_dest(c: Vector2i) -> Vector2i:
	if _tile_at(c.x, c.y + 1) == DB.T_AIR:
		return _lowest_air(c.x, c.y + 1)
	var dirs := [-1, 1] if (c.x + c.y + Engine.get_physics_frames()) % 2 == 0 else [1, -1]
	for d in dirs:
		if _tile_at(c.x + d, c.y) == DB.T_AIR and _tile_at(c.x + d, c.y + 1) == DB.T_AIR:
			return _lowest_air(c.x + d, c.y + 1)
	for d in dirs:
		for k in range(1, LAVA_SEEK + 1):
			var x: int = c.x + d * k
			if _tile_at(x, c.y) != DB.T_AIR:
				break
			if _tile_at(x, c.y + 1) == DB.T_AIR:
				return _lowest_air(x, c.y + 1)
	return Vector2i(-1, -1)


func _lowest_air(x: int, y: int) -> Vector2i:
	while _tile_at(x, y + 1) == DB.T_AIR:
		y += 1
	return Vector2i(x, y)


func _lava_top(c: Vector2i) -> Vector2i:
	var y := c.y
	while _tile_at(c.x, y - 1) == DB.T_LAVA:
		y -= 1
	return Vector2i(c.x, y)


func _move_lava(from: Vector2i, to: Vector2i) -> void:
	if decor.has(to):
		_remove_decor(to)
	_light_grow = 6  # lava moves only need a small lighting refresh
	_set_tile(to.x, to.y, DB.T_LAVA)
	_set_tile(from.x, from.y, DB.T_AIR)
	_light_grow = 14
	_lava_active[to] = true


func _build_bounds() -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var sz := world_size()
	for r in [Rect2(-40, -400, 40, sz.y + 440), Rect2(sz.x, -400, 40, sz.y + 440), Rect2(0, -240, sz.x, 40)]:
		var cs := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = r.size
		cs.shape = shape
		cs.position = r.position + r.size / 2.0
		body.add_child(cs)
	add_child(body)


# ================================================================== digging & building
func can_break(cell: Vector2i) -> bool:
	var t := get_tile(cell)
	if t == DB.T_AIR or not DB.TILES.has(t):
		return false
	return float(DB.TILES[t].hardness) > 0.0


## Adds dig work (in seconds of digging). Returns true when the tile breaks.
func dig(cell: Vector2i, amount: float, by_player := true) -> bool:
	if not can_break(cell):
		return false
	# platforms only come down when the player deliberately digs them (bombs, weapons and
	# miners can't break them)
	if get_tile(cell) == DB.T_PLATFORM and not by_player:
		return false
	var t := get_tile(cell)
	var hard: float = DB.TILES[t].hardness
	var now := Time.get_ticks_msec() / 1000.0
	var entry: Array = dig_progress.get(cell, [0.0, now])
	entry[0] = float(entry[0]) + amount / hard
	entry[1] = now
	if entry[0] >= 1.0:
		dig_progress.erase(cell)
		break_tile(cell, by_player)
		crack_drawer.queue_redraw()
		return true
	dig_progress[cell] = entry
	crack_drawer.queue_redraw()
	return false


## Base cell of a choppable prop covering this cell, or (-1, -1).
func prop_at(cell: Vector2i) -> Vector2i:
	var p := cell_center(cell)
	for base in props:
		var spr: Sprite2D = props[base]
		if not CHOPPABLE.has(spr.get_meta("kind", "")):
			continue
		var sz := spr.texture.get_size()
		# the trunk column plus the canopy, but not the empty corners of the sprite
		var r := Rect2(spr.position + Vector2(sz.x * 0.2, 0), Vector2(sz.x * 0.6, sz.y))
		if r.has_point(p):
			return base
	return Vector2i(-1, -1)


## Adds chopping work to a prop; returns true when it falls.
func chop(base: Vector2i, amount: float) -> bool:
	if not props.has(base):
		return false
	var spr: Sprite2D = props[base]
	var info: Array = CHOPPABLE.get(spr.get_meta("kind", ""), [4, 1.0])
	var prog: float = chop_progress.get(base, 0.0) + amount / float(info[1])
	if prog < 1.0:
		chop_progress[base] = prog
		# shake the tree while it is being chopped
		spr.offset.x = sin(Time.get_ticks_msec() * 0.06) * 1.0
		return false
	chop_progress.erase(base)
	props.erase(base)
	spr.offset.x = 0.0
	var sz := spr.texture.get_size()
	spr.centered = true
	spr.position += Vector2(sz.x / 2.0, sz.y)
	spr.offset = Vector2(0, -sz.y / 2.0)
	var tw := spr.create_tween()
	tw.tween_property(spr, "rotation", (1.4 if randf() < 0.5 else -1.4), 0.5).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(spr, "modulate:a", 0.0, 0.6)
	tw.tween_callback(spr.queue_free)
	tree_chopped.emit(base, int(info[0]))
	return true


func break_tile(cell: Vector2i, by_player := true) -> void:
	var t := get_tile(cell)
	if t == DB.T_AIR or not _in(cell.x, cell.y):
		return
	_set_tile(cell.x, cell.y, DB.T_AIR)
	# decor standing on top / hanging below loses support
	var above := cell + Vector2i.UP
	if decor.has(above) and not decor[above] in HANGING:
		_remove_decor(above)
	var below := cell + Vector2i.DOWN
	if decor.has(below) and decor[below] in HANGING:
		_remove_decor(below)
	if props.has(cell):
		# a tree whose ground is gone falls over and still drops its wood
		chop(cell, 999.0)
	tile_broken.emit(cell, t, by_player)


func _remove_decor(c: Vector2i) -> void:
	var was_glow := DECOR_GLOW.has(decor[c])
	decor.erase(c)
	decor_layer.erase_cell(c)
	if was_glow:
		_mark_light(Rect2i(c.x, c.y, 1, 1))


## Damage every breakable tile in a circle (bombs).
func blast(center: Vector2, radius: float, power: float) -> void:
	var c := to_cell(center)
	var r := int(ceil(radius / TS))
	for y in range(c.y - r, c.y + r + 1):
		for x in range(c.x - r, c.x + r + 1):
			var cc := Vector2i(x, y)
			if cell_center(cc).distance_to(center) <= radius:
				dig(cc, power, false)
	# explosions knock down trees too (and give their wood)
	for base in props.keys():
		var spr: Sprite2D = props[base]
		if not CHOPPABLE.has(spr.get_meta("kind", "")):
			continue
		var tree_rect := Rect2(spr.position, spr.texture.get_size()).grow(radius * 0.5)
		if tree_rect.has_point(center):
			chop(base, 999.0)


## Blocks and platforms can be built on any empty cell, even floating in mid-air.
func can_place(cell: Vector2i) -> bool:
	return _in(cell.x, cell.y) and get_tile(cell) == DB.T_AIR


func is_platform_cell(cell: Vector2i) -> bool:
	return get_tile(cell) == DB.T_PLATFORM


func place(cell: Vector2i, t: int) -> bool:
	if not can_place(cell):
		return false
	if decor.has(cell):
		_remove_decor(cell)
	_set_tile(cell.x, cell.y, t)
	return true


func _draw_cracks() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var stale := []
	for c in dig_progress:
		var e: Array = dig_progress[c]
		if now - float(e[1]) > 2.5:
			stale.append(c)
			continue
		var frame := clampi(int(float(e[0]) * 4.0), 0, 3)
		crack_drawer.draw_texture_rect_region(_crack_tex, Rect2(c.x * TS, c.y * TS, TS, TS), Rect2(frame * 8, 0, 8, 8))
	for c in stale:
		dig_progress.erase(c)


# ================================================================== spawning helpers
## Finds a standable spot (solid floor + 3 free cells above) in a column near a target row.
func find_ground_spot(cx: int, near_y: int, span := 30) -> Variant:
	if cx < 2 or cx >= w - 2:
		return null
	for k in span * 2:
		var dy := (k + 1) / 2 * (1 if k % 2 == 0 else -1)
		var y := near_y + dy
		if y < 4 or y >= h - 2:
			continue
		if _solid(cx, y) and not _solid(cx, y - 1) and not _solid(cx, y - 2) and not _solid(cx, y - 3) \
				and _tile_at(cx, y - 1) != DB.T_LAVA:
			return Vector2(cx * TS + 4, (y - 1) * TS - 2)
	return null


## Nearest open (non-solid, non-lava) cell to a buried point, searched through the rock with a
## breadth-first walk that only goes up and sideways (never down, so pickups float upward instead
## of dropping into a cave below and hanging under its ceiling). Returns that cell's centre, or null.
func find_open_spot(p: Vector2, radius: int) -> Variant:
	var start := to_cell(p)
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	var dirs := [Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d in dirs:
			var n: Vector2i = c + d
			if seen.has(n) or not _in(n.x, n.y):
				continue
			if absi(n.x - start.x) > radius or absi(n.y - start.y) > radius:
				continue
			seen[n] = true
			var t := tiles[n.y * w + n.x]
			if t == DB.T_AIR:
				return cell_center(n)
			if t != DB.T_LAVA:
				queue.append(n)
	return null


# ================================================================== lighting
func _emission(i: int, x: int, y: int) -> Color:
	var t := tiles[i]
	var col := Color(0, 0, 0)
	if t == DB.T_AIR and walls[i] == 0 and stage.gen == "surface":
		col = Color(SKY_LIGHT, SKY_LIGHT, SKY_LIGHT)
	if t != DB.T_AIR and DB.TILES.has(t) and DB.TILES[t].has("light"):
		col = DB.TILES[t].light
	var d = decor.get(Vector2i(x, y), -1)
	if d != -1 and DECOR_GLOW.has(d):
		var dc: Color = DECOR_GLOW[d]
		col = Color(maxf(col.r, dc.r), maxf(col.g, dc.g), maxf(col.b, dc.b))
	return col


func _init_light() -> void:
	var n := w * h
	light_r.resize(n)
	light_g.resize(n)
	light_b.resize(n)
	light_img = Image.create(w, h, false, Image.FORMAT_RGB8)
	_compute_light(Rect2i(0, 0, w, h))
	light_tex = ImageTexture.create_from_image(light_img)
	light_node = PointLight2D.new()
	light_node.texture = light_tex
	light_node.texture_scale = float(TS)
	light_node.position = world_size() / 2.0
	light_node.energy = 1.0
	light_node.blend_mode = Light2D.BLEND_MODE_ADD
	light_node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(light_node)


func _compute_light(r: Rect2i) -> void:
	r = r.intersection(Rect2i(0, 0, w, h))
	if r.size.x <= 0 or r.size.y <= 0:
		return
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	for y in range(y0, y1):
		for x in range(x0, x1):
			var i := y * w + x
			var e := _emission(i, x, y)
			light_r[i] = e.r
			light_g[i] = e.g
			light_b[i] = e.b
	for _iter in 2:
		# left -> right and right -> left
		for y in range(y0, y1):
			for x in range(max(x0, 1), x1):
				_prop(y * w + x, y * w + x - 1)
			for x in range(min(x1, w - 1) - 1, x0 - 1, -1):
				_prop(y * w + x, y * w + x + 1)
		for x in range(x0, x1):
			for y in range(max(y0, 1), y1):
				_prop(y * w + x, (y - 1) * w + x)
			for y in range(min(y1, h - 1) - 1, y0 - 1, -1):
				_prop(y * w + x, (y + 1) * w + x)
	for y in range(y0, y1):
		for x in range(x0, x1):
			var i := y * w + x
			light_img.set_pixel(x, y, Color(min(light_r[i], 1.0), min(light_g[i], 1.0), min(light_b[i], 1.0)))


func _prop(i: int, from: int) -> void:
	var t := tiles[i]
	var decay := SOLID_DECAY if (t != DB.T_AIR and t != DB.T_LAVA and t != DB.T_PLATFORM) else AIR_DECAY
	var v := light_r[from] - decay
	if v > light_r[i]:
		light_r[i] = v
	v = light_g[from] - decay
	if v > light_g[i]:
		light_g[i] = v
	v = light_b[from] - decay
	if v > light_b[i]:
		light_b[i] = v


func _mark_light(r: Rect2i) -> void:
	var g := r.grow(_light_grow)
	if _light_has_dirty:
		_light_dirty = _light_dirty.merge(g)
	else:
		_light_dirty = g
		_light_has_dirty = true


func _process(delta: float) -> void:
	_lava_t -= delta
	if _lava_t <= 0.0:
		_lava_t = LAVA_STEP
		_step_lava()
	_light_timer -= delta
	if _light_has_dirty and _light_timer <= 0.0:
		_light_has_dirty = false
		_light_timer = 0.08
		_compute_light(_light_dirty)
		light_tex.update(light_img)
	if _map_dirty:
		_map_dirty = false
		map_tex.update(map_img)
	if not dig_progress.is_empty() and Engine.get_process_frames() % 30 == 0:
		crack_drawer.queue_redraw()


# ================================================================== minimap
func _init_minimap() -> void:
	map_img = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			map_img.set_pixel(x, y, _map_color(x, y))
	map_tex = ImageTexture.create_from_image(map_img)


func _map_color(x: int, y: int) -> Color:
	var i := y * w + x
	var t := tiles[i]
	if t != 0:
		return DB.TILES[t].color
	if walls[i] != 0:
		return DB.WALL_COLORS[walls[i]].darkened(0.35)
	return Color(0.45, 0.65, 0.9) if stage.gen == "surface" else Color(0.05, 0.05, 0.08)


func _map_set(x: int, y: int) -> void:
	map_img.set_pixel(x, y, _map_color(x, y))
	_map_dirty = true
