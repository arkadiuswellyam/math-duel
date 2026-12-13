extends Node2D
## Math Duel — duel matematika: jawab benar = karaktermu menyerang lawan,
## jawab salah / waktu habis = lawan menyerangmu.
## Alur: SplashScreen -> Menu Utama -> Pengaturan -> Duel -> Game Over.
## Seluruh UI dibangun dari kode supaya scene tetap sederhana dan konsisten.

# ------------------------------------------------------------------ konstanta
const VIEW_SIZE := Vector2(1280, 720)
const TEX_BACKGROUND := "res://background_tk.jpg"
const TEX_PLAYER := "res://player1.png"
const TEX_CPU := "res://player2.png"
const TEX_SPECTATOR := "res://spectator.png"
const SPEC_POS := Vector2(640, 406) # di tangga depan pintu sekolah, belakang arena
const SPEC_HEIGHT := 126.0 # lebih kecil dari petarung (218): kesan agak jauh, tetap terbaca
const SPEC_WAIT := 0 # pose menunggu (clipboard)
const SPEC_SHOCK := 1 # pose kaget: pemain keserang
const SPEC_HAPPY := 2 # pose senang melonjak: pemain berhasil nyerang
const TEX_PLAYER_CHERIS := "res://player_cheris_bubble.png"
const TEX_PLAYER_TIAN := "res://player_tian_bubble.png"
const TEX_PLAYER_ARUNA := "res://player_aruna_bubble.png"
const TEX_PLAYER_MIKA := "res://player_mika_bubble.png"
const P_FRAME_STANDBY := 0
const P_FRAME_ATTACK := 1
const P_FRAME_HURT := 2
const P_FRAME_WIN := 3
const P_FRAME_KO := 4
# sheet lama (player_sheet.png / player_bima.png / player_nia.png / player_sari.png)
# tetap dipertahankan di repo, tidak lagi dipakai CHAR_DEFS
# karakter pemain yang bisa dipilih di menu. Sheet bubble berurutan pose:
# standby, menyerang (pistol gelembung), kena hit (di dalam gelembung), menang, KO.
# Di art pose KO semua karakter pemain arah badannya ke kiri (berbaring ke kiri /
# pistol menunjuk kiri) — pose itu di-flip agar pemain selalu menghadap kanan;
# pose lain di art sudah menghadap kanan / hadap depan.
const CHAR_DEFS: Array[Dictionary] = [
	{"name": "Cheris", "trait": "", "sheet": TEX_PLAYER_CHERIS, "flips": [P_FRAME_KO]},
	{"name": "Tian", "trait": "", "sheet": TEX_PLAYER_TIAN, "flips": [P_FRAME_KO]},
	{"name": "Aruna", "trait": "", "sheet": TEX_PLAYER_ARUNA, "flips": [P_FRAME_KO]},
	{"name": "Mika", "trait": "", "sheet": TEX_PLAYER_MIKA, "flips": [P_FRAME_KO]},
]
const TEX_CPU_POOP := "res://cpu_poop_bubble.png"
const TEX_CPU_COMBRO := "res://cpu_combro_bubble.png"
const TEX_CPU_MIGORENG := "res://cpu_migoreng_bubble.png"
const TEX_BUBBLE_PROJECTILE := "res://bubble_projectile.png"
# jenjang CPU: menang melawan satu CPU membuka level berikutnya.
# Arah hadap di art sheet bubble: standby Poop & Mi Goreng sudah ke kiri, standby
# Combro ke kanan; pose menyerang ketiganya ke kanan; hurt/win hadap depan;
# pose KO ketiganya sudah ke kiri. "flips" = pose yang di-flip horizontal di kode
# agar CPU selalu menghadap kiri (0=standby, 1=menyerang).
const CPU_DEFS: Array[Dictionary] = [
	{"name": "Poop Karate", "sheet": TEX_CPU_POOP, "size": 0.96, "flips": [1]},
	{"name": "Combro Punk", "sheet": TEX_CPU_COMBRO, "size": 1.08, "flips": [0, 1]},
	{"name": "Mi Goreng Pedas", "sheet": TEX_CPU_MIGORENG, "size": 1.18, "flips": [1]},
]
const C_FRAME_STANDBY := 0
const C_FRAME_ATTACK := 1
const C_FRAME_HURT := 2
const C_FRAME_WIN := 3
const C_FRAME_KO := 4
const FIGHTER_HEIGHT := 218.0
const P_HOME := Vector2(360, 598)
const C_HOME := Vector2(920, 598)
const P_BASE_ROT := 0.10 # condong ke kanan, menghadap CPU
const C_BASE_ROT := -0.10 # condong ke kiri, menghadap pemain
const TURN_SQUASH := 0.8 # sprite dipipihkan horizontal: efek badan berputar 3/4 menghadap lawan
const ATTACK_TRAVEL := 372.0 # jarak dash saat menyerang (mendekati lawan)
const SAVE_PATH := "user://math_duel_settings.cfg"

const DIFF_NAMES: Array[String] = ["Pemula", "Mudah", "Sedang", "Sulit", "Custom"]
const DIFF_OPS := {
	0: ["+", "-"],
	1: ["+", "-", "x"],
	2: ["+", "-", "x", "/"],
	3: ["+", "-", "x", "/", "+", "x"],
}
const TIME_OPTIONS: Array[int] = [5, 10, 15, 20]
const HP_OPTIONS: Array[int] = [5, 10, 20]

const COL_GOLD := Color(1.0, 0.8, 0.25)
const COL_GREEN := Color(0.25, 0.8, 0.35)
const COL_RED := Color(0.95, 0.35, 0.35)
const COL_WHITE := Color(1, 1, 1)

enum GameState { SPLASH, MENU, INTRO, QUESTION, ATTACK, GAMEOVER, CHAR_SELECT }

# ------------------------------------------------------------------ pengaturan
var _difficulty := 0 # 0 Pemula, 1 Mudah, 2 Sedang, 3 Sulit, 4 Custom (default instalasi baru: Pemula)
var _custom_ops: Array[bool] = [true, true, false, false] # +, -, x, /
var _custom_digits := 1 # jumlah digit angka untuk mode Custom (1-3)
var _time_idx := 1 # 10 detik
var _hp_idx := 1 # 10 HP
var _music_on := true
var _sfx_on := true
var _volume := 80

# ------------------------------------------------------------------ status game
var _state: GameState = GameState.SPLASH
var _paused := false
var _match_token := 0 # pengaman async: cegah animasi lama lanjut setelah restart/menu
var _time_limit := 10.0
var _time_left := 10.0
var _last_tick_second := -1
var _answer := 0
var _player_hp := 10
var _cpu_hp := 10
var _max_hp := 10
var _streak := 0
var _stat_total := 0
var _stat_correct := 0
var _stat_best_streak := 0

# fighter nodes
var _world: Node2D
var _fx_world: Node2D
var _p_root: Node2D
var _p_body: Node2D
var _p_sprite: Sprite2D
var _c_root: Node2D
var _c_body: Node2D
var _c_sprite: Sprite2D
var _p_busy := false
var _c_busy := false
var _winner_is_player := true

# penonton (ibu guru di belakang arena)
var _spec_sprite: Sprite2D
var _spec_frames: Array[Texture2D] = []
var _spec_offsets: Array[float] = []
var _spec_scale := 1.0
var _spec_pose := SPEC_WAIT
var _spec_token := 0
var _spec_busy := false

# frame sprite pemain (sheet: standby, menyerang, kena hit, menang, KO)
var _p_frames: Array[Texture2D] = []
var _p_frame_offsets: Array[float] = []
var _p_flips: Array[int] = [] # pose pemain yang di-flip horizontal (lihat CHAR_DEFS)
var _p_scale := 1.0
var _p_pose := P_FRAME_STANDBY
# semua karakter yang bisa dipilih; _p_frames/_p_frame_offsets/_p_scale menunjuk karakter aktif
var _chars: Array = []
var _char_idx := 0
var _char_panel: Control
var _char_card_panels: Array[PanelContainer] = []
var _bg_sprite: Sprite2D

# frame sprite CPU (sheet: standby, menyerang, kena hit, menang, KO)
var _c_frames: Array[Texture2D] = []
var _c_frame_offsets: Array[float] = []
var _c_frame_scales: Array[float] = []
var _c_flips: Array[int] = [] # pose CPU yang di-flip horizontal (lihat CPU_DEFS)
var _bubble_frames: Array[Texture2D] = [] # proyektil gelembung: terbang, menabrak, retak, splash, sparkle
var _c_pose := C_FRAME_STANDBY
# semua level CPU; _c_frames/_c_frame_offsets/_c_frame_scales menunjuk level aktif
var _cpu_levels: Array = []
var _cpu_level_idx := 0

# efek
var _fx_layer: CanvasLayer
var _shake_left := 0.0
var _shake_dur := 0.1
var _shake_amt := 0.0
var _world_base := Vector2.ZERO # posisi dunia hasil _fit_viewport (selalu di tengah layar); shake mengoffset dari sini

# UI refs
var _ui: CanvasLayer
var _hud: Control
var _splash_panel: Control
var _menu_panel: Control
var _help_panel: Control
var _pause_panel: Control
var _gameover_panel: Control
var _settings_panel: Control
var _splash_bar: ProgressBar
var _splash_tween: Tween
var _settings_return := "menu"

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
var _pause_btn: Button
var _result_label: Label
var _stats_label: Label
var _again_btn: Button
var _hp_tween: Tween
var _intro_tween: Tween

var _diff_btns: Array[Button] = []
var _time_btns: Array[Button] = []
var _hp_btns: Array[Button] = []
var _custom_op_btns: Array[Button] = []
var _custom_digit_btns: Array[Button] = []
var _custom_rows: Array[Control] = []
var _music_check: CheckButton
var _sfx_check: CheckButton
var _volume_slider: HSlider

# audio
var _sfx_pool: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _sfx_click: AudioStreamWAV
var _sfx_correct: AudioStreamWAV
var _sfx_wrong: AudioStreamWAV
var _sfx_shoot: AudioStreamWAV
var _sfx_splash: AudioStreamWAV
var _sfx_tick: AudioStreamWAV
var _sfx_win: AudioStreamWAV
var _sfx_lose: AudioStreamWAV


# ================================================================== lifecycle
func _ready() -> void:
	_load_settings()
	_build_audio()
	_build_world()
	_build_ui()
	get_tree().root.size_changed.connect(_fit_viewport)
	_fit_viewport()
	_apply_volume()
	_set_music_on(_music_on)
	_show_splash()
	if OS.get_cmdline_user_args().has("--autotest") or OS.get_cmdline_args().has("--autotest"):
		_run_autotest()


