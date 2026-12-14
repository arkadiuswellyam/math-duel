class_name DuelScreen
extends Node2D
## The battle stage: background, fighters, spectator, HUD, question flow, and
## attack animations for one match. Screen-level navigation (menus, pause
## overlay, game over panel) is owned by the main root, which talks to this
## screen through signals and the small public API below.

signal pause_changed(paused: bool)
signal match_finished(player_won: bool, is_final_win: bool, level_idx: int, correct: int, total: int, best_streak: int)

enum Phase { IDLE, INTRO, QUESTION, ATTACK, GAMEOVER }

const VIEW_SIZE := Vector2(1280, 720)
const TEX_BACKGROUND := "res://assets/background_tk.jpg"
const TEX_SPECTATOR := "res://assets/spectator.png"
const TEX_BUBBLE_PROJECTILE := "res://assets/bubble_projectile.png"
const SPEC_POS := Vector2(640, 406) # on the stairs in front of the school door, behind the arena
const P_HOME := Vector2(360, 598)
const C_HOME := Vector2(920, 598)
const P_BASE_ROT := 0.10 # leaning right, facing the CPU
const C_BASE_ROT := -0.10 # leaning left, facing the player

var phase: Phase = Phase.IDLE
var paused := false
var player_hp := 10
var cpu_hp := 10
var max_hp := 10
var answer := 0
var time_left := 10.0 # public so the autotest can force a timeout
var cpu_level_idx := 0
var char_idx := 0
var winner_is_player := true

var player_fighter: Fighter
var cpu_fighter: Fighter
var spectator: Spectator
var fx: BattleEffects
var bubble_frames: Array[Texture2D] = []
var character_thumbnails: Array[Texture2D] = []
var character_defs: Array[CharacterDef] = []
var cpu_defs: Array[CpuLevelDef] = []

var _world: Node2D
var _bg_sprite: Sprite2D
var _world_base := Vector2.ZERO
var _character_pose_sets: Array = []
var _cpu_pose_sets: Array = []
var _match_token := 0 # async guard: stale animations stop after restart/menu
var _time_limit := 10.0
var _last_tick_second := -1
var _streak := 0
var _stat_total := 0
var _stat_correct := 0
var _stat_best_streak := 0
var _intro_tween: Tween
var _hp_tween: Tween

# HUD nodes
var _hud: Control
var _player_bar: ProgressBar
var _cpu_bar: ProgressBar
var _player_fill: StyleBoxFlat
var _cpu_fill: StyleBoxFlat
var _player_hp_label: Label
var _player_name_label: Label
var _cpu_hp_label: Label
var _cpu_name_label: Label
var _timer_bar: ProgressBar
var _timer_fill: StyleBoxFlat
var _timer_label: Label
var _question_label: Label
var _combo_label: Label
var _answer_buttons: Array[Button] = []
var _vs_label: Label


func _ready() -> void:
	_world = Node2D.new()
	_world.name = "World"
	add_child(_world)

	var bg_tex := load(TEX_BACKGROUND) as Texture2D
	var bg := Sprite2D.new()
	bg.name = "Background"
	bg.texture = bg_tex
	var bg_size: Vector2 = bg_tex.get_size()
	var cover := maxf(VIEW_SIZE.x / bg_size.x, VIEW_SIZE.y / bg_size.y)
	bg.scale = Vector2(cover, cover)
	bg.position = VIEW_SIZE * 0.5
	_world.add_child(bg)
	_bg_sprite = bg

	spectator = Spectator.new()
	spectator.position = SPEC_POS
	_world.add_child(spectator)
	spectator.setup(TEX_SPECTATOR)

	player_fighter = Fighter.new()
	player_fighter.setup(P_HOME, P_BASE_ROT, "FighterPlayer")
	_world.add_child(player_fighter)

	cpu_fighter = Fighter.new()
	cpu_fighter.setup(C_HOME, C_BASE_ROT, "FighterCPU")
	cpu_fighter.bob_phase = 2.0
	cpu_fighter.bounce_phase = 1.0
	_world.add_child(cpu_fighter)

	bubble_frames = SpriteSlicer.slice_sheet(TEX_BUBBLE_PROJECTILE, 5, 28, false)

	fx = BattleEffects.new()
	fx.name = "FX"
	_world.add_child(fx)

	var fx_layer := CanvasLayer.new()
	fx_layer.layer = 2
	add_child(fx_layer)
	fx.setup(_world, fx_layer)

	_build_hud()
	_build_vs_label()

	get_tree().root.size_changed.connect(_fit_viewport)
	_fit_viewport()


