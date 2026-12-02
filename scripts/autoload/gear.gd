extends Node
## Equipment dropped by stage bosses: generation, rarity, affixes, legendary uniques, gold sinks
## (reroll / upgrade), equipping and the stat bonuses gear gives a run. Data lives in Meta.gear.
##
## Item level = the boss wave the item dropped from (1 boss = lvl 1, 2 bosses = lvl 2, 4 = lvl 3...).
## Affix values scale with item level but level off, so gear always improves yet converges.

const SLOTS := ["helmet", "shoulders", "chest", "gloves", "belt", "amulet", "ring1", "ring2", "boots", "offhand"]

## which item types each stage's boss drops
const STAGE_TYPES := [["ring", "amulet", "belt"], ["helmet", "chest", "boots"], ["gloves", "shoulders", "offhand"]]

## Every type has 4 base items. A base always carries its implicit stat and rolls its random
## affixes from its own pool, so each one pushes a different build.
const TYPES := {
	"ring": {"name": "Ring", "icon": "gear_ring", "slots": ["ring1", "ring2"], "bases": [
		{"name": "Ruby Band", "implicit": "might", "pool": ["might", "area", "cooldown", "boss_dmg", "crit"]},
		{"name": "Sapphire Loop", "implicit": "crit", "pool": ["crit", "crit_dmg", "might", "cooldown", "xp"]},
		{"name": "Emerald Ring", "implicit": "heal_kill", "pool": ["heal_kill", "regen", "max_hp", "dmg_reduction", "xp"]},
		{"name": "Onyx Signet", "implicit": "boss_dmg", "pool": ["boss_dmg", "crit_dmg", "might", "armor", "cooldown"]},
	]},
	"amulet": {"name": "Amulet", "icon": "gear_amulet", "slots": ["amulet"], "bases": [
		{"name": "Scholar's Pendant", "implicit": "xp", "pool": ["xp", "magnet", "gold", "area", "regen"]},
		{"name": "Gilded Locket", "implicit": "gold", "pool": ["gold", "magnet", "xp", "speed", "heal_kill"]},
		{"name": "Storm Talisman", "implicit": "area", "pool": ["area", "cooldown", "might", "crit", "xp"]},
		{"name": "Lifebloom Charm", "implicit": "regen", "pool": ["regen", "max_hp", "heal_kill", "dmg_reduction", "magnet"]},
	]},
	"belt": {"name": "Belt", "icon": "gear_belt", "slots": ["belt"], "bases": [
		{"name": "Leather Strap", "implicit": "max_hp", "pool": ["max_hp", "regen", "armor", "fuel", "speed"]},
		{"name": "Iron Girdle", "implicit": "armor", "pool": ["armor", "dmg_reduction", "max_hp", "regen", "boss_dmg"]},
		{"name": "Fuel Harness", "implicit": "fuel", "pool": ["fuel", "speed", "magnet", "cooldown", "max_hp"]},
		{"name": "Bandolier", "implicit": "cooldown", "pool": ["cooldown", "might", "area", "crit", "fuel"]},
	]},
	"helmet": {"name": "Helmet", "icon": "gear_helmet", "slots": ["helmet"], "bases": [
		{"name": "Miner's Helm", "implicit": "max_hp", "pool": ["max_hp", "armor", "xp", "magnet", "regen"]},
		{"name": "Hunter's Hood", "implicit": "crit", "pool": ["crit", "crit_dmg", "speed", "xp", "might"]},
		{"name": "Sage Circlet", "implicit": "xp", "pool": ["xp", "area", "cooldown", "gold", "regen"]},
		{"name": "Warlord Visor", "implicit": "boss_dmg", "pool": ["boss_dmg", "might", "armor", "max_hp", "crit_dmg"]},
	]},
	"chest": {"name": "Chestplate", "icon": "gear_chest", "slots": ["chest"], "bases": [
		{"name": "Plate Cuirass", "implicit": "armor", "pool": ["armor", "max_hp", "dmg_reduction", "regen", "boss_dmg"]},
		{"name": "Bloodweave Vest", "implicit": "heal_kill", "pool": ["heal_kill", "regen", "max_hp", "might", "speed"]},
		{"name": "Flight Jacket", "implicit": "fuel", "pool": ["fuel", "speed", "dmg_reduction", "magnet", "cooldown"]},
		{"name": "Arcane Robe", "implicit": "area", "pool": ["area", "cooldown", "xp", "crit", "regen"]},
	]},
	"boots": {"name": "Boots", "icon": "gear_boots", "slots": ["boots"], "bases": [
		{"name": "Sprint Boots", "implicit": "speed", "pool": ["speed", "fuel", "magnet", "dmg_reduction", "xp"]},
		{"name": "Iron Greaves", "implicit": "dmg_reduction", "pool": ["dmg_reduction", "armor", "max_hp", "regen", "speed"]},
		{"name": "Prospector Boots", "implicit": "gold", "pool": ["gold", "magnet", "xp", "speed", "fuel"]},
		{"name": "Rocket Soles", "implicit": "fuel", "pool": ["fuel", "speed", "cooldown", "crit", "might"]},
	]},
	"gloves": {"name": "Gloves", "icon": "gear_gloves", "slots": ["gloves"], "bases": [
		{"name": "Brawler Wraps", "implicit": "might", "pool": ["might", "area", "boss_dmg", "heal_kill", "crit"]},
		{"name": "Duelist Gloves", "implicit": "crit_dmg", "pool": ["crit_dmg", "crit", "cooldown", "might", "speed"]},
		{"name": "Tinker Gauntlets", "implicit": "cooldown", "pool": ["cooldown", "area", "xp", "crit", "might"]},
		{"name": "Grave Grips", "implicit": "heal_kill", "pool": ["heal_kill", "might", "regen", "crit_dmg", "max_hp"]},
	]},
	"shoulders": {"name": "Pauldrons", "icon": "gear_shoulders", "slots": ["shoulders"], "bases": [
		{"name": "Titan Mantle", "implicit": "max_hp", "pool": ["max_hp", "armor", "dmg_reduction", "regen", "boss_dmg"]},
		{"name": "Spiked Pauldrons", "implicit": "might", "pool": ["might", "armor", "area", "boss_dmg", "crit_dmg"]},
		{"name": "Mage Epaulets", "implicit": "area", "pool": ["area", "cooldown", "xp", "crit", "regen"]},
		{"name": "Hawk Spaulders", "implicit": "crit", "pool": ["crit", "speed", "crit_dmg", "fuel", "might"]},
	]},
	"offhand": {"name": "Offhand", "icon": "gear_offhand", "slots": ["offhand"], "bases": [
		{"name": "Tower Shield", "implicit": "dmg_reduction", "pool": ["dmg_reduction", "armor", "max_hp", "regen", "boss_dmg"]},
		{"name": "Spell Orb", "implicit": "area", "pool": ["area", "cooldown", "crit", "might", "xp"]},
		{"name": "War Banner", "implicit": "boss_dmg", "pool": ["boss_dmg", "might", "crit_dmg", "area", "heal_kill"]},
		{"name": "Lucky Coin", "implicit": "gold", "pool": ["gold", "xp", "magnet", "crit", "speed"]},
	]},
}

