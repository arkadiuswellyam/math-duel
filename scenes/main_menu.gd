class_name MainMenu
extends Control
## Title screen with the four main actions over the idle arena. Emits one
## signal per button; navigation is owned by the main root.

signal play_pressed
signal character_select_pressed
signal settings_pressed
signal help_pressed


func _ready() -> void:
	UiTheme.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var center := CenterContainer.new()
	UiTheme.full_rect(center)
	add_child(center)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 20)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(vbox)

	var title := UiTheme.make_label("MATH DUEL", 88, UiTheme.GOLD)
	title.custom_minimum_size = Vector2(760, 120)
	vbox.add_child(title)
	vbox.add_child(UiTheme.make_label("Jawab cepat, serang lawan, jadilah juara!", 28, UiTheme.WHITE))

	var btn_play := UiTheme.make_button("MAIN", Color(0.2, 0.62, 0.3), 40, Vector2(360, 78))
	btn_play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_play.pressed.connect(_on_play_pressed)
	vbox.add_child(btn_play)

	var btn_char := UiTheme.make_button("PILIH KARAKTER", Color(0.55, 0.3, 0.75), 36, Vector2(360, 72))
	btn_char.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_char.pressed.connect(_on_character_select_pressed)
	vbox.add_child(btn_char)

	var btn_settings := UiTheme.make_button("PENGATURAN", Color(0.85, 0.5, 0.15), 36, Vector2(360, 72))
	btn_settings.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_settings.pressed.connect(_on_settings_pressed)
	vbox.add_child(btn_settings)

	var btn_help := UiTheme.make_button("CARA MAIN", Color(0.25, 0.45, 0.75), 36, Vector2(360, 72))
	btn_help.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_help.pressed.connect(_on_help_pressed)
	vbox.add_child(btn_help)

	visible = false


func _on_play_pressed() -> void:
	AudioManager.play_click()
	play_pressed.emit()


func _on_character_select_pressed() -> void:
	AudioManager.play_click()
	character_select_pressed.emit()


func _on_settings_pressed() -> void:
	AudioManager.play_click()
	settings_pressed.emit()


func _on_help_pressed() -> void:
	AudioManager.play_click()
	help_pressed.emit()
