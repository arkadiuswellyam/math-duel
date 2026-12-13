class_name PauseScreen
extends Control
## Pause overlay shown over the duel. Visibility is driven by the duel
## screen's pause state via the main root; buttons emit signals for the root
## to route (resume/restart/settings/menu).

signal resume_pressed
signal restart_pressed
signal settings_pressed
signal menu_pressed


func _ready() -> void:
	UiTheme.full_rect(self)
	add_child(UiTheme.dim())

	var made := UiTheme.centered_panel(440.0)
	add_child(made.center)
	var vbox: VBoxContainer = made.vbox
	vbox.add_child(UiTheme.make_label("JEDA", 52, UiTheme.GOLD))

	var b_resume := UiTheme.make_button("LANJUTKAN", Color(0.2, 0.62, 0.3), 34, Vector2(320, 66))
	b_resume.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_resume.pressed.connect(_on_resume_pressed)
	vbox.add_child(b_resume)

	var b_restart := UiTheme.make_button("ULANGI", Color(0.85, 0.5, 0.15), 34, Vector2(320, 66))
	b_restart.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_restart.pressed.connect(_on_restart_pressed)
	vbox.add_child(b_restart)

	var b_settings := UiTheme.make_button("PENGATURAN", Color(0.35, 0.4, 0.55), 34, Vector2(320, 66))
	b_settings.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_settings.pressed.connect(_on_settings_pressed)
	vbox.add_child(b_settings)

	var b_menu := UiTheme.make_button("MENU UTAMA", Color(0.6, 0.3, 0.3), 34, Vector2(320, 66))
	b_menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_menu.pressed.connect(_on_menu_pressed)
	vbox.add_child(b_menu)

	visible = false


func _on_resume_pressed() -> void:
	AudioManager.play_click()
	resume_pressed.emit()


func _on_restart_pressed() -> void:
	AudioManager.play_click()
	restart_pressed.emit()


func _on_settings_pressed() -> void:
	AudioManager.play_click()
	settings_pressed.emit()


func _on_menu_pressed() -> void:
	AudioManager.play_click()
	menu_pressed.emit()
