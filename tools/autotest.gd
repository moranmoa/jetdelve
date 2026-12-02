extends Node
## Dev harness: opens a scene, optionally plays a bit, saves screenshots and quits.
## godot res://tools/autotest.tscn -- --scene=game --stage=0 --shots=3,8 --out=C:/tmp --skip=0 --play

var args := {}
var shots: Array = []
var t := 0.0
var _started := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := String(a).trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for s in String(args.get("shots", "3")).split(","):
		shots.append(float(s))
	if args.has("stage"):
		Meta.selected_stage = int(args.stage)
	if args.has("gold"):
		Meta.gold = int(args.gold)
	if not args.has("tutorial"):
		Meta.tutorial_done = true
	if args.has("skills"):
		# --skills=might:3,vitality:3 sets skill-tree levels for balance tests
		for pair in String(args.skills).split(","):
			var kv := pair.split(":")
			Meta.skills[kv[0]] = int(kv[1])
	if args.has("loadout"):
		Meta.loadout = Array(String(args.loadout).split("+"))
	if args.has("cleared"):
		for i in int(args.cleared):
			Meta.stages_cleared.append(i)
	if args.has("endless"):
		Meta.stages_cleared = [0, 1, 2]
		Meta.endless_mode = true
	if args.has("gear"):
		# give a handful of random items for testing the GEAR tab
		for k in int(args.gear):
			Gear.add_item(Gear.roll_item(k % 3, 1 + k % 6))
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_go")


func _go() -> void:
	var root := get_tree().root
	get_parent().remove_child(self)
	root.add_child(self)
	var scene: String = args.get("scene", "main_menu")
	get_tree().change_scene_to_file("res://scenes/%s.tscn" % scene)
	_started = true


var _worst_frame := 0.0