func _process(delta: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	# idle bob + bounce kemenangan
	if not _p_busy:
		if _state == GameState.GAMEOVER and _winner_is_player:
			_p_body.position.y = -absf(sin(t * 5.0)) * 22.0
		else:
			_p_body.position.y = sin(t * 3.1) * 5.0
	if not _c_busy:
		if _state == GameState.GAMEOVER and not _winner_is_player:
			_c_body.position.y = -absf(sin(t * 5.0 + 1.0)) * 22.0
		else:
			_c_body.position.y = sin(t * 3.1 + 2.0) * 5.0
	if _spec_sprite != null and not _spec_busy and _spec_pose == SPEC_WAIT and _spec_pose < _spec_offsets.size():
		_spec_sprite.position.y = _spec_offsets[_spec_pose] + sin(t * 2.2) * 2.0
	# screen shake
	if _shake_left > 0.0:
		_shake_left -= delta
		var k := clampf(_shake_left / maxf(_shake_dur, 0.001), 0.0, 1.0)
		var amt := _shake_amt * k
		_world.position = _world_base + Vector2(randf_range(-amt, amt), randf_range(-amt, amt))
		if _shake_left <= 0.0:
			_world.position = _world_base
	# timer soal
	if _state == GameState.QUESTION and not _paused:
		_time_left -= delta
		if _time_left <= 0.0:
			_time_left = 0.0
			_update_timer_ui()
			_on_time_up()
		else:
			_update_timer_ui()
			var sec := int(ceil(_time_left))
			if sec <= 3 and sec != _last_tick_second:
				_last_tick_second = sec
				_play_sfx(_sfx_tick)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _settings_panel.visible:
			_close_settings()
		elif _help_panel.visible:
			help_panel_hide()
		elif _state == GameState.QUESTION:
			_toggle_pause()
		return
	if _state == GameState.SPLASH:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			_skip_splash()
		elif event is InputEventKey and (event as InputEventKey).pressed:
			_skip_splash()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.keycode == KEY_P and _state == GameState.QUESTION:
			_toggle_pause()
			return
		if _state == GameState.QUESTION and not _paused:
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
				_on_answer_button(_answer_buttons[idx])


# ================================================================== dunia & fighter
# Fullscreen di semua rasio layar: stretch keep_height membuat tinggi desain selalu
# 720 dan lebar desain menyesuaikan layar. Dunia digeser agar area desain 1280x720
# selalu di tengah layar; pada layar lebih lebar dari 16:9 background diregangkan
# selebar layar agar tidak ada bar hitam. Elemen UI ber-anchor mengikuti tepi layar.
func _fit_viewport() -> void:
	if _world == null:
		return
	var vis := get_viewport_rect().size
	_world_base = Vector2((vis.x - VIEW_SIZE.x) * 0.5, 0.0)
	_world.position.x = _world_base.x
	if _bg_sprite != null:
		var cover := _bg_sprite.scale.y
		_bg_sprite.scale = Vector2(cover * maxf(vis.x / VIEW_SIZE.x, 1.0), cover)


func _build_world() -> void:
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

	_build_spectator()

	var p := _build_fighter(TEX_PLAYER, P_HOME, false, "FighterPlayer")
	_p_root = p.root
	_p_body = p.body
	_p_sprite = p.sprite
	_build_all_characters()
	var c := _build_fighter(TEX_CPU, C_HOME, false, "FighterCPU") # asset original CPU sudah menghadap kiri ke pemain, tanpa flip
	_c_root = c.root
	_c_body = c.body
	_c_sprite = c.sprite
	_build_all_cpu_levels()
	_build_bubble_projectile()

	_fx_world = Node2D.new()
	_fx_world.name = "FX"
	_world.add_child(_fx_world)

	_reset_fighters()


func _build_fighter(path: String, home: Vector2, flip: bool, node_name: String) -> Dictionary:
	var root := Node2D.new()
	root.name = node_name
	root.position = home
	_world.add_child(root)

	# bayangan di tanah (tidak ikut bob badan)
	var shadow := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(28):
		var a := TAU * float(i) / 28.0
		pts.append(Vector2(cos(a) * 68.0, sin(a) * 15.0))
	shadow.polygon = pts
	shadow.color = Color(0, 0, 0, 0.25)
	shadow.position = Vector2(0, 6)
	root.add_child(shadow)

	var body := Node2D.new()
	body.name = "Body"
	root.add_child(body)

	var sprite := Sprite2D.new()
	sprite.texture = _cropped_texture(path)
	sprite.flip_h = flip
	var sz: Vector2 = sprite.texture.get_size()
	var s := FIGHTER_HEIGHT / maxf(sz.y, 1.0)
	sprite.scale = Vector2(s * TURN_SQUASH, s)
	sprite.position = Vector2(0, -FIGHTER_HEIGHT * 0.5)
	body.add_child(sprite)

	return {"root": root, "body": body, "sprite": sprite}


func _cropped_texture(path: String) -> Texture2D:
	var tex := load(path) as Texture2D
	if tex == null:
		return null
	var img := tex.get_image()
	if img == null:
		return tex
	var rect := img.get_used_rect()
	if rect.size.x <= 0 or rect.size.y <= 0 or rect.size == img.get_size():
		return tex
	return ImageTexture.create_from_image(img.get_region(rect))


func _reset_fighter(root: Node2D, body: Node2D, sprite: Sprite2D, home: Vector2, base_rot := 0.0) -> void:
	root.position = home
	body.position = Vector2.ZERO
	body.rotation = base_rot
	body.scale = Vector2.ONE
	sprite.modulate = Color.WHITE


func _reset_fighters() -> void:
	_reset_fighter(_p_root, _p_body, _p_sprite, P_HOME, P_BASE_ROT)
	_set_player_pose(P_FRAME_STANDBY)
	_reset_fighter(_c_root, _c_body, _c_sprite, C_HOME, C_BASE_ROT)
	_set_cpu_pose(C_FRAME_STANDBY)
	_p_busy = false
	_c_busy = false


# Batas bawah ring gelembung pada frame kena hit: turun dari dasar badan melewati
# sisi ring sampai celah transparan panjang (stray FX di dasar crop diabaikan),
# karena tinggi crop bisa menggembung oleh FX di tepi sheet.
func _bubble_bottom(img: Image, from_y: int) -> int:
	if img == null:
		return from_y
	var last := from_y
	var gap := 0
	var y := from_y
	while y < img.get_height():
		var cnt := 0
		for x in range(0, img.get_width(), 2):
			if img.get_pixel(x, y).a > 0.04:
				cnt += 1
		if cnt > 2:
			last = y
			gap = 0
		else:
			gap += 1
			if gap >= 15:
				break
		y += 1
	return last + 1


func _build_all_characters() -> void:
	# Memotong semua sheet karakter. Skala satu per karakter dari tinggi badan pose
	# standby (komponen terbesar, bukan tinggi crop) agar semua karakter tampil
	# setinggi petarung biasa; offset tiap pose menyelaraskan bawah badan ke tanah.
	_chars.clear()
	for def_v in CHAR_DEFS:
		var def: Dictionary = def_v
		# clean=true + keep_enclosing: potongan pose tetangga dibuang; hanya ring
		# gelembung pose kena hit (komponen yang membungkus badan) dipertahankan
		var frames := _slice_sheet(String(def.sheet), 5, 28, true, true)
		var offsets: Array[float] = []
		var scale := 1.0
		if not frames.is_empty():
			var bboxes: Array[Rect2i] = []
			var ref_h := 1.0
			for i in range(frames.size()):
				var bb := _char_bbox(frames[i].get_image())
				if bb.size.y <= 0:
					bb = Rect2i(0, 0, frames[i].get_width(), frames[i].get_height())
				bboxes.append(bb)
				if i == 0:
					ref_h = maxf(float(bb.size.y), 1.0)
			scale = FIGHTER_HEIGHT / ref_h
			for i in range(frames.size()):
				var crop_h := float(frames[i].get_height())
				var char_bottom := float(bboxes[i].position.y + bboxes[i].size.y)
				if i == P_FRAME_HURT:
					char_bottom = float(_bubble_bottom(frames[i].get_image(), int(char_bottom))) # dasar ring gelembung di tanah
				var off := -(char_bottom - crop_h * 0.5) * scale
				if i == P_FRAME_WIN:
					off -= 12.0 # pose menang sedang melonjak: kaki terangkat dari tanah
				offsets.append(off)
		_chars.append({"name": String(def.name), "trait": String(def.trait),
			"frames": frames, "offsets": offsets, "scale": scale, "flips": def.get("flips", [])})
	_apply_character(_char_idx)


func _apply_character(idx: int) -> void:
	if idx < 0 or idx >= _chars.size():
		return
	_char_idx = idx
	var c: Dictionary = _chars[idx]
	var fr: Array = c.frames
	_p_frames.assign(fr)
	var of: Array = c.offsets
	_p_frame_offsets.assign(of)
	_p_scale = float(c.scale)
	var pfl: Array = c.get("flips", [])
	_p_flips.assign(pfl)
	_set_player_pose(P_FRAME_STANDBY)
	if is_instance_valid(_player_name_label):
		_player_name_label.text = String(c.name).to_upper()
	_refresh_char_cards()


func _select_character(idx: int) -> void:
	_apply_character(idx)
	_save_settings()


func _set_player_pose(idx: int) -> void:
	if _p_frames.is_empty() or idx < 0 or idx >= _p_frames.size():
		return
	_p_pose = idx
	_p_sprite.texture = _p_frames[idx]
	_p_sprite.flip_h = idx in _p_flips # pose KO di art menghadap kiri -> di-flip (lihat CHAR_DEFS)
	_p_sprite.scale = Vector2(_p_scale * TURN_SQUASH, _p_scale)
	_p_sprite.position = Vector2(0, _p_frame_offsets[idx])


# Batas badan karakter sebenarnya di sebuah frame: bounding box komponen piksel-alpha
# terbesar (grid langkah 3). Efek seperti percikan/keringat/spiral pingsan dan noise
# alpha kompresi yang menggembungkan crop TIDAK ikut terhitung di sini.
func _char_bbox(img: Image) -> Rect2i:
	if img == null:
		return Rect2i()
	var step := 3
	var gw := maxi(img.get_width() / step, 1)
	var gh := maxi(img.get_height() / step, 1)
	var seen := PackedByteArray()
	seen.resize(gw * gh)
	var best_count := 0
	var best := Rect2i()
	var stack: Array[Vector2i] = []
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for gy in range(gh):
		for gx in range(gw):
			var idx := gy * gw + gx
			if seen[idx] == 1:
				continue
			seen[idx] = 1
			if img.get_pixel(gx * step, gy * step).a <= 0.04:
				continue
			stack.clear()
			stack.append(Vector2i(gx, gy))
			var count := 0
			var minx := gx
			var maxx := gx
			var miny := gy
			var maxy := gy
			while not stack.is_empty():
				var c: Vector2i = stack.pop_back()
				count += 1
				minx = mini(minx, c.x)
				maxx = maxi(maxx, c.x)
				miny = mini(miny, c.y)
				maxy = maxi(maxy, c.y)
				for d in dirs:
					var n: Vector2i = c + d
					if n.x < 0 or n.y < 0 or n.x >= gw or n.y >= gh:
						continue
					var ni: int = n.y * gw + n.x
					if seen[ni] == 1:
						continue
					seen[ni] = 1
					if img.get_pixel(n.x * step, n.y * step).a > 0.04:
						stack.append(n)
			if count > best_count:
				best_count = count
				best = Rect2i(minx * step, miny * step, (maxx - minx + 1) * step, (maxy - miny + 1) * step)
	return best


func _build_all_cpu_levels() -> void:
	# Memotong sheet tiap CPU. SATU skala per level dari tinggi badan karakter pose
	# standby (komponen terbesar, bukan tinggi crop yang bisa menggembung oleh
	# efek/noise alpha) agar semua pose dan semua level tampil sebanding dengan
	# pemain. Offset tiap pose menyelaraskan BAGIAN BAWAH badan karakter ke tanah.
	_cpu_levels.clear()
	for def_v in CPU_DEFS:
		var def: Dictionary = def_v
		# clean=true + keep_enclosing seperti _build_all_characters (ring gelembung dipertahankan)
		var frames := _slice_sheet(String(def.sheet), 5, 28, true, true)
		var offsets: Array[float] = []
		var scales: Array[float] = []
		if not frames.is_empty():
			var bboxes: Array[Rect2i] = []
			var ref_h := 1.0
			for i in range(frames.size()):
				var bb := _char_bbox(frames[i].get_image())
				if bb.size.y <= 0:
					bb = Rect2i(0, 0, frames[i].get_width(), frames[i].get_height())
				bboxes.append(bb)
				if i == 0:
					ref_h = maxf(float(bb.size.y), 1.0)
			var sc := FIGHTER_HEIGHT * float(def.get("size", 0.96)) / ref_h
			for i in range(frames.size()):
				scales.append(sc)
				var crop_h := float(frames[i].get_height())
				var char_bottom := float(bboxes[i].position.y + bboxes[i].size.y)
				if i == C_FRAME_HURT:
					char_bottom = float(_bubble_bottom(frames[i].get_image(), int(char_bottom))) # dasar ring gelembung di tanah
				var off := -(char_bottom - crop_h * 0.5) * sc
				if i == C_FRAME_WIN:
					off -= 12.0 # pose menang sedang melonjak: kaki terangkat dari tanah
				offsets.append(off)
		_cpu_levels.append({"name": String(def.name), "frames": frames, "offsets": offsets, "scales": scales, "flips": def.get("flips", [])})
	_apply_cpu_level(_cpu_level_idx)


func _apply_cpu_level(idx: int) -> void:
	if idx < 0 or idx >= _cpu_levels.size():
		return
	_cpu_level_idx = idx
	var lv: Dictionary = _cpu_levels[idx]
	var fr: Array = lv.frames
	_c_frames.assign(fr)
	var of: Array = lv.offsets
	_c_frame_offsets.assign(of)
	var scs: Array = lv.scales
	_c_frame_scales.assign(scs)
	var cfl: Array = lv.get("flips", [])
	_c_flips.assign(cfl)
	_set_cpu_pose(C_FRAME_STANDBY)
	if is_instance_valid(_cpu_name_label):
		_cpu_name_label.text = "LV.%d %s" % [idx + 1, String(lv.name).to_upper()]


func _set_cpu_pose(idx: int) -> void:
	if _c_frames.is_empty() or idx < 0 or idx >= _c_frames.size():
		return
	_c_pose = idx
	_c_sprite.texture = _c_frames[idx]
	# Pose yang di art menghadap kanan di-flip (lihat "flips" di CPU_DEFS) supaya
	# CPU selalu menghadap kiri ke pemain di semua animasi — tidak tiba-tiba
	# terbalik saat berganti pose.
	_c_sprite.flip_h = idx in _c_flips
	var sc: float = _c_frame_scales[idx]
	_c_sprite.scale = Vector2(sc * TURN_SQUASH, sc)
	_c_sprite.position = Vector2(0, _c_frame_offsets[idx])


func _build_spectator() -> void:
	_spec_frames = _slice_sheet(TEX_SPECTATOR)
	if _spec_frames.is_empty():
		return
	var root := Node2D.new()
	root.name = "Spectator"
	root.position = SPEC_POS
	_world.add_child(root)
	# bayangan kecil di bawah kaki
	var shadow := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(24):
		var a := TAU * float(i) / 24.0
		pts.append(Vector2(cos(a) * 34.0, sin(a) * 7.0))
	shadow.polygon = pts
	shadow.color = Color(0, 0, 0, 0.2)
	shadow.position = Vector2(0, 3)
	root.add_child(shadow)
	_spec_sprite = Sprite2D.new()
	root.add_child(_spec_sprite)
	# satu skala untuk ketiga pose (referensi tinggi pose menunggu) agar ukuran konsisten,
	# offset vertikal tiap pose dihitung agar telapak kaki tetap di titik root
	var ref_h := maxf(float(_spec_frames[0].get_height()), 1.0)
	_spec_scale = SPEC_HEIGHT / ref_h
	_spec_offsets.clear()
	for f in _spec_frames:
		_spec_offsets.append(-float(f.get_height()) * _spec_scale * 0.5)
	_set_spectator_pose(SPEC_WAIT, true)


func _slice_sheet(path: String, expected := 3, min_gap := 48, clean := false, keep_enclosing := false) -> Array[Texture2D]:
	# memotong sprite sheet jadi per pose berdasarkan kolom transparan di gambar
	var result: Array[Texture2D] = []
	var tex := load(path) as Texture2D
	if tex == null:
		return result
	var img := tex.get_image()
	if img == null:
		return result
	var w := img.get_width()
	var h := img.get_height()
	var col_has: Array[bool] = []
	col_has.resize(w)
	var col_counts: Array[int] = []
	col_counts.resize(w)
	for x in range(w):
		var cnt := 0
		for y in range(0, h, 3):
			if img.get_pixel(x, y).a > 0.04:
				cnt += 1
		col_counts[x] = cnt
		col_has[x] = cnt > 0
	var clusters: Array[Vector2i] = []
	var start := -1
	var last := -1
	var gap := 0
	for x in range(w):
		if col_has[x]:
			if start == -1:
				start = x
			last = x
			gap = 0
		elif start != -1:
			gap += 1
			if gap >= min_gap: # celah antar pose lebar; percikan kecil di pose senang tidak memisah
				clusters.append(Vector2i(start, last))
				start = -1
				last = -1
				gap = 0
	if start != -1:
		clusters.append(Vector2i(start, last))
	if clusters.size() != expected:
		# cadangan: bagi jadi `expected` bagian sama lebar, tapi setiap batas digeser
		# ke kolom paling kosong di sekitar batas rata-rata agar batas potong jatuh
		# di celah antar-pose dan tidak menyayat/membawa potongan pose tetangga
		clusters.clear()
		var bounds: Array[int] = [0]
		for i in range(1, expected):
			var ideal := i * w / expected
			var lo := maxi(bounds[i - 1] + 8, ideal - 40)
			var hi := mini(w - 8, ideal + 40)
			var best_x := ideal
			var best_n := 1 << 30
			for x in range(lo, hi + 1):
				if col_counts[x] < best_n:
					best_n = col_counts[x]
					best_x = x
			bounds.append(best_x)
		bounds.append(w)
		for i in range(expected):
			clusters.append(Vector2i(bounds[i], bounds[i + 1] - 1))
	for c in clusters:
		var x0 := maxi(0, c.x - 4)
		var x1 := mini(w - 1, c.y + 4)
		var region := img.get_region(Rect2i(x0, 0, x1 - x0 + 1, h))
		var used := region.get_used_rect()
		if used.size.x > 0 and used.size.y > 0:
			var frame_img := region.get_region(used)
			if clean:
				_keep_largest_component(frame_img, keep_enclosing)
			result.append(ImageTexture.create_from_image(frame_img))
	return result


# Membuang semua piksel yang bukan bagian badan karakter utama (komponen alpha terbesar
# pada grid langkah 2, konektivitas 8 arah): potongan pose tetangga dan efek yang
# terpisah dari badan ikut terbuang; badan yang menempel utuh dipertahankan.
# keep_enclosing: komponen terpisah yang BBOX-nya membungkus badan (ring gelembung
# pada pose kena hit) ikut dipertahankan.
func _keep_largest_component(img: Image, keep_enclosing := false) -> void:
	if img == null:
		return
	var step := 2
	var gw := maxi(img.get_width() / step, 1)
	var gh := maxi(img.get_height() / step, 1)
	var seen := PackedByteArray()
	seen.resize(gw * gh)
	var comps: Array = [] # tiap komponen alpha: {"cells": [...], "bbox": Rect2i}
	var best_i := -1
	var best_count := 0
	var stack: Array[Vector2i] = []
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
		Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
	for gy in range(gh):
		for gx in range(gw):
			var idx := gy * gw + gx
			if seen[idx] == 1:
				continue
			seen[idx] = 1
			if img.get_pixel(gx * step, gy * step).a <= 0.04:
				continue
			stack.clear()
			stack.append(Vector2i(gx, gy))
			var cells: Array[int] = [idx]
			var minx := gx
			var maxx := gx
			var miny := gy
			var maxy := gy
			while not stack.is_empty():
				var c: Vector2i = stack.pop_back()
				minx = mini(minx, c.x)
				maxx = maxi(maxx, c.x)
				miny = mini(miny, c.y)
				maxy = maxi(maxy, c.y)
				for d in dirs:
					var n: Vector2i = c + d
					if n.x < 0 or n.y < 0 or n.x >= gw or n.y >= gh:
						continue
					var ni: int = n.y * gw + n.x
					if seen[ni] == 1:
						continue
					seen[ni] = 1
					if img.get_pixel(n.x * step, n.y * step).a > 0.04:
						stack.append(n)
						cells.append(ni)
			comps.append({"cells": cells, "bbox": Rect2i(minx, miny, maxx - minx + 1, maxy - miny + 1)})
			if cells.size() > best_count:
				best_count = cells.size()
				best_i = comps.size() - 1
	if best_i < 0:
		return
	var keep := PackedByteArray()
	keep.resize(gw * gh)
	for ci in comps[best_i].cells:
		keep[ci] = 1
	if keep_enclosing:
		var best_bbox: Rect2i = comps[best_i].bbox
		for j in range(comps.size()):
			if j == best_i:
				continue
			var bb: Rect2i = comps[j].bbox
			if bb.position.x <= best_bbox.position.x and bb.position.y <= best_bbox.position.y \
				and bb.end.x >= best_bbox.end.x and bb.end.y >= best_bbox.end.y:
				for ci in comps[j].cells:
					keep[ci] = 1
	# dilasi 1 sel agar tepi anti-aliasing badan tidak ikut terpotong kasar
	var dil := PackedByteArray(keep)
	for gy in range(gh):
		for gx in range(gw):
			if keep[gy * gw + gx] == 1:
				for d in dirs:
					var nx := gx + d.x
					var ny := gy + d.y
					if nx >= 0 and ny >= 0 and nx < gw and ny < gh:
						dil[ny * gw + nx] = 1
	var transparent := Color(0, 0, 0, 0)
	for y in range(img.get_height()):
		var cy := mini(y / step, gh - 1)
		for x in range(img.get_width()):
			if dil[cy * gw + mini(x / step, gw - 1)] == 0:
				img.set_pixel(x, y, transparent)


func _set_spectator_pose(pose: int, sticky := false) -> void:
	if _spec_frames.is_empty() or pose < 0 or pose >= _spec_frames.size():
		return
	_spec_pose = pose
	_spec_token += 1
	var token := _spec_token
	_spec_sprite.texture = _spec_frames[pose]
	_spec_sprite.scale = Vector2(_spec_scale, _spec_scale)
	var base_y: float = _spec_offsets[pose]
	_spec_sprite.position.y = base_y
	if pose == SPEC_HAPPY and not sticky:
		_spec_busy = true
		var tw := create_tween()
		tw.tween_property(_spec_sprite, "position:y", base_y - 16.0, 0.18) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_spec_sprite, "position:y", base_y, 0.3) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.finished.connect(func() -> void:
			if token == _spec_token:
				_spec_busy = false)
	if not sticky:
		_spec_return_later(token)