const RARITIES := [
	{"name": "Common", "color": Color("c8c8d0"), "affixes": 1},
	{"name": "Rare", "color": Color("4a9cff"), "affixes": 2},
	{"name": "Epic", "color": Color("b464ff"), "affixes": 3},
	{"name": "Legendary", "color": Color("ff9a30"), "affixes": 3},
]

## Affix ranges at item level 1. pct = shown as a percentage.
const AFFIXES := {
	"might": {"min": 0.03, "max": 0.06, "pct": true, "text": "damage", "prefix": "Brutal"},
	"area": {"min": 0.03, "max": 0.06, "pct": true, "text": "area", "prefix": "Vast"},
	"cooldown": {"min": 0.02, "max": 0.04, "pct": true, "text": "cooldown", "neg": true, "prefix": "Quick"},
	"max_hp": {"min": 8.0, "max": 15.0, "pct": false, "text": "max health", "prefix": "Sturdy"},
	"armor": {"min": 0.5, "max": 1.5, "pct": false, "text": "armor", "prefix": "Plated"},
	"regen": {"min": 0.1, "max": 0.2, "pct": false, "text": "health regen/s", "prefix": "Living"},
	"speed": {"min": 0.02, "max": 0.04, "pct": true, "text": "move speed", "prefix": "Swift"},
	"magnet": {"min": 0.05, "max": 0.10, "pct": true, "text": "pickup range", "prefix": "Magnetic"},
	"xp": {"min": 0.03, "max": 0.06, "pct": true, "text": "experience", "prefix": "Wise"},
	"gold": {"min": 0.04, "max": 0.08, "pct": true, "text": "gold", "prefix": "Gilded"},
	"crit": {"min": 0.01, "max": 0.03, "pct": true, "text": "crit chance", "prefix": "Keen"},
	"crit_dmg": {"min": 0.10, "max": 0.20, "pct": true, "text": "crit damage", "prefix": "Savage"},
	"boss_dmg": {"min": 0.05, "max": 0.10, "pct": true, "text": "damage to bosses", "prefix": "Slayer's"},
	"dmg_reduction": {"min": 0.01, "max": 0.025, "pct": true, "text": "damage taken", "neg": true, "prefix": "Warded"},
	"fuel": {"min": 0.05, "max": 0.10, "pct": true, "text": "jetpack fuel", "prefix": "Soaring"},
	"heal_kill": {"min": 0.10, "max": 0.25, "pct": false, "text": "health per kill", "prefix": "Vampiric"},
}