func _process(delta: float) -> void:
	if not _started:
		return
	t += delta
	if t > 3.0:
		_worst_frame = maxf(_worst_frame, delta)
	if args.has("lavatest") and int(t) % 2 == 1 and not has_meta("wf%d" % int(t)):
		set_meta("wf%d" % int(t), true)
		print("worst frame so far: %.1f ms" % (_worst_frame * 1000.0))
	var g := get_tree().current_scene
	if args.has("tab") and g != null and g.has_method("show_tab") and not has_meta("tabbed") and t > 0.5:
		set_meta("tabbed", true)
		if args.has("buy"):
			for id in String(args.buy).split("+"):
				Meta.skills[id] = DB.SKILLS[id].max
		g.show_tab(args.tab)
		if args.has("selectgear") and not Gear.items().is_empty():
			var gv: GearView = g._views["gear"]
			var it: Dictionary = Gear.items()[0]
			for cand in Gear.items():
				if not Gear.is_equipped(int(cand.uid)):
					it = cand
					break
			if args.has("reroll"):
				var before := str(Gear.describe(it))
				var cost := Gear.reroll_cost(it)
				var ok := Gear.reroll(int(it.uid))
				print("reroll ok=%s cost=%d next_cost=%d
  before=%s
  after=%s" % [ok, cost, Gear.reroll_cost(it), before, str(Gear.describe(it))])
			gv._select(int(it.uid))
			if args.has("hovertest"):
				for cand in Gear.items():
					if not Gear.is_equipped(int(cand.uid)) and int(cand.uid) != gv.selected:
						gv._hover = int(cand.uid)
						break
				gv._build_mid()
			if args.has("multisell"):
				gv.selected = -1
				for cand in Gear.items():
					if not Gear.is_equipped(int(cand.uid)) and gv.multi.size() < 3:
						gv.multi.append(int(cand.uid))
				gv.refresh()
			if args.has("bulktest"):
				for step in 4:
					var counts := [0, 0, 0, 0]
					for cand in Gear.items():
						if not Gear.is_equipped(int(cand.uid)):
							counts[int(cand.rarity)] += 1
					print("BULK step %d: button='%s' stash common/rare/epic/legendary=%s sold=%d" % [step, gv._bottom_btn.text, str(counts), Gear.sold_items().size()])
					gv._sell_tier()
			if args.has("sellbuy"):
				var n0 := Gear.items().size()
				var g0 := Meta.gold
				var price := Gear.salvage(int(it.uid))
				var n1 := Gear.items().size()
				var ok := Gear.buyback(Gear.sold_items().size() - 1)
				print("SELLBUY sold for %d: items %d -> %d -> %d, gold %d -> %d, buyback ok=%s, sold list=%d" % [price, n0, n1, Gear.items().size(), g0, Meta.gold, ok, Gear.sold_items().size()])
				Gear.salvage(int(Gear.items()[Gear.items().size() - 1].uid))
				gv._set_view("sold")
	if g is Game and g.player != null:
		if args.has("god"):
			g.player.hp = g.player.max_hp
		if args.has("skip") and not has_meta("skipped"):
			set_meta("skipped", true)
			g.time = float(args.skip)
			g._event_i = 0
			while g._event_i < DB.EVENTS.size() and DB.EVENTS[g._event_i].t < g.time:
				g._event_i += 1
		if args.has("tutbot") and g.tutorial_active():
			_tutorial_bot(g)
		elif args.has("smart"):
			_smart_bot(g)
		elif args.has("play"):
			# wander left/right, hop and jetpack, auto-pick level-ups
			var phase := int(t / 2.0) % 4
			Input.action_release("move_left")
			Input.action_release("move_right")
			if phase == 0 or phase == 1:
				Input.action_press("move_right")
			else:
				Input.action_press("move_left")
			if fmod(t, 3.0) < 1.2:
				Input.action_press("jump")
			else:
				Input.action_release("jump")
		if args.has("levelup") and not has_meta("lu") and t > 2.0:
			set_meta("lu", true)
			g.pending_levels = 1
		if args.has("aimtest") and t > 1.5 and not has_meta("aim"):
			# carve an air pocket to the right of the player and aim into it: the dig target must
			# be the wall at the end of the pocket, not the empty cell under the cursor
			set_meta("aim", true)
			var w: World = g.world
			var p: Player = g.player
			var reach: float = (g.S.reach + 0.5) * World.TS
			var pc := w.to_cell(p.global_position)
			for x in range(1, 4):
				for y in range(-1, 2):
					w._set_tile(pc.x + x, pc.y + y, DB.T_AIR)
			for y in range(-1, 2):
				w._set_tile(pc.x + 4, pc.y + y, DB.T_STONE)
			var aim := w.cell_center(pc + Vector2i(2, 0))
			print("AIM reach ", reach, " player cell ", pc, " aim at air ", pc + Vector2i(2, 0), " -> target ", p._smart_dig_target(aim, reach), " (offset ", p._smart_dig_target(aim, reach) - pc, ")")
			var far := p.global_position + Vector2(200, 0)
			print("AIM far right beyond reach -> offset ", p._smart_dig_target(far, reach) - pc)
			var down := p.global_position + Vector2(30, 60)
			print("AIM down-right into the ground -> offset ", p._smart_dig_target(down, reach) - pc)
			var sky := p.global_position + Vector2(0, -200)
			print("AIM straight up at the sky -> ", p._smart_dig_target(sky, reach))
		if args.has("drilltest"):
			# max Orbit Drills, put a platform in the orbit, then count solid cells around the player
			var w: World = g.world
			var pc := w.to_cell(g.player.global_position)
			if not has_meta("dr0") and t > 1.5:
				set_meta("dr0", true)
				g._add_item("orbit_drills", 6)
				for x in range(-3, 4):
					w.place(pc + Vector2i(x, -9), DB.T_PLATFORM)
				set_meta("drpc", pc)
			if has_meta("dr0") and not has_meta("dr1"):
				var c0: Vector2i = get_meta("drpc")
				var solid := 0
				var plat := 0
				for y in range(-12, 13):
					for x in range(-12, 13):
						if w.is_solid_cell(c0 + Vector2i(x, y)):
							solid += 1
						if w.is_platform_cell(c0 + Vector2i(x, y)):
							plat += 1
				if not has_meta("drs"):
					set_meta("drs", solid)
					print("DRILL start solid ", solid, " platforms ", plat)
				elif t > 9.0:
					set_meta("dr1", true)
					var feet := 0
					for x in range(-1, 2):
						for y in range(1, 4):
							if w.is_solid_cell(c0 + Vector2i(x, y)):
								feet += 1
					print("DRILL after 7.5s solid ", solid, " (dug ", int(get_meta("drs")) - solid, ") platforms ", plat, " floor under feet ", feet, "/9")
		if args.has("maxedtest"):
			# max every item, take the +15 max HP pick with "always" ticked, then check later
			# level-ups apply it on their own without opening the panel
			if not has_meta("mx0") and t > 2.0:
				set_meta("mx0", true)
				for id in Meta.unlocked_items():
					g._add_item(id, int(DB.ITEMS[id].max))
				set_meta("hp0", float(g.player.max_hp))
				g.pending_levels = 1
			if has_meta("mx0") and not has_meta("mx1") and t > 4.0:
				set_meta("mx1", true)
				var lp: LevelUpPanel = g.overlay_root.find_children("*", "LevelUpPanel", true, false)[0]
				print("MAXED panel cards: ", lp._cards.get_child_count(), " auto visible: ", lp._auto.visible, " skip visible: ", lp._skip_btn.visible)
				lp._auto.button_pressed = true
				(lp._cards.get_child(0) as Button).pressed.emit()
				print("MAXED after pick: max_hp ", float(get_meta("hp0")), " -> ", g.player.max_hp, " auto_pick=", g.auto_pick)
				g.pending_levels = 2
			if has_meta("mx1") and not has_meta("mx2") and t > 5.5:
				set_meta("mx2", true)
				print("MAXED after 2 auto level-ups: max_hp ", g.player.max_hp, " panel open: ", g.modal_open)
				g.open_pause()
		if args.has("pause") and not has_meta("pa") and t > 2.0:
			set_meta("pa", true)
			g.open_pause()
		if args.has("bury") and not has_meta("bury") and t > 1.0:
			set_meta("bury", true)
			var base: Vector2 = g.player.global_position
			for k in 12:
				g.pickups.spawn(Pickups.XP, base + Vector2(70 + k * 9, 40 + (k % 3) * 14), 1)
			g.pickups.spawn(Pickups.CHEST, base + Vector2(-90, 60), 1)
			g.pickups.spawn(Pickups.COIN, base + Vector2(-130, 80), 1)
		if args.has("lavatest") and not has_meta("lv") and t > 2.0:
			set_meta("lv", true)
			var w: World = g.world
			var pc := w.to_cell(g.player.global_position)
			var best := Vector2i(-1, -1)
			var bd := 1e9
			for y in range(4, w.h - 8):
				for x in range(4, w.w - 4):
					if w.get_tile(Vector2i(x, y)) == DB.T_LAVA and w.is_solid_cell(Vector2i(x, y + 1)) and w.get_tile(Vector2i(x, y - 1)) == DB.T_AIR:
						var d := Vector2(x - pc.x, y - pc.y).length()
						if d < bd:
							bd = d
							best = Vector2i(x, y)
			set_meta("lava_cell", best)
			var depth := int(args.get("lavadepth", "6"))
			for k in range(1, depth + 1):
				for dx in range(0, int(args.get("lavawidth", "1"))):
					if w.can_break(best + Vector2i(dx, k)):
						w.break_tile(best + Vector2i(dx, k), false)
			g.player.global_position = w.cell_center(best + Vector2i(-6, -3))
			print("lava test at ", best)
		if args.has("lavatest") and has_meta("lava_cell") and int(t) % 2 == 0 and not has_meta("lvp%d" % int(t)):
			set_meta("lvp%d" % int(t), true)
			var c: Vector2i = get_meta("lava_cell")
			var col := ""
			for k in range(0, 7):
				col += "L" if g.world.get_tile(c + Vector2i(0, k)) == DB.T_LAVA else ("." if g.world.get_tile(c + Vector2i(0, k)) == DB.T_AIR else "#")
			print("t=%d shaft: %s active=%d fps=%d" % [int(t), col, g.world._lava_active.size(), Engine.get_frames_per_second()])
		if args.has("plattest") and not has_meta("pt") and t > 1.5:
			set_meta("pt", true)
			var pc0: Vector2i = g.world.to_cell(g.player.global_position)
			var row: int = pc0.y - 5
			g.world._set_tile(pc0.x - 4, row, DB.T_DIRT)
			for k in range(-3, 6):
				g.world._set_tile(pc0.x + k, row, DB.T_PLATFORM)
			g.player.global_position = Vector2((pc0.x + 1) * World.TS + 4, row * World.TS - 12)
			g.player.velocity = Vector2.ZERO
			set_meta("prow", row)
		if args.has("plattest") and has_meta("prow"):
			var row: int = get_meta("prow")
			var feet := int(floor((g.player.global_position.y + 10.0) / World.TS))
			if t > 4.0 and t < 4.6:
				Input.action_press("down")
				Input.action_press("jump")
			elif t > 4.6 and t < 5.0:
				Input.action_release("down")
				Input.action_release("jump")
			if t > 6.0 and t < 6.12:
				Input.action_press("jump")
			elif t > 6.12:
				Input.action_release("jump")
			if int(t * 4.0) % 2 == 0 and not has_meta("pp%d" % int(t * 4.0)):
				set_meta("pp%d" % int(t * 4.0), true)
				print("plat t=%.1f feet_row=%d platform_row=%d on_floor=%s" % [t, feet, row, g.player.is_on_floor()])
		if args.has("airbuild") and not has_meta("ab") and t > 1.5:
			set_meta("ab", true)
			# place through the real player path: aim at empty sky well above the ground
			g.build_mode = "platform"
			g.wood = 10
			var pc1: Vector2i = g.world.to_cell(g.player.global_position)
			var placed := 0
			for k in range(-2, 3):
				var cell := pc1 + Vector2i(k, -4)
				var ok: bool = g.world.can_place(cell)
				g.player._place(cell)
				if g.world.is_platform_cell(cell):
					placed += 1
				print("air cell %s can_place=%s placed=%s" % [cell, ok, g.world.is_platform_cell(cell)])
			g.build_mode = "block"
			var bcell := pc1 + Vector2i(3, -6)
			g.player._place(bcell)
			print("air block placed=%s  platforms placed=%d/5" % [g.world.get_tile(bcell) == g.stage_block(), placed])
		if args.has("maptoggle") and not has_meta("mt") and t > 2.0:
			set_meta("mt", true)
			g.hud.toggle_map()
			print("map visible after toggle: ", g.hud.map_frame.visible, "  button: ", g.hud.map_btn.text)
		if args.has("bosspos") and g.boss_spawned and not has_meta("bp%d" % int(t * 2.0)) and int(t * 2.0) % 1 == 0:
			set_meta("bp%d" % int(t * 2.0), true)
			var rel := []
			for b in g.wave_bosses:
				rel.append(str(Vector2i(b.global_position - g.player.global_position)))
			if g.wave_bosses.size() > 0 and int(t * 2.0) % 2 == 0:
				print("t=%.1f view_top_rel=%d bosses_rel_to_player=%s" % [t, int(g._view_rect().position.y - g.player.global_position.y), ", ".join(rel)])
		if args.has("digtest") and t > 1.5 and not has_meta("dt_done"):
			var w: World = g.world
			var p: Player = g.player
			if not has_meta("dt0"):
				set_meta("dt0", true)
				# 1) platforms vs a bomb blast
				var pc0: Vector2i = w.to_cell(p.global_position)
				for k in range(3, 7):
					w._set_tile(pc0.x + k, pc0.y - 6, DB.T_PLATFORM)
				w.blast(w.cell_center(Vector2i(pc0.x + 5, pc0.y - 6)), 30.0, 5.0)
				var left_ok := 0
				for k in range(3, 7):
					if w.is_platform_cell(Vector2i(pc0.x + k, pc0.y - 6)):
						left_ok += 1
				print("DIGTEST platforms surviving blast: %d/4" % left_ok)
				# 2) blast at a tree gives wood
				var wood0: int = g.wood
				var tree_base := Vector2i(-1, -1)
				var bd := 1e9
				for base in w.props:
					var dd: float = absf(base.x - pc0.x)
					if dd < bd:
						bd = dd
						tree_base = base
				var spr: Sprite2D = w.props[tree_base]
				w.blast(spr.position + spr.texture.get_size() / 2.0, 20.0, 1.0)
				set_meta("wood0", wood0)
				# 3) smart dig: target under the right foot
				var feet_row := floori((p.global_position.y + 10.9) / World.TS)
				var rc := floori((p.global_position.x + 3.9) / World.TS)
				var lc := floori((p.global_position.x - 4.0) / World.TS)
				set_meta("cells", [Vector2i(rc, feet_row), Vector2i(lc, feet_row)])
				print("DIGTEST feet cells right=%s left=%s tiles=%d,%d" % [Vector2i(rc, feet_row), Vector2i(lc, feet_row), w.get_tile(Vector2i(rc, feet_row)), w.get_tile(Vector2i(lc, feet_row))])
			var cells: Array = get_meta("cells")
			# aim at the right-foot cell (it becomes empty once dug) and hold dig
			var screen := g.get_viewport().get_canvas_transform() * w.cell_center(cells[0])
			Input.warp_mouse(screen * 2.0)
			Input.action_press("dig")
			if t > 5.0:
				Input.action_release("dig")
				set_meta("dt_done", true)
				print("DIGTEST wood after tree blast: %d -> %d" % [get_meta("wood0"), g.wood])
				print("DIGTEST after digging: right cell=%d left cell=%d (0 = dug)" % [w.get_tile(cells[0]), w.get_tile(cells[1])])
		if args.has("tunneltest") and t > 1.5:
			var w: World = g.world
			var p: Player = g.player
			if not has_meta("tt"):
				set_meta("tt", true)
				var feet: int = floori((p.global_position.y + 10.5) / World.TS)
				var x0: int = floori(p.global_position.x / World.TS)
				# stone block with a 2-high tunnel through it, floor at the feet row
				for x in range(x0 + 2, x0 + 14):
					for y in range(feet - 6, feet + 1):
						w._set_tile(x, y, DB.T_STONE)
					w._set_tile(x, feet - 1, DB.T_AIR)
					w._set_tile(x, feet - 2, DB.T_AIR)
				for x in range(x0 - 3, x0 + 2):
					w._set_tile(x, feet, DB.T_STONE)
					for y in range(feet - 6, feet):
						w._set_tile(x, y, DB.T_AIR)
				set_meta("tx0", p.global_position.x)
				set_meta("tend", (x0 + 14) * World.TS)
			Input.action_press("move_right")
			if t > 5.5 and not has_meta("tdone"):
				set_meta("tdone", true)
				Input.action_release("move_right")
				print("TUNNEL start_x=%d now_x=%d tunnel_end_x=%d passed=%s" % [get_meta("tx0"), p.global_position.x, get_meta("tend"), p.global_position.x > float(get_meta("tend"))])
		if args.has("bridgetest") and t > 1.5:
			var w: World = g.world
			var p: Player = g.player
			if not has_meta("bt"):
				set_meta("bt", true)
				var feet: int = floori((p.global_position.y + 10.5) / World.TS)
				var x0: int = floori(p.global_position.x / World.TS)
				# flat run-up, then a pit 8 wide and 6 deep, then flat ground again
				for x in range(x0 - 4, x0 + 22):
					for y in range(feet - 8, feet):
						w._set_tile(x, y, DB.T_AIR)
					w._set_tile(x, feet, DB.T_STONE)
				for x in range(x0 + 3, x0 + 11):
					for y in range(feet, feet + 6):
						w._set_tile(x, y, DB.T_AIR)
				g.build_mode = args.get("bridgemode", "block")
				if args.has("fast"):
					g.S.speed = float(args.fast)  # simulate big move-speed upgrades
				g.blocks = 40
				g.wood = 40
				set_meta("feet", feet)
				set_meta("pit_end", (x0 + 11) * World.TS)
			Input.action_press("move_right")
			var aim: Vector2 = p.global_position + Vector2(18, 13)
			Input.warp_mouse((g.get_viewport().get_canvas_transform() * aim) * 2.0)
			Input.action_press("place")
			if t > 4.5 and not has_meta("bdone"):
				set_meta("bdone", true)
				Input.action_release("move_right")
				Input.action_release("place")
				var feet_now := floori((p.global_position.y + 10.5) / World.TS)
				var rows := {}
				for y in range(int(get_meta("feet")) - 8, int(get_meta("feet")) + 6):
					for x in range(floori(float(get_meta("pit_end")) / World.TS) - 14, floori(float(get_meta("pit_end")) / World.TS) + 12):
						if w.is_platform_cell(Vector2i(x, y)):
							rows[y] = int(rows.get(y, 0)) + 1
				print("BRIDGE platforms per row: ", rows)
				print("BRIDGE mode=%s x=%d pit_end=%d crossed=%s feet_row start=%d now=%d fell=%s blocks_left=%d wood_left=%d" % [g.build_mode, p.global_position.x, get_meta("pit_end"), p.global_position.x > float(get_meta("pit_end")), get_meta("feet"), feet_now, feet_now > int(get_meta("feet")), g.blocks, g.wood])
		if args.has("roottest") and not has_meta("rt") and t > 1.5:
			set_meta("rt", true)
			var w: World = g.world
			var roots := 0
			var first := Vector2i(-1, -1)
			for y in w.h:
				for x in w.w:
					if w.get_tile(Vector2i(x, y)) == DB.T_ROOT:
						roots += 1
						if first.x < 0:
							first = Vector2i(x, y)
			var wood0: int = g.wood
			if first.x >= 0:
				w.break_tile(first, true)
			var trees := 0
			for base in w.props:
				trees += 1
			print("ROOTS stage=%d root_tiles=%d choppable_props=%d wood_from_one_root=%d" % [g.stage_index, roots, trees, g.wood - wood0])
		if args.has("lootpanel") and not has_meta("lp") and t > 2.0:
			set_meta("lp", true)
			var opts := []
			for pair in [["ring", 3], ["belt", 2], ["amulet", 1]]:
				var it: Dictionary = Gear.roll_item(0, 6, pair[0])
				it.rarity = pair[1]
				Gear._roll_affixes(it)
				opts.append(it)
			var lp := LootPanel.new()
			lp.game = g
			lp.options = opts
			g.modal_open = true
			g.get_tree().paused = true
			g.overlay_root.add_child(lp)
		if args.has("rungear") and not has_meta("rg") and t > 2.0:
			set_meta("rg", true)
			for k in 3:
				g.take_loot(Gear.roll_item(k % 3, 4))
			g.open_run_gear()
		if args.has("wavecurve") and not has_meta("wc"):
			set_meta("wc", true)
			for w in [2, 5, 11, 12, 13, 15, 19, 20, 25, 30, 40]:
				print("CURVE wave %d step %.1f%% total x%.2f" % [w, Game.wave_step_percent(w), Game.wave_growth_mult(w)])
		if args.has("chest") and not has_meta("ch") and t > 2.0:
			set_meta("ch", true)
			g.open_chest(1)
		if args.has("die") and not has_meta("die") and t > float(args.die):
			set_meta("die", true)
			g.player.invuln = 0.0
			g.player.take_damage(99999.0, true)
		if args.has("dig"):
			var target: Vector2 = g.player.global_position + Vector2(12, 14)
			var screen := g.get_viewport().get_canvas_transform() * target
			Input.warp_mouse(screen * 2.0)
			Input.action_press("dig")
		if args.has("oneshot"):
			g.S.boss_dmg = 60.0
		if args.has("speed") and not has_meta("sp") and t > 1.0:
			set_meta("sp", true)
			g.set_speed(int(args.speed))
		if args.has("items"):
			if not has_meta("items_given"):
				set_meta("items_given", true)
				for id in String(args["items"]).split("+"):
					g._add_item(id, 3)
		for c in g.overlay_root.get_children():
			if c is LevelUpPanel and t > 0.0 and args.has("play"):
				if c.options.size() > 0:
					c._choose(c.options[0])
				else:
					c._close()
			elif c is ChestPanel and args.has("play"):
				c._choose(0)
			elif c is LootPanel and args.has("play") and not args.has("keeploot"):
				c._choose(0)
	if g is Game and g.player != null and int(t * 10.0) % (10 if args.has("bury") else 50) == 0 and not has_meta("p%d" % int(t)):
		set_meta("p%d" % int(t), true)
		if args.has("bury"):
			var buried := 0
			for it in g.pickups.items:
				if g.world.is_solid_at(it.pos):
					buried += 1
			print("pickups=%d buried=%d" % [g.pickups.items.size(), buried])
		if g.tutorial_active():
			print("tutorial step=%s" % g.tutorial.current())
		if g.boss_spawned:
			print("wave=%d bosses=%d speed=%d loot=%d hp=%d/%d" % [g.wave, g.wave_bosses.size(), g.speed, g.loot_gained.size(), g.player.hp, g.player.max_hp])
		print("t=%d fps=%d enemies=%d lvl=%d kills=%d gold=%d hp=%d proj=%d" % [g.time, Engine.get_frames_per_second(), g.enemies.size(), g.level, g.kills, g.gold_run, g.player.hp, g.proj_root.get_child_count()])
	if args.has("report") and g is Game and g.run_over and not has_meta("reported"):
		set_meta("reported", true)
		var r: Dictionary = Meta.last_run
		var dmg: Dictionary = r.damage
		var parts := []
		for k in dmg:
			parts.append("%s=%d" % [k, dmg[k]])
		var tk := []
		for k in r.get("taken", {}):
			tk.append("%s=%d" % [k, r.taken[k]])
		print("TAKEN " + ", ".join(tk))
		print("REPORT stage=%d victory=%s time=%d level=%d kills=%d gold=%d wave=%d build=%s dmg={%s}" % [r.stage, r.victory, r.time, r.level, r.kills, r.total, r.get("wave", 0), str(r.weapons), ", ".join(parts)])
		get_tree().quit()
	if shots.size() > 0 and t >= shots[0]:
		shots.pop_front()
		var img := get_viewport().get_texture().get_image()
		var out: String = args.get("out", "user://")
		var path := "%s/shot_%s_%d.png" % [out, args.get("scene", "x"), int(t)]
		img.save_png(path)
		print("saved ", path)
		if shots.is_empty():
			get_tree().quit()


## Kites away from nearby enemies, flies over crowds, otherwise collects xp shards.
func _smart_bot(g: Game) -> void:
	var p: Player = g.player
	var pos := p.global_position
	var threat := Vector2.ZERO
	var close := 0
	for e in g.query_enemies(pos, 110.0):
		var d: Vector2 = pos - e.global_position
		var w := 1.0 / maxf(d.length(), 8.0)
		threat += d.normalized() * w * (3.0 if e.is_boss else 1.0)
		if d.length() < 45.0:
			close += 1
	var dir := 0.0
	if threat.length() > 0.004:
		dir = signf(threat.x) if absf(threat.x) > 0.001 else 1.0
	else:
		var best := Vector2.ZERO
		var bd := 1e9
		for it in g.pickups.items:
			var dd: float = it.pos.distance_squared_to(pos)
			if dd < bd:
				bd = dd
				best = it.pos
		if bd < 250.0 * 250.0:
			dir = signf(best.x - pos.x)
	# don't run into world edges
	if pos.x < 60.0:
		dir = 1.0
	elif pos.x > g.world.world_size().x - 60.0:
		dir = -1.0
	Input.action_release("move_left")
	Input.action_release("move_right")
	if dir > 0.0:
		Input.action_press("move_right")
	elif dir < 0.0:
		Input.action_press("move_left")
	var want_up := close >= 2 or threat.y < -0.01 or p.is_on_wall()
	if want_up and (p.is_on_floor() or p.fuel > 0.25):
		Input.action_press("jump")
	else:
		Input.action_release("jump")
	if g.S.dash and close >= 3:
		Input.action_press("dash")
	else:
		Input.action_release("dash")


## Level-up heuristic: upgrade owned weapons, then take new weapons, then passives.
func _best_option(g: Game, opts: Array) -> String:
	var best: String = opts[0]
	var best_score := -1.0
	for id in opts:
		var item: Dictionary = DB.ITEMS[id]
		var lvl := g.item_level(id)
		var score := 1.0
		if item.type == "weapon":
			score = 5.0 if lvl > 0 else 4.0
		elif id in ["power_core", "iron_heart", "overclock_chip", "duplicator"]:
			score = 3.0
		if score > best_score:
			best_score = score
			best = id
	return best


var _tb_t := 0.0
var _tb_step := ""


## Performs whatever the current tutorial step asks, through real inputs where possible.
func _tutorial_bot(g: Game) -> void:
	var step: String = g.tutorial.current()
	if step != _tb_step:
		_tb_step = step
		_tb_t = 0.0
		print("TUTORIAL STEP ", step, " at t=", snapped(t, 0.1))
		for a in ["move_left", "move_right", "jump", "dig", "place", "down"]:
			Input.action_release(a)
	_tb_t += get_process_delta_time()
	var p: Player = g.player
	var w: World = g.world
	var pc := w.to_cell(p.global_position)
	match step:
		"move":
			Input.action_press("move_right")
		"jump":
			if fmod(_tb_t, 0.6) < 0.1:
				Input.action_press("jump")
			else:
				Input.action_release("jump")
		"jet":
			Input.action_press("jump")
		"dig":
			for c in [pc + Vector2i(1, 2), pc + Vector2i(-1, 2), pc + Vector2i(1, 1), pc + Vector2i(0, 2), pc + Vector2i(2, 2)]:
				if w.can_break(c):
					_aim(g, w.cell_center(c))
					Input.action_press("dig")
					return
		"chop":
			var best := Vector2i(-1, -1)
			var bd := 1e9
			for base in w.props:
				var d: float = absf(base.x - pc.x)
				if d < bd:
					bd = d
					best = base
			if best.x < 0:
				return
			Input.action_release("move_left")
			Input.action_release("move_right")
			if bd > 3:
				Input.action_press("move_right" if best.x > pc.x else "move_left")
				Input.action_release("dig")
			else:
				_aim(g, w.cell_center(best + Vector2i(0, -2)))
				Input.action_press("dig")
		"platform":
			if g.build_mode != "platform":
				g.toggle_build_mode()
			_place_somewhere(g, pc)
		"drop":
			if not has_meta("teleported"):
				for y in range(pc.y - 6, pc.y + 6):
					for x in range(pc.x - 8, pc.x + 9):
						if w.is_platform_cell(Vector2i(x, y)) and w.get_tile(Vector2i(x, y - 1)) == DB.T_AIR and w.get_tile(Vector2i(x, y - 2)) == DB.T_AIR:
							p.global_position = Vector2(x * World.TS + 4, y * World.TS - 10)
							p.velocity = Vector2.ZERO
							set_meta("teleported", true)
							return
			elif p.is_on_floor():
				Input.action_press("down")
				if fmod(_tb_t, 0.4) < 0.1:
					Input.action_press("jump")
				else:
					Input.action_release("jump")
		"block":
			if g.build_mode != "block":
				g.toggle_build_mode()
			_place_somewhere(g, pc)


func _place_somewhere(g: Game, pc: Vector2i) -> void:
	Input.action_release("place")
	if fmod(_tb_t, 0.25) > 0.05:
		return
	for dy in range(-3, 3):
		for dx in [3, 4, 5, -3, -4, 2]:
			var c := pc + Vector2i(dx, dy)
			if g.world.can_place(c):
				_aim(g, g.world.cell_center(c))
				Input.action_press("place")
				return


func _aim(g: Game, world_pos: Vector2) -> void:
	var screen := g.get_viewport().get_canvas_transform() * world_pos
	Input.warp_mouse(screen * 2.0)