## Fullscreen fit for every aspect ratio: stretch keep_height always yields a
## 720-tall design whose width follows the screen. The world is shifted so the
## 1280x720 design area stays centered; on screens wider than 16:9 the
## background stretches to full width so there are no black bars. UI elements
## anchored to the edges follow the screen on their own.
func _fit_viewport() -> void:
	if _world == null or fx == null:
		return
	var vis := get_viewport_rect().size
	_world_base = Vector2((vis.x - VIEW_SIZE.x) * 0.5, 0.0)
	fx.set_world_base(_world_base)
	if _bg_sprite != null:
		var cover := _bg_sprite.scale.y
		_bg_sprite.scale = Vector2(cover * maxf(vis.x / VIEW_SIZE.x, 1.0), cover)


## Builds pose sets and thumbnails for every character and CPU level, then
## applies the saved character and CPU level 1. Called once by the main root
## after this screen enters the tree.
func build_roster(characters: Array[CharacterDef], cpu_levels: Array[CpuLevelDef]) -> void:
	character_defs = characters
	cpu_defs = cpu_levels
	_character_pose_sets.clear()
	character_thumbnails.clear()
	for def in character_defs:
		var pose_set := Fighter.build_pose_set(def.sheet_path, 1.0)
		_character_pose_sets.append(pose_set)
		var char_frames: Array = pose_set.get("frames", [])
		character_thumbnails.append(_make_thumbnail(char_frames[0]) if not char_frames.is_empty() else null)
	_cpu_pose_sets.clear()
	for def in cpu_defs:
		_cpu_pose_sets.append(Fighter.build_pose_set(def.sheet_path, def.size_factor))
	apply_character(GameSettings.character_idx)
	apply_cpu_level(0)
	reset_fighters()


## Thumbnail cropped tight to the character body so every select card shows
## characters at the same size (a raw frame can carry transparent margins).
func _make_thumbnail(frame: Texture2D) -> Texture2D:
	if frame == null:
		return null
	var fimg := frame.get_image()
	if fimg == null:
		return frame
	var bb := SpriteSlicer.char_bbox(fimg)
	if bb.size.y > 0:
		var r := Rect2i(maxi(bb.position.x - 4, 0), maxi(bb.position.y - 4, 0),
			bb.size.x + 8, bb.size.y + 8)
		r = r.intersection(Rect2i(0, 0, fimg.get_width(), fimg.get_height()))
		return ImageTexture.create_from_image(fimg.get_region(r))
	return frame


func apply_character(idx: int) -> void:
	if idx < 0 or idx >= _character_pose_sets.size():
		return
	char_idx = idx
	player_fighter.load_pose_set(_character_pose_sets[idx], Array(character_defs[idx].flips))
	if is_instance_valid(_player_name_label):
		_player_name_label.text = character_defs[idx].display_name.to_upper()


func apply_cpu_level(idx: int) -> void:
	if idx < 0 or idx >= _cpu_pose_sets.size():
		return
	cpu_level_idx = idx
	cpu_fighter.load_pose_set(_cpu_pose_sets[idx], Array(cpu_defs[idx].flips))
	if is_instance_valid(_cpu_name_label):
		_cpu_name_label.text = "LV.%d %s" % [idx + 1, cpu_defs[idx].display_name.to_upper()]


func reset_fighters() -> void:
	player_fighter.reset_transform()
	player_fighter.set_pose(Fighter.POSE_STANDBY)
	cpu_fighter.reset_transform()
	cpu_fighter.set_pose(Fighter.POSE_STANDBY)
	player_fighter.busy = false
	cpu_fighter.busy = false
	player_fighter.celebrate = false
	cpu_fighter.celebrate = false


## Back to the idle arena shown behind the main menu.
func reset_for_menu() -> void:
	_match_token += 1
	set_paused(false)
	phase = Phase.IDLE
	_hud.visible = false
	_vs_label.visible = false
	reset_fighters()
	spectator.freeze_return = false
	spectator.set_pose(Spectator.POSE_WAIT, true)
	refresh_hud(true)