## One unique power per item type, only on Legendary items. Not affected by level or upgrades.
const UNIQUES := {
	"ring": {"name": "Band of Echoes", "desc": "+1 projectile for all weapons.", "stats": {"amount": 1.0}},
	"amulet": {"name": "Moth-Heart Locket", "desc": "+1 revive per run.", "stats": {"revive": 1.0}},
	"belt": {"name": "Prospector's Girdle", "desc": "+100% dig speed, +50% gold from ore.", "stats": {"dig": 1.0, "ore": 0.5}},
	"helmet": {"name": "Crown of Choices", "desc": "Level-ups offer one more choice.", "stats": {"choices": 1.0}},
	"chest": {"name": "Obsidian Heartplate", "desc": "-10% damage taken.", "stats": {"dmg_reduction": 0.10}},
	"boots": {"name": "Rocket Treads", "desc": "+100% jetpack fuel, -30% dash cooldown.", "stats": {"fuel": 1.0, "dash_cd": 0.3}},
	"gloves": {"name": "Stormgrip Gauntlets", "desc": "+50% critical damage.", "stats": {"crit_dmg": 0.5}},
	"shoulders": {"name": "Titan Pauldrons", "desc": "+60 max health.", "stats": {"max_hp": 60.0}},
	"offhand": {"name": "Veteran's Focus", "desc": "Starting items begin 1 level higher.", "stats": {"start_level": 1.0}},
}

const MAX_UPGRADE := 5
const STASH_LIMIT := 80
const SOLD_LIMIT := 50  # recently sold items that can be bought back


# ------------------------------------------------------------------ levels & scaling
## Item level for a drop from boss wave `wave` (1-based).
func level_for_wave(wave: int) -> int:
	return maxi(1, wave)


## Affix multiplier for an item level: 1.0 at lvl 1, levels off near 3.5x.
func value_scale(ilvl: int) -> float:
	return 1.0 + 2.5 * (1.0 - exp(-float(ilvl - 1) / 4.0))


# ------------------------------------------------------------------ generation
func roll_rarity(wave: int) -> int:
	var luck := float(mini(wave, 20))
	var legendary := minf(0.01 + 0.006 * luck, 0.12)
	var epic := minf(0.08 + 0.02 * luck, 0.35)
	var rare := 0.32
	var r := randf()
	if r < legendary:
		return 3
	if r < legendary + epic:
		return 2
	if r < legendary + epic + rare:
		return 1
	return 0


func roll_item(stage_idx: int, wave: int, forced_type := "") -> Dictionary:
	var types: Array = STAGE_TYPES[clampi(stage_idx, 0, 2)]
	var type: String = forced_type if forced_type != "" else types[randi() % types.size()]
	var item := {
		"uid": 0, "type": type, "base": randi() % 4, "rarity": roll_rarity(wave), "ilvl": level_for_wave(wave),
		"implicit": 0.0, "affixes": [], "upgrade": 0, "rerolls": 0, "stage": stage_idx,
	}
	_roll_affixes(item)
	return item


func base_of(item: Dictionary) -> Dictionary:
	return TYPES[item.type].bases[clampi(int(item.get("base", 0)), 0, 3)]


## Rolls the implicit value and the random affixes (from the base's pool, implicit stat excluded).
func _roll_affixes(item: Dictionary) -> void:
	var base := base_of(item)
	var s := value_scale(item.ilvl)
	var imp: Dictionary = AFFIXES[base.implicit]
	item.implicit = randf_range(imp.min, imp.max) * 1.5 * s
	var pool: Array = base.pool.duplicate()
	pool.erase(base.implicit)
	pool.shuffle()
	var n: int = RARITIES[item.rarity].affixes
	var list := []
	for i in mini(n, pool.size()):
		var a: Dictionary = AFFIXES[pool[i]]
		list.append([pool[i], randf_range(a.min, a.max) * s])
	item.affixes = list
	item.name = _make_name(item)


