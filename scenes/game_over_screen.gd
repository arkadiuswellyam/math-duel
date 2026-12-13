class_name GameOverScreen
extends Control
## End-of-match panel: result headline, match statistics, and the
## play-again / menu actions. The main root fills it via show_result() when
## the duel screen reports a finished match.

signal play_again_pressed
signal menu_pressed

var result_label: Label
var stats_label: Label
var again_btn: Button


func _ready() -> void:
	UiTheme.full_rect(self)
	add_child(UiTheme.dim())

	var made := UiTheme.centered_panel(560.0)
	add_child(made.center)
	var vbox: VBoxContainer = made.vbox
	result_label = UiTheme.make_label("KAMU MENANG!", 64, UiTheme.GOLD)
	vbox.add_child(result_label)
	stats_label = UiTheme.make_label("", 28, UiTheme.WHITE)
	vbox.add_child(stats_label)

	var row := UiTheme.hbox_center(vbox)
	again_btn = UiTheme.make_button("MAIN LAGI", Color(0.2, 0.62, 0.3), 34, Vector2(240, 68))
	again_btn.pressed.connect(_on_play_again_pressed)
	row.add_child(again_btn)
	var b_menu := UiTheme.make_button("MENU UTAMA", Color(0.35, 0.4, 0.55), 34, Vector2(240, 68))
	b_menu.pressed.connect(_on_menu_pressed)
	row.add_child(b_menu)

	visible = false


## Fills in the result for a finished match and shows the panel.
## `next_level_idx` is the ladder level the play-again button leads to.
func show_result(player_won: bool, is_final_win: bool, next_level_idx: int, correct: int, total: int, best_streak: int) -> void:
	result_label.text = "KAMU JUARA!" if is_final_win else ("KAMU MENANG!" if player_won else "KAMU KALAH!")
	result_label.add_theme_color_override("font_color", UiTheme.GOLD if player_won else UiTheme.RED)
	stats_label.text = "Jawaban benar: %d dari %d soal\nCombo terbaik: x%d" % [correct, total, best_streak]
	if is_final_win:
		stats_label.text += "\nKamu mengalahkan semua CPU!"
	if player_won and not is_final_win:
		again_btn.text = "LANJUT LEVEL %d" % [next_level_idx + 1]
	else:
		again_btn.text = "MAIN LAGI"
	visible = true


func _on_play_again_pressed() -> void:
	AudioManager.play_click()
	play_again_pressed.emit()


func _on_menu_pressed() -> void:
	AudioManager.play_click()
	menu_pressed.emit()
