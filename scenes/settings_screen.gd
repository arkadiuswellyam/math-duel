class_name SettingsScreen
extends Control
## Settings overlay: difficulty, time per question, HP, custom operators and
## digits, music, SFX, and volume. Every control writes straight to the
## GameSettings autoload and autosaves, so leaving the screen never loses a
## change. Emits `closed` when dismissed.

signal closed

var music_check: CheckButton
var sfx_check: CheckButton
var volume_slider: HSlider

var _diff_btns: Array[Button] = []
var _time_btns: Array[Button] = []
var _hp_btns: Array[Button] = []
var _custom_op_btns: Array[Button] = []
var _custom_digit_btns: Array[Button] = []
var _custom_rows: Array[Control] = []


func _ready() -> void:
	UiTheme.full_rect(self)
	add_child(UiTheme.dim())

	var made := UiTheme.centered_panel(760.0)
	add_child(made.center)
	var vbox: VBoxContainer = made.vbox
	vbox.add_theme_constant_override("separation", 8)

	vbox.add_child(UiTheme.make_label("PENGATURAN", 38, UiTheme.GOLD))

	var diff_row := _setting_row(vbox, "Kesulitan")
	var diff_group := ButtonGroup.new()
	for i in range(GameSettings.DIFFICULTY_NAMES.size()):
		var b := UiTheme.make_button(GameSettings.DIFFICULTY_NAMES[i], Color(0.3, 0.45, 0.7), 20, Vector2(106, 44))
		b.toggle_mode = true
		b.button_group = diff_group
		b.pressed.connect(choose_difficulty.bind(i))
		diff_row.add_child(b)
		_diff_btns.append(b)

	var time_row := _setting_row(vbox, "Waktu/soal")
	var time_group := ButtonGroup.new()
	for i in range(GameSettings.TIME_OPTIONS.size()):
		var b := UiTheme.make_button("%d detik" % GameSettings.TIME_OPTIONS[i], Color(0.3, 0.45, 0.7), 20, Vector2(130, 44))
		b.toggle_mode = true
		b.button_group = time_group
		b.pressed.connect(choose_time.bind(i))
		time_row.add_child(b)
		_time_btns.append(b)

	var hp_row := _setting_row(vbox, "Nyawa (HP)")
	var hp_group := ButtonGroup.new()
	for i in range(GameSettings.HP_OPTIONS.size()):
		var b := UiTheme.make_button(str(GameSettings.HP_OPTIONS[i]), Color(0.3, 0.45, 0.7), 20, Vector2(168, 44))
		b.toggle_mode = true
		b.button_group = hp_group
		b.pressed.connect(choose_hp.bind(i))
		hp_row.add_child(b)
		_hp_btns.append(b)

	# --- Custom mode only: operator and digit pickers (rows visible only in Custom mode)
	var ops_row := _setting_row(vbox, "Operator*")
	var op_texts: Array[String] = ["+ Tambah", "- Kurang", "x Kali", "/ Bagi"]
	for i in range(4):
		var b := UiTheme.make_button(op_texts[i], Color(0.3, 0.55, 0.45), 20, Vector2(134, 44))
		b.toggle_mode = true
		b.toggled.connect(toggle_custom_op.bind(i))
		ops_row.add_child(b)
		_custom_op_btns.append(b)
	_custom_rows.append(ops_row)

	var digit_row := _setting_row(vbox, "Digit angka*")
	var digit_group := ButtonGroup.new()
	for i in range(3):
		var b := UiTheme.make_button("%d digit" % (i + 1), Color(0.3, 0.45, 0.7), 20, Vector2(150, 44))
		b.toggle_mode = true
		b.button_group = digit_group
		b.pressed.connect(choose_custom_digit.bind(i))
		digit_row.add_child(b)
		_custom_digit_btns.append(b)
	_custom_rows.append(digit_row)

	music_check = _make_check_row(vbox, "Musik", GameSettings.music_on)
	music_check.toggled.connect(_on_music_toggled)
	sfx_check = _make_check_row(vbox, "Efek suara", GameSettings.sfx_on)
	sfx_check.toggled.connect(_on_sfx_toggled)

	var vol_row := _setting_row(vbox, "Volume")
	volume_slider = HSlider.new()
	volume_slider.min_value = 0
	volume_slider.max_value = 100
	volume_slider.step = 1
	volume_slider.custom_minimum_size = Vector2(300, 30)
	volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_slider.focus_mode = Control.FOCUS_NONE
	volume_slider.set_value_no_signal(GameSettings.volume)
	volume_slider.value_changed.connect(_on_volume_changed)
	vol_row.add_child(volume_slider)

	var note := UiTheme.make_label("Pemula: 1 digit tambah/kurang, hasil tidak minus. *Operator & digit hanya untuk mode Custom. HP berlaku mulai match berikutnya.", 16, Color(0.8, 0.85, 1.0))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(700, 0)
	vbox.add_child(note)

	var back := UiTheme.make_button("SIMPAN & KEMBALI", Color(0.2, 0.62, 0.3), 28, Vector2(320, 52))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_on_back_pressed)
	vbox.add_child(back)

	refresh()
	visible = false


