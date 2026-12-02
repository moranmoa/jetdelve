extends Node
## Pixel UI theme, input map and small helpers for building UI in code.

const C_BG := Color("12152a")
const C_PANEL := Color("1b2040")
const C_PANEL_2 := Color("252b52")
const C_BORDER := Color("3d4688")
const C_ACCENT := Color("f0b840")
const C_ACCENT_2 := Color("2fd5e0")
const C_TEXT := Color("e8e6f0")
const C_DIM := Color("8a8cab")
const C_GOOD := Color("6ee06a")
const C_BAD := Color("ff5a6a")

var font: FontFile
var font_small: FontFile  # compact 3x5 font for dense stat lists
var theme: Theme


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	font = load("res://assets/fonts/pixel.fnt")
	font.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
	font_small = load("res://assets/fonts/pixel_small.fnt")
	font_small.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
	theme = _build_theme()
	get_tree().root.theme = theme
	var cur: Texture2D = load("res://assets/ui/cursor.png")
	Input.set_custom_mouse_cursor(cur, Input.CURSOR_ARROW, Vector2(15, 15))
	Input.set_custom_mouse_cursor(cur, Input.CURSOR_POINTING_HAND, Vector2(15, 15))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		Meta.settings.fullscreen = not Meta.settings.fullscreen
		Meta.apply_settings()
		Meta.save_game()


# ------------------------------------------------------------------ input
func _setup_input() -> void:
	var keys := {
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_W, KEY_SPACE, KEY_UP],
		"down": [KEY_S, KEY_DOWN],
		"dash": [KEY_SHIFT],
		"pause": [KEY_ESCAPE, KEY_P],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	for pair in [["dig", MOUSE_BUTTON_LEFT], ["place", MOUSE_BUTTON_RIGHT]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
		var mb := InputEventMouseButton.new()
		mb.button_index = pair[1]
		InputMap.action_add_event(pair[0], mb)
	# gamepad basics
	var pad := {"jump": JOY_BUTTON_A, "dash": JOY_BUTTON_B, "pause": JOY_BUTTON_START}
	for action in pad:
		var jb := InputEventJoypadButton.new()
		jb.button_index = pad[action]
		InputMap.action_add_event(action, jb)
	for pair in [["move_left", -1.0], ["move_right", 1.0]]:
		var jm := InputEventJoypadMotion.new()
		jm.axis = JOY_AXIS_LEFT_X
		jm.axis_value = pair[1]
		InputMap.action_add_event(pair[0], jm)


# ------------------------------------------------------------------ theme
func box(bg: Color, border: Color, bw := 2, pad := 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_content_margin_all(pad)
	s.anti_aliasing = false
	if bw >= 2:
		# chamfered (cut) corners: Jetdelve's panel style
		s.set_corner_radius_all(3)
		s.corner_detail = 1
	return s


func _build_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = 8

	t.set_stylebox("normal", "Button", box(C_PANEL_2, C_BORDER, 2, 4))
	t.set_stylebox("hover", "Button", box(Color("323a6e"), C_ACCENT, 2, 4))
	t.set_stylebox("pressed", "Button", box(Color("151933"), C_ACCENT, 2, 4))
	t.set_stylebox("disabled", "Button", box(Color("191c33"), Color("2c3158"), 2, 4))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", C_TEXT)
	t.set_color("font_hover_color", "Button", C_ACCENT)
	t.set_color("font_pressed_color", "Button", C_ACCENT)
	t.set_color("font_disabled_color", "Button", Color("555a80"))
	t.set_color("font_focus_color", "Button", C_TEXT)

	t.set_stylebox("panel", "Panel", box(C_PANEL, C_BORDER, 2, 6))
	t.set_stylebox("panel", "PanelContainer", box(C_PANEL, C_BORDER, 2, 6))

	t.set_color("font_color", "Label", C_TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.7))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_constant("line_spacing", "Label", 1)

	t.set_color("default_color", "RichTextLabel", C_TEXT)
	t.set_font("normal_font", "RichTextLabel", font)
	t.set_font_size("normal_font_size", "RichTextLabel", 8)

	var bar_bg := box(Color("0c0e1c"), Color("3d4688"), 1, 0)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", box(C_ACCENT_2, C_ACCENT_2, 0, 0))
	t.set_color("font_color", "ProgressBar", C_TEXT)

	var slider := box(Color("0c0e1c"), C_BORDER, 1, 2)
	t.set_stylebox("slider", "HSlider", slider)
	t.set_stylebox("grabber_area", "HSlider", box(C_ACCENT_2, C_ACCENT_2, 0, 2))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(C_ACCENT, C_ACCENT, 0, 2))
	var grab := _square_tex(6, 10, C_ACCENT)
	t.set_icon("grabber", "HSlider", grab)
	t.set_icon("grabber_highlight", "HSlider", _square_tex(6, 10, Color.WHITE))

	t.set_icon("checked", "CheckBox", _check_tex(true))
	t.set_icon("unchecked", "CheckBox", _check_tex(false))
	t.set_stylebox("normal", "CheckBox", StyleBoxEmpty.new())
	t.set_stylebox("hover", "CheckBox", StyleBoxEmpty.new())
	t.set_stylebox("pressed", "CheckBox", StyleBoxEmpty.new())
	t.set_stylebox("focus", "CheckBox", StyleBoxEmpty.new())
	t.set_color("font_color", "CheckBox", C_TEXT)
	t.set_color("font_hover_color", "CheckBox", C_ACCENT)

	t.set_stylebox("panel", "TooltipPanel", box(Color("0c0e1c"), C_ACCENT, 1, 4))
	t.set_color("font_color", "TooltipLabel", C_TEXT)

	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	return t