func toggle_pause() -> void:
	if phase != Phase.QUESTION:
		return
	set_paused(not paused)
	AudioManager.play_click()


func set_paused(p: bool) -> void:
	paused = p
	pause_changed.emit(paused)


func _process(delta: float) -> void:
	if phase != Phase.QUESTION or paused:
		return
	time_left -= delta
	if time_left <= 0.0:
		time_left = 0.0
		_update_timer_ui()
		_on_time_up()
	else:
		_update_timer_ui()
		var sec := int(ceil(time_left))
		if sec <= 3 and sec != _last_tick_second:
			_last_tick_second = sec
			AudioManager.play_tick()


func _unhandled_input(event: InputEvent) -> void:
	if phase != Phase.QUESTION:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.keycode == KEY_P:
			toggle_pause()
			return
		if paused:
			return
		var idx := -1
		match k.keycode:
			KEY_1:
				idx = 0
			KEY_2:
				idx = 1
			KEY_3:
				idx = 2
			KEY_4:
				idx = 3
		if idx >= 0 and idx < _answer_buttons.size():
			answer_button_pressed(_answer_buttons[idx])


# ------------------------------------------------------------------ HUD
func _build_hud() -> void:
	var ui_layer := CanvasLayer.new()
	ui_layer.layer = 1
	add_child(ui_layer)

	_hud = Control.new()
	_hud.name = "HUD"
	UiTheme.full_rect(_hud)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(_hud)

	# --- player HP bar (left)
	_player_name_label = UiTheme.make_label("KAMU", 28, Color(0.55, 1.0, 0.6), HORIZONTAL_ALIGNMENT_LEFT)
	UiTheme.place(_player_name_label, 0, 0, 0, 0, 24, 8, 404, 44)
	_hud.add_child(_player_name_label)
	_player_bar = UiTheme.make_bar(Vector2(24, 46), Vector2(380, 28), UiTheme.GREEN)
	_hud.add_child(_player_bar)
	_player_fill = _player_bar.get_theme_stylebox("fill") as StyleBoxFlat
	_player_hp_label = UiTheme.make_label("10/10", 20, UiTheme.WHITE)
	UiTheme.place(_player_hp_label, 0, 0, 0, 0, 24, 46, 404, 74)
	_hud.add_child(_player_hp_label)

	# --- CPU HP bar (right)
	_cpu_name_label = UiTheme.make_label("CPU", 28, Color(1.0, 0.55, 0.55), HORIZONTAL_ALIGNMENT_RIGHT)
	UiTheme.place(_cpu_name_label, 1, 0, 1, 0, -404, 8, -24, 44)
	_hud.add_child(_cpu_name_label)
	_cpu_bar = UiTheme.make_bar(Vector2(876, 46), Vector2(380, 28), UiTheme.RED)
	_cpu_bar.anchor_left = 1.0
	_cpu_bar.anchor_right = 1.0
	_cpu_bar.offset_left = -404
	_cpu_bar.offset_right = -24
	_hud.add_child(_cpu_bar)
	_cpu_fill = _cpu_bar.get_theme_stylebox("fill") as StyleBoxFlat
	_cpu_hp_label = UiTheme.make_label("10/10", 20, UiTheme.WHITE)
	UiTheme.place(_cpu_hp_label, 1, 0, 1, 0, -404, 46, -24, 74)
	_hud.add_child(_cpu_hp_label)

	# --- center timer
	_timer_bar = UiTheme.make_bar(Vector2(490, 16), Vector2(300, 20), UiTheme.GOLD)
	_timer_bar.anchor_left = 0.5
	_timer_bar.anchor_right = 0.5
	_timer_bar.offset_left = -150
	_timer_bar.offset_right = 150
	_hud.add_child(_timer_bar)
	_timer_fill = _timer_bar.get_theme_stylebox("fill") as StyleBoxFlat
	_timer_label = UiTheme.make_label("10", 32, UiTheme.WHITE)
	UiTheme.place(_timer_label, 0, 0, 0, 0, 490, 40, 790, 82)
	_timer_label.pivot_offset = Vector2(150, 21)
	_hud.add_child(_timer_label)

	# --- question panel
	var q_panel := PanelContainer.new()
	q_panel.add_theme_stylebox_override("panel",
		UiTheme.stylebox(Color(0.06, 0.08, 0.18, 0.88), Color(1, 1, 1, 0.75), 18, 3))
	UiTheme.place(q_panel, 0.5, 0, 0.5, 0, -330, 94, 330, 200)
	_hud.add_child(q_panel)
	_question_label = UiTheme.make_label("Siap?", 64, UiTheme.WHITE)
	_question_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	q_panel.add_child(_question_label)

	_combo_label = UiTheme.make_label("", 30, UiTheme.GOLD)
	UiTheme.place(_combo_label, 0.5, 0, 0.5, 0, -250, 206, 250, 248)
	_hud.add_child(_combo_label)

	# --- answer buttons (one row of 4)
	var a_panel := PanelContainer.new()
	a_panel.add_theme_stylebox_override("panel",
		UiTheme.stylebox(Color(0.06, 0.08, 0.18, 0.85), Color(1, 1, 1, 0.6), 16, 3))
	UiTheme.place(a_panel, 0.5, 1, 0.5, 1, -420, -108, 420, -14)
	_hud.add_child(a_panel)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	a_panel.add_child(grid)
	for i in range(4):
		var b := UiTheme.make_button("?", Color(0.2, 0.32, 0.55), 40, Vector2(188, 72))
		b.disabled = true
		b.pressed.connect(answer_button_pressed.bind(b))
		grid.add_child(b)
		_answer_buttons.append(b)

	# --- pause button
	var pause_btn := UiTheme.make_button("JEDA", Color(0.45, 0.42, 0.35), 24, Vector2(110, 54))
	UiTheme.place(pause_btn, 1, 1, 1, 1, -150, -196, -16, -128)
	pause_btn.pressed.connect(toggle_pause)
	_hud.add_child(pause_btn)

	_hud.visible = false


