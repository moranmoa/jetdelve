class_name SkillTreeView
extends Control
## Pannable skill tree. Click a node to buy its next level. Drag or WASD to look around.

signal changed

const SPACING := 40.0
const NODE := 22.0

var pan := Vector2.ZERO
var hover := ""
var _dragging := false
var _drag_moved := 0.0
var _info: PanelContainer
var _info_title: Label
var _info_level: Label
var _info_desc: Label
var _info_cost: Label
var _flash := {}
var _t := 0.0


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_info = UIKit.panel(Color(0.05, 0.06, 0.12, 0.92), UIKit.C_BORDER, 5)
	_info.position = Vector2(4, 4)
	_info.custom_minimum_size = Vector2(170, 0)
	add_child(_info)
	var v := UIKit.vbox(2)
	_info.add_child(v)
	_info_title = UIKit.label("", 8, UIKit.C_ACCENT)
	v.add_child(_info_title)
	_info_level = UIKit.label("", 8, UIKit.C_ACCENT_2)
	v.add_child(_info_level)
	_info_desc = UIKit.label("", 8, UIKit.C_TEXT)
	_info_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	_info_desc.custom_minimum_size = Vector2(160, 0)
	v.add_child(_info_desc)
	_info_cost = UIKit.label("", 8, UIKit.C_DIM)
	v.add_child(_info_cost)
	var help := UIKit.label("GREEN = YOU CAN AFFORD IT NOW\nCLICK A SKILL TO BUY IT\nDRAG OR WASD TO LOOK AROUND", 8, UIKit.C_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	help.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	add_child(help)
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	help.offset_left = -220
	help.offset_top = -36
	help.offset_right = -4
	help.offset_bottom = -4
	var reset := UIKit.button("REFUND ALL", _refund, Vector2(70, 14))
	add_child(reset)
	reset.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	reset.offset_left = 4
	reset.offset_top = -20
	reset.offset_right = 74
	reset.offset_bottom = -4
	Meta.skills_changed.connect(queue_redraw)
	_show_info("core")


func _center() -> Vector2:
	return size / 2.0 + pan


func _node_rect(id: String) -> Rect2:
	var p: Vector2i = DB.SKILLS[id].pos
	var c := _center() + Vector2(p) * SPACING
	return Rect2(c - Vector2(NODE, NODE) / 2.0, Vector2(NODE, NODE))


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	queue_redraw()  # affordable nodes pulse
	var dir := Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("jump", "down"))
	if dir != Vector2.ZERO:
		pan -= dir * 160.0 * delta
		pan = pan.clamp(Vector2(-300, -220), Vector2(300, 220))
		queue_redraw()
	if not _flash.is_empty():
		for k in _flash.keys():
			_flash[k] -= delta
			if _flash[k] <= 0.0:
				_flash.erase(k)
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_drag_moved = 0.0
		else:
			_dragging = false
			if _drag_moved < 4.0 and hover != "":
				_try_buy(hover)
	elif event is InputEventMouseMotion:
		if _dragging and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			pan += event.relative
			pan = pan.clamp(Vector2(-300, -220), Vector2(300, 220))
			_drag_moved += event.relative.length()
		var h := ""
		for id in DB.SKILLS:
			if _node_rect(id).grow(2).has_point(event.position):
				h = id
				break
		if h != hover:
			hover = h
			if h != "":
				_show_info(h)
				Sfx.play("click", -16.0, 0.1, 0.0)
		queue_redraw()


func _try_buy(id: String) -> void:
	if Meta.buy_skill(id):
		Sfx.play("buy", -2.0, 0.0)
		_flash[id] = 0.4
		changed.emit()
	else:
		Sfx.play("error", -4.0)
	_show_info(id)
	queue_redraw()


func _refund() -> void:
	Meta.reset_skills()
	Sfx.play("coin")
	changed.emit()
	_show_info("core")


