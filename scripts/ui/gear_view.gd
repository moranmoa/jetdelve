class_name GearView
extends Control
## Base Camp GEAR tab: equipped slots, item details (scrolls) with the action buttons pinned at
## the bottom, and the stash / SOLD grid (scrolls).
##
## Selection: click selects one item (Ctrl/Shift+click or MULTI-SELECT picks several). Hovering
## any item previews it; moving off returns the panel to the selection. Buttons always act on the
## selection, never on the hovered preview.

signal changed

const LEFT_SLOTS := ["helmet", "shoulders", "chest", "gloves", "belt"]
const RIGHT_SLOTS := ["amulet", "ring1", "ring2", "boots", "offhand"]
const SLOT_ICON := {
	"helmet": "gear_helmet", "shoulders": "gear_shoulders", "chest": "gear_chest", "gloves": "gear_gloves",
	"belt": "gear_belt", "amulet": "gear_amulet", "ring1": "gear_ring", "ring2": "gear_ring",
	"boots": "gear_boots", "offhand": "gear_offhand",
}
const SORTS := ["slot", "power", "rarity", "level"]
const TEXT_W := 250  # width of stat lines in the details panel

var selected := -1  # uid of the clicked item
var multi: Array = []  # uids picked for selling together
var multi_mode := false
var view := "stash"  # "stash" or "sold"
var sold_sel := -1  # index into Gear.sold_items()
var sort_mode := "slot"
var _hover := -1  # uid under the mouse (preview only)
var _left: VBoxContainer
var _details: VBoxContainer
var _actions: VBoxContainer
var _grid: GridContainer
var _tab_stash: Button
var _tab_sold: Button
var _sort_btn: Button
var _multi_btn: Button
var _bulk_btn: Button
var _bulk_tier := -1  # rarity the bulk-sell button currently sells


func _ready() -> void:
	var h := UIKit.hbox(6)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(h)

	var lp := UIKit.panel()
	lp.custom_minimum_size = Vector2(132, 0)
	h.add_child(lp)
	_left = UIKit.vbox(4)
	lp.add_child(_left)

	# middle: scrolling details on top, action buttons pinned to the bottom
	var mp := UIKit.panel(Color("12152a"))
	mp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(mp)
	var mv := UIKit.vbox(4)
	mp.add_child(mv)
	var ds := ScrollContainer.new()
	ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ds.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mv.add_child(ds)
	_details = UIKit.vbox(2)
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ds.add_child(_details)
	_actions = UIKit.vbox(2)
	mv.add_child(_actions)

	# right: tabs, scrolling grid, multi-select and bulk sell
	var rp := UIKit.panel()
	rp.custom_minimum_size = Vector2(196, 0)
	h.add_child(rp)
	var rv := UIKit.vbox(4)
	rp.add_child(rv)
	var tabs := UIKit.hbox(3)
	rv.add_child(tabs)
	_tab_stash = UIKit.button("STASH", func(): _set_view("stash"), Vector2(70, 14))
	_tab_sold = UIKit.button("SOLD", func(): _set_view("sold"), Vector2(52, 14))
	_sort_btn = UIKit.button("SORT", _cycle_sort, Vector2(58, 14))
	_sort_btn.tooltip_text = "Change the stash order"
	for b in [_tab_stash, _tab_sold, _sort_btn]:
		tabs.add_child(b)
	var gs := ScrollContainer.new()
	gs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rv.add_child(gs)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 4)
	_grid.add_theme_constant_override("v_separation", 4)
	gs.add_child(_grid)
	_multi_btn = UIKit.button("MULTI-SELECT: OFF", _toggle_multi, Vector2(0, 14))
	_multi_btn.tooltip_text = "Pick several items to sell at once (or Ctrl/Shift + click)"
	rv.add_child(_multi_btn)
	_bulk_btn = UIKit.button("SELL ALL COMMON", _sell_tier, Vector2(0, 14))
	rv.add_child(_bulk_btn)
	refresh()


func refresh() -> void:
	if _left == null:
		return
	_build_left()
	_build_mid()
	_build_grid()


