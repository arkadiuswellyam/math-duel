class_name CharacterSelect
extends Control
## Character picking screen: one card per CharacterDef with a body-cropped
## thumbnail, name, and trait. The main root supplies the definitions and
## thumbnails via setup(), applies the choice, and routes start/back.

signal character_chosen(idx: int)
signal start_pressed
signal back_pressed

var _row: HBoxContainer
var _card_panels: Array[PanelContainer] = []
var _selected_idx := 0


func _ready() -> void:
	UiTheme.full_rect(self)
	add_child(UiTheme.dim())

	var made := UiTheme.centered_panel(940.0)
	add_child(made.center)
	var vbox: VBoxContainer = made.vbox
	vbox.add_child(UiTheme.make_label("PILIH KARAKTER", 44, UiTheme.GOLD))
	vbox.add_child(UiTheme.make_label("Siapa yang akan berduel kali ini?", 24, UiTheme.WHITE))

	_row = HBoxContainer.new()
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 12)
	vbox.add_child(_row)

	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 16)
	vbox.add_child(brow)
	var btn_start := UiTheme.make_button("MULAI!", Color(0.2, 0.62, 0.3), 36, Vector2(240, 68))
	btn_start.pressed.connect(_on_start_pressed)
	brow.add_child(btn_start)
	var btn_back := UiTheme.make_button("KEMBALI", Color(0.75, 0.3, 0.25), 36, Vector2(240, 68))
	btn_back.pressed.connect(_on_back_pressed)
	brow.add_child(btn_back)

	visible = false


## Builds one card per character definition. `thumbnails` holds a body-cropped
## standby texture per character (prepared by the duel screen).
func setup(defs: Array[CharacterDef], thumbnails: Array[Texture2D], selected_idx: int) -> void:
	_selected_idx = selected_idx
	for child in _row.get_children():
		child.queue_free()
	_card_panels.clear()
	# Fit the row inside the 1280-wide design width: the panel insets total
	# 80px (stylebox 16 + margin 24 per side), so keep the row within a
	# 1160px budget and shrink cards as the roster grows.
	var count := maxi(defs.size(), 1)
	var sep := 12
	_row.add_theme_constant_override("separation", sep)
	var card_w := minf(200.0, (1160.0 - float(sep * (count - 1))) / float(count))
	for i in range(defs.size()):
		var def := defs[i]
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(card_w, 300)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)
		var tex := TextureRect.new()
		tex.custom_minimum_size = Vector2(card_w - 32.0, 200)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if i < thumbnails.size():
			tex.texture = thumbnails[i]
		cv.add_child(tex)
		cv.add_child(UiTheme.make_label(def.display_name, 32, UiTheme.GOLD))
		cv.add_child(UiTheme.make_label(def.subtitle, 20, UiTheme.WHITE))
		var overlay := Button.new()
		overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		overlay.focus_mode = Control.FOCUS_NONE
		overlay.add_theme_stylebox_override("normal", UiTheme.stylebox(Color(0, 0, 0, 0), Color(0, 0, 0, 0)))
		overlay.add_theme_stylebox_override("hover", UiTheme.stylebox(Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.25)))
		overlay.add_theme_stylebox_override("pressed", UiTheme.stylebox(Color(1, 1, 1, 0.14), UiTheme.GOLD))
		overlay.pressed.connect(_on_card_pressed.bind(i))
		card.add_child(overlay)
		_row.add_child(card)
		_card_panels.append(card)
	refresh_selection(selected_idx)


## Highlights the currently selected card.
func refresh_selection(idx: int) -> void:
	_selected_idx = idx
	for i in range(_card_panels.size()):
		var selected := i == idx
		var bg := Color(0.16, 0.19, 0.36, 0.97) if selected else Color(0.09, 0.11, 0.24, 0.95)
		var border := UiTheme.GOLD if selected else Color(0.45, 0.5, 0.68)
		_card_panels[i].add_theme_stylebox_override("panel",
			UiTheme.stylebox(bg, border, 16, 6 if selected else 3))


func _on_card_pressed(idx: int) -> void:
	AudioManager.play_click()
	character_chosen.emit(idx)


func _on_start_pressed() -> void:
	AudioManager.play_click()
	start_pressed.emit()


func _on_back_pressed() -> void:
	AudioManager.play_click()
	back_pressed.emit()