func _show_info(id: String) -> void:
	var s: Dictionary = DB.SKILLS[id]
	var lvl := Meta.skill_level(id)
	_info_title.text = String(s.name).to_upper()
	_info_level.text = "LEVEL %d/%d" % [lvl, s.max]
	_info_desc.text = s.desc
	if lvl >= int(s.max):
		_info_cost.text = "MAXED"
		_info_cost.add_theme_color_override("font_color", UIKit.C_GOOD)
	elif not Meta.skill_available(id):
		var names := []
		for r in s.req:
			names.append(String(DB.SKILLS[r].name).to_upper())
		_info_cost.text = "REQUIRES: " + ", ".join(names)
		_info_cost.add_theme_color_override("font_color", UIKit.C_BAD)
	else:
		var cost := Meta.skill_next_cost(id)
		_info_cost.text = "COST: %d GOLD - CLICK TO BUY" % cost
		_info_cost.add_theme_color_override("font_color", UIKit.C_ACCENT if Meta.gold >= cost else UIKit.C_BAD)


func _draw() -> void:
	# connections
	for id in DB.SKILLS:
		var s: Dictionary = DB.SKILLS[id]
		for r in s.req:
			var a := _node_rect(id).get_center()
			var b := _node_rect(r).get_center()
			var col := Color(0.25, 0.27, 0.42)
			if Meta.skill_level(id) > 0:
				col = UIKit.C_ACCENT
			elif Meta.skill_available(id):
				col = Color(0.55, 0.58, 0.8)
			# elbow lines for a circuit-board look
			var mid := Vector2(b.x, a.y) if absf(a.y - b.y) > 1.0 and absf(a.x - b.x) > 1.0 else a
			draw_line(a, mid, col.darkened(0.4), 4.0)
			draw_line(mid, b, col.darkened(0.4), 4.0)
			draw_line(a, mid, col, 2.0)
			draw_line(mid, b, col, 2.0)
	# nodes
	var font := UIKit.font
	var pulse := 0.5 + 0.5 * sin(_t * 5.0)
	for id in DB.SKILLS:
		var s: Dictionary = DB.SKILLS[id]
		var r := _node_rect(id)
		var lvl := Meta.skill_level(id)
		var avail := Meta.skill_available(id)
		var maxed := lvl >= int(s.max)
		var affordable := avail and not maxed and Meta.gold >= Meta.skill_next_cost(id)
		# the frame shows what you can do next: gold = maxed, green = affordable right now,
		# light = available but too expensive, dark = not reachable yet
		var bg := Color("0c0e1c")
		var border := Color(0.25, 0.27, 0.42)
		if maxed:
			border = UIKit.C_ACCENT
			bg = Color("3a2c10")
		elif affordable:
			border = UIKit.C_GOOD
			bg = Color("12301c")
		elif avail:
			border = Color(0.5, 0.52, 0.7)
		if id == hover:
			border = Color.WHITE
		if _flash.has(id):
			bg = bg.lerp(Color.WHITE, _flash[id] / 0.4)
		if affordable:
			draw_rect(r.grow(3), Color(UIKit.C_GOOD, 0.25 + 0.45 * pulse), false, 2.0)
		draw_rect(r.grow(1), Color(0, 0, 0, 0.6))
		draw_rect(r, bg)
		draw_rect(r, border, false, 2.0)
		var tex := DB.icon(s.icon)
		var mod := Color.WHITE if (avail or lvl > 0) else Color(0.35, 0.35, 0.45)
		draw_texture(tex, r.position + Vector2(3, 3), mod)
		if String(id).begins_with("bp_"):
			draw_rect(Rect2(r.position + Vector2(1, 1), Vector2(5, 5)), Color("4a8cff"))
		if affordable:
			draw_texture_rect(DB.icon("gold"), Rect2(r.end - Vector2(9, 9), Vector2(8, 8)), false)
		if int(s.max) > 1:
			var txt := "%d/%d" % [lvl, s.max]
			var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			var tp := Vector2(r.get_center().x - tw / 2.0, r.end.y + 9)
			var tcol := UIKit.C_ACCENT if maxed else (UIKit.C_ACCENT_2 if lvl > 0 else UIKit.C_DIM)
			draw_string(font, tp + Vector2(1, 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0, 0, 0, 0.8))
			draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, tcol)


func refresh() -> void:
	queue_redraw()