func _make_name(item: Dictionary) -> String:
	if item.rarity == 3:
		return UNIQUES[item.type].name
	var base: String = base_of(item).name
	if item.affixes.is_empty():
		return base
	var best = item.affixes[0]
	for a in item.affixes:
		if a[1] / AFFIXES[a[0]].max > best[1] / AFFIXES[best[0]].max:
			best = a
	return "%s %s" % [AFFIXES[best[0]].prefix, base]


# ------------------------------------------------------------------ values & text
func affix_value(item: Dictionary, a: Array) -> float:
	return float(a[1]) * (1.0 + 0.1 * int(item.get("upgrade", 0)))


func affix_text(stat: String, value: float) -> String:
	var a: Dictionary = AFFIXES[stat]
	var sign := "-" if a.get("neg", false) else "+"
	if a.pct:
		return "%s%s%% %s" % [sign, _num(value * 100.0), a.text]
	return "%s%s %s" % [sign, _num(value), a.text]


func _num(v: float) -> String:
	if absf(v - roundf(v)) < 0.05 or v >= 10.0:
		return str(int(roundf(v)))
	return "%.1f" % v


func implicit_value(item: Dictionary) -> float:
	return float(item.get("implicit", 0.0)) * (1.0 + 0.1 * int(item.get("upgrade", 0)))


## First line is the base's implicit stat, then the random affixes, then a legendary's unique.
func describe(item: Dictionary) -> Array:
	var out := [affix_text(base_of(item).implicit, implicit_value(item))]
	for a in item.affixes:
		out.append(affix_text(a[0], affix_value(item, a)))
	if item.rarity == 3:
		out.append("UNIQUE: " + String(UNIQUES[item.type].desc))
	return out


func rarity_color(item: Dictionary) -> Color:
	return RARITIES[item.rarity].color


func icon(item: Dictionary) -> Texture2D:
	return DB.icon("%s_%d" % [TYPES[item.type].icon, clampi(int(item.get("base", 0)), 0, 3)])


## Every stat an item gives (implicit + affixes, upgrades included), summed per stat.
func item_stats(item: Dictionary) -> Dictionary:
	var out := {}
	if item.is_empty():
		return out
	var imp: String = base_of(item).implicit
	out[imp] = implicit_value(item)
	for a in item.affixes:
		out[a[0]] = float(out.get(a[0], 0.0)) + affix_value(item, a)
	return out


## "+2.1%" / "-1.5" style difference for one stat.
func diff_text(stat: String, diff: float) -> String:
	var a: Dictionary = AFFIXES[stat]
	var sign := "+" if diff >= 0.0 else "-"
	var v := absf(diff)
	if a.pct:
		return "%s%s%%" % [sign, _num(v * 100.0)]
	return "%s%s" % [sign, _num(v)]


## Rough strength for comparing items of the same slot.
func power(item: Dictionary) -> float:
	if item.is_empty():
		return 0.0
	var p := implicit_value(item) / float(AFFIXES[base_of(item).implicit].max)
	for a in item.affixes:
		p += affix_value(item, a) / float(AFFIXES[a[0]].max)
	if item.rarity == 3:
		p += 3.0
	return p


# ------------------------------------------------------------------ gold sinks
func reroll_cost(item: Dictionary) -> int:
	var base := 40.0 * (1 + int(item.rarity)) * float(item.ilvl)
	return int(round(base * pow(1.8, int(item.get("rerolls", 0)))))


func upgrade_cost(item: Dictionary) -> int:
	var base := 60.0 * (1 + int(item.rarity)) * float(item.ilvl)
	return int(round(base * pow(2.0, int(item.get("upgrade", 0)))))


func salvage_value(item: Dictionary) -> int:
	return int(round(10.0 * (1 + int(item.rarity) * 2) * float(item.ilvl)))


## Re-rolls which stats the item has and their values (rarity, level and unique stay).
func reroll(uid: int) -> bool:
	var item := find(uid)
	if item.is_empty():
		return false
	var cost := reroll_cost(item)
	if Meta.gold < cost:
		return false
	Meta.gold -= cost
	item.rerolls = int(item.get("rerolls", 0)) + 1
	_roll_affixes(item)
	Meta.gold_changed.emit(Meta.gold)
	Meta.save_game()
	return true


func upgrade(uid: int) -> bool:
	var item := find(uid)
	if item.is_empty() or int(item.upgrade) >= MAX_UPGRADE:
		return false
	var cost := upgrade_cost(item)
	if Meta.gold < cost:
		return false
	Meta.gold -= cost
	item.upgrade = int(item.upgrade) + 1
	Meta.gold_changed.emit(Meta.gold)
	Meta.save_game()
	return true