# ------------------------------------------------------------------ equipped
func _build_left() -> void:
	for c in _left.get_children():
		c.queue_free()
	_left.add_child(UIKit.label("EQUIPPED", 8, UIKit.C_ACCENT))
	var row := UIKit.hbox(4)
	_left.add_child(row)
	var lcol := UIKit.vbox(4)
	row.add_child(lcol)
	var mid := CenterContainer.new()
	mid.custom_minimum_size = Vector2(48, 0)
	row.add_child(mid)
	var rcol := UIKit.vbox(4)
	row.add_child(rcol)
	for s in LEFT_SLOTS:
		lcol.add_child(_slot_button(s))
	for s in RIGHT_SLOTS:
		rcol.add_child(_slot_button(s))
	var at := AtlasTexture.new()
	at.atlas = DB.sprite("player")
	at.region = Rect2(0, 0, 16, 24)
	var pr := UIKit.icon_rect(at, 48)
	pr.custom_minimum_size = Vector2(48, 72)
	mid.add_child(pr)
	var count := 0
	for s in Gear.SLOTS:
		if not Gear.equipped(s).is_empty():
			count += 1
	_left.add_child(UIKit.label("%d/%d SLOTS FILLED" % [count, Gear.SLOTS.size()], 8, UIKit.C_DIM))


func _slot_button(slot_name: String) -> Control:
	var item := Gear.equipped(slot_name)
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(30, 30)
	var sl := GearUI.slot(item, 30, SLOT_ICON[slot_name])
	sl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not item.is_empty() and int(item.uid) == selected:
		sl.add_theme_stylebox_override("panel", UIKit.box(Gear.rarity_color(item).darkened(0.6), Color.WHITE, 2, 2))
	b.add_child(sl)
	b.tooltip_text = slot_name.trim_suffix("1").trim_suffix("2").capitalize()
	if not item.is_empty():
		var uid := int(item.uid)
		b.pressed.connect(func():
			multi.clear()
			_select(uid)
		)
		_hook_hover(b, uid)
	return b


# ------------------------------------------------------------------ details + actions
func _build_mid() -> void:
	for c in _details.get_children():
		c.queue_free()
	for c in _actions.get_children():
		c.queue_free()
	if Gear.find(selected).is_empty():
		selected = -1
	_build_actions()
	# details: hovered item first (preview), otherwise the selection
	var hov := Gear.find(_hover) if _hover >= 0 else {}
	if not hov.is_empty():
		_item_details(hov, int(hov.uid) != selected)
	elif not multi.is_empty():
		_multi_details()
	elif view == "sold" and sold_sel >= 0 and sold_sel < Gear.sold_items().size():
		_sold_details()
	elif selected >= 0:
		_item_details(Gear.find(selected), false)
	else:
		_summary()


func _item_details(item: Dictionary, preview: bool) -> void:
	var eq := Gear.is_equipped(int(item.uid))
	var top := UIKit.hbox(6)
	_details.add_child(top)
	top.add_child(GearUI.slot(item, 22))
	var tv := UIKit.vbox(1)
	top.add_child(tv)
	var status := "EQUIPPED" if eq else "IN STASH"
	if preview:
		status += "  -  PREVIEW"
	tv.add_child(UIKit.label(status, 8, UIKit.C_ACCENT_2 if preview else UIKit.C_DIM))
	var tag := GearUI.compare_tag(item)
	tv.add_child(UIKit.label(tag[0], 8, tag[1]))
	_details.add_child(GearUI.info(item, TEXT_W))
	if not eq:
		_details.add_child(GearUI.compare(item, TEXT_W))


func _multi_details() -> void:
	var total := 0
	var list: Array = []
	for uid in multi:
		var it := Gear.find(int(uid))
		if not it.is_empty():
			total += Gear.salvage_value(it)
			list.append(it)
	_details.add_child(UIKit.label("%d ITEMS SELECTED  -  %d GOLD" % [list.size(), total], 8, UIKit.C_ACCENT))
	for it in list:
		var row := UIKit.hbox(4)
		row.add_child(GearUI.slot(it, 14))
		row.add_child(UIKit.label(String(it.name).to_upper(), 8, Gear.rarity_color(it)))
		row.add_child(UIKit.spacer())
		row.add_child(UIKit.label(str(Gear.salvage_value(it)), 8, UIKit.C_DIM))
		_details.add_child(row)


func _sold_details() -> void:
	var entry: Dictionary = Gear.sold_items()[sold_sel]
	var item: Dictionary = entry.item
	var top := UIKit.hbox(6)
	_details.add_child(top)
	top.add_child(GearUI.slot(item, 22))
	var tv := UIKit.vbox(1)
	top.add_child(tv)
	tv.add_child(UIKit.label("SOLD FOR %d GOLD" % int(entry.price), 8, UIKit.C_DIM))
	var tag := GearUI.compare_tag(item)
	tv.add_child(UIKit.label(tag[0], 8, tag[1]))
	_details.add_child(GearUI.info(item, TEXT_W))
	_details.add_child(GearUI.compare(item, TEXT_W))


