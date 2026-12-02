class_name GearUI
extends RefCounted
## Shared widgets for showing gear items (loot panel, GEAR tab, results).


## Square slot with the item's icon and a rarity-coloured frame. Empty slot when item is {}.
static func slot(item: Dictionary, px := 28, placeholder := "") -> PanelContainer:
	var color := Gear.rarity_color(item) if not item.is_empty() else UIKit.C_BORDER
	var bg := Color("0c0e1c") if item.is_empty() else color.darkened(0.78)
	var p := UIKit.panel(bg, color, 2)
	p.custom_minimum_size = Vector2(px, px)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex: Texture2D = null
	if not item.is_empty():
		tex = Gear.icon(item)
	elif placeholder != "":
		tex = DB.icon(placeholder)
	if tex:
		var r := UIKit.icon_rect(tex, px - 8)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if item.is_empty():
			r.modulate = Color(1, 1, 1, 0.18)
		p.add_child(r)
	return p


## Name, rarity / type / level line and every stat line of an item.
static func info(item: Dictionary, width := 200) -> VBoxContainer:
	var v := UIKit.vbox(1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var name := UIKit.label(String(item.name).to_upper(), 8, Gear.rarity_color(item))
	v.add_child(name)
	var up := int(item.get("upgrade", 0))
	var sub := "%s %s  LV %d" % [Gear.RARITIES[item.rarity].name.to_upper(), String(Gear.TYPES[item.type].name).to_upper(), item.ilvl]
	if up > 0:
		sub += "  +%d" % up
	v.add_child(UIKit.label(sub, 8, UIKit.C_DIM))
	var lines := Gear.describe(item)
	for i in lines.size():
		var col := UIKit.C_ACCENT_2 if i == 0 else UIKit.C_TEXT
		if String(lines[i]).begins_with("UNIQUE"):
			col = Gear.RARITIES[3].color
		var l := UIKit.label(("* " if i == 0 else "  ") + String(lines[i]).to_upper(), 8, col)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.custom_minimum_size = Vector2(width, 0)
		v.add_child(l)
	for c in v.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


## Stat-by-stat comparison against the item worn in the same slot: every line shows the new
## value and how much it goes up (green) or down (red).
static func compare(item: Dictionary, width := 200) -> VBoxContainer:
	var v := UIKit.vbox(1)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cur := Gear.equipped(Gear.target_slot(item))
	if not cur.is_empty() and int(cur.uid) == int(item.get("uid", -1)):
		v.add_child(UIKit.label("CURRENTLY EQUIPPED", 8, UIKit.C_ACCENT))
		return v
	if cur.is_empty():
		v.add_child(UIKit.label("VS: EMPTY SLOT - EVERY STAT IS A GAIN", 8, UIKit.C_GOOD))
	else:
		var head := UIKit.hbox(4)
		head.add_child(UIKit.label("VS:", 8, UIKit.C_DIM))
		head.add_child(UIKit.label(String(cur.name).to_upper(), 8, Gear.rarity_color(cur)))
		v.add_child(head)
	var a := Gear.item_stats(item)
	var b := Gear.item_stats(cur)
	var order := a.keys()
	for k in b.keys():
		if not k in order:
			order.append(k)
	for stat in order:
		var nv: float = a.get(stat, 0.0)
		var ov: float = b.get(stat, 0.0)
		var diff := nv - ov
		var row := UIKit.hbox(4)
		var name_txt: String = Gear.affix_text(stat, nv) if nv > 0.0 else "NO " + String(Gear.AFFIXES[stat].text)
		var nl := UIKit.label(name_txt.to_upper(), 8, UIKit.C_TEXT if nv > 0.0 else UIKit.C_DIM)
		nl.custom_minimum_size = Vector2(width - 50, 0)
		row.add_child(nl)
		var col := UIKit.C_DIM
		if diff > 0.0001:
			col = UIKit.C_GOOD
		elif diff < -0.0001:
			col = UIKit.C_BAD
		row.add_child(UIKit.label(Gear.diff_text(stat, diff) if absf(diff) > 0.0001 else "=", 8, col))
		v.add_child(row)
	var ul: bool = int(item.rarity) == 3
	var uc := not cur.is_empty() and int(cur.rarity) == 3
	if ul and not uc:
		v.add_child(UIKit.label("+ GAINS UNIQUE POWER", 8, UIKit.C_GOOD))
	elif uc and not ul:
		v.add_child(UIKit.label("- LOSES UNIQUE POWER", 8, UIKit.C_BAD))
	for c in v.get_children():
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


## True when this item would beat what is worn in its slot (or the slot is empty).
static func is_upgrade(item: Dictionary) -> bool:
	var cur := Gear.equipped(Gear.target_slot(item))
	if cur.is_empty():
		return true
	if int(cur.uid) == int(item.get("uid", -1)):
		return false
	return Gear.power(item) > Gear.power(cur) + 0.001


## "EMPTY SLOT", "+12% POWER" or "-5% POWER" compared with what is worn in that slot.
static func compare_tag(item: Dictionary) -> Array:
	var cur := Gear.equipped(Gear.target_slot(item))
	if cur.is_empty():
		return ["EMPTY SLOT", UIKit.C_GOOD]
	if int(cur.uid) == int(item.get("uid", -1)):
		return ["EQUIPPED", UIKit.C_ACCENT]
	var a := Gear.power(item)
	var b := Gear.power(cur)
	var diff := roundi((a / maxf(b, 0.01) - 1.0) * 100.0)
	if diff >= 0:
		return ["+%d%% POWER" % diff, UIKit.C_GOOD]
	return ["%d%% POWER" % diff, UIKit.C_BAD]