func salvage(uid: int) -> int:
	var item := find(uid)
	if item.is_empty():
		return 0
	unequip_uid(uid)
	Meta.gear.items.erase(item)
	var g := salvage_value(item)
	Meta.add_gold(g)
	# remember it so it can be bought back for the same price
	var sold: Array = Meta.gear.get("sold", [])
	sold.append({"item": item, "price": g})
	while sold.size() > SOLD_LIMIT:
		sold.pop_front()
	Meta.gear["sold"] = sold
	Meta.save_game()
	return g


func sold_items() -> Array:
	return Meta.gear.get("sold", [])


## Buys back a recently sold item (index into sold_items()) for the price it sold for.
func buyback(index: int) -> bool:
	var sold: Array = sold_items()
	if index < 0 or index >= sold.size():
		return false
	var entry: Dictionary = sold[index]
	var price := int(entry.price)
	if Meta.gold < price or Meta.gear.items.size() >= STASH_LIMIT:
		return false
	Meta.gold -= price
	sold.remove_at(index)
	Meta.gear.items.append(entry.item)
	Meta.gold_changed.emit(Meta.gold)
	Meta.save_game()
	return true


# ------------------------------------------------------------------ inventory
func items() -> Array:
	return Meta.gear.items


func find(uid: int) -> Dictionary:
	for it in Meta.gear.items:
		if int(it.uid) == uid:
			return it
	return {}


func equipped(slot: String) -> Dictionary:
	var uid = Meta.gear.equipped.get(slot, -1)
	if uid == null or int(uid) < 0:
		return {}
	return find(int(uid))


func is_equipped(uid: int) -> bool:
	for s in Meta.gear.equipped:
		if int(Meta.gear.equipped[s]) == uid:
			return true
	return false


## Best slot for an item: an empty compatible slot, else the weakest compatible one.
func target_slot(item: Dictionary) -> String:
	var slots: Array = TYPES[item.type].slots
	var best: String = slots[0]
	var best_p := INF
	for s in slots:
		var cur := equipped(s)
		if cur.is_empty():
			return s
		var p := power(cur)
		if p < best_p:
			best_p = p
			best = s
	return best


func equip(uid: int, slot := "") -> void:
	var item := find(uid)
	if item.is_empty():
		return
	unequip_uid(uid)
	if slot == "" or not slot in TYPES[item.type].slots:
		slot = target_slot(item)
	Meta.gear.equipped[slot] = uid
	Meta.save_game()


func unequip(slot: String) -> void:
	Meta.gear.equipped.erase(slot)
	Meta.save_game()


func unequip_uid(uid: int) -> void:
	for s in Meta.gear.equipped.keys():
		if int(Meta.gear.equipped[s]) == uid:
			Meta.gear.equipped.erase(s)


## Adds a new drop. It is only put on when its slot is empty - it never replaces worn gear
## by itself (use WEAR / E for that). Returns true if it was equipped.
func add_item(item: Dictionary) -> bool:
	item.uid = int(Meta.gear.next_uid)
	Meta.gear.next_uid = int(Meta.gear.next_uid) + 1
	Meta.gear.items.append(item)
	var slot := target_slot(item)
	var cur := equipped(slot)
	var equip_it := cur.is_empty()
	if equip_it:
		Meta.gear.equipped[slot] = int(item.uid)
	_enforce_stash_limit()
	Meta.save_game()
	return equip_it


func _enforce_stash_limit() -> void:
	while Meta.gear.items.size() > STASH_LIMIT:
		var worst := {}
		for it in Meta.gear.items:
			if is_equipped(int(it.uid)):
				continue
			if worst.is_empty() or power(it) < power(worst):
				worst = it
		if worst.is_empty():
			return
		salvage(int(worst.uid))


# ------------------------------------------------------------------ bonuses
## Sum of a stat over everything equipped (affixes + legendary uniques).
func bonus(stat: String) -> float:
	var total := 0.0
	for s in Meta.gear.equipped:
		var item := equipped(s)
		if item.is_empty():
			continue
		if base_of(item).implicit == stat:
			total += implicit_value(item)
		for a in item.affixes:
			if a[0] == stat:
				total += affix_value(item, a)
		if item.rarity == 3:
			total += float(UNIQUES[item.type].stats.get(stat, 0.0))
	return total


func all_bonuses() -> Dictionary:
	var out := {}
	for stat in AFFIXES.keys() + ["amount", "revive", "dig", "ore", "choices", "dash_cd", "start_level"]:
		var v := bonus(stat)
		if v != 0.0:
			out[stat] = v
	return out
