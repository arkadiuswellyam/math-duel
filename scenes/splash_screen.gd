class_name SplashScreen
extends Control
## Startup splash: title pop-in plus a progress bar. Advances after about
## 2.4 seconds or immediately when tapped/clicked, then emits `finished`
## exactly once. The root control doubles as the dim backdrop.

signal finished

const DURATION := 2.4

var _bar: ProgressBar
var _tween: Tween
var _done := false


func _ready() -> void:
	UiTheme.full_rect(self)
	var dim := UiTheme.dim()
	dim.gui_input.connect(_on_dim_gui_input)
	add_child(dim)

	var center := CenterContainer.new()
	UiTheme.full_rect(center)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 20)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(vbox)

	var title := UiTheme.make_label("MATH DUEL", 110, UiTheme.GOLD)
	title.custom_minimum_size = Vector2(940, 150)
	title.pivot_offset = Vector2(470, 75)
	title.scale = Vector2(0.3, 0.3)
	vbox.add_child(title)
	var pop := create_tween()
	pop.tween_property(title, "scale", Vector2(1.08, 1.08), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(title, "scale", Vector2.ONE, 0.18)

	vbox.add_child(UiTheme.make_label("DUEL MATEMATIKA", 38, Color(0.75, 0.9, 1.0)))
	_bar = UiTheme.make_bar(Vector2.ZERO, Vector2.ZERO, UiTheme.GREEN)
	_bar.custom_minimum_size = Vector2(440, 24)
	_bar.value = 0
	_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(_bar)
	vbox.add_child(UiTheme.make_label("Klik di mana saja untuk lanjut", 24, Color(1, 1, 1, 0.85)))
	vbox.add_child(UiTheme.make_label("Math Duel v1.0", 18, Color(1, 1, 1, 0.5)))


## Shows the splash and (re)starts the progress bar.
func start() -> void:
	visible = true
	_done = false
	_bar.max_value = 100
	_bar.value = 0
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_bar, "value", 100.0, DURATION)
	_tween.finished.connect(_finish)


## Skips straight to the end (used by input and by the autotest).
func skip() -> void:
	_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	if _tween and _tween.is_valid():
		_tween.kill()
	finished.emit()


func _on_dim_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_finish()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _done:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_finish()
	elif event is InputEventKey and (event as InputEventKey).pressed:
		_finish()