func _spec_return_later(token: int) -> void:
	await _wait(1.5)
	if token != _spec_token:
		return
	if _state == GameState.GAMEOVER:
		return
	_set_spectator_pose(SPEC_WAIT, true)


# ================================================================== UI: pabrik widget
func _stylebox(bg: Color, border: Color, radius := 14, border_w := 3) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


func _apply_button_style(b: Button, base: Color, disabled_font := Color(0.85, 0.85, 0.85)) -> void:
	b.add_theme_stylebox_override("normal", _stylebox(base, base.darkened(0.35)))
	b.add_theme_stylebox_override("hover", _stylebox(base.lightened(0.18), base.lightened(0.05)))
	b.add_theme_stylebox_override("pressed", _stylebox(base.lightened(0.22), COL_GOLD))
	b.add_theme_stylebox_override("disabled", _stylebox(base.darkened(0.45), base.darkened(0.6)))
	b.add_theme_stylebox_override("focus", _stylebox(Color(0, 0, 0, 0), Color(0, 0, 0, 0)))
	b.add_theme_color_override("font_color", COL_WHITE)
	b.add_theme_color_override("font_hover_color", COL_WHITE)
	b.add_theme_color_override("font_pressed_color", COL_WHITE)
	b.add_theme_color_override("font_disabled_color", disabled_font)


func _make_button(text: String, base: Color, font_size := 34, min_size := Vector2(340, 72)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	_apply_button_style(b, base)
	return b


func _make_label(text: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("outline_size", maxi(6, size / 7))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _place(c: Control, al: float, at: float, ar: float, ab: float,
		ol: float, ot: float, orr: float, ob: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = orr
	c.offset_bottom = ob


func _full_rect(c: Control) -> void:
	_place(c, 0, 0, 1, 1, 0, 0, 0, 0)


func _dim() -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.02, 0.03, 0.09, 0.62)
	_full_rect(r)
	return r


func _centered_panel(min_w: float) -> Dictionary:
	# mengembalikan {"center": CenterContainer, "vbox": VBoxContainer}
	var center := CenterContainer.new()
	_full_rect(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",
		_stylebox(Color(0.08, 0.1, 0.22, 0.97), COL_GOLD, 18, 3))
	panel.custom_minimum_size = Vector2(min_w, 0)
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	margin.add_child(vbox)
	return {"center": center, "vbox": vbox}


func _hbox_center(vbox: VBoxContainer) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	vbox.add_child(h)
	return h


# ================================================================== UI: bangun semua layar
func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 1
	add_child(_ui)

	_fx_layer = CanvasLayer.new()
	_fx_layer.layer = 3
	add_child(_fx_layer)

	_build_hud()
	_build_splash()
	_build_menu()
	_build_char_select()
	_build_help()
	_build_pause()
	_build_gameover()
	_build_settings()
	_build_vs_label()


func _build_hud() -> void:
	_hud = Control.new()
	_hud.name = "HUD"
	_full_rect(_hud)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_hud)

	# --- bar HP pemain (kiri)
	_player_name_label = _make_label("KAMU", 28, Color(0.55, 1.0, 0.6), HORIZONTAL_ALIGNMENT_LEFT)
	if _char_idx >= 0 and _char_idx < _chars.size():
		_player_name_label.text = String((_chars[_char_idx] as Dictionary).name).to_upper()
	_place(_player_name_label, 0, 0, 0, 0, 24, 8, 404, 44)
	_hud.add_child(_player_name_label)
	_player_bar = _make_bar(Vector2(24, 46), Vector2(380, 28), COL_GREEN)
	_hud.add_child(_player_bar)
	_player_fill = _player_bar.get_theme_stylebox("fill") as StyleBoxFlat
	_player_hp_label = _make_label("10/10", 20, COL_WHITE)
	_place(_player_hp_label, 0, 0, 0, 0, 24, 46, 404, 74)
	_hud.add_child(_player_hp_label)

	# --- bar HP CPU (kanan)
	_cpu_name_label = _make_label("CPU", 28, Color(1.0, 0.55, 0.55), HORIZONTAL_ALIGNMENT_RIGHT)
	_place(_cpu_name_label, 1, 0, 1, 0, -404, 8, -24, 44)
	_hud.add_child(_cpu_name_label)
	_cpu_bar = _make_bar(Vector2(876, 46), Vector2(380, 28), COL_RED)
	_cpu_bar.anchor_left = 1.0
	_cpu_bar.anchor_right = 1.0
	_cpu_bar.offset_left = -404
	_cpu_bar.offset_right = -24
	_hud.add_child(_cpu_bar)
	_cpu_fill = _cpu_bar.get_theme_stylebox("fill") as StyleBoxFlat
	_cpu_hp_label = _make_label("10/10", 20, COL_WHITE)
	_place(_cpu_hp_label, 1, 0, 1, 0, -404, 46, -24, 74)
	_hud.add_child(_cpu_hp_label)

	# --- timer tengah
	_timer_bar = _make_bar(Vector2(490, 16), Vector2(300, 20), COL_GOLD)
	_timer_bar.anchor_left = 0.5
	_timer_bar.anchor_right = 0.5
	_timer_bar.offset_left = -150
	_timer_bar.offset_right = 150
	_hud.add_child(_timer_bar)
	_timer_fill = _timer_bar.get_theme_stylebox("fill") as StyleBoxFlat
	_timer_label = _make_label("10", 32, COL_WHITE)
	_place(_timer_label, 0, 0, 0, 0, 490, 40, 790, 82)
	_timer_label.pivot_offset = Vector2(150, 21)
	_hud.add_child(_timer_label)

	# --- panel soal
	var q_panel := PanelContainer.new()
	q_panel.add_theme_stylebox_override("panel",
		_stylebox(Color(0.06, 0.08, 0.18, 0.88), Color(1, 1, 1, 0.75), 18, 3))
	_place(q_panel, 0.5, 0, 0.5, 0, -330, 94, 330, 200)
	_hud.add_child(q_panel)
	_question_label = _make_label("Siap?", 64, COL_WHITE)
	_question_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	q_panel.add_child(_question_label)

	_combo_label = _make_label("", 30, COL_GOLD)
	_place(_combo_label, 0.5, 0, 0.5, 0, -250, 206, 250, 248)
	_hud.add_child(_combo_label)

	# --- tombol jawaban (1 baris, 4 tombol)
	var a_panel := PanelContainer.new()
	a_panel.add_theme_stylebox_override("panel",
		_stylebox(Color(0.06, 0.08, 0.18, 0.85), Color(1, 1, 1, 0.6), 16, 3))
	_place(a_panel, 0.5, 1, 0.5, 1, -420, -108, 420, -14)
	_hud.add_child(a_panel)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	a_panel.add_child(grid)
	for i in range(4):
		var b := _make_button("?", Color(0.2, 0.32, 0.55), 40, Vector2(188, 72))
		b.disabled = true
		b.pressed.connect(_on_answer_button.bind(b))
		grid.add_child(b)
		_answer_buttons.append(b)

	# --- tombol jeda
	_pause_btn = _make_button("JEDA", Color(0.45, 0.42, 0.35), 24, Vector2(110, 54))
	_place(_pause_btn, 1, 1, 1, 1, -150, -196, -16, -128)
	_pause_btn.pressed.connect(func() -> void:
		if _state == GameState.QUESTION:
			_toggle_pause())
	_hud.add_child(_pause_btn)

	_hud.visible = false


func _make_bar(pos: Vector2, size: Vector2, fill: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.position = pos
	bar.size = size
	bar.min_value = 0
	bar.max_value = 10
	bar.value = 10
	bar.step = 0.1
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", _stylebox(Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.8), 10, 2))
	bar.add_theme_stylebox_override("fill", _stylebox(fill, fill.darkened(0.3), 10, 1))
	return bar


func _build_splash() -> void:
	_splash_panel = _dim()
	_splash_panel.name = "SplashScreen"
	_splash_panel.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			_skip_splash())
	_ui.add_child(_splash_panel)

	var center := CenterContainer.new()
	_full_rect(center)
	_splash_panel.add_child(center)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 20)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(vbox)

	var title := _make_label("MATH DUEL", 110, COL_GOLD)
	title.custom_minimum_size = Vector2(940, 150)
	title.pivot_offset = Vector2(470, 75)
	title.scale = Vector2(0.3, 0.3)
	vbox.add_child(title)
	var pop := create_tween()
	pop.tween_property(title, "scale", Vector2(1.08, 1.08), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(title, "scale", Vector2.ONE, 0.18)

	vbox.add_child(_make_label("DUEL MATEMATIKA", 38, Color(0.75, 0.9, 1.0)))
	_splash_bar = _make_bar(Vector2.ZERO, Vector2.ZERO, COL_GREEN)
	_splash_bar.custom_minimum_size = Vector2(440, 24)
	_splash_bar.value = 0
	_splash_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(_splash_bar)
	vbox.add_child(_make_label("Klik di mana saja untuk lanjut", 24, Color(1, 1, 1, 0.85)))
	vbox.add_child(_make_label("Math Duel v1.0", 18, Color(1, 1, 1, 0.5)))


func _build_menu() -> void:
	_menu_panel = Control.new()
	_menu_panel.name = "MainMenu"
	_full_rect(_menu_panel)
	_menu_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_menu_panel)

	var center := CenterContainer.new()
	_full_rect(center)
	_menu_panel.add_child(center)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 20)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(vbox)

	var title := _make_label("MATH DUEL", 88, COL_GOLD)
	title.custom_minimum_size = Vector2(760, 120)
	vbox.add_child(title)
	vbox.add_child(_make_label("Jawab cepat, serang lawan, jadilah juara!", 28, COL_WHITE))

	var btn_play := _make_button("MAIN", Color(0.2, 0.62, 0.3), 40, Vector2(360, 78))
	btn_play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_play.pressed.connect(func() -> void:
		_play_sfx(_sfx_click)
		_apply_cpu_level(0)
		_start_match())
	vbox.add_child(btn_play)

	var btn_char := _make_button("PILIH KARAKTER", Color(0.55, 0.3, 0.75), 36, Vector2(360, 72))
	btn_char.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_char.pressed.connect(func() -> void:
		_play_sfx(_sfx_click)
		_show_char_select())
	vbox.add_child(btn_char)

	var btn_settings := _make_button("PENGATURAN", Color(0.85, 0.5, 0.15), 36, Vector2(360, 72))
	btn_settings.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_settings.pressed.connect(func() -> void:
		_play_sfx(_sfx_click)
		_open_settings("menu"))
	vbox.add_child(btn_settings)

	var btn_help := _make_button("CARA MAIN", Color(0.25, 0.45, 0.75), 36, Vector2(360, 72))
	btn_help.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn_help.pressed.connect(func() -> void:
		_play_sfx(_sfx_click)
		help_panel_show())
	vbox.add_child(btn_help)
	_menu_panel.visible = false


