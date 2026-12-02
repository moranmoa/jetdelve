extends Control
## Base camp between runs: skill tree, armory (3-item loadout) and stage select.

var _tabs := {}
var _views := {}
var _gold_label: Label
var _start_btn: Button
var _stage_label: Label
var _loadout_box: HBoxContainer
var _warn: Label
var _current := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = false
	var bgc := ColorRect.new()
	bgc.color = UIKit.C_BG
	bgc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bgc)
	var deco := HubBackdrop.new()
	deco.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(deco)

	# top bar
	var top := UIKit.panel(Color("161a33"), UIKit.C_BORDER, 3)
	top.position = Vector2(0, 0)
	top.size = Vector2(640, 24)
	add_child(top)
	var th := UIKit.hbox(4)
	top.add_child(th)
	th.add_child(UIKit.button("< MENU", func(): get_tree().change_scene_to_file("res://scenes/main_menu.tscn"), Vector2(56, 0)))
	th.add_child(UIKit.label(" BASE CAMP", 8, UIKit.C_DIM))
	th.add_child(UIKit.spacer())
	for pair in [["skills", "SKILL TREE"], ["armory", "ARMORY"], ["gear", "GEAR"], ["stages", "STAGES"]]:
		var b := UIKit.button(pair[1], func(): show_tab(pair[0]), Vector2(70, 0))
		th.add_child(b)
		_tabs[pair[0]] = b
	th.add_child(UIKit.spacer())
	th.add_child(UIKit.icon_rect(DB.icon("gold"), 16))
	_gold_label = UIKit.label("0", 8, UIKit.C_ACCENT)
	_gold_label.custom_minimum_size = Vector2(44, 0)
	_gold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	th.add_child(_gold_label)
	th.add_child(UIKit.button("SETTINGS", _settings, Vector2(60, 0)))

	# views
	var area := Rect2(6, 28, 628, 290)
	var skills := SkillTreeView.new()
	var armory := ArmoryView.new()
	var stages := StagesView.new()
	var gear := GearView.new()
	for pair in [["skills", skills], ["armory", armory], ["gear", gear], ["stages", stages]]:
		var view: Control = pair[1]
		view.position = area.position
		view.size = area.size
		add_child(view)
		_views[pair[0]] = view
	armory.changed.connect(_refresh)
	stages.changed.connect(_refresh)
	skills.changed.connect(_refresh)
	gear.changed.connect(_refresh)

	# bottom bar
	var bottom := UIKit.panel(Color("161a33"), UIKit.C_BORDER, 4)
	bottom.position = Vector2(0, 322)
	bottom.size = Vector2(640, 38)
	add_child(bottom)
	var bh := UIKit.hbox(8)
	bottom.add_child(bh)
	var sv := UIKit.vbox(1)
	sv.custom_minimum_size = Vector2(200, 0)
	bh.add_child(sv)
	sv.add_child(UIKit.label("STAGE", 8, UIKit.C_DIM))
	_stage_label = UIKit.label("", 8, Color.WHITE)
	sv.add_child(_stage_label)
	_start_btn = UIKit.button("START RUN", _start, Vector2(150, 28), 16)
	_start_btn.add_theme_color_override("font_color", UIKit.C_ACCENT)
	bh.add_child(_start_btn)
	var lv := UIKit.vbox(1)
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(lv)
	_warn = UIKit.label("STARTING ITEMS", 8, UIKit.C_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	lv.add_child(_warn)
	_loadout_box = UIKit.hbox(3)
	_loadout_box.alignment = BoxContainer.ALIGNMENT_END
	lv.add_child(_loadout_box)

	Meta.gold_changed.connect(func(_g): _refresh())
	Sfx.music("music_menu")
	UIKit.fade_in(self)
	show_tab("skills" if Meta.stats.runs > 0 else "armory")
	_refresh()


func show_tab(id: String) -> void:
	_current = id
	for k in _views:
		_views[k].visible = k == id
		var b: Button = _tabs[k]
		b.add_theme_color_override("font_color", UIKit.C_ACCENT if k == id else UIKit.C_TEXT)
		b.add_theme_stylebox_override("normal", UIKit.box(Color("323a6e") if k == id else UIKit.C_PANEL_2, UIKit.C_ACCENT if k == id else UIKit.C_BORDER, 2, 4))
	if _views[id].has_method("refresh"):
		_views[id].refresh()


func _refresh() -> void:
	_gold_label.text = str(Meta.gold)
	var st: Dictionary = DB.STAGES[Meta.selected_stage]
	_stage_label.text = "%d. %s" % [Meta.selected_stage + 1, String(st.name).to_upper()]
	for c in _loadout_box.get_children():
		c.queue_free()
	for i in DB.LOADOUT_SIZE:
		var p := UIKit.panel(Color("0c0e1c"), UIKit.C_BORDER, 1)
		p.custom_minimum_size = Vector2(20, 20)
		if i < Meta.loadout.size():
			p.add_child(UIKit.icon_rect(DB.icon(DB.ITEMS[Meta.loadout[i]].icon), 16))
		_loadout_box.add_child(p)
	var ok := Meta.loadout_has_weapon()
	_start_btn.disabled = not ok
	var endless := Meta.endless_mode and Meta.endless_unlocked()
	_start_btn.text = "START ENDLESS" if endless else "START RUN"
	if endless:
		_stage_label.text += "  - ENDLESS"
	_warn.text = "STARTING ITEMS" if ok else "PICK A WEAPON IN THE ARMORY!"
	_warn.add_theme_color_override("font_color", UIKit.C_DIM if ok else UIKit.C_BAD)
	for k in _views:
		if _views[k].visible and _views[k].has_method("refresh") and k != "skills":
			_views[k].refresh()


func _start() -> void:
	if not Meta.loadout_has_weapon():
		Sfx.play("error")
		show_tab("armory")
		return
	Meta.save_game()
	get_tree().change_scene_to_file("res://scenes/game.tscn")


func _settings() -> void:
	var s := SettingsPanel.new()
	add_child(s)


class HubBackdrop extends Control:
	var t := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		# slow drifting embers over a dark grid
		for x in range(0, 640, 32):
			draw_line(Vector2(x, 0), Vector2(x, 360), Color(1, 1, 1, 0.025))
		for y in range(0, 360, 32):
			draw_line(Vector2(0, y), Vector2(640, y), Color(1, 1, 1, 0.025))
		for i in 30:
			var px := fposmod(i * 97.0 + sin(t * 0.3 + i) * 20.0, 640.0)
			var py := fposmod(360.0 - (t * (8.0 + i % 5 * 3.0) + i * 53.0), 380.0) - 10.0
			draw_rect(Rect2(px, py, 1, 1), Color(1, 0.7, 0.3, 0.35))