func _summary() -> void:
	_details.add_child(UIKit.label("GEAR BONUSES", 8, UIKit.C_ACCENT))
	var b := Gear.all_bonuses()
	if b.is_empty():
		var l := UIKit.label("DEFEAT STAGE BOSSES TO FIND GEAR.\n\nHOLLOW MOTH: RINGS, AMULETS, BELTS\nMYCELORD: HELMETS, CHESTPLATES, BOOTS\nMAGMA HEART: GLOVES, PAULDRONS, OFFHANDS\n\nEVERY TYPE HAS 4 BASE ITEMS WITH DIFFERENT STATS. ITEM LEVEL = BOSS WAVE IT DROPPED FROM (ENDLESS MODE).", 8, UIKit.C_DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		l.custom_minimum_size = Vector2(TEXT_W, 0)
		_details.add_child(l)
		return
	for stat in b:
		var txt := Gear.affix_text(stat, b[stat]) if Gear.AFFIXES.has(stat) else _unique_text(stat, b[stat])
		_details.add_child(UIKit.label(txt.to_upper(), 8, UIKit.C_TEXT))


## Pinned buttons. They always belong to the selection (never to a hovered preview).
func _build_actions() -> void:
	if not multi.is_empty():
		var total := 0
		var n := 0
		for uid in multi:
			var it := Gear.find(int(uid))
			if not it.is_empty():
				total += Gear.salvage_value(it)
				n += 1
		var sell := UIKit.button("SELL %d ITEMS FOR %d GOLD" % [n, total], func():
			for uid in multi.duplicate():
				Gear.salvage(int(uid))
			multi.clear()
			Sfx.play("coin", -2.0, 0.0)
			_after_change()
		, Vector2(0, 18))
		sell.add_theme_color_override("font_color", UIKit.C_ACCENT)
		_actions.add_child(sell)
		_actions.add_child(_deselect_button("CLEAR SELECTION", 0))
		return
	if view == "sold" and sold_sel >= 0 and sold_sel < Gear.sold_items().size():
		var entry: Dictionary = Gear.sold_items()[sold_sel]
		var price := int(entry.price)
		var full := Gear.items().size() >= Gear.STASH_LIMIT
		var row := UIKit.hbox(3)
		_actions.add_child(row)
		var bb := UIKit.button("STASH FULL" if full else "BUY BACK - %d GOLD" % price, func():
			Sfx.play("buy" if Gear.buyback(sold_sel) else "error", -2.0, 0.0)
			sold_sel = -1
			_after_change()
		, Vector2(0, 18))
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bb.disabled = full or Meta.gold < price
		row.add_child(bb)
		row.add_child(_deselect_button("DESELECT", 84))
		return
	var item := Gear.find(selected)
	if item.is_empty():
		_actions.add_child(UIKit.label("CLICK AN ITEM TO SELECT IT. CTRL/SHIFT+CLICK\nSELECTS SEVERAL. HOVER TO PREVIEW.", 8, UIKit.C_DIM))
		return
	var uid := int(item.uid)
	var eq := Gear.is_equipped(uid)
	if _hover >= 0 and _hover != uid:
		_actions.add_child(UIKit.label("SELECTED: " + String(item.name).to_upper(), 8, Gear.rarity_color(item)))
	var row := UIKit.hbox(3)
	_actions.add_child(row)
	var wear := UIKit.button("TAKE OFF" if eq else "WEAR", func():
		if eq:
			Gear.unequip_uid(uid)
			Meta.save_game()
		else:
			Gear.equip(uid)
		_after_change()
	, Vector2(0, 16))
	wear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not eq:
		wear.add_theme_color_override("font_color", UIKit.C_GOOD)
	row.add_child(wear)
	row.add_child(_deselect_button("DESELECT", 84))
	var rc := Gear.reroll_cost(item)
	var rerolls := int(item.get("rerolls", 0))
	var rb := UIKit.button(("REROLL STATS (%dX) - %d GOLD" % [rerolls, rc]) if rerolls > 0 else ("REROLL STATS - %d GOLD" % rc), func():
		Sfx.play("buy" if Gear.reroll(uid) else "error", -2.0, 0.0)
		_after_change()
	, Vector2(0, 16))
	rb.disabled = Meta.gold < rc
	rb.tooltip_text = "Re-rolls every stat within this item's level. Each reroll costs more."
	_actions.add_child(rb)
	if int(item.upgrade) < Gear.MAX_UPGRADE:
		var uc := Gear.upgrade_cost(item)
		var ub := UIKit.button("UPGRADE +%d (+10%% STATS) - %d GOLD" % [int(item.upgrade) + 1, uc], func():
			Sfx.play("buy" if Gear.upgrade(uid) else "error", -2.0, 0.0)
			_after_change()
		, Vector2(0, 16))
		ub.disabled = Meta.gold < uc
		_actions.add_child(ub)
	_actions.add_child(UIKit.button("SELL FOR %d GOLD" % Gear.salvage_value(item), func():
		Gear.salvage(uid)
		Sfx.play("coin", -2.0, 0.0)
		selected = -1
		_after_change()
	, Vector2(0, 16)))


## Gold-framed so it stands out from the other buttons.
func _deselect_button(text: String, width: int) -> Button:
	var b := UIKit.button(text, _clear_selection, Vector2(width, 16 if width > 0 else 18))
	b.add_theme_color_override("font_color", UIKit.C_ACCENT)
	b.add_theme_stylebox_override("normal", UIKit.box(Color("3a2c10"), UIKit.C_ACCENT, 2, 4))
	b.add_theme_stylebox_override("hover", UIKit.box(Color("4a3a18"), Color.WHITE, 2, 4))
	return b


func _unique_text(stat: String, v: float) -> String:
	match stat:
		"amount": return "+%d projectile" % int(v)
		"revive": return "+%d revive" % int(v)
		"dig": return "+%d%% dig speed" % roundi(v * 100)
		"ore": return "+%d%% ore gold" % roundi(v * 100)
		"choices": return "+%d level-up choice" % int(v)
		"dash_cd": return "-%d%% dash cooldown" % roundi(v * 100)
		"start_level": return "+%d starting item level" % int(v)
	return "%s %.2f" % [stat, v]


# ------------------------------------------------------------------ stash / sold grid
func _set_view(v: String) -> void:
	view = v
	selected = -1
	sold_sel = -1
	multi.clear()
	_hover = -1
	refresh()


func _cycle_sort() -> void:
	sort_mode = SORTS[(SORTS.find(sort_mode) + 1) % SORTS.size()]
	Sfx.play("click", -4.0)
	_build_grid()


func _sorted_stash() -> Array:
	var stash := []
	for it in Gear.items():
		if not Gear.is_equipped(int(it.uid)):
			stash.append(it)
	var types := Gear.TYPES.keys()
	match sort_mode:
		"power":
			stash.sort_custom(func(a, b): return Gear.power(a) > Gear.power(b))
		"rarity":
			stash.sort_custom(func(a, b):
				if a.rarity != b.rarity:
					return a.rarity > b.rarity
				return Gear.power(a) > Gear.power(b))
		"level":
			stash.sort_custom(func(a, b):
				if a.ilvl != b.ilvl:
					return a.ilvl > b.ilvl
				return Gear.power(a) > Gear.power(b))
		_:
			stash.sort_custom(func(a, b):
				if a.type != b.type:
					return types.find(a.type) < types.find(b.type)
				return Gear.power(a) > Gear.power(b))
	return stash


func _build_grid() -> void:
	for c in _grid.get_children():
		c.queue_free()
	var stash := _sorted_stash()
	var sold := Gear.sold_items()
	_tab_stash.text = "STASH %d/%d" % [stash.size(), Gear.STASH_LIMIT]
	_tab_sold.text = "SOLD %d" % sold.size()
	_sort_btn.text = "SORT: " + sort_mode.to_upper()
	for pair in [[_tab_stash, "stash"], [_tab_sold, "sold"]]:
		var on: bool = view == pair[1]
		pair[0].add_theme_color_override("font_color", UIKit.C_ACCENT if on else UIKit.C_TEXT)
		pair[0].add_theme_stylebox_override("normal", UIKit.box(Color("323a6e") if on else UIKit.C_PANEL_2, UIKit.C_ACCENT if on else UIKit.C_BORDER, 2, 2))
	_sort_btn.visible = view == "stash"
	_multi_btn.visible = view == "stash"
	_multi_btn.text = "MULTI-SELECT: ON" if multi_mode else "MULTI-SELECT: OFF"
	_multi_btn.add_theme_color_override("font_color", UIKit.C_GOOD if multi_mode else UIKit.C_TEXT)
	if view == "sold":
		_bulk_btn.visible = false
		for i in range(sold.size() - 1, -1, -1):  # newest first
			var idx := i
			var b := _grid_cell(sold[i].item, idx == sold_sel, false, false)
			b.pressed.connect(func():
				sold_sel = -1 if sold_sel == idx else idx
				Sfx.play("click", -6.0)
				refresh()
			)
			_grid.add_child(b)
		return
	for it in stash:
		var uid := int(it.uid)
		var b := _grid_cell(it, uid == selected, uid in multi, GearUI.is_upgrade(it))
		b.pressed.connect(func(): _on_stash_click(uid))
		_hook_hover(b, uid)
		_grid.add_child(b)
	# bulk sell climbs the tiers: common first, then rare, then epic - never legendary
	_bulk_tier = -1
	var count := 0
	for tier in 3:
		count = 0
		for it in stash:
			if int(it.rarity) == tier:
				count += 1
		if count > 0:
			_bulk_tier = tier
			break
	_bulk_btn.visible = true
	_bulk_btn.disabled = _bulk_tier < 0
	if _bulk_tier < 0:
		_bulk_btn.text = "NOTHING TO BULK SELL"
		_bulk_btn.remove_theme_color_override("font_color")
	else:
		_bulk_btn.text = "SELL ALL %s (%d)" % [String(Gear.RARITIES[_bulk_tier].name).to_upper(), count]
		_bulk_btn.add_theme_color_override("font_color", Gear.RARITIES[_bulk_tier].color)


## Stash cell: icon, item level badge, green arrow when it beats what you wear.
func _grid_cell(item: Dictionary, is_selected: bool, is_multi: bool, upgrade: bool) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(30, 30)
	var sl := GearUI.slot(item, 30)
	sl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if is_selected:
		sl.add_theme_stylebox_override("panel", UIKit.box(Gear.rarity_color(item).darkened(0.6), Color.WHITE, 2, 2))
	elif is_multi:
		sl.add_theme_stylebox_override("panel", UIKit.box(Color("12301c"), UIKit.C_GOOD, 2, 2))
	b.add_child(sl)
	var lvl := UIKit.small(str(int(item.ilvl)), Color(1, 1, 1, 0.85))
	lvl.position = Vector2(3, 22)
	lvl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(lvl)
	if upgrade:
		var arrow := Polygon2D.new()
		arrow.polygon = PackedVector2Array([Vector2(26, 3), Vector2(29, 7), Vector2(23, 7)])
		arrow.color = UIKit.C_GOOD
		b.add_child(arrow)
	b.tooltip_text = String(item.name)
	return b


## Hover previews an item in the details panel; leaving restores the selection.
func _hook_hover(b: Control, uid: int) -> void:
	b.mouse_entered.connect(func():
		if _hover != uid:
			_hover = uid
			_build_mid()
	)
	b.mouse_exited.connect(func():
		if _hover == uid:
			_hover = -1
			_build_mid()
	)


func _on_stash_click(uid: int) -> void:
	var additive := multi_mode or Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_SHIFT)
	if additive:
		if selected >= 0 and not selected in multi and not Gear.is_equipped(selected):
			multi.append(selected)  # the single selection joins the group
		selected = -1
		if uid in multi:
			multi.erase(uid)
		else:
			multi.append(uid)
		Sfx.play("click", -6.0)
		refresh()
		return
	multi.clear()
	if selected == uid:
		_clear_selection()
	else:
		_select(uid)


func _toggle_multi() -> void:
	multi_mode = not multi_mode
	if not multi_mode and multi.size() == 1:
		selected = int(multi[0])
		multi.clear()
	refresh()


## Sells every unequipped item of the current bulk tier (they can be bought back in SOLD).
func _sell_tier() -> void:
	if _bulk_tier < 0:
		return
	for it in Gear.items().duplicate():
		if int(it.rarity) == _bulk_tier and not Gear.is_equipped(int(it.uid)):
			Gear.salvage(int(it.uid))
	Sfx.play("coin")
	selected = -1
	multi.clear()
	_after_change()


func _clear_selection() -> void:
	selected = -1
	sold_sel = -1
	multi.clear()
	Sfx.play("click", -6.0)
	refresh()


func _select(uid: int) -> void:
	selected = uid
	Sfx.play("click", -6.0)
	refresh()


func _after_change() -> void:
	refresh()
	changed.emit()
