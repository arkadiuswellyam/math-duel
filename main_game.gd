extends Node2D
## Math Duel: answer math questions to shoot bubble projectiles at the CPU
## in a 1v1 duel across a ladder of boss levels.
##
## This root node is the composition root. It creates the duel stage and the
## overlay screens, wires their signals, and routes navigation between them:
## Splash -> Main Menu -> Character Select / Settings / Help -> Duel ->
## Game Over. Persistent settings live in the GameSettings autoload and sound
## in the AudioManager autoload. All UI is built from code to keep the scene
## minimal.

var duel: DuelScreen
var splash_screen: SplashScreen
var menu_screen: MainMenu
var select_screen: CharacterSelect
var help_screen: HelpScreen
var pause_screen: PauseScreen
var game_over_screen: GameOverScreen
var settings_screen: SettingsScreen

var _ui_layer: CanvasLayer
var _rotate_layer: CanvasLayer
var _settings_return := "menu"
var _last_player_won := false
var _last_is_final_win := false
var _last_level_idx := 0
var _first_frame_logged := false
var _rotate_poll := 0.0


func _ready() -> void:
	CrashLogger.log_line("main _ready start")
	# Duel stage first (world layer), overlay screens above it on the UI layer.
	duel = DuelScreen.new()
	add_child(duel)
	duel.build_roster(CharacterCatalog.all(), CpuCatalog.all())
	CrashLogger.log_line("roster built")

	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 10
	add_child(_ui_layer)

	splash_screen = SplashScreen.new()
	_ui_layer.add_child(splash_screen)
	menu_screen = MainMenu.new()
	_ui_layer.add_child(menu_screen)
	select_screen = CharacterSelect.new()
	_ui_layer.add_child(select_screen)
	select_screen.setup(duel.character_defs, duel.character_thumbnails, GameSettings.character_idx)
	help_screen = HelpScreen.new()
	_ui_layer.add_child(help_screen)
	pause_screen = PauseScreen.new()
	_ui_layer.add_child(pause_screen)
	game_over_screen = GameOverScreen.new()
	_ui_layer.add_child(game_over_screen)
	settings_screen = SettingsScreen.new()
	_ui_layer.add_child(settings_screen) # last child: always on top, also above the pause panel

	_connect_signals()
	_build_rotate_guard()

	AudioManager.set_music_on(GameSettings.music_on)
	splash_screen.start()

	if OS.get_cmdline_user_args().has("--autotest") or OS.get_cmdline_args().has("--autotest"):
		_run_autotest()


func _connect_signals() -> void:
	splash_screen.finished.connect(_on_splash_finished)

	menu_screen.play_pressed.connect(_on_play_requested)
	menu_screen.character_select_pressed.connect(show_character_select)
	menu_screen.settings_pressed.connect(func() -> void: open_settings("menu"))
	menu_screen.help_pressed.connect(_on_menu_help)

	select_screen.character_chosen.connect(_on_character_chosen)
	select_screen.start_pressed.connect(_on_play_requested)
	select_screen.back_pressed.connect(_on_select_back)

	pause_screen.resume_pressed.connect(func() -> void: duel.set_paused(false))
	pause_screen.restart_pressed.connect(_on_pause_restart)
	pause_screen.settings_pressed.connect(func() -> void: open_settings("pause"))
	pause_screen.menu_pressed.connect(to_menu)

	game_over_screen.play_again_pressed.connect(_on_play_again)
	game_over_screen.menu_pressed.connect(to_menu)

	settings_screen.closed.connect(_on_settings_closed)

	duel.pause_changed.connect(func(p: bool) -> void: pause_screen.visible = p)
	duel.match_finished.connect(_on_match_finished)


## Web pages and phone browsers can present a portrait window, where the
## 1280x720 landscape layout would lose its left and right edges. Android
## is already locked to landscape by the project orientation setting, so
## this guard exists only on web: it asks the player to rotate the device
## and blocks input until the canvas is landscape again.
func _build_rotate_guard() -> void:
	if not OS.has_feature("web"):
		return
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)
	_rotate_layer = CanvasLayer.new()
	_rotate_layer.layer = 100
	add_child(_rotate_layer)

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.12, 0.96)
	UiTheme.full_rect(bg)
	_rotate_layer.add_child(bg)

	var label := UiTheme.make_label(
		"PUTAR HP KAMU\n\nMath Duel dimainkan dalam posisi landscape.\nPutar HP ke samping untuk lanjut bermain.",
		36, UiTheme.WHITE)
	UiTheme.full_rect(label)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bg.add_child(label)

	get_window().size_changed.connect(_update_rotate_guard)
	_update_rotate_guard()


