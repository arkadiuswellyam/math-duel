class_name HelpScreen
extends Control
## "How to play" overlay reached from the main menu.

signal back_pressed


func _ready() -> void:
	UiTheme.full_rect(self)
	add_child(UiTheme.dim())

	var made := UiTheme.centered_panel(660.0)
	add_child(made.center)
	var vbox: VBoxContainer = made.vbox
	vbox.add_child(UiTheme.make_label("CARA MAIN", 44, UiTheme.GOLD))
	var body := UiTheme.make_label("", 26, UiTheme.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	body.text = "Jawab soal matematika sebelum waktu habis!\n\n" \
		+ "• Jawaban BENAR -> karaktermu menyerang lawan.\n" \
		+ "• Jawaban SALAH / waktu habis -> lawan menyerangmu.\n" \
		+ "• Jawab cepat & jaga combo untuk damage besar (CRITICAL!).\n" \
		+ "• Klik jawaban atau tekan tombol 1-4 di keyboard.\n" \
		+ "• Level Pemula untuk anak TK: angka 1 digit, tambah/kurang, hasil tidak minus.\n" \
		+ "• Mode Custom di Pengaturan: pilih sendiri operator (+ - x /) dan jumlah digit (1-3).\n" \
		+ "• Tekan ESC untuk jeda."
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(580, 0)
	vbox.add_child(body)
	var back := UiTheme.make_button("KEMBALI", Color(0.25, 0.45, 0.75), 32, Vector2(280, 64))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(_on_back_pressed)
	vbox.add_child(back)

	visible = false


## Shows the help panel.
func show_panel() -> void:
	visible = true


## Hides the help panel.
func hide_panel() -> void:
	visible = false


func _on_back_pressed() -> void:
	AudioManager.play_click()
	back_pressed.emit()
	hide_panel()