## Syncs all controls with the current GameSettings values. Called on open.
func refresh() -> void:
	for i in range(_diff_btns.size()):
		_diff_btns[i].set_pressed_no_signal(i == GameSettings.difficulty)
	for i in range(_time_btns.size()):
		_time_btns[i].set_pressed_no_signal(i == GameSettings.time_idx)
	for i in range(_hp_btns.size()):
		_hp_btns[i].set_pressed_no_signal(i == GameSettings.hp_idx)
	for i in range(_custom_op_btns.size()):
		if i < GameSettings.custom_ops.size():
			_custom_op_btns[i].set_pressed_no_signal(GameSettings.custom_ops[i])
	for i in range(_custom_digit_btns.size()):
		_custom_digit_btns[i].set_pressed_no_signal(GameSettings.custom_digits == i + 1)
	var is_custom := GameSettings.difficulty == GameSettings.DIFFICULTY_CUSTOM
	for c in _custom_rows:
		c.visible = is_custom
	if music_check != null:
		music_check.set_pressed_no_signal(GameSettings.music_on)
	if sfx_check != null:
		sfx_check.set_pressed_no_signal(GameSettings.sfx_on)
	if volume_slider != null:
		volume_slider.set_value_no_signal(GameSettings.volume)


## Hides the panel and notifies the main root.
func close() -> void:
	GameSettings.save()
	visible = false
	closed.emit()


func _setting_row(parent: VBoxContainer, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var l := UiTheme.make_label(text, 21, UiTheme.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	l.custom_minimum_size = Vector2(148, 44)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	return row


func _make_check_row(vbox: VBoxContainer, text: String, initial: bool) -> CheckButton:
	var row := _setting_row(vbox, text)
	var c := CheckButton.new()
	c.custom_minimum_size = Vector2(52, 36)
	c.focus_mode = Control.FOCUS_NONE
	c.set_pressed_no_signal(initial)
	row.add_child(c)
	return c


# ------------------------------------------------------------------ choices
func choose_difficulty(i: int) -> void:
	GameSettings.difficulty = i
	refresh()
	GameSettings.save()
	AudioManager.play_click()


func choose_time(i: int) -> void:
	GameSettings.time_idx = i
	GameSettings.save()
	AudioManager.play_click()


func choose_hp(i: int) -> void:
	GameSettings.hp_idx = i
	GameSettings.save()
	AudioManager.play_click()


func toggle_custom_op(on: bool, idx: int) -> void:
	if not on:
		var any_other := false
		for i in range(GameSettings.custom_ops.size()):
			if i != idx and GameSettings.custom_ops[i]:
				any_other = true
		if not any_other:
			# At least one operator must stay active.
			GameSettings.custom_ops[idx] = true
			_custom_op_btns[idx].set_pressed_no_signal(true)
			return
	GameSettings.custom_ops[idx] = on
	GameSettings.save()
	AudioManager.play_click()


func choose_custom_digit(i: int) -> void:
	GameSettings.custom_digits = i + 1
	GameSettings.save()
	AudioManager.play_click()


func _on_music_toggled(on: bool) -> void:
	GameSettings.music_on = on
	AudioManager.set_music_on(on)
	GameSettings.save()


func _on_sfx_toggled(on: bool) -> void:
	GameSettings.sfx_on = on
	GameSettings.save()
	if on:
		AudioManager.play_click()


func _on_volume_changed(v: float) -> void:
	GameSettings.volume = int(v)
	GameSettings.apply_volume()
	GameSettings.save()


func _on_back_pressed() -> void:
	AudioManager.play_click()
	close()