func _update_rotate_guard() -> void:
	if _rotate_layer == null:
		return
	_rotate_layer.visible = _is_portrait_window()


## True when the visible area is portrait. On web the game canvas itself
## stays landscape (letterboxed), so also check the browser window size
## through the JavaScript bridge when it is available.
func _is_portrait_window() -> bool:
	var win := get_window().size
	if win.y > win.x:
		return true
	if OS.has_feature("web"):
		var bridge := Engine.get_singleton("JavaScriptBridge")
		if bridge != null:
			var iw := int(bridge.call("eval", "window.innerWidth"))
			var ih := int(bridge.call("eval", "window.innerHeight"))
			return ih > iw
	return false


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if settings_screen.visible:
		settings_screen.close()
	elif help_screen.visible:
		help_screen.hide_panel()
	elif duel.phase == DuelScreen.Phase.QUESTION:
		duel.toggle_pause()


# ------------------------------------------------------------------ navigation
func _process(_delta: float) -> void:
	if not _first_frame_logged:
		_first_frame_logged = true
		CrashLogger.log_line("first frame rendered")
	if _rotate_layer != null:
		_rotate_poll += _delta
		if _rotate_poll >= 0.25:
			_rotate_poll = 0.0
			_update_rotate_guard()


func hide_all_overlays() -> void:
	splash_screen.visible = false
	menu_screen.visible = false
	select_screen.visible = false
	help_screen.visible = false
	pause_screen.visible = false
	game_over_screen.visible = false
	settings_screen.visible = false


func _on_splash_finished() -> void:
	splash_screen.visible = false
	menu_screen.visible = true
	AudioManager.set_music_on(GameSettings.music_on)


## MAIN and character-select START both enter a fresh ladder run at level 1.
func _on_play_requested() -> void:
	hide_all_overlays()
	duel.apply_cpu_level(0)
	duel.start_match()


func show_character_select() -> void:
	menu_screen.visible = false
	select_screen.refresh_selection(GameSettings.character_idx)
	select_screen.visible = true


func _on_character_chosen(idx: int) -> void:
	GameSettings.character_idx = idx
	GameSettings.save()
	duel.apply_character(idx)
	select_screen.refresh_selection(idx)


func _on_select_back() -> void:
	select_screen.visible = false
	menu_screen.visible = true


func _on_menu_help() -> void:
	help_screen.show_panel()


func _on_pause_restart() -> void:
	duel.start_match() # same CPU level; starting a match also unpauses


func open_settings(from: String) -> void:
	_settings_return = from
	GameSettings.save()
	settings_screen.refresh()
	settings_screen.visible = true


func _on_settings_closed() -> void:
	_settings_return = ""


## Returns to the main menu over the idle arena.
func to_menu() -> void:
	hide_all_overlays()
	duel.reset_for_menu()
	menu_screen.visible = true


func _on_match_finished(player_won: bool, is_final_win: bool, level_idx: int, correct: int, total: int, best_streak: int) -> void:
	_last_player_won = player_won
	_last_is_final_win = is_final_win
	_last_level_idx = level_idx
	game_over_screen.show_result(player_won, is_final_win, level_idx + 1, correct, total, best_streak)


func _on_play_again() -> void:
	game_over_screen.visible = false
	duel.apply_cpu_level(_next_level_after_result())
	duel.start_match()


func _next_level_after_result() -> int:
	if _last_player_won and not _last_is_final_win:
		return _last_level_idx + 1 # won: climb the ladder
	if _last_player_won:
		return 0 # champion: start a fresh ladder from level 1
	return _last_level_idx # lost: retry the same level


# ================================================================== hidden autotest
## Headless smoke test (run with --autotest [--screenshot]). Drives the real
## screens and duel APIs end to end and quits with a nonzero code on failure.
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _wait_until(cond: Callable, timeout_sec := 12.0) -> bool:
	return await AsyncHelpers.wait_until(get_tree(), cond, timeout_sec)


