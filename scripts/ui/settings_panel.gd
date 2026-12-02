class_name SettingsPanel
extends Control
## Volume, display and gameplay toggles. Saved immediately.

signal closed

var allow_wipe := false
var _wipe_btn: Button
var _wipe_armed := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(UIKit.dim(0.5))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := UIKit.panel(UIKit.C_PANEL, UIKit.C_BORDER, 10)
	center.add_child(panel)
	var v := UIKit.vbox(6)
	v.custom_minimum_size = Vector2(240, 0)
	panel.add_child(v)
	v.add_child(UIKit.label("SETTINGS", 16, UIKit.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
	for pair in [["master", "MASTER VOLUME"], ["music", "MUSIC"], ["sfx", "SOUND EFFECTS"]]:
		v.add_child(_slider(pair[0], pair[1]))
	v.add_child(_check("fullscreen", "FULLSCREEN (F11)"))
	v.add_child(_check("shake", "SCREEN SHAKE"))
	v.add_child(_check("numbers", "DAMAGE NUMBERS"))
	if allow_wipe:
		_wipe_btn = UIKit.button("RESET ALL PROGRESS", _wipe, Vector2(0, 16))
		v.add_child(_wipe_btn)
	v.add_child(UIKit.button("BACK", _close, Vector2(0, 18)))


func _slider(key: String, title: String) -> Control:
	var row := UIKit.hbox(6)
	var l := UIKit.label(title, 8)
	l.custom_minimum_size = Vector2(100, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = float(Meta.settings[key])
	s.custom_minimum_size = Vector2(120, 10)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(func(val: float):
		Meta.settings[key] = val
		Meta.apply_settings()
		if key != "music":
			Sfx.play("click", -6.0, 0.0, 0.08)
	)
	row.add_child(s)
	return row


func _check(key: String, title: String) -> Control:
	var c := CheckBox.new()
	c.text = title
	c.button_pressed = bool(Meta.settings[key])
	c.focus_mode = Control.FOCUS_NONE
	c.toggled.connect(func(on: bool):
		Meta.settings[key] = on
		Meta.apply_settings()
		Sfx.play("click", -4.0)
	)
	return c


func _wipe() -> void:
	if not _wipe_armed:
		_wipe_armed = true
		_wipe_btn.text = "REALLY? CLICK AGAIN"
		return
	Meta.wipe_save()
	_wipe_btn.text = "PROGRESS RESET"
	_wipe_btn.disabled = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	Meta.save_game()
	closed.emit()
	queue_free()