func _build_char_select() -> void:
	_char_panel = _dim()
	_char_panel.name = "PilihKarakter"
	_ui.add_child(_char_panel)
	var made := _centered_panel(940.0)
	_char_panel.add_child(made.center)
	var vbox: VBoxContainer = made.vbox
	vbox.add_child(_make_label("PILIH KARAKTER", 44, COL_GOLD))
	vbox.add_child(_make_label("Siapa yang akan berduel kali ini?", 24, COL_WHITE))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	vbox.add_child(row)
	_char_card_panels.clear()
	for i in range(CHAR_DEFS.size()):
		var def := CHAR_DEFS[i]
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(200, 300)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 4)
		card.add_child(cv)
		var tex := TextureRect.new()
		tex.custom_minimum_size = Vector2(175, 200)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if i < _chars.size():
			var fr: Array = (_chars[i] as Dictionary).frames
			if not fr.is_empty():
				# thumbnail dipotong tepat ke badan karakter agar semua kartu sama besar
				# (crop frame bisa membawa margin transparan/noise dari sheet)
				var f0: Texture2D = fr[0] as Texture2D
				var fimg := f0.get_image()
				var bb := _char_bbox(fimg)
				if bb.size.y > 0:
					var r := Rect2i(maxi(bb.position.x - 4, 0), maxi(bb.position.y - 4, 0),
						bb.size.x + 8, bb.size.y + 8)
					r = r.intersection(Rect2i(0, 0, fimg.get_width(), fimg.get_height()))
					tex.texture = ImageTexture.create_from_image(fimg.get_region(r))
				else:
					tex.texture = f0
		cv.add_child(tex)
		cv.add_child(_make_label(String(def.name), 32, COL_GOLD))
		cv.add_child(_make_label(String(def.trait), 20, COL_WHITE))
		var overlay := Button.new()
		overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		overlay.focus_mode = Control.FOCUS_NONE
		overlay.add_theme_stylebox_override("normal", _stylebox(Color(0, 0, 0, 0), Color(0, 0, 0, 0)))
		overlay.add_theme_stylebox_override("hover", _stylebox(Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.25)))
		overlay.add_theme_stylebox_override("pressed", _stylebox(Color(1, 1, 1, 0.14), COL_GOLD))
		var pick := i
		overlay.pressed.connect(func() -> void:
			_play_sfx(_sfx_click)
			_select_character(pick))
		card.add_child(overlay)
		row.add_child(card)
		_char_card_panels.append(card)

	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 16)
	vbox.add_child(brow)
	var btn_start := _make_button("MULAI!", Color(0.2, 0.62, 0.3), 36, Vector2(240, 68))
	btn_start.pressed.connect(func() -> void:
		_play_sfx(_sfx_click)
		_apply_cpu_level(0)
		_start_match())
	brow.add_child(btn_start)
	var btn_back := _make_button("KEMBALI", Color(0.75, 0.3, 0.25), 36, Vector2(240, 68))
	btn_back.pressed.connect(func() -> void:
		_play_sfx(_sfx_click)
		_char_panel.visible = false
		_state = GameState.MENU
		_menu_panel.visible = true)
	brow.add_child(btn_back)
	_char_panel.visible = false
	_refresh_char_cards()


func _refresh_char_cards() -> void:
	for i in range(_char_card_panels.size()):
		var selected := i == _char_idx
		var bg := Color(0.16, 0.19, 0.36, 0.97) if selected else Color(0.09, 0.11, 0.24, 0.95)
		var border := COL_GOLD if selected else Color(0.45, 0.5, 0.68)
		_char_card_panels[i].add_theme_stylebox_override("panel",
			_stylebox(bg, border, 16, 6 if selected else 3))


func _show_char_select() -> void:
	_state = GameState.CHAR_SELECT
	_menu_panel.visible = false
	_char_panel.visible = true
	_refresh_char_cards()


func _build_help() -> void:
	_help_panel = _dim()
	_help_panel.name = "CaraMain"
	_ui.add_child(_help_panel)
	var made := _centered_panel(660.0)
	_help_panel.add_child(made.center)
	var vbox: VBoxContainer = made.vbox
	vbox.add_child(_make_label("CARA MAIN", 44, COL_GOLD))
	var body := _make_label("", 26, COL_WHITE, HORIZONTAL_ALIGNMENT_LEFT)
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
	var back := _make_button("KEMBALI", Color(0.25, 0.45, 0.75), 32, Vector2(280, 64))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void:
		_play_sfx(_sfx_click)
		help_panel_hide())
	vbox.add_child(back)
	_help_panel.visible = false


func help_panel_show() -> void:
	_help_panel.visible = true


func help_panel_hide() -> void:
	_help_panel.visible = false


func _build_pause() -> void:
	_pause_panel = _dim()
	_pause_panel.name = "Pause"
	_ui.add_child(_pause_panel)
	var made := _centered_panel(440.0)
	_pause_panel.add_child(made.center)
	var vbox: VBoxContainer = made.vbox
	vbox.add_child(_make_label("JEDA", 52, COL_GOLD))

	var b_resume := _make_button("LANJUTKAN", Color(0.2, 0.62, 0.3), 34, Vector2(320, 66))
	b_resume.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_resume.pressed.connect(func() -> void:
		_play_sfx(_sfx_click)
		_toggle_pause())
	vbox.add_child(b_resume)

	var b_restart := _make_button("ULANGI", Color(0.85, 0.5, 0.15), 34, Vector2(320, 66))
	b_restart.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_restart.pressed.connect(func() -> void:
		_play_sfx(_sfx_click)
		_paused = false
		_pause_panel.visible = false
		_start_match())
	vbox.add_child(b_restart)

	var b_settings := _make_button("PENGATURAN", Color(0.35, 0.4, 0.55), 34, Vector2(320, 66))
	b_settings.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_settings.pressed.connect(func() -> void:
		_play_sfx(_sfx_click)
		_open_settings("pause"))
	vbox.add_child(b_settings)

	var b_menu := _make_button("MENU UTAMA", Color(0.6, 0.3, 0.3), 34, Vector2(320, 66))
	b_menu.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b_menu.pressed.connect(func() -> void:
		_play_sfx(_sfx_click)
		_to_menu())
	vbox.add_child(b_menu)
	_pause_panel.visible = false


func _build_gameover() -> void:
	_gameover_panel = _dim()
	_gameover_panel.name = "GameOver"
	_ui.add_child(_gameover_panel)
	var made := _centered_panel(560.0)
	_gameover_panel.add_child(made.center)
	var vbox: VBoxContainer = made.vbox
	_result_label = _make_label("KAMU MENANG!", 64, COL_GOLD)
	vbox.add_child(_result_label)
	_stats_label = _make_label("", 28, COL_WHITE)
	vbox.add_child(_stats_label)

	var row := _hbox_center(vbox)
	_again_btn = _make_button("MAIN LAGI", Color(0.2, 0.62, 0.3), 34, Vector2(240, 68))
	_again_btn.pressed.connect(func() -> void:
		_play_sfx(_sfx_click)
		if _winner_is_player and _cpu_level_idx + 1 < _cpu_levels.size():
			_apply_cpu_level(_cpu_level_idx + 1) # menang: lanjut ke CPU berikutnya
		elif _winner_is_player:
			_apply_cpu_level(0) # juara: mulai tangga baru dari level 1
		_start_match())
	row.add_child(_again_btn)
	var b_menu := _make_button("MENU UTAMA", Color(0.35, 0.4, 0.55), 34, Vector2(240, 68))
	b_menu.pressed.connect(func() -> void:
		_play_sfx(_sfx_click)
		_to_menu())
	row.add_child(b_menu)
	_gameover_panel.visible = false