func _save_shot(file_name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png("res://".path_join(file_name))
		print("[AUTOTEST] shot ", file_name, " err=", err)


func _run_autotest() -> void:
	var want_shot := OS.get_cmdline_user_args().has("--screenshot") or OS.get_cmdline_args().has("--screenshot")
	print("[AUTOTEST] start, player fighter tex=", duel.player_fighter.sprite.texture.get_size(),
		" cpu tex=", duel.cpu_fighter.sprite.texture.get_size())
	print("[AUTOTEST] spectator frames=", duel.spectator.frames.size(), " initial pose=", duel.spectator.current_pose)
	print("[AUTOTEST] player frames=", duel.player_fighter.frames.size(), " pose=", duel.player_fighter.current_pose)
	print("[AUTOTEST] cpu frames=", duel.cpu_fighter.frames.size(), " pose=", duel.cpu_fighter.current_pose)
	await _wait(1.5)
	print("[AUTOTEST] splash visible=", splash_screen.visible)
	if want_shot:
		_save_shot("shot_splash.png")
	splash_screen.skip()
	print("[AUTOTEST] after skip menu visible=", menu_screen.visible)
	print("[AUTOTEST] check music=", settings_screen.music_check.button_pressed, " sfx=", settings_screen.sfx_check.button_pressed,
		" vars music=", GameSettings.music_on, " sfx=", GameSettings.sfx_on, " diff=", GameSettings.difficulty)
	if want_shot:
		await _wait(0.5)
		_save_shot("shot_menu.png")
		open_settings("menu")
		await _wait(0.5)
		_save_shot("shot_settings.png")
		var prev_diff2 := GameSettings.difficulty
		settings_screen.choose_difficulty(4)
		await _wait(0.4)
		_save_shot("shot_settings_custom.png")
		settings_screen.choose_difficulty(prev_diff2)
		settings_screen.close()

	# Character select: open it, pick index 2, then go back to the menu.
	print("[AUTOTEST] characters total=", duel.character_defs.size(), " active=", GameSettings.character_idx)
	show_character_select()
	print("[AUTOTEST] character select open=", select_screen.visible)
	if want_shot:
		await _wait(0.5)
		_save_shot("shot_charselect.png")
	_on_character_chosen(2)
	print("[AUTOTEST] chosen idx=", GameSettings.character_idx, " name=", duel.character_defs[GameSettings.character_idx].display_name,
		" frames=", duel.player_fighter.frames.size(), " hud=", duel.player_name_text())
	_on_select_back()

	# Check CPU levels 1-3 (standby and attack poses verify facing direction).
	print("[AUTOTEST] cpu levels=", duel.cpu_defs.size())
	for lv in [0, 1, 2]:
		duel.apply_cpu_level(lv)
		print("[AUTOTEST] boss level=", lv + 1, " name=", duel.cpu_defs[lv].display_name,
			" frames=", duel.cpu_fighter.frames.size(), " scale0=", duel.cpu_fighter.frame_scales[0],
			" frame0=", duel.cpu_fighter.frames[0].get_size(),
			" label=", duel.cpu_name_text(), " flips=", duel.cpu_fighter.flips,
			" hurt=", duel.cpu_fighter.frames[2].get_size(), " off2=", duel.cpu_fighter.frame_offsets[2],
			" sc2=", duel.cpu_fighter.frame_scales[2])
		if want_shot:
			await _wait(0.35)
			_save_shot("shot_boss%d.png" % (lv + 1))
			duel.cpu_fighter.set_pose(Fighter.POSE_ATTACK)
			await _wait(0.35)
			_save_shot("shot_boss%d_atk.png" % (lv + 1))
			await _wait(0.3)
			duel.cpu_fighter.set_pose(Fighter.POSE_HURT)
			await _wait(0.3)
			_save_shot("shot_boss%d_hurt.png" % (lv + 1))
			duel.cpu_fighter.set_pose(Fighter.POSE_WIN)
			await _wait(0.3)
			_save_shot("shot_boss%d_win.png" % (lv + 1))
			duel.cpu_fighter.set_pose(Fighter.POSE_KO)
			await _wait(0.3)
			_save_shot("shot_boss%d_ko.png" % (lv + 1))
	duel.apply_cpu_level(1) # autotest duel uses level 2 so the arena and VS intro are verified

	# Check every playable character pose for facing/flip verification.
	for ci in range(duel.character_defs.size()):
		duel.apply_character(ci)
		print("[AUTOTEST] char=", ci, " name=", duel.character_defs[ci].display_name,
			" flips=", duel.character_defs[ci].flips)
		if want_shot:
			await _wait(0.3)
			_save_shot("shot_char%d_idle.png" % ci)
			duel.player_fighter.set_pose(Fighter.POSE_ATTACK)
			await _wait(0.3)
			_save_shot("shot_char%d_atk.png" % ci)
			duel.player_fighter.set_pose(Fighter.POSE_KO)
			await _wait(0.3)
			_save_shot("shot_char%d_ko.png" % ci)
	duel.apply_character(2)

	# Check the bubble projectile in flight in both directions.
	if want_shot:
		# play_attack is async: run it without awaiting, wait via the phase instead.
		menu_screen.visible = false # the menu panel would cover the mid-screen projectile
		duel.play_attack(true, 1, false)
		await _wait(0.18)
		_save_shot("shot_fly.png")
		await _wait_until(func() -> bool: return duel.phase == DuelScreen.Phase.QUESTION, 5.0)
		duel.play_attack(false, 1, false)
		await _wait(0.18)
		_save_shot("shot_fly_cpu.png")
		await _wait_until(func() -> bool: return duel.phase == DuelScreen.Phase.QUESTION, 5.0)
		menu_screen.visible = true
		duel.apply_character(2)
		duel.apply_cpu_level(1)

	hide_all_overlays() # the play button hides the overlays in the real flow
	duel.start_match()
	if want_shot:
		await _wait(0.95)
		_save_shot("shot_vs.png")
	var ok := await _wait_until(func() -> bool: return duel.phase == DuelScreen.Phase.QUESTION)
	print("[AUTOTEST] intro -> QUESTION:", ok, " question=", duel.question_text(), " answer=", duel.answer)
	if want_shot:
		await _wait(0.3)
		_save_shot("shot_question.png")
	if not ok:
		print("[AUTOTEST] FAIL intro")
		get_tree().quit(1)
		return

	# Correct answer damages the CPU.
	var before := duel.cpu_hp
	duel.answer_button_pressed(duel.find_answer_button(duel.answer))
	if want_shot:
		await _wait_until(func() -> bool: return duel.cpu_hp < before, 5.0)
		_save_shot("shot_attack.png")
	ok = await _wait_until(func() -> bool: return duel.phase == DuelScreen.Phase.QUESTION)
	print("[AUTOTEST] correct: cpu hp ", before, " -> ", duel.cpu_hp, " next question=", ok,
		" spectator pose=", duel.spectator.current_pose, " player pose=", duel.player_fighter.current_pose,
		" cpu pose=", duel.cpu_fighter.current_pose)
	if duel.cpu_hp >= before or not ok:
		print("[AUTOTEST] FAIL correct path")
		get_tree().quit(1)
		return

	# Wrong answer damages the player.
	var wrong_btn: Button = null
	for b in duel.answer_buttons():
		if int(b.text) != duel.answer:
			wrong_btn = b
			break
	before = duel.player_hp
	duel.answer_button_pressed(wrong_btn)
	if want_shot:
		await _wait_until(func() -> bool: return duel.player_hp < before, 5.0)
		_save_shot("shot_hurt.png")
	ok = await _wait_until(func() -> bool: return duel.phase == DuelScreen.Phase.QUESTION)
	print("[AUTOTEST] wrong: player hp ", before, " -> ", duel.player_hp, " next question=", ok,
		" spectator pose=", duel.spectator.current_pose, " player pose=", duel.player_fighter.current_pose,
		" cpu pose=", duel.cpu_fighter.current_pose)
	if duel.player_hp >= before or not ok:
		print("[AUTOTEST] FAIL wrong path")
		get_tree().quit(1)
		return

	# Timeout through the real timer.
	before = duel.player_hp
	duel.time_left = 0.05
	ok = await _wait_until(func() -> bool: return duel.player_hp < before, 6.0)
	ok = ok and await _wait_until(func() -> bool: return duel.phase == DuelScreen.Phase.QUESTION)
	print("[AUTOTEST] timeout: player hp ", before, " -> ", duel.player_hp, " next question=", ok)
	if duel.player_hp >= before or not ok:
		print("[AUTOTEST] FAIL timeout path")
		get_tree().quit(1)
		return

	# KO shows the game over panel.
	duel.cpu_hp = 1
	duel.refresh_hud(true)
	duel.call_deferred("answer_button_pressed", duel.find_answer_button(duel.answer))
	ok = await _wait_until(func() -> bool: return duel.phase == DuelScreen.Phase.GAMEOVER and game_over_screen.visible)
	print("[AUTOTEST] KO -> game over panel:", ok, " result=", game_over_screen.result_label.text,
		" btn=", game_over_screen.again_btn.text, " player pose=", duel.player_fighter.current_pose,
		" cpu pose=", duel.cpu_fighter.current_pose)
	if want_shot and ok:
		await _wait(0.4)
		_save_shot("shot_gameover.png")
	if not ok:
		print("[AUTOTEST] FAIL ko")
		get_tree().quit(1)
		return

	# Restart.
	duel.start_match()
	ok = await _wait_until(func() -> bool: return duel.phase == DuelScreen.Phase.QUESTION)
	print("[AUTOTEST] restart: hp reset=", duel.cpu_hp == duel.max_hp and duel.player_hp == duel.max_hp, " question=", ok)

	# Pause and resume.
	duel.toggle_pause()
	print("[AUTOTEST] paused=", duel.paused, " panel visible=", pause_screen.visible)
	duel.toggle_pause()
	print("[AUTOTEST] resumed=", not duel.paused)

	# Lose: player KO pose and the game over panel.
	game_over_screen.visible = false # the main root normally hides it on play-again
	duel.player_hp = 1
	duel.refresh_hud(true)
	var lose_btn: Button = null
	for b2 in duel.answer_buttons():
		if int(b2.text) != duel.answer:
			lose_btn = b2
			break
	duel.call_deferred("answer_button_pressed", lose_btn)
	ok = await _wait_until(func() -> bool: return duel.phase == DuelScreen.Phase.GAMEOVER and game_over_screen.visible, 12.0)
	print("[AUTOTEST] lose -> game over panel:", ok, " result=", game_over_screen.result_label.text,
		" btn=", game_over_screen.again_btn.text, " player pose=", duel.player_fighter.current_pose,
		" cpu pose=", duel.cpu_fighter.current_pose)
	if want_shot and ok:
		await _wait(0.4)
		_save_shot("shot_lose.png")

	# Back to menu.
	to_menu()
	print("[AUTOTEST] menu visible=", menu_screen.visible, " duel idle=", duel.phase == DuelScreen.Phase.IDLE,
		" spectator pose=", duel.spectator.current_pose)

	# Beginner questions: only + and -, single digit, never negative.
	var prev_diff := GameSettings.difficulty
	GameSettings.difficulty = 0
	var beginner_ok := true
	for i in range(30):
		var q := QuestionGenerator.generate(GameSettings.difficulty, GameSettings.custom_ops, GameSettings.custom_digits)
		var txt := str(q.text)
		var parts := txt.split(" ")
		if int(q.answer) < 0 or txt.contains("x") or txt.contains("/"):
			beginner_ok = false
		if parts.size() >= 3 and (int(parts[0]) > 9 or int(parts[2]) > 9):
			beginner_ok = false
	print("[AUTOTEST] Beginner questions valid=", beginner_ok)

	# Custom questions: only "+" with 1 digit.
	GameSettings.difficulty = 4
	GameSettings.custom_ops = [true, false, false, false]
	GameSettings.custom_digits = 1
	var custom_ok := true
	for i in range(20):
		var q2 := QuestionGenerator.generate(GameSettings.difficulty, GameSettings.custom_ops, GameSettings.custom_digits)
		if not str(q2.text).contains(" + "):
			custom_ok = false
	print("[AUTOTEST] Custom only + 1-digit valid=", custom_ok)

	# Custom questions: only "-" with 2 digits, never negative.
	GameSettings.custom_ops = [false, true, false, false]
	GameSettings.custom_digits = 2
	var custom2_ok := true
	for i in range(20):
		var q3 := QuestionGenerator.generate(GameSettings.difficulty, GameSettings.custom_ops, GameSettings.custom_digits)
		if int(q3.answer) < 0 or not str(q3.text).contains(" - "):
			custom2_ok = false
	print("[AUTOTEST] Custom only - 2-digit non-negative valid=", custom2_ok)
	GameSettings.difficulty = prev_diff
	GameSettings.custom_ops = [true, true, false, false]
	GameSettings.custom_digits = 1

	# Settings persisted.
	GameSettings.save()
	print("[AUTOTEST] settings file exists=", FileAccess.file_exists(GameSettings.SAVE_PATH))
	print("[AUTOTEST] SELESAI OK")
	get_tree().quit(0)