func _build_vs_label() -> void:
	_vs_label = UiTheme.make_label("VS", 130, UiTheme.GOLD)
	# Full-width rect so the text (especially long boss names) is truly centered
	# on screen and never clipped at the edges.
	UiTheme.place(_vs_label, 0, 0.5, 1, 0.5, 0, -110, 0, 110)
	_vs_label.pivot_offset = Vector2(640, 110)
	_vs_label.modulate.a = 0.0
	_vs_label.visible = false
	_hud.get_parent().add_child(_vs_label)


func refresh_hud(instant: bool) -> void:
	_player_bar.max_value = max_hp
	_cpu_bar.max_value = max_hp
	_player_hp_label.text = "%d/%d" % [player_hp, max_hp]
	_cpu_hp_label.text = "%d/%d" % [cpu_hp, max_hp]
	_player_fill.bg_color = _hp_color(player_hp, max_hp, true)
	_cpu_fill.bg_color = _hp_color(cpu_hp, max_hp, false)
	if instant:
		if _hp_tween and _hp_tween.is_valid():
			_hp_tween.kill()
		_player_bar.value = player_hp
		_cpu_bar.value = cpu_hp
		return
	if _hp_tween and _hp_tween.is_valid():
		_hp_tween.kill()
	_hp_tween = create_tween()
	_hp_tween.set_parallel(true)
	_hp_tween.tween_property(_player_bar, "value", float(player_hp), 0.4)
	_hp_tween.tween_property(_cpu_bar, "value", float(cpu_hp), 0.4)


func _hp_color(hp: int, p_max_hp: int, is_player: bool) -> Color:
	var base := Color(0.3, 0.85, 0.4) if is_player else Color(0.9, 0.35, 0.35)
	if p_max_hp > 0 and float(hp) / float(p_max_hp) <= 0.3 and hp > 0:
		return UiTheme.GOLD
	return base


func _update_timer_ui() -> void:
	_timer_bar.max_value = _time_limit
	_timer_bar.value = time_left
	var ratio := 0.0
	if _time_limit > 0.0:
		ratio = time_left / _time_limit
	var col := UiTheme.GREEN
	if ratio <= 0.25:
		col = UiTheme.RED
	elif ratio <= 0.5:
		col = UiTheme.GOLD
	_timer_fill.bg_color = col
	_timer_fill.border_color = col.darkened(0.3)
	_timer_label.text = str(maxi(0, int(ceil(time_left))))
	_timer_label.add_theme_color_override("font_color", col if ratio <= 0.25 else UiTheme.WHITE)