func _setting_row(parent: VBoxContainer, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var l := _make_label(text, 21, COL_WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	l.custom_minimum_size = Vector2(148, 44)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	return row


func _build_settings() -> void:
	_settings_panel = _dim()
	_settings_panel.name = "Pengaturan"
	_ui.add_child(_settings_panel)
	var made := _centered_panel(760.0)
	_settings_panel.add_child(made.center)
	var vbox: VBoxContainer = made.vbox
	vbox.add_theme_constant_override("separation", 8)

	vbox.add_child(_make_label("PENGATURAN", 38, COL_GOLD))

	var diff_row := _setting_row(vbox, "Kesulitan")
	var diff_group := ButtonGroup.new()
	for i in range(DIFF_NAMES.size()):
		var b := _make_button(DIFF_NAMES[i], Color(0.3, 0.45, 0.7), 20, Vector2(106, 44))
		b.toggle_mode = true
		b.button_group = diff_group
		b.pressed.connect(_on_diff_chosen.bind(i))
		diff_row.add_child(b)
		_diff_btns.append(b)

	var time_row := _setting_row(vbox, "Waktu/soal")
	var time_group := ButtonGroup.new()
	for i in range(TIME_OPTIONS.size()):
		var b := _make_button("%d detik" % TIME_OPTIONS[i], Color(0.3, 0.45, 0.7), 20, Vector2(130, 44))
		b.toggle_mode = true
		b.button_group = time_group
		b.pressed.connect(_on_time_chosen.bind(i))
		time_row.add_child(b)
		_time_btns.append(b)

	var hp_row := _setting_row(vbox, "Nyawa (HP)")
	var hp_group := ButtonGroup.new()
	for i in range(HP_OPTIONS.size()):
		var b := _make_button(str(HP_OPTIONS[i]), Color(0.3, 0.45, 0.7), 20, Vector2(168, 44))
		b.toggle_mode = true
		b.button_group = hp_group
		b.pressed.connect(_on_hp_chosen.bind(i))
		hp_row.add_child(b)
		_hp_btns.append(b)

	# --- khusus mode Custom: pilih operator & jumlah digit (baris ini hanya tampil saat Custom dipilih)
	var ops_row := _setting_row(vbox, "Operator*")
	var op_texts: Array[String] = ["+ Tambah", "- Kurang", "x Kali", "/ Bagi"]
	for i in range(4):
		var b := _make_button(op_texts[i], Color(0.3, 0.55, 0.45), 20, Vector2(134, 44))
		b.toggle_mode = true
		b.toggled.connect(_on_custom_op_toggled.bind(i))
		ops_row.add_child(b)
		_custom_op_btns.append(b)
	_custom_rows.append(ops_row)

	var digit_row := _setting_row(vbox, "Digit angka*")
	var digit_group := ButtonGroup.new()
	for i in range(3):
		var b := _make_button("%d digit" % (i + 1), Color(0.3, 0.45, 0.7), 20, Vector2(150, 44))
		b.toggle_mode = true
		b.button_group = digit_group
		b.pressed.connect(_on_custom_digit_chosen.bind(i))
		digit_row.add_child(b)
		_custom_digit_btns.append(b)
	_custom_rows.append(digit_row)

	_music_check = _make_check_row(vbox, "Musik", _music_on)
	_music_check.toggled.connect(func(on: bool) -> void:
		_music_on = on
		_set_music_on(on)
		_save_settings())
	_sfx_check = _make_check_row(vbox, "Efek suara", _sfx_on)
	_sfx_check.toggled.connect(func(on: bool) -> void:
		_sfx_on = on
		_save_settings()
		if on:
			_play_sfx(_sfx_click))

	var vol_row := _setting_row(vbox, "Volume")
	_volume_slider = HSlider.new()
	_volume_slider.min_value = 0
	_volume_slider.max_value = 100
	_volume_slider.step = 1
	_volume_slider.custom_minimum_size = Vector2(300, 30)
	_volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_volume_slider.focus_mode = Control.FOCUS_NONE
	_volume_slider.set_value_no_signal(_volume)
	_volume_slider.value_changed.connect(func(v: float) -> void:
		_volume = int(v)
		_apply_volume()
		_save_settings())
	vol_row.add_child(_volume_slider)

	var note := _make_label("Pemula: 1 digit tambah/kurang, hasil tidak minus. *Operator & digit hanya untuk mode Custom. HP berlaku mulai match berikutnya.", 16, Color(0.8, 0.85, 1.0))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(700, 0)
	vbox.add_child(note)

	var back := _make_button("SIMPAN & KEMBALI", Color(0.2, 0.62, 0.3), 28, Vector2(320, 52))
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func() -> void:
		_play_sfx(_sfx_click)
		_close_settings())
	vbox.add_child(back)

	_refresh_setting_buttons()
	_settings_panel.visible = false


func _make_check_row(vbox: VBoxContainer, text: String, initial: bool) -> CheckButton:
	var row := _setting_row(vbox, text)
	var c := CheckButton.new()
	c.custom_minimum_size = Vector2(52, 36)
	c.focus_mode = Control.FOCUS_NONE
	c.set_pressed_no_signal(initial)
	row.add_child(c)
	return c


func _build_vs_label() -> void:
	_vs_label = _make_label("VS", 130, COL_GOLD)
	# rect selebar layar agar teks (terutama nama boss yang panjang) selalu benar-benar
	# di tengah layar dan tidak kepotong di tepi
	_place(_vs_label, 0, 0.5, 1, 0.5, 0, -110, 0, 110)
	_vs_label.pivot_offset = Vector2(640, 110)
	_vs_label.modulate.a = 0.0
	_vs_label.visible = false
	_ui.add_child(_vs_label)


# ================================================================== pengaturan: pilihan & simpan
func _refresh_setting_buttons() -> void:
	for i in range(_diff_btns.size()):
		_diff_btns[i].set_pressed_no_signal(i == _difficulty)
	for i in range(_time_btns.size()):
		_time_btns[i].set_pressed_no_signal(i == _time_idx)
	for i in range(_hp_btns.size()):
		_hp_btns[i].set_pressed_no_signal(i == _hp_idx)
	for i in range(_custom_op_btns.size()):
		if i < _custom_ops.size():
			_custom_op_btns[i].set_pressed_no_signal(_custom_ops[i])
	for i in range(_custom_digit_btns.size()):
		_custom_digit_btns[i].set_pressed_no_signal(_custom_digits == i + 1)
	var is_custom := _difficulty == 4
	for c in _custom_rows:
		c.visible = is_custom


func _on_diff_chosen(i: int) -> void:
	_difficulty = i
	_refresh_setting_buttons()
	_save_settings()
	_play_sfx(_sfx_click)


func _on_time_chosen(i: int) -> void:
	_time_idx = i
	_save_settings()
	_play_sfx(_sfx_click)


func _on_hp_chosen(i: int) -> void:
	_hp_idx = i
	_save_settings()
	_play_sfx(_sfx_click)


func _on_custom_op_toggled(on: bool, idx: int) -> void:
	if not on:
		var any_other := false
		for i in range(_custom_ops.size()):
			if i != idx and _custom_ops[i]:
				any_other = true
		if not any_other:
			# minimal harus ada 1 operator aktif
			_custom_ops[idx] = true
			_custom_op_btns[idx].set_pressed_no_signal(true)
			return
	_custom_ops[idx] = on
	_save_settings()
	_play_sfx(_sfx_click)


func _on_custom_digit_chosen(i: int) -> void:
	_custom_digits = i + 1
	_save_settings()
	_play_sfx(_sfx_click)


func _open_settings(from: String) -> void:
	_settings_return = from
	_save_settings()
	_settings_panel.visible = true
	if from == "menu":
		_state = GameState.MENU


func _close_settings() -> void:
	_save_settings()
	_settings_panel.visible = false


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		var ver := int(cfg.get_value("game", "version", 1))
		_difficulty = clampi(int(cfg.get_value("game", "difficulty", 0)), 0, 4)
		if ver < 2 and _difficulty <= 2:
			_difficulty += 1 # data lama: 0=Mudah, 1=Sedang, 2=Sulit -> geser (Pemula di depan)
		_time_idx = clampi(int(cfg.get_value("game", "time_idx", 1)), 0, TIME_OPTIONS.size() - 1)
		_hp_idx = clampi(int(cfg.get_value("game", "hp_idx", 1)), 0, HP_OPTIONS.size() - 1)
		_music_on = bool(cfg.get_value("game", "music", true))
		_sfx_on = bool(cfg.get_value("game", "sfx", true))
		_volume = clampi(int(cfg.get_value("game", "volume", 80)), 0, 100)
		_custom_ops = [
			bool(cfg.get_value("game", "custom_plus", true)),
			bool(cfg.get_value("game", "custom_minus", true)),
			bool(cfg.get_value("game", "custom_mul", false)),
			bool(cfg.get_value("game", "custom_div", false)),
		]
		_custom_digits = clampi(int(cfg.get_value("game", "custom_digits", 1)), 1, 3)
		_char_idx = clampi(int(cfg.get_value("game", "character", 0)), 0, CHAR_DEFS.size() - 1)


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "version", 2)
	cfg.set_value("game", "difficulty", _difficulty)
	cfg.set_value("game", "time_idx", _time_idx)
	cfg.set_value("game", "hp_idx", _hp_idx)
	cfg.set_value("game", "music", _music_on)
	cfg.set_value("game", "sfx", _sfx_on)
	cfg.set_value("game", "volume", _volume)
	cfg.set_value("game", "custom_plus", _custom_ops[0])
	cfg.set_value("game", "custom_minus", _custom_ops[1])
	cfg.set_value("game", "custom_mul", _custom_ops[2])
	cfg.set_value("game", "custom_div", _custom_ops[3])
	cfg.set_value("game", "custom_digits", _custom_digits)
	cfg.set_value("game", "character", _char_idx)
	cfg.save(SAVE_PATH)


func _apply_volume() -> void:
	if _volume <= 0:
		AudioServer.set_bus_mute(0, true)
		AudioServer.set_bus_volume_db(0, -80.0)
	else:
		AudioServer.set_bus_mute(0, false)
		AudioServer.set_bus_volume_db(0, linear_to_db(float(_volume) / 100.0))


# ================================================================== navigasi layar
func _show_splash() -> void:
	_state = GameState.SPLASH
	_hud.visible = false
	_menu_panel.visible = false
	_splash_panel.visible = true
	_splash_bar.max_value = 100
	_splash_bar.value = 0
	if _splash_tween and _splash_tween.is_valid():
		_splash_tween.kill()
	_splash_tween = create_tween()
	_splash_tween.tween_property(_splash_bar, "value", 100.0, 2.4)
	_splash_tween.finished.connect(_on_splash_done)


func _on_splash_done() -> void:
	if _state == GameState.SPLASH:
		_skip_splash()


func _skip_splash() -> void:
	if _state != GameState.SPLASH:
		return
	if _splash_tween and _splash_tween.is_valid():
		_splash_tween.kill()
	_state = GameState.MENU
	_splash_panel.visible = false
	_menu_panel.visible = true
	_set_music_on(_music_on)


func _to_menu() -> void:
	_match_token += 1
	_paused = false
	_state = GameState.MENU
	_pause_panel.visible = false
	_gameover_panel.visible = false
	_settings_panel.visible = false
	_help_panel.visible = false
	_char_panel.visible = false
	_hud.visible = false
	_vs_label.visible = false
	_reset_fighters()
	_set_spectator_pose(SPEC_WAIT, true)
	_refresh_hud(true)
	_menu_panel.visible = true


func _toggle_pause() -> void:
	if _state != GameState.QUESTION:
		return
	_paused = not _paused
	_pause_panel.visible = _paused
	_play_sfx(_sfx_click)


