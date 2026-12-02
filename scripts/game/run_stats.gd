class_name RunStats
extends RefCounted
## Combined player stats for one run: base values + skill tree + passive items + equipped gear.

var max_hp := 100.0
var armor := 0.0
var regen := 0.0
var speed := 1.0
var fuel := 1.0
var recharge := 1.0
var might := 1.0
var cooldown := 1.0
var area := 1.0
var amount := 0
var crit := 0.05
var magnet := 40.0
var xp := 1.0
var gold := 1.0
var ore := 1.0
var dig := 1.0
var reach := 5.0
var rerolls := 0
var choices := 3
var revive := 0
var dash := false
var afterburn := false
var veteran := false
var crit_dmg := 2.0  # critical hit damage multiplier
var boss_dmg := 0.0  # extra damage dealt to bosses
var dmg_reduction := 0.0  # fraction of incoming damage removed
var heal_kill := 0.0  # health restored per kill
var dash_cd := 1.0  # dash cooldown multiplier
var start_level := 0  # extra levels on starting items
var wide_bore := false  # digging clears a walk-through tunnel
var lava_ward := 0.0  # fraction of lava damage blocked (1.0 = immune)


func compute(passives: Dictionary) -> void:
	var p := {}
	for id in passives:
		var item: Dictionary = DB.ITEMS[id]
		p[item.stat] = float(p.get(item.stat, 0.0)) + float(item.per_level) * int(passives[id])
	var g := Gear.all_bonuses()
	max_hp = 100.0 + Meta.bonus("max_hp") + p.get("max_hp", 0.0) + g.get("max_hp", 0.0)
	armor = Meta.bonus("armor") + p.get("armor", 0.0) + g.get("armor", 0.0)
	regen = Meta.bonus("regen") + p.get("regen", 0.0) + g.get("regen", 0.0)
	speed = 1.0 + Meta.bonus("speed") + p.get("speed", 0.0) + g.get("speed", 0.0)
	fuel = 1.0 + Meta.bonus("fuel") + p.get("fuel", 0.0) + g.get("fuel", 0.0)
	recharge = 1.0 + Meta.bonus("recharge")
	might = 1.0 + Meta.bonus("might") + p.get("might", 0.0) + g.get("might", 0.0)
	cooldown = maxf(0.35, 1.0 - Meta.bonus("cooldown") - p.get("cooldown", 0.0) - g.get("cooldown", 0.0))
	area = 1.0 + Meta.bonus("area") + p.get("area", 0.0) + g.get("area", 0.0)
	amount = int(Meta.bonus("amount") + p.get("amount", 0.0) + g.get("amount", 0.0))
	crit = minf(1.0, 0.05 + Meta.bonus("crit") + p.get("crit", 0.0) + g.get("crit", 0.0))
	magnet = 40.0 * (1.0 + Meta.bonus("magnet") + p.get("magnet", 0.0) + g.get("magnet", 0.0))
	xp = 1.0 + Meta.bonus("xp") + p.get("xp", 0.0) + g.get("xp", 0.0)
	gold = 1.0 + Meta.bonus("gold") + g.get("gold", 0.0)
	ore = 1.0 + Meta.bonus("ore") + g.get("ore", 0.0)
	dig = 1.0 + Meta.bonus("dig") + g.get("dig", 0.0)
	reach = 5.0 + Meta.bonus("reach")
	rerolls = int(Meta.bonus("reroll"))
	choices = 3 + int(Meta.bonus("choices") + g.get("choices", 0.0))
	revive = int(Meta.bonus("revive") + g.get("revive", 0.0))
	crit_dmg = 2.0 + g.get("crit_dmg", 0.0)
	boss_dmg = g.get("boss_dmg", 0.0)
	dmg_reduction = minf(0.6, g.get("dmg_reduction", 0.0))
	heal_kill = g.get("heal_kill", 0.0)
	dash_cd = maxf(0.3, 1.0 - Meta.bonus("dash_cd") - g.get("dash_cd", 0.0))
	start_level = int(g.get("start_level", 0.0))
	wide_bore = Meta.bonus("wide_bore") > 0.0
	lava_ward = clampf(Meta.bonus("lava_ward"), 0.0, 1.0)
	dash = Meta.bonus("dash") > 0.0
	afterburn = Meta.bonus("afterburn") > 0.0
	veteran = Meta.bonus("veteran") > 0.0