func _update_combo_label() -> void:
	if _streak >= 2:
		_combo_label.text = "COMBO x%d!" % _streak
	else:
		_combo_label.text = ""


# ------------------------------------------------------------------ match flow
func start_match() -> void:
	_match_token += 1
	var token := _match_token
	_hud.visible = true
	set_paused(false)
	apply_cpu_level(cpu_level_idx)
	apply_character(char_idx)
	_question_label.text = ""
	_combo_label.text = ""

	max_hp = GameSettings.max_hp()
	player_hp = max_hp
	cpu_hp = max_hp
	_streak = 0
	_stat_total = 0
	_stat_correct = 0
	_stat_best_streak = 0
	refresh_hud(true)
	reset_fighters()
	spectator.freeze_return = false
	spectator.set_pose(Spectator.POSE_WAIT, true)
	_set_answers_enabled(false)
	for b in _answer_buttons:
		b.text = "?"

	# --- VS intro: fighters slide in from the screen edges
	phase = Phase.INTRO
	if _intro_tween and _intro_tween.is_valid():
		_intro_tween.kill()
	player_fighter.position = Vector2(-160, P_HOME.y)
	cpu_fighter.position = Vector2(VIEW_SIZE.x + 160, C_HOME.y)
	player_fighter.busy = true
	cpu_fighter.busy = true
	_intro_tween = create_tween()
	_intro_tween.set_parallel(true)
	_intro_tween.tween_property(player_fighter, "position", P_HOME, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(cpu_fighter, "position", C_HOME, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _intro_tween.finished
	if token != _match_token:
		return
	player_fighter.busy = false
	cpu_fighter.busy = false

	_vs_label.visible = true
	var boss_name := "CPU"
	if cpu_level_idx >= 0 and cpu_level_idx < cpu_defs.size():
		boss_name = cpu_defs[cpu_level_idx].display_name
	_vs_label.text = "LEVEL %d\n%s" % [cpu_level_idx + 1, boss_name.to_upper()]
	var vs_fs := 130
	if boss_name.length() > 12:
		vs_fs = 80
	elif boss_name.length() > 9:
		vs_fs = 104
	_vs_label.add_theme_font_size_override("font_size", vs_fs)
	_vs_label.modulate.a = 1.0
	_vs_label.scale = Vector2(0.3, 0.3)
	var vtw := create_tween()
	vtw.tween_property(_vs_label, "scale", Vector2(1.15, 1.15), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	vtw.tween_property(_vs_label, "scale", Vector2.ONE, 0.12)
	vtw.tween_interval(0.45)
	vtw.tween_property(_vs_label, "modulate:a", 0.0, 0.25)
	await vtw.finished
	if token != _match_token:
		return
	_vs_label.visible = false
	_start_question()


func _start_question() -> void:
	if player_hp <= 0 or cpu_hp <= 0:
		return
	phase = Phase.QUESTION
	_time_limit = GameSettings.time_limit()
	time_left = _time_limit
	_last_tick_second = -1
	var q := QuestionGenerator.generate(GameSettings.difficulty, GameSettings.custom_ops, GameSettings.custom_digits)
	answer = int(q.answer)
	_question_label.text = str(q.text)
	_question_label.add_theme_color_override("font_color", UiTheme.WHITE)
	_update_combo_label()
	_setup_answer_buttons()
	_set_answers_enabled(true)
	_update_timer_ui()


func _setup_answer_buttons() -> void:
	var options := QuestionGenerator.make_choices(answer)
	for i in range(_answer_buttons.size()):
		_answer_buttons[i].text = str(options[i])
		UiTheme.apply_button_style(_answer_buttons[i], Color(0.2, 0.32, 0.55))


func _set_answers_enabled(enabled: bool) -> void:
	for b in _answer_buttons:
		b.disabled = not enabled


func find_answer_button(value: int) -> Button:
	for b in _answer_buttons:
		if int(b.text) == value:
			return b
	return null


## Answer button list (read by the main root autotest).
func answer_buttons() -> Array[Button]:
	return _answer_buttons


## Current HUD name label text (read by the autotest).
func player_name_text() -> String:
	return _player_name_label.text if is_instance_valid(_player_name_label) else ""


## Current CPU name label text (read by the autotest).
func cpu_name_text() -> String:
	return _cpu_name_label.text if is_instance_valid(_cpu_name_label) else ""


## Current question/result headline text (read by the autotest).
func question_text() -> String:
	return _question_label.text if is_instance_valid(_question_label) else ""


func answer_button_pressed(button: Button) -> void:
	if phase != Phase.QUESTION or paused:
		return
	var token := _match_token
	var chosen := int(button.text)
	var correct := chosen == answer
	phase = Phase.ATTACK
	_set_answers_enabled(false)
	_reveal_answers(button, correct)
	_stat_total += 1
	if correct:
		_stat_correct += 1
		_streak += 1
		_stat_best_streak = maxi(_stat_best_streak, _streak)
		var damage := 1
		var fast := time_left > _time_limit * 0.6
		if fast:
			damage += 1
		var critical := _streak >= 3 and _streak % 3 == 0
		if critical:
			damage += 1
		damage = mini(damage, 3)
		_question_label.text = "CRITICAL!" if critical else ("CEPAT! -%d" % damage if fast else "BENAR! -%d" % damage)
		_question_label.add_theme_color_override("font_color", UiTheme.GREEN if not critical else UiTheme.GOLD)
		_update_combo_label()
		AudioManager.play_correct()
		await get_tree().create_timer(0.18).timeout
		if token != _match_token:
			return
		await play_attack(true, damage, critical)
	else:
		_streak = 0
		_update_combo_label()
		_question_label.text = "SALAH!"
		_question_label.add_theme_color_override("font_color", UiTheme.RED)
		AudioManager.play_wrong()
		await get_tree().create_timer(0.55).timeout
		if token != _match_token:
			return
		await play_attack(false, 1, false)


func _on_time_up() -> void:
	if phase != Phase.QUESTION or paused:
		return
	var token := _match_token
	phase = Phase.ATTACK
	_set_answers_enabled(false)
	_reveal_answers(null, false)
	_stat_total += 1
	_streak = 0
	_update_combo_label()
	_question_label.text = "WAKTU HABIS!"
	_question_label.add_theme_color_override("font_color", UiTheme.RED)
	AudioManager.play_wrong()
	await get_tree().create_timer(0.55).timeout
	if token != _match_token:
		return
	await play_attack(false, 1, false)


func _reveal_answers(chosen: Button, is_correct: bool) -> void:
	for b in _answer_buttons:
		var v := int(b.text)
		if v == answer:
			UiTheme.apply_button_style(b, Color(0.15, 0.62, 0.3), UiTheme.WHITE)
		elif b == chosen:
			UiTheme.apply_button_style(b, Color(0.78, 0.22, 0.22), UiTheme.WHITE)
		else:
			UiTheme.apply_button_style(b, Color(0.2, 0.32, 0.55), Color(0.55, 0.6, 0.7))


# ------------------------------------------------------------------ attacks
func _set_proj_frame(proj: Sprite2D, idx: int, pos: Vector2, target_h: float) -> void:
	if idx < 0 or idx >= bubble_frames.size():
		return
	proj.texture = bubble_frames[idx]
	var s := target_h / maxf(proj.texture.get_height(), 1.0)
	proj.scale = Vector2(s, s)
	proj.position = pos


## Plays one bubble-shot exchange: the attacker stays in place with a small
## recoil, the bubble flies from the gun tip, bursts on the defender, and the
## defender gets knocked back. Applies damage, then either ends the match or
## starts the next question.
func play_attack(attacker_is_player: bool, damage: int, critical: bool) -> void:
	var token := _match_token
	phase = Phase.ATTACK
	var atk := player_fighter if attacker_is_player else cpu_fighter
	var def := cpu_fighter if attacker_is_player else player_fighter
	var atk_home := P_HOME if attacker_is_player else C_HOME
	var def_home := C_HOME if attacker_is_player else P_HOME
	var dir := 1.0 if attacker_is_player else -1.0
	var atk_base := P_BASE_ROT if attacker_is_player else C_BASE_ROT
	var def_base := C_BASE_ROT if attacker_is_player else P_BASE_ROT
	atk.busy = true

	atk.set_pose(Fighter.POSE_ATTACK)
	fx.spawn_dust(atk.position + Vector2(-dir * 40.0, 4))
	# --- shooting: the fighter does not lunge. It recoils in place while the
	# bubble flies from the gun tip to the opponent and bursts there ---
	var fmul := 1.35 if critical else 1.0
	var gun_pos := atk_home + Vector2(dir * 84.0, -140.0)
	var hit_pos := def_home + Vector2(-dir * 6.0, -118.0)
	var recoil := create_tween()
	recoil.set_parallel(true)
	recoil.tween_property(atk.body, "rotation", dir * 0.16, 0.12)
	recoil.tween_property(atk.body, "scale", Vector2(1.10, 0.97) if not critical else Vector2(1.16, 0.95), 0.12)
	recoil.chain().tween_property(atk.body, "rotation", atk_base, 0.55)
	recoil.parallel().tween_property(atk.body, "scale", Vector2.ONE, 0.55)
	if bubble_frames.size() > 4:
		var muzzle := Sprite2D.new()
		muzzle.texture = bubble_frames[4]
		muzzle.flip_h = dir < 0.0
		var ms := 46.0 / maxf(muzzle.texture.get_height(), 1.0)
		muzzle.scale = Vector2(ms, ms)
		muzzle.position = gun_pos
		muzzle.z_index = 6
		_world.add_child(muzzle)
		var mfade := create_tween()
		mfade.tween_property(muzzle, "modulate:a", 0.0, 0.16)
		mfade.tween_callback(muzzle.queue_free)
	AudioManager.play_shoot() # bubble gun shot sound
	var proj := Sprite2D.new()
	proj.texture = bubble_frames[0]
	proj.flip_h = dir < 0.0 # flight art flies right; CPU shots go left
	var psc := 74.0 * fmul / maxf(proj.texture.get_height(), 1.0)
	proj.scale = Vector2(psc, psc)
	proj.position = gun_pos
	proj.z_index = 6
	_world.add_child(proj)
	var fly := create_tween()
	fly.tween_property(proj, "position", hit_pos, 0.36 if not critical else 0.28) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await fly.finished
	if token != _match_token:
		proj.queue_free()
		return
	# Frame 1: the bubble hits the defender's body; the shooter returns to standby.
	_set_proj_frame(proj, 1, hit_pos, 78.0 * fmul)
	atk.set_pose(Fighter.POSE_STANDBY)
	await get_tree().create_timer(0.08).timeout
	if token != _match_token:
		proj.queue_free()
		return

	# --- impact moment: the bubble bursts on the defender ---
	AudioManager.play_splash()
	fx.shake(0.18, 4.0 if not critical else 7.0)
	# hit_pos (from the shooting block) is the chest point where the bubble bursts.
	# The impact effect uses the projectile crack/splash frames.
	fx.spawn_damage_text(def.position + Vector2(-dir * 30.0, -Fighter.TARGET_HEIGHT - 6.0), damage, critical, attacker_is_player)
	if attacker_is_player:
		spectator.set_pose(Spectator.POSE_HAPPY)
		cpu_fighter.set_pose(Fighter.POSE_HURT)
	else:
		spectator.set_pose(Spectator.POSE_SHOCK)
		player_fighter.set_pose(Fighter.POSE_HURT)
	if attacker_is_player:
		cpu_hp = maxi(0, cpu_hp - damage)
	else:
		player_hp = maxi(0, player_hp - damage)
	refresh_hud(false)
	fx.spawn_dust(def.position + Vector2(dir * 30.0, 4))

	# Defender is knocked back, then springs home.
	def.busy = true
	var knock := create_tween()
	knock.tween_property(def, "position:x", def_home.x + dir * 54.0, 0.09) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	knock.tween_property(def, "position:x", def_home.x, 0.55) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var react := create_tween()
	react.set_parallel(true)
	react.tween_property(def.body, "rotation", -dir * 0.2, 0.1)
	react.tween_property(def.sprite, "modulate", Color(1.0, 0.35, 0.35), 0.03)
	react.chain().tween_property(def.body, "rotation", def_base, 0.45)
	react.parallel().tween_property(def.sprite, "modulate", UiTheme.WHITE, 0.4)

	# Frames 2-4: bubble cracks -> splash -> sparkle fades out (while the defender recoils)
	_set_proj_frame(proj, 2, hit_pos, 96.0 * fmul)
	await get_tree().create_timer(0.1).timeout
	if token != _match_token:
		proj.queue_free()
		return
	_set_proj_frame(proj, 3, hit_pos, 124.0 * fmul)
	await get_tree().create_timer(0.13).timeout
	if token != _match_token:
		proj.queue_free()
		return
	_set_proj_frame(proj, 4, hit_pos, 104.0 * fmul)
	var fade := create_tween()
	fade.tween_property(proj, "modulate:a", 0.0, 0.22)
	await AsyncHelpers.await_tween(get_tree(), fade)
	proj.queue_free()
	await AsyncHelpers.await_tween(get_tree(), recoil)
	await AsyncHelpers.await_tween(get_tree(), knock)
	await AsyncHelpers.await_tween(get_tree(), react)
	if token != _match_token:
		return
	atk.sprite.modulate = UiTheme.WHITE
	player_fighter.busy = false
	cpu_fighter.busy = false

	if player_hp > 0:
		player_fighter.set_pose(Fighter.POSE_STANDBY)
	if cpu_hp > 0:
		cpu_fighter.set_pose(Fighter.POSE_STANDBY)

	if (attacker_is_player and cpu_hp <= 0) or (not attacker_is_player and player_hp <= 0):
		await play_ko(not attacker_is_player, dir)
		if token != _match_token:
			return
		_finish_match(attacker_is_player)
	else:
		await get_tree().create_timer(0.3).timeout
		if token != _match_token:
			return
		_start_question()


func play_ko(loser_is_player: bool, attack_dir: float) -> void:
	phase = Phase.GAMEOVER
	winner_is_player = not loser_is_player
	var loser := player_fighter if loser_is_player else cpu_fighter
	var winner := cpu_fighter if loser_is_player else player_fighter
	loser.busy = true
	var fall := create_tween()
	fall.set_parallel(true)
	if loser_is_player:
		# Player KO: swap to the downed pose and straighten the body (no spinning fall).
		player_fighter.set_pose(Fighter.POSE_KO)
		fall.tween_property(loser.body, "rotation", 0.0, 0.25)
		fall.tween_property(loser.sprite, "modulate", Color(0.85, 0.85, 0.9), 0.4)
		# slide out from behind the game over panel so the KO pose stays fully visible
		fall.tween_property(loser, "position:x", 215.0, 0.45) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		cpu_fighter.set_pose(Fighter.POSE_KO)
		fall.tween_property(loser.body, "rotation", 0.0, 0.25)
		fall.tween_property(loser.sprite, "modulate", Color(0.85, 0.85, 0.9), 0.4)
		# slide out from behind the game over panel so the KO pose stays fully visible
		fall.tween_property(loser, "position:x", 1065.0, 0.45) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	fx.spawn_confetti(winner.position + Vector2(0, -Fighter.TARGET_HEIGHT - 10.0))
	if winner_is_player:
		player_fighter.set_pose(Fighter.POSE_WIN)
		var wtw := create_tween()
		wtw.tween_property(player_fighter.body, "rotation", 0.0, 0.3)
		wtw.parallel().tween_property(player_fighter, "position:x", 235.0, 0.4) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_question_label.text = "KAMU JUARA!" if cpu_level_idx + 1 >= cpu_defs.size() else "KAMU MENANG!"
		_question_label.add_theme_color_override("font_color", UiTheme.GOLD)
		AudioManager.play_win()
	else:
		cpu_fighter.set_pose(Fighter.POSE_WIN)
		var ctw := create_tween()
		ctw.tween_property(cpu_fighter.body, "rotation", 0.0, 0.3)
		ctw.parallel().tween_property(cpu_fighter, "position:x", 1045.0, 0.4) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_question_label.text = "KAMU KALAH!"
		_question_label.add_theme_color_override("font_color", UiTheme.RED)
		AudioManager.play_lose()
	spectator.set_pose(Spectator.POSE_HAPPY if winner_is_player else Spectator.POSE_SHOCK, true)
	spectator.freeze_return = true
	winner.celebrate = true
	loser.celebrate = false
	await fall.finished
	await get_tree().create_timer(0.7).timeout


## Hides the HUD and reports the result to the main root, which shows the
## game over panel.
func _finish_match(player_won: bool) -> void:
	phase = Phase.GAMEOVER
	_hud.visible = false
	winner_is_player = player_won
	var is_final_win := player_won and cpu_level_idx + 1 >= cpu_defs.size()
	match_finished.emit(player_won, is_final_win, cpu_level_idx, _stat_correct, _stat_total, _stat_best_streak)