# ================================================================== alur pertandingan
func _start_match() -> void:
	_match_token += 1
	var token := _match_token
	_paused = false
	_pause_panel.visible = false
	_gameover_panel.visible = false
	_settings_panel.visible = false
	_char_panel.visible = false
	_menu_panel.visible = false
	_splash_panel.visible = false
	_hud.visible = true
	_apply_cpu_level(_cpu_level_idx)
	_apply_character(_char_idx)
	_question_label.text = ""
	_combo_label.text = ""

	_max_hp = HP_OPTIONS[_hp_idx]
	_player_hp = _max_hp
	_cpu_hp = _max_hp
	_streak = 0
	_stat_total = 0
	_stat_correct = 0
	_stat_best_streak = 0
	_refresh_hud(true)
	_reset_fighters()
	_set_spectator_pose(SPEC_WAIT, true)
	_set_answers_enabled(false)
	for b in _answer_buttons:
		b.text = "?"

	# --- intro VS: fighter masuk dari sisi layar
	_state = GameState.INTRO
	if _intro_tween and _intro_tween.is_valid():
		_intro_tween.kill()
	_p_root.position = Vector2(-160, P_HOME.y)
	_c_root.position = Vector2(VIEW_SIZE.x + 160, C_HOME.y)
	_p_busy = true
	_c_busy = true
	_intro_tween = create_tween()
	_intro_tween.set_parallel(true)
	_intro_tween.tween_property(_p_root, "position", P_HOME, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_intro_tween.tween_property(_c_root, "position", C_HOME, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _intro_tween.finished
	if token != _match_token:
		return
	_p_busy = false
	_c_busy = false

	_vs_label.visible = true
	var boss_name := "CPU"
	if _cpu_level_idx >= 0 and _cpu_level_idx < _cpu_levels.size():
		boss_name = String((_cpu_levels[_cpu_level_idx] as Dictionary).name)
	_vs_label.text = "LEVEL %d\n%s" % [_cpu_level_idx + 1, boss_name.to_upper()]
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
	if _player_hp <= 0 or _cpu_hp <= 0:
		return
	_state = GameState.QUESTION
	_time_limit = float(TIME_OPTIONS[_time_idx])
	_time_left = _time_limit
	_last_tick_second = -1
	var q := _generate_question()
	_answer = int(q.answer)
	_question_label.text = str(q.text)
	_question_label.add_theme_color_override("font_color", COL_WHITE)
	_update_combo_label()
	_setup_answer_buttons()
	_set_answers_enabled(true)
	_update_timer_ui()


func _rand_digits(digits: int) -> int:
	# angka tepat `digits` digit: 1 -> 1-9, 2 -> 10-99, 3 -> 100-999
	var lo := int(pow(10.0, float(digits - 1)))
	var hi := int(pow(10.0, float(digits))) - 1
	return randi_range(lo, hi)


func _generate_question() -> Dictionary:
	if _difficulty == 4:
		# mode Custom: operator & digit bebas dari pengaturan
		var symbols: Array[String] = ["+", "-", "x", "/"]
		var enabled: Array[String] = []
		for i in range(4):
			if _custom_ops[i]:
				enabled.append(symbols[i])
		if enabled.is_empty():
			enabled = ["+"]
		var op := enabled[randi() % enabled.size()]
		return _question_custom(op)
	var ops: Array = DIFF_OPS[_difficulty]
	var op := str(ops[randi() % ops.size()])
	return _question_preset(_difficulty, op)


func _question_preset(level: int, op: String) -> Dictionary:
	# level: 0 Pemula (TK), 1 Mudah, 2 Sedang, 3 Sulit
	var a := 0
	var b := 0
	var ans := 0
	match op:
		"+":
			if level == 0: # Pemula: 1 digit saja, mis. 6 + 5
				a = randi_range(1, 9)
				b = randi_range(1, 9)
			elif level == 1:
				a = randi_range(1, 10)
				b = randi_range(1, 10)
			elif level == 2:
				a = randi_range(6, 60)
				b = randi_range(3, 40)
			else:
				a = randi_range(25, 250)
				b = randi_range(15, 180)
			ans = a + b
		"-":
			if level == 0: # Pemula: 1 digit, hasil tidak pernah minus (mis. 2 - 1)
				a = randi_range(1, 9)
			elif level == 1:
				a = randi_range(2, 12)
			elif level == 2:
				a = randi_range(10, 90)
			else:
				a = randi_range(40, 300)
			b = randi_range(1, a)
			ans = a - b
		"x":
			if level == 1:
				a = randi_range(2, 5)
				b = randi_range(2, 5)
			elif level == 2:
				a = randi_range(3, 9)
				b = randi_range(3, 9)
			else:
				a = randi_range(6, 15)
				b = randi_range(6, 12)
			ans = a * b
		"/":
			var hasil := randi_range(2, 9) if level == 2 else randi_range(3, 12)
			b = randi_range(2, 9) if level == 2 else randi_range(3, 12)
			a = b * hasil
			ans = hasil
	return {"text": "%d %s %d = ?" % [a, op, b], "answer": ans}


func _question_custom(op: String) -> Dictionary:
	var a := 0
	var b := 0
	var ans := 0
	var d := _custom_digits
	match op:
		"+":
			a = _rand_digits(d)
			b = _rand_digits(d)
			ans = a + b
		"-":
			a = _rand_digits(d)
			b = randi_range(1, a) # hasil tidak pernah minus
			ans = a - b
		"x":
			a = _rand_digits(d)
			b = randi_range(2, 9) if d <= 2 else randi_range(2, 4)
			ans = a * b
		"/":
			var hasil := _rand_digits(d)
			b = randi_range(2, 9)
			a = b * hasil
			ans = hasil
	return {"text": "%d %s %d = ?" % [a, op, b], "answer": ans}


func _setup_answer_buttons() -> void:
	var options: Array[int] = [_answer]
	var scale_step := 2 if _answer > 40 else 1
	var offsets: Array[int] = [1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 10, -10, 7, -7]
	offsets.shuffle()
	for off in offsets:
		if options.size() >= 4:
			break
		var cand := _answer + off * scale_step
		if cand >= 0 and not options.has(cand):
			options.append(cand)
	var guard := 1
	while options.size() < 4:
		var cand2 := _answer + guard
		if not options.has(cand2):
			options.append(cand2)
		guard += 1
	options.shuffle()
	for i in range(_answer_buttons.size()):
		_answer_buttons[i].text = str(options[i])
		_apply_button_style(_answer_buttons[i], Color(0.2, 0.32, 0.55))


func _set_answers_enabled(enabled: bool) -> void:
	for b in _answer_buttons:
		b.disabled = not enabled


func _update_combo_label() -> void:
	if _streak >= 2:
		_combo_label.text = "COMBO x%d!" % _streak
	else:
		_combo_label.text = ""


func _update_timer_ui() -> void:
	_timer_bar.max_value = _time_limit
	_timer_bar.value = _time_left
	var ratio := 0.0
	if _time_limit > 0.0:
		ratio = _time_left / _time_limit
	var col := COL_GREEN
	if ratio <= 0.25:
		col = COL_RED
	elif ratio <= 0.5:
		col = COL_GOLD
	_timer_fill.bg_color = col
	_timer_fill.border_color = col.darkened(0.3)
	_timer_label.text = str(maxi(0, int(ceil(_time_left))))
	_timer_label.add_theme_color_override("font_color", col if ratio <= 0.25 else COL_WHITE)


func _refresh_hud(instant: bool) -> void:
	_player_bar.max_value = _max_hp
	_cpu_bar.max_value = _max_hp
	_player_hp_label.text = "%d/%d" % [_player_hp, _max_hp]
	_cpu_hp_label.text = "%d/%d" % [_cpu_hp, _max_hp]
	_player_fill.bg_color = _hp_color(_player_hp, _max_hp, true)
	_cpu_fill.bg_color = _hp_color(_cpu_hp, _max_hp, false)
	if instant:
		if _hp_tween and _hp_tween.is_valid():
			_hp_tween.kill()
		_player_bar.value = _player_hp
		_cpu_bar.value = _cpu_hp
		return
	if _hp_tween and _hp_tween.is_valid():
		_hp_tween.kill()
	_hp_tween = create_tween()
	_hp_tween.set_parallel(true)
	_hp_tween.tween_property(_player_bar, "value", float(_player_hp), 0.4)
	_hp_tween.tween_property(_cpu_bar, "value", float(_cpu_hp), 0.4)


func _hp_color(hp: int, max_hp: int, is_player: bool) -> Color:
	var base := Color(0.3, 0.85, 0.4) if is_player else Color(0.9, 0.35, 0.35)
	if max_hp > 0 and float(hp) / float(max_hp) <= 0.3 and hp > 0:
		return COL_GOLD
	return base


# ================================================================== jawaban & serangan
func _on_answer_button(button: Button) -> void:
	if _state != GameState.QUESTION or _paused:
		return
	var token := _match_token
	var chosen := int(button.text)
	var correct := chosen == _answer
	_state = GameState.ATTACK
	_set_answers_enabled(false)
	_reveal_answers(button, correct)
	_stat_total += 1
	if correct:
		_stat_correct += 1
		_streak += 1
		_stat_best_streak = maxi(_stat_best_streak, _streak)
		var damage := 1
		var fast := _time_left > _time_limit * 0.6
		if fast:
			damage += 1
		var critical := _streak >= 3 and _streak % 3 == 0
		if critical:
			damage += 1
		damage = mini(damage, 3)
		_question_label.text = "CRITICAL!" if critical else ("CEPAT! -%d" % damage if fast else "BENAR! -%d" % damage)
		_question_label.add_theme_color_override("font_color", COL_GREEN if not critical else COL_GOLD)
		_update_combo_label()
		_play_sfx(_sfx_correct)
		await _wait(0.18)
		if token != _match_token:
			return
		await _play_attack(true, damage, critical)
	else:
		_streak = 0
		_update_combo_label()
		_question_label.text = "SALAH!"
		_question_label.add_theme_color_override("font_color", COL_RED)
		_play_sfx(_sfx_wrong)
		await _wait(0.55)
		if token != _match_token:
			return
		await _play_attack(false, 1, false)


func _on_time_up() -> void:
	if _state != GameState.QUESTION or _paused:
		return
	var token := _match_token
	_state = GameState.ATTACK
	_set_answers_enabled(false)
	_reveal_answers(null, false)
	_stat_total += 1
	_streak = 0
	_update_combo_label()
	_question_label.text = "WAKTU HABIS!"
	_question_label.add_theme_color_override("font_color", COL_RED)
	_play_sfx(_sfx_wrong)
	await _wait(0.55)
	if token != _match_token:
		return
	await _play_attack(false, 1, false)


func _reveal_answers(chosen: Button, is_correct: bool) -> void:
	for b in _answer_buttons:
		var v := int(b.text)
		if v == _answer:
			_apply_button_style(b, Color(0.15, 0.62, 0.3), COL_WHITE)
		elif b == chosen:
			_apply_button_style(b, Color(0.78, 0.22, 0.22), COL_WHITE)
		else:
			_apply_button_style(b, Color(0.2, 0.32, 0.55), Color(0.55, 0.6, 0.7))


func _build_bubble_projectile() -> void:
	_bubble_frames = _slice_sheet(TEX_BUBBLE_PROJECTILE, 5, 28, false)


func _set_proj_frame(proj: Sprite2D, idx: int, pos: Vector2, target_h: float) -> void:
	if idx < 0 or idx >= _bubble_frames.size():
		return
	proj.texture = _bubble_frames[idx]
	var s := target_h / maxf(proj.texture.get_height(), 1.0)
	proj.scale = Vector2(s, s)
	proj.position = pos


func _play_attack(attacker_is_player: bool, damage: int, critical: bool) -> void:
	var token := _match_token
	_state = GameState.ATTACK
	var atk_root := _p_root if attacker_is_player else _c_root
	var atk_body := _p_body if attacker_is_player else _c_body
	var atk_sprite := _p_sprite if attacker_is_player else _c_sprite
	var atk_home := P_HOME if attacker_is_player else C_HOME
	var def_root := _c_root if attacker_is_player else _p_root
	var def_body := _c_body if attacker_is_player else _p_body
	var def_sprite := _c_sprite if attacker_is_player else _p_sprite
	var def_home := C_HOME if attacker_is_player else P_HOME
	var dir := 1.0 if attacker_is_player else -1.0
	var atk_base := P_BASE_ROT if attacker_is_player else C_BASE_ROT
	var def_base := C_BASE_ROT if attacker_is_player else P_BASE_ROT
	if attacker_is_player:
		_p_busy = true
	else:
		_c_busy = true

	if attacker_is_player:
		_set_player_pose(P_FRAME_ATTACK)
	else:
		_set_cpu_pose(C_FRAME_ATTACK)
	_spawn_dust(atk_root.position + Vector2(-dir * 40.0, 4))
	# --- menembak: petarung TIDAK maju seperti memukul. Ia tetap di tempat dengan
	# recoil kecil, lalu gelembung meluncur dari ujung pistol ke lawan dan pecah ---
	var fmul := 1.35 if critical else 1.0
	var gun_pos := atk_home + Vector2(dir * 84.0, -140.0)
	var hit_pos := def_home + Vector2(-dir * 6.0, -118.0)
	var recoil := create_tween()
	recoil.set_parallel(true)
	recoil.tween_property(atk_body, "rotation", dir * 0.16, 0.12)
	recoil.tween_property(atk_body, "scale", Vector2(1.10, 0.97) if not critical else Vector2(1.16, 0.95), 0.12)
	recoil.chain().tween_property(atk_body, "rotation", atk_base, 0.55)
	recoil.parallel().tween_property(atk_body, "scale", Vector2.ONE, 0.55)
	if _bubble_frames.size() > 4:
		var muzzle := Sprite2D.new()
		muzzle.texture = _bubble_frames[4]
		muzzle.flip_h = dir < 0.0
		var ms := 46.0 / maxf(muzzle.texture.get_height(), 1.0)
		muzzle.scale = Vector2(ms, ms)
		muzzle.position = gun_pos
		muzzle.z_index = 6
		_world.add_child(muzzle)
		var mfade := create_tween()
		mfade.tween_property(muzzle, "modulate:a", 0.0, 0.16)
		mfade.tween_callback(muzzle.queue_free)
	_play_sfx(_sfx_shoot) # suara tembakan gelembung
	var proj := Sprite2D.new()
	proj.texture = _bubble_frames[0]
	proj.flip_h = dir < 0.0 # art gelembung terbang menuju kanan; tembakan CPU ke kiri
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
	# frame 1: gelembung menabrak badan lawan; penembak kembali ke pose standby
	_set_proj_frame(proj, 1, hit_pos, 78.0 * fmul)
	if attacker_is_player:
		_set_player_pose(P_FRAME_STANDBY)
	else:
		_set_cpu_pose(C_FRAME_STANDBY)
	await _wait(0.08)
	if token != _match_token:
		proj.queue_free()
		return

	# --- momen kena: gelembung pecah di badan lawan ---
	_play_sfx(_sfx_splash)
	_shake(0.18, 4.0 if not critical else 7.0)
	# hit_pos sudah ditentukan di blok menembak: titik dada lawan tempat gelembung pecah.
	# Efek kena memakai frame retak/splash proyektil — starburst tidak dipakai lagi.
	_spawn_damage_text(def_root.position + Vector2(-dir * 30.0, -FIGHTER_HEIGHT - 6.0), damage, critical, attacker_is_player)
	if attacker_is_player:
		_set_spectator_pose(SPEC_HAPPY)
		_set_cpu_pose(C_FRAME_HURT)
	else:
		_set_spectator_pose(SPEC_SHOCK)
		_set_player_pose(P_FRAME_HURT)
	if attacker_is_player:
		_cpu_hp = maxi(0, _cpu_hp - damage)
	else:
		_player_hp = maxi(0, _player_hp - damage)
	_refresh_hud(false)
	_spawn_dust(def_root.position + Vector2(dir * 30.0, 4))

	# defender terpental lalu kembali (spring)
	if attacker_is_player:
		_c_busy = true
	else:
		_p_busy = true
	var knock := create_tween()
	knock.tween_property(def_root, "position:x", def_home.x + dir * 54.0, 0.09) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	knock.tween_property(def_root, "position:x", def_home.x, 0.55) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var react := create_tween()
	react.set_parallel(true)
	react.tween_property(def_body, "rotation", -dir * 0.2, 0.1)
	react.tween_property(def_sprite, "modulate", Color(1.0, 0.35, 0.35), 0.03)
	react.chain().tween_property(def_body, "rotation", def_base, 0.45)
	react.parallel().tween_property(def_sprite, "modulate", COL_WHITE, 0.4)

	# frame 2-4: gelembung retak -> splash -> sparkle memudar (sambil lawan terpental)
	_set_proj_frame(proj, 2, hit_pos, 96.0 * fmul)
	await _wait(0.1)
	if token != _match_token:
		proj.queue_free()
		return
	_set_proj_frame(proj, 3, hit_pos, 124.0 * fmul)
	await _wait(0.13)
	if token != _match_token:
		proj.queue_free()
		return
	_set_proj_frame(proj, 4, hit_pos, 104.0 * fmul)
	var fade := create_tween()
	fade.tween_property(proj, "modulate:a", 0.0, 0.22)
	await _await_tween(fade)
	proj.queue_free()
	await _await_tween(recoil)
	await _await_tween(knock)
	await _await_tween(react)
	if token != _match_token:
		return
	atk_sprite.modulate = COL_WHITE
	if attacker_is_player:
		_p_busy = false
		_c_busy = false
	else:
		_c_busy = false
		_p_busy = false

	if _player_hp > 0:
		_set_player_pose(P_FRAME_STANDBY)
	if _cpu_hp > 0:
		_set_cpu_pose(C_FRAME_STANDBY)

	if (attacker_is_player and _cpu_hp <= 0) or (not attacker_is_player and _player_hp <= 0):
		await _play_ko(not attacker_is_player, dir)
		if token != _match_token:
			return
		_show_gameover(attacker_is_player)
	else:
		await _wait(0.3)
		if token != _match_token:
			return
		_start_question()


func _play_ko(loser_is_player: bool, attack_dir: float) -> void:
	_state = GameState.GAMEOVER
	_winner_is_player = not loser_is_player
	var loser_body := _p_body if loser_is_player else _c_body
	var loser_sprite := _p_sprite if loser_is_player else _c_sprite
	var loser_root := _p_root if loser_is_player else _c_root
	var winner_root := _c_root if loser_is_player else _p_root
	if loser_is_player:
		_p_busy = true
	else:
		_c_busy = true
	var fall := create_tween()
	fall.set_parallel(true)
	if loser_is_player:
		# pemain KO: ganti ke pose tumbang di tanah, tegakkan badan (tanpa animasi jatuh berputar)
		_set_player_pose(P_FRAME_KO)
		fall.tween_property(loser_body, "rotation", 0.0, 0.25)
		fall.tween_property(loser_sprite, "modulate", Color(0.85, 0.85, 0.9), 0.4)
		# geser ke luar panel game over agar pose KO terlihat penuh
		fall.tween_property(loser_root, "position:x", 215.0, 0.45) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		_set_cpu_pose(C_FRAME_KO)
		fall.tween_property(loser_body, "rotation", 0.0, 0.25)
		fall.tween_property(loser_sprite, "modulate", Color(0.85, 0.85, 0.9), 0.4)
		# geser ke luar panel game over agar pose KO terlihat penuh
		fall.tween_property(loser_root, "position:x", 1065.0, 0.45) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_spawn_confetti(winner_root.position + Vector2(0, -FIGHTER_HEIGHT - 10.0))
	if _winner_is_player:
		_set_player_pose(P_FRAME_WIN)
		var wtw := create_tween()
		wtw.tween_property(_p_body, "rotation", 0.0, 0.3)
		wtw.parallel().tween_property(_p_root, "position:x", 235.0, 0.4) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_question_label.text = "KAMU JUARA!" if _cpu_level_idx + 1 >= _cpu_levels.size() else "KAMU MENANG!"
		_question_label.add_theme_color_override("font_color", COL_GOLD)
		_play_sfx(_sfx_win)
	else:
		_set_cpu_pose(C_FRAME_WIN)
		var ctw := create_tween()
		ctw.tween_property(_c_body, "rotation", 0.0, 0.3)
		ctw.parallel().tween_property(_c_root, "position:x", 1045.0, 0.4) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_question_label.text = "KAMU KALAH!"
		_question_label.add_theme_color_override("font_color", COL_RED)
		_play_sfx(_sfx_lose)
	_set_spectator_pose(SPEC_HAPPY if _winner_is_player else SPEC_SHOCK, true)
	await fall.finished
	await _wait(0.7)


func _show_gameover(player_won: bool) -> void:
	_state = GameState.GAMEOVER
	_hud.visible = false
	_winner_is_player = player_won
	var is_final_win := player_won and _cpu_level_idx + 1 >= _cpu_levels.size()
	_result_label.text = "KAMU JUARA!" if is_final_win else ("KAMU MENANG!" if player_won else "KAMU KALAH!")
	_result_label.add_theme_color_override("font_color", COL_GOLD if player_won else COL_RED)
	_stats_label.text = "Jawaban benar: %d dari %d soal\nCombo terbaik: x%d" % [
		_stat_correct, _stat_total, _stat_best_streak]
	if is_final_win:
		_stats_label.text += "\nKamu mengalahkan semua CPU!"
	if is_instance_valid(_again_btn):
		if player_won and not is_final_win:
			_again_btn.text = "LANJUT LEVEL %d" % [_cpu_level_idx + 2]
		else:
			_again_btn.text = "MAIN LAGI"
	_gameover_panel.visible = true


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _await_tween(tw: Tween) -> void:
	# Aman untuk tween yang mungkin sudah selesai sebelum sempat di-await
	# (await pada sinyal `finished` yang sudah lewat akan menggantung selamanya).
	if tw == null or not tw.is_valid():
		return
	if not tw.is_running() and tw.get_total_elapsed_time() > 0.0:
		return # sudah selesai sebelum sempat di-await
	var done := [false]
	tw.finished.connect(func() -> void: done[0] = true)
	while not done[0]:
		if not tw.is_valid():
			break
		await get_tree().process_frame


# ================================================================== efek visual
func _shake(dur: float, amt: float) -> void:
	_shake_dur = dur
	_shake_left = dur
	_shake_amt = amt


func _star_points(outer: float, inner: float, spikes := 10) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(spikes * 2):
		var a := -PI * 0.5 + TAU * float(i) / float(spikes * 2)
		var r := outer if i % 2 == 0 else inner
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts


func _spawn_starburst(pos: Vector2, critical: bool) -> void:
	var holder := Node2D.new()
	holder.position = pos
	_fx_world.add_child(holder)
	var outer := 108.0 if critical else 80.0
	var star := Polygon2D.new()
	star.polygon = _star_points(outer, outer * 0.45)
	star.color = Color(1.0, 0.32, 0.12, 0.95)
	holder.add_child(star)
	var star2 := Polygon2D.new()
	star2.polygon = _star_points(outer * 0.68, outer * 0.32)
	star2.color = Color(1.0, 0.85, 0.25, 0.98)
	holder.add_child(star2)
	var star3 := Polygon2D.new()
	star3.polygon = _star_points(outer * 0.36, outer * 0.18)
	star3.color = Color(1, 1, 1, 0.98)
	holder.add_child(star3)
	if critical:
		var word := _make_label("CRITICAL!", 34, COL_GOLD)
		word.position = Vector2(-110, -outer - 52)
		word.size = Vector2(220, 44)
		holder.add_child(word)
	holder.scale = Vector2(0.25, 0.25)
	holder.rotation = randf_range(-0.4, 0.4)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(holder, "scale", Vector2(1.3, 1.3), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(holder, "rotation", holder.rotation + 0.5, 0.45)
	tw.chain().tween_property(holder, "modulate:a", 0.0, 0.34)
	tw.tween_callback(holder.queue_free)


func _spawn_damage_text(pos: Vector2, damage: int, critical: bool, by_player: bool) -> void:
	var col := Color(1.0, 0.75, 0.2) if by_player else Color(1.0, 0.45, 0.4)
	var l := _make_label("-%d" % damage, 66 if critical else 54, col)
	l.size = Vector2(240, 80)
	l.position = pos - Vector2(120, 70)
	l.pivot_offset = Vector2(120, 40)
	l.scale = Vector2(0.5, 0.5)
	_fx_layer.add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - 78.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(l, "modulate:a", 0.0, 0.3)
	tw.tween_callback(l.queue_free)


func _spawn_dust(pos: Vector2) -> void:
	var pts := PackedVector2Array()
	for i in range(20):
		var a := TAU * float(i) / 20.0
		pts.append(Vector2(cos(a) * 52.0, sin(a) * 13.0))
	var dust := Polygon2D.new()
	dust.polygon = pts
	dust.color = Color(1, 1, 1, 0.45)
	dust.position = pos
	_fx_world.add_child(dust)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(dust, "scale", Vector2(1.7, 1.4), 0.4)
	tw.tween_property(dust, "modulate:a", 0.0, 0.4)
	tw.chain().tween_callback(dust.queue_free)


func _spawn_confetti(origin: Vector2) -> void:
	var colors: Array[Color] = [
		Color(1, 0.3, 0.3), Color(1, 0.85, 0.25), Color(0.3, 0.9, 0.4),
		Color(0.35, 0.6, 1), Color(1, 0.55, 0.2), Color(0.85, 0.45, 1)]
	for i in range(28):
		var piece := Polygon2D.new()
		piece.polygon = PackedVector2Array([
			Vector2(-5, -8), Vector2(5, -8), Vector2(5, 8), Vector2(-5, 8)])
		piece.color = colors[i % colors.size()]
		piece.position = origin
		piece.rotation = randf_range(0.0, TAU)
		_fx_world.add_child(piece)
		var dx := randf_range(-280.0, 280.0)
		var up := randf_range(-240.0, -120.0)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(piece, "position", origin + Vector2(dx * 0.7, up), 0.45) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(piece, "rotation", piece.rotation + randf_range(-4.0, 4.0), 0.45)
		tw.chain()
		tw.tween_property(piece, "position", origin + Vector2(dx, randf_range(80.0, 220.0)), 0.75) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(piece, "modulate:a", 0.0, 0.75)
		tw.tween_callback(piece.queue_free)


# ================================================================== audio (sintesis)
func _build_audio() -> void:
	_sfx_click = _seq_wav([620.0], 0.07, 0.35)
	_sfx_correct = _seq_wav([659.0, 784.0, 988.0], 0.085, 0.5)
	_sfx_wrong = _wrong_wav()
	_sfx_shoot = _bubble_shoot_wav()
	_sfx_splash = _bubble_pop_wav()
	_sfx_tick = _seq_wav([950.0], 0.05, 0.25)
	_sfx_win = _seq_wav([523.0, 659.0, 784.0, 1047.0, 1319.0], 0.12, 0.5)
	_sfx_lose = _seq_wav([440.0, 392.0, 330.0, 262.0], 0.19, 0.45)
	for i in range(4):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_sfx_pool.append(p)
	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = -16.0
	_music_player.stream = _music_wav()
	add_child(_music_player)


func _play_sfx(stream: AudioStreamWAV) -> void:
	if not _sfx_on or stream == null:
		return
	for p in _sfx_pool:
		if not p.playing:
			p.stream = stream
			p.play()
			return
	_sfx_pool[0].stream = stream
	_sfx_pool[0].play()


func _set_music_on(on: bool) -> void:
	if _music_player == null:
		return
	if on and not _music_player.playing:
		_music_player.play()
	elif not on and _music_player.playing:
		_music_player.stop()


func _wav(samples: PackedFloat32Array, rate := 22050) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w


func _seq_wav(freqs: Array, note_dur: float, vol: float) -> AudioStreamWAV:
	var rate := 22050
	var total := int(rate * note_dur * float(freqs.size()) + rate * 0.22)
	var samples := PackedFloat32Array()
	samples.resize(total)
	for i in range(total):
		var t := float(i) / float(rate)
		var idx := mini(int(t / note_dur), freqs.size() - 1)
		var lt := t - float(idx) * note_dur
		var f := float(freqs[idx])
		var env := exp(-lt * 14.0) * vol
		samples[i] = (sin(TAU * f * lt) + 0.3 * sin(TAU * f * 2.0 * lt)) * env
	return _wav(samples, rate)


func _wrong_wav() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.32
	var total := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(total)
	var phase := 0.0
	for i in range(total):
		var t := float(i) / float(rate)
		var f := lerpf(210.0, 105.0, t / dur)
		phase += TAU * f / float(rate)
		var frac := phase / TAU - floorf(phase / TAU)
		samples[i] = (frac * 2.0 - 1.0) * exp(-t * 5.5) * 0.32
	return _wav(samples, rate)


func _bubble_shoot_wav() -> AudioStreamWAV:
	# "pew" pistol gelembung: sweep naik cepat dengan harmonik ringan
	var rate := 22050
	var dur := 0.18
	var total := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(total)
	var phase := 0.0
	for i in range(total):
		var t := float(i) / float(rate)
		var f := lerpf(480.0, 1350.0, t / dur)
		phase += TAU * f / float(rate)
		var env := exp(-t * 11.0) * 0.5
		samples[i] = (sin(phase) + 0.25 * sin(phase * 2.0)) * env
	return _wav(samples, rate)


func _bubble_pop_wav() -> AudioStreamWAV:
	# gelembung pecah: "bloop" turun + cipratan noise lembut + letupan awal kecil
	var rate := 22050
	var dur := 0.22
	var total := int(rate * dur)
	var samples := PackedFloat32Array()
	samples.resize(total)
	var phase := 0.0
	var lp := 0.0
	for i in range(total):
		var t := float(i) / float(rate)
		var f := lerpf(720.0, 190.0, t / dur)
		phase += TAU * f / float(rate)
		lp += 0.18 * (randf_range(-1.0, 1.0) - lp)
		var env := exp(-t * 9.0)
		samples[i] = (sin(phase) * 0.55 + lp * 0.6) * env + sin(TAU * 880.0 * t) * exp(-t * 85.0) * 0.4
	return _wav(samples, rate)


func _music_wav() -> AudioStreamWAV:
	var rate := 22050
	var beat := 0.5 # 16 ketukan = 8 detik, berulang mulus
	var total := int(rate * beat * 16.0)
	var melody: Array[int] = [72, 76, 79, 76, 81, 79, 76, 74, 72, 76, 79, 84, 79, 76, 74, 71]
	var bass_roots: Array[int] = [48, 45, 41, 43] # C A F G per 4 ketukan
	var samples := PackedFloat32Array()
	samples.resize(total)
	for i in range(total):
		var t := float(i) / float(rate)
		var idx := int(t / beat) % 16
		var lt := t - float(int(t / beat)) * beat
		var mf := _midi_freq(melody[idx])
		var v := (sin(TAU * mf * lt) + 0.3 * sin(TAU * mf * 2.0 * lt)) * exp(-lt * 5.0) * 0.34
		if int(t / beat) % 4 == 0:
			var bf := _midi_freq(bass_roots[(int(t / beat) / 4) % 4])
			v += (sin(TAU * bf * lt) + 0.2 * sin(TAU * bf * 2.0 * lt)) * exp(-lt * 2.2) * 0.3
		# fade pendek di tepi loop agar tidak klik
		var edge := 2200
		if i < edge:
			v *= float(i) / float(edge)
		elif i > total - edge:
			v *= float(total - i) / float(edge)
		samples[i] = v
	var w := _wav(samples, rate)
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = 0
	w.loop_end = total
	return w


func _midi_freq(midi: int) -> float:
	return 440.0 * pow(2.0, (float(midi) - 69.0) / 12.0)


# ================================================================== autotest tersembunyi
func _wait_until(cond: Callable, timeout_sec := 12.0) -> bool:
	var start := Time.get_ticks_msec()
	while not cond.call():
		await get_tree().process_frame
		if Time.get_ticks_msec() - start > int(timeout_sec * 1000.0):
			return false
	return true


func _find_answer_button(value: int) -> Button:
	for b in _answer_buttons:
		if int(b.text) == value:
			return b
	return null


func _save_shot(file_name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png("res://".path_join(file_name))
		print("[AUTOTEST] shot ", file_name, " err=", err)


func _run_autotest() -> void:
	var want_shot := OS.get_cmdline_user_args().has("--screenshot") or OS.get_cmdline_args().has("--screenshot")
	print("[AUTOTEST] mulai, fighter player tex=", _p_sprite.texture.get_size(),
		" cpu tex=", _c_sprite.texture.get_size())
	print("[AUTOTEST] penonton frames=", _spec_frames.size(), " pose awal=", _spec_pose)
	print("[AUTOTEST] player frames=", _p_frames.size(), " pose=", _p_pose)
	print("[AUTOTEST] cpu frames=", _c_frames.size(), " pose=", _c_pose)
	await _wait(1.5)
	print("[AUTOTEST] state splash=", _state == GameState.SPLASH)
	if want_shot:
		_save_shot("shot_splash.png")
	_skip_splash()
	print("[AUTOTEST] setelah skip state menu=", _state == GameState.MENU, " menu visible=", _menu_panel.visible)
	print("[AUTOTEST] check musik=", _music_check.button_pressed, " sfx=", _sfx_check.button_pressed,
		" var musik=", _music_on, " sfx=", _sfx_on, " diff=", _difficulty)
	if want_shot:
		await _wait(0.5)
		_save_shot("shot_menu.png")
		_open_settings("menu")
		await _wait(0.5)
		_save_shot("shot_settings.png")
		var prev_diff2 := _difficulty
		_on_diff_chosen(4)
		await _wait(0.4)
		_save_shot("shot_settings_custom.png")
		_on_diff_chosen(prev_diff2)
		_close_settings()

	# pilih karakter: buka layar pilih, pilih Nia (indeks 2), lalu kembali ke menu
	print("[AUTOTEST] karakter total=", _chars.size(), " aktif=", _char_idx)
	_show_char_select()
	print("[AUTOTEST] pilih karakter terbuka=", _char_panel.visible, " state=", _state == GameState.CHAR_SELECT)
	if want_shot:
		await _wait(0.5)
		_save_shot("shot_charselect.png")
	_select_character(2)
	print("[AUTOTEST] terpilih=", _char_idx, " nama=", String((_chars[_char_idx] as Dictionary).name),
		" frames=", _p_frames.size(), " hud=", _player_name_label.text)
	_char_panel.visible = false
	_state = GameState.MENU
	_menu_panel.visible = true

	# cek level CPU 2 & 3 (pose standby + menyerang untuk verifikasi arah pukulan)
	print("[AUTOTEST] cpu levels=", _cpu_levels.size())
	for lv in [0, 1, 2]:
		_apply_cpu_level(lv)
		print("[AUTOTEST] boss level=", lv + 1, " nama=", String((_cpu_levels[lv] as Dictionary).name),
			" frames=", _c_frames.size(), " scale0=", _c_frame_scales[0], " frame0=", _c_frames[0].get_size(),
			" label=", _cpu_name_label.text, " flips=", _c_flips,
			" hurt=", _c_frames[2].get_size(), " off2=", _c_frame_offsets[2], " sc2=", _c_frame_scales[2])
		if want_shot:
			await _wait(0.35)
			_save_shot("shot_boss%d.png" % (lv + 1))
			_set_cpu_pose(C_FRAME_ATTACK)
			await _wait(0.35)
			_save_shot("shot_boss%d_atk.png" % (lv + 1))
			await _wait(0.3)
			_set_cpu_pose(C_FRAME_HURT)
			await _wait(0.3)
			_save_shot("shot_boss%d_hurt.png" % (lv + 1))
			_set_cpu_pose(C_FRAME_WIN)
			await _wait(0.3)
			_save_shot("shot_boss%d_win.png" % (lv + 1))
			_set_cpu_pose(C_FRAME_KO)
			await _wait(0.3)
			_save_shot("shot_boss%d_ko.png" % (lv + 1))
	_apply_cpu_level(1) # duel autotest memakai Combro Punk agar terverifikasi di arena + intro VS

	# cek pose semua karakter pemain untuk verifikasi arah hadap & flip KO
	for ci in range(CHAR_DEFS.size()):
		_apply_character(ci)
		print("[AUTOTEST] char=", ci, " nama=", String((_chars[ci] as Dictionary).name),
			" flips=", (_chars[ci] as Dictionary).get("flips", []))
		if want_shot:
			await _wait(0.3)
			_save_shot("shot_char%d_idle.png" % ci)
			_set_player_pose(P_FRAME_ATTACK)
			await _wait(0.3)
			_save_shot("shot_char%d_atk.png" % ci)
			_set_player_pose(P_FRAME_KO)
			await _wait(0.3)
			_save_shot("shot_char%d_ko.png" % ci)
	_apply_character(2)

	# cek proyektil gelembung meluncur di udara (kedua arah tembak)
	if want_shot:
		# _play_attack() bertipe void: jalankan tanpa await, tunggu selesai via state
		_menu_panel.visible = false # panel menu menutupi proyektil di tengah layar
		_play_attack(true, 1, false)
		await _wait(0.18)
		_save_shot("shot_fly.png")
		await _wait_until(func() -> bool: return _state == GameState.QUESTION, 5.0)
		_play_attack(false, 1, false)
		await _wait(0.18)
		_save_shot("shot_fly_cpu.png")
		await _wait_until(func() -> bool: return _state == GameState.QUESTION, 5.0)
		_menu_panel.visible = true
		_apply_character(2)
		_apply_cpu_level(1)

	_start_match()
	if want_shot:
		await _wait(0.95)
		_save_shot("shot_vs.png")
	var ok := await _wait_until(func() -> bool: return _state == GameState.QUESTION)
	print("[AUTOTEST] intro -> QUESTION:", ok, " soal=", _question_label.text, " jawaban=", _answer)
	if want_shot:
		await _wait(0.3)
		_save_shot("shot_question.png")
	if not ok:
		print("[AUTOTEST] GAGAL intro")
		get_tree().quit(1)
		return

	# jawab BENAR -> CPU kena damage
	var before := _cpu_hp
	_on_answer_button(_find_answer_button(_answer))
	if want_shot:
		await _wait_until(func() -> bool: return _cpu_hp < before, 5.0)
		_save_shot("shot_attack.png")
	ok = await _wait_until(func() -> bool: return _state == GameState.QUESTION)
	print("[AUTOTEST] benar: cpu hp ", before, " -> ", _cpu_hp, " lanjut soal=", ok, " pose penonton=", _spec_pose, " pose pemain=", _p_pose, " pose cpu=", _c_pose)
	if _cpu_hp >= before or not ok:
		print("[AUTOTEST] GAGAL jalur benar")
		get_tree().quit(1)
		return

	# jawab SALAH -> player kena damage
	var wrong_btn: Button = null
	for b in _answer_buttons:
		if int(b.text) != _answer:
			wrong_btn = b
			break
	before = _player_hp
	_on_answer_button(wrong_btn)
	if want_shot:
		await _wait_until(func() -> bool: return _player_hp < before, 5.0)
		_save_shot("shot_hurt.png")
	ok = await _wait_until(func() -> bool: return _state == GameState.QUESTION)
	print("[AUTOTEST] salah: player hp ", before, " -> ", _player_hp, " lanjut soal=", ok, " pose penonton=", _spec_pose, " pose pemain=", _p_pose, " pose cpu=", _c_pose)
	if _player_hp >= before or not ok:
		print("[AUTOTEST] GAGAL jalur salah")
		get_tree().quit(1)
		return

	# WAKTU HABIS via timer sungguhan
	before = _player_hp
	_time_left = 0.05
	ok = await _wait_until(func() -> bool: return _player_hp < before, 6.0)
	ok = ok and await _wait_until(func() -> bool: return _state == GameState.QUESTION)
	print("[AUTOTEST] timeout: player hp ", before, " -> ", _player_hp, " lanjut soal=", ok)
	if _player_hp >= before or not ok:
		print("[AUTOTEST] GAGAL jalur timeout")
		get_tree().quit(1)
		return

	# KO -> game over
	_cpu_hp = 1
	_refresh_hud(true)
	call_deferred("_on_answer_button", _find_answer_button(_answer))
	ok = await _wait_until(func() -> bool: return _state == GameState.GAMEOVER and _gameover_panel.visible)
	print("[AUTOTEST] KO -> gameover panel:", ok, " hasil=", _result_label.text, " btn=", _again_btn.text, " pose pemain=", _p_pose, " pose cpu=", _c_pose)
	if want_shot and ok:
		await _wait(0.4)
		_save_shot("shot_gameover.png")
	if not ok:
		print("[AUTOTEST] GAGAL KO")
		get_tree().quit(1)
		return

	# restart
	_start_match()
	ok = await _wait_until(func() -> bool: return _state == GameState.QUESTION)
	print("[AUTOTEST] restart: hp reset=", _cpu_hp == _max_hp and _player_hp == _max_hp, " soal=", ok)

	# pause & resume
	_toggle_pause()
	print("[AUTOTEST] pause=", _paused, " panel=", _pause_panel.visible)
	_toggle_pause()
	print("[AUTOTEST] resume=", not _paused)

	# kalah -> pose KO pemain
	_player_hp = 1
	_refresh_hud(true)
	var lose_btn: Button = null
	for b2 in _answer_buttons:
		if int(b2.text) != _answer:
			lose_btn = b2
			break
	call_deferred("_on_answer_button", lose_btn)
	ok = await _wait_until(func() -> bool: return _state == GameState.GAMEOVER and _gameover_panel.visible, 12.0)
	print("[AUTOTEST] kalah -> gameover panel:", ok, " hasil=", _result_label.text, " btn=", _again_btn.text, " pose pemain=", _p_pose, " pose cpu=", _c_pose)
	if want_shot and ok:
		await _wait(0.4)
		_save_shot("shot_lose.png")

	# menu
	_to_menu()
	print("[AUTOTEST] menu state=", _state == GameState.MENU, " hud hidden=", not _hud.visible, " pose penonton=", _spec_pose)

	# soal Pemula: hanya +,- 1 digit, hasil tidak minus
	var prev_diff := _difficulty
	_difficulty = 0
	var pemula_ok := true
	for i in range(30):
		var q := _generate_question()
		var txt := str(q.text)
		var parts := txt.split(" ")
		if int(q.answer) < 0 or txt.contains("x") or txt.contains("/"):
			pemula_ok = false
		if parts.size() >= 3 and (int(parts[0]) > 9 or int(parts[2]) > 9):
			pemula_ok = false
	print("[AUTOTEST] soal Pemula valid=", pemula_ok)

	# soal Custom: hanya "+" 1 digit
	_difficulty = 4
	_custom_ops = [true, false, false, false]
	_custom_digits = 1
	var custom_ok := true
	for i in range(20):
		var q2 := _generate_question()
		if not str(q2.text).contains(" + "):
			custom_ok = false
	print("[AUTOTEST] soal Custom hanya + 1digit valid=", custom_ok)

	# soal Custom: hanya "-" 2 digit, hasil tidak minus
	_custom_ops = [false, true, false, false]
	_custom_digits = 2
	var custom2_ok := true
	for i in range(20):
		var q3 := _generate_question()
		if int(q3.answer) < 0 or not str(q3.text).contains(" - "):
			custom2_ok = false
	print("[AUTOTEST] soal Custom hanya - 2digit tidak minus=", custom2_ok)
	_difficulty = prev_diff
	_custom_ops = [true, true, false, false]
	_custom_digits = 1

	# pengaturan tersimpan
	_save_settings()
	print("[AUTOTEST] settings file ada=", FileAccess.file_exists(SAVE_PATH))
	print("[AUTOTEST] SELESAI OK")
	get_tree().quit(0)