func _square_tex(w: int, h: int, c: Color) -> Texture2D:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(c)
	for x in w:
		img.set_pixel(x, 0, c.darkened(0.4))
		img.set_pixel(x, h - 1, c.darkened(0.4))
	for y in h:
		img.set_pixel(0, y, c.darkened(0.4))
		img.set_pixel(w - 1, y, c.darkened(0.4))
	return ImageTexture.create_from_image(img)


func _check_tex(on: bool) -> Texture2D:
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	img.fill(Color("0c0e1c"))
	for i in 9:
		for c in [Vector2i(i, 0), Vector2i(i, 8), Vector2i(0, i), Vector2i(8, i)]:
			img.set_pixelv(c, C_BORDER)
	if on:
		for y in range(2, 7):
			for x in range(2, 7):
				img.set_pixel(x, y, C_ACCENT)
	return ImageTexture.create_from_image(img)


# ------------------------------------------------------------------ helpers
func label(text: String, size := 8, color := C_TEXT, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	if size != 8:
		l.add_theme_font_size_override("font_size", size)
	if color != C_TEXT:
		l.add_theme_color_override("font_color", color)
	return l


## Label in the compact 3x5 font (7 px per line instead of 10).
func small(text: String, color := C_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font_small)
	l.add_theme_font_size_override("font_size", 6)
	l.add_theme_constant_override("line_spacing", 0)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 0)
	if color != C_TEXT:
		l.add_theme_color_override("font_color", color)
	return l


func button(text: String, cb: Callable = Callable(), min_size := Vector2(0, 0), size := 8) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	if size != 8:
		b.add_theme_font_size_override("font_size", size)
	if cb.is_valid():
		b.pressed.connect(cb)
	b.pressed.connect(func(): Sfx.play("click", -4.0, 0.05, 0.0))
	return b


func panel(bg := C_PANEL, border := C_BORDER, pad := 6) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, border, 2, pad))
	return p


func icon_rect(tex: Texture2D, px := 16) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.custom_minimum_size = Vector2(px, px)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return r


func vbox(sep := 4) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	return b


func hbox(sep := 4) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	return b


func spacer(expand_h := true, expand_v := false) -> Control:
	var c := Control.new()
	if expand_h:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if expand_v:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


func bar(fill: Color, w := 60, h := 6) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.custom_minimum_size = Vector2(w, h)
	p.add_theme_stylebox_override("fill", box(fill, fill.lightened(0.25), 0, 0))
	return p


func fmt_time(sec: float) -> String:
	var s := int(sec)
	return "%02d:%02d" % [s / 60, s % 60]


## Big clickable choice card (icon, numbered title, tag, description) used by level-up and chests.
func reward_card(icon: Texture2D, title: String, tag: String, desc: String, num: int, tag_color: Color) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(300, 38)
	b.focus_mode = Control.FOCUS_NONE
	# coloured stripe on the left edge marks the card's kind (new / upgrade / reward)
	var stripe := ColorRect.new()
	stripe.color = tag_color
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stripe.anchor_bottom = 1.0
	stripe.offset_left = 3
	stripe.offset_top = 4
	stripe.offset_right = 6
	stripe.offset_bottom = -4
	b.add_child(stripe)
	var h := hbox(8)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 10
	h.offset_right = -6
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ic := icon_rect(icon, 32)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var v := vbox(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var top := hbox(6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	top.add_child(label("%d. %s" % [num, title.to_upper()], 8, Color.WHITE))
	top.add_child(spacer())
	top.add_child(label(tag, 8, tag_color))
	var d := label(desc, 8, C_DIM)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD
	d.custom_minimum_size = Vector2(240, 0)
	v.add_child(d)
	for c in [top, d]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.mouse_entered.connect(func(): Sfx.play("click", -14.0, 0.1, 0.0))
	return b


## Fades a screen in from black when it opens.
func fade_in(target: Node, time := 0.35) -> void:
	var cl := CanvasLayer.new()
	cl.layer = 100
	cl.process_mode = Node.PROCESS_MODE_ALWAYS
	var r := ColorRect.new()
	r.color = C_BG
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl.add_child(r)
	target.add_child(cl)
	var tw := r.create_tween()
	tw.tween_property(r, "modulate:a", 0.0, time)
	tw.tween_callback(cl.queue_free)


## full-screen dim overlay used behind modal panels
func dim(alpha := 0.6) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.02, 0.02, 0.06, alpha)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	return r
