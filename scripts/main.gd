extends Node2D

# Data & Palette Brand Kit Muda Mendunia
const DEEP_NAVY := Color("#102B60")
const DEEP_NAVY_DARK := Color("#0B1E45")
const GLOBAL_BLUE := Color("#159BE8")
const ORBIT_GOLD := Color("#FFB800")
const WARM_IVORY := Color("#F9F8F5")
const DANGER_RED := Color("#E04848")
const SUCCESS_GREEN := Color("#21B573")

const KANA_BEGINNER := [
	{"kana": "あ", "romaji": "A"}, {"kana": "い", "romaji": "I"}, {"kana": "う", "romaji": "U"},
	{"kana": "え", "romaji": "E"}, {"kana": "お", "romaji": "O"},
	{"kana": "か", "romaji": "KA"}, {"kana": "き", "romaji": "KI"}, {"kana": "く", "romaji": "KU"},
	{"kana": "け", "romaji": "KE"}, {"kana": "こ", "romaji": "KO"},
	{"kana": "さ", "romaji": "SA"}, {"kana": "し", "romaji": "SHI"}, {"kana": "す", "romaji": "SU"},
	{"kana": "せ", "romaji": "SE"}, {"kana": "そ", "romaji": "SO"},
]

const KANA_FULL := [
	{"kana": "あ", "romaji": "A"}, {"kana": "い", "romaji": "I"}, {"kana": "う", "romaji": "U"},
	{"kana": "え", "romaji": "E"}, {"kana": "お", "romaji": "O"},
	{"kana": "か", "romaji": "KA"}, {"kana": "き", "romaji": "KI"}, {"kana": "く", "romaji": "KU"},
	{"kana": "け", "romaji": "KE"}, {"kana": "こ", "romaji": "KO"},
	{"kana": "さ", "romaji": "SA"}, {"kana": "し", "romaji": "SHI"}, {"kana": "す", "romaji": "SU"},
	{"kana": "せ", "romaji": "SE"}, {"kana": "そ", "romaji": "SO"},
	{"kana": "た", "romaji": "TA"}, {"kana": "ち", "romaji": "CHI"}, {"kana": "つ", "romaji": "TSU"},
	{"kana": "て", "romaji": "TE"}, {"kana": "と", "romaji": "TO"},
	{"kana": "な", "romaji": "NA"}, {"kana": "に", "romaji": "NI"}, {"kana": "ぬ", "romaji": "NU"},
	{"kana": "ね", "romaji": "NE"}, {"kana": "の", "romaji": "NO"},
	{"kana": "は", "romaji": "HA"}, {"kana": "ひ", "romaji": "HI"}, {"kana": "ふ", "romaji": "FU"},
	{"kana": "へ", "romaji": "HE"}, {"kana": "ほ", "romaji": "HO"},
	{"kana": "ま", "romaji": "MA"}, {"kana": "み", "romaji": "MI"}, {"kana": "む", "romaji": "MU"},
	{"kana": "め", "romaji": "ME"}, {"kana": "も", "romaji": "MO"},
	{"kana": "や", "romaji": "YA"}, {"kana": "ゆ", "romaji": "YU"}, {"kana": "よ", "romaji": "YO"},
	{"kana": "ら", "romaji": "RA"}, {"kana": "り", "romaji": "RI"}, {"kana": "る", "romaji": "RU"},
	{"kana": "れ", "romaji": "RE"}, {"kana": "ろ", "romaji": "RO"},
	{"kana": "わ", "romaji": "WA"}, {"kana": "を", "romaji": "WO"}, {"kana": "ん", "romaji": "N"},
]

enum State { TITLE, PLAYING, GAME_OVER }
var state: int = State.TITLE
var mode_full: bool = false
var pool: Array = KANA_BEGINNER

const GAME_DURATION := 60.0
const MAX_LIVES := 3
const HIGHSCORE_PATH := "user://ninja_kana_highscore.save"
const CTA_URL := "https://mudamendunia.id/kursus-gratis/?utm_source=ninja_kana"

var time_left: float = GAME_DURATION
var lives: int = MAX_LIVES
var score: int = 0
var high_score: int = 0
var combo: int = 0
var max_combo: int = 0
var hits: int = 0
var attempts: int = 0
var missed_kana: Dictionary = {}

var target_item: Dictionary = {}
var bubbles: Array = [] # Array of Dictionary: {pos, vel_y, radius, kana, romaji, is_bomb, color, drift_phase, popped}
var particles: Array = [] # Array of Dictionary: {pos, vel, life, max_life, radius, color}
var float_texts: Array = [] # Array of Dictionary: {pos, text, color, life, max_life}
var bg_stars: Array = []

var wave_timer: float = 0.0
var shake_time: float = 0.0
var shake_amp: float = 0.0
var fever_active: bool = false

# UI Nodes
var ui_root: Control
var sfx_player: AudioStreamPlayer
var sfx_pop: AudioStreamWAV
var sfx_wrong: AudioStreamWAV
var jp_font: Font = null


func _ready() -> void:
	randomize()
	if ResourceLoader.exists("res://assets/fonts/NotoSansJP-Subset.otf"):
		jp_font = load("res://assets/fonts/NotoSansJP-Subset.otf")
	else:
		jp_font = ThemeDB.fallback_font
	_load_high_score()
	_init_stars()
	_init_sfx()
	_show_title_ui()


func _init_stars() -> void:
	bg_stars.clear()
	for i in range(28):
		bg_stars.append({
			"pos": Vector2(randf_range(0, 540), randf_range(0, 960)),
			"r": randf_range(1.5, 4.0),
			"speed": randf_range(10.0, 28.0),
			"alpha": randf_range(0.08, 0.25)
		})


func _init_sfx() -> void:
	sfx_player = AudioStreamPlayer.new()
	add_child(sfx_player)
	sfx_pop = _make_tone_wav(680.0, 1080.0, 0.09, 0.35)
	sfx_wrong = _make_tone_wav(210.0, 120.0, 0.22, 0.35)


func _make_tone_wav(freq_start: float, freq_end: float, duration: float, volume: float) -> AudioStreamWAV:
	var sample_rate := 22050
	var num_samples := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(num_samples * 2)
	var phase := 0.0
	for i in range(num_samples):
		var t := float(i) / float(num_samples)
		var freq := lerpf(freq_start, freq_end, t)
		var env := (1.0 - t) * (1.0 - t)
		var sample := sin(phase * TAU) * env * volume
		phase += freq / float(sample_rate)
		var val := clampi(int(sample * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, val)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.data = data
	return wav


func _play_sfx(stream: AudioStreamWAV) -> void:
	if sfx_player and stream:
		sfx_player.stream = stream
		sfx_player.play()


func _load_high_score() -> void:
	if FileAccess.file_exists(HIGHSCORE_PATH):
		var f := FileAccess.open(HIGHSCORE_PATH, FileAccess.READ)
		if f:
			high_score = int(f.get_as_text().strip_edges())
			f.close()


func _save_high_score() -> void:
	if score > high_score:
		high_score = score
		var f := FileAccess.open(HIGHSCORE_PATH, FileAccess.WRITE)
		if f:
			f.store_string(str(high_score))
			f.close()


func _make_style(bg: Color, radius: int = 16, border: Color = Color.TRANSPARENT, border_w: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	if border_w > 0:
		s.border_color = border
		s.border_width_left = border_w
		s.border_width_top = border_w
		s.border_width_right = border_w
		s.border_width_bottom = border_w
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s


func _make_button(label_txt: String, bg: Color, fg: Color, min_h: int = 54, font_sz: int = 16, border: Color = Color.TRANSPARENT) -> Button:
	var btn := Button.new()
	btn.text = label_txt
	btn.custom_minimum_size = Vector2(0, min_h)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	var bw := 2 if border != Color.TRANSPARENT else 0
	btn.add_theme_stylebox_override("normal", _make_style(bg, 14, border, bw))
	btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.08), 14, border, bw))
	btn.add_theme_stylebox_override("pressed", _make_style(bg.darkened(0.08), 14, border, bw))
	btn.add_theme_stylebox_override("focus", _make_style(bg.lightened(0.08), 14, border, bw))
	return btn


func _make_label(txt: String, sz: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.horizontal_alignment = align
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
	return lbl


func _clear_ui() -> void:
	if ui_root:
		ui_root.queue_free()
		ui_root = null


func _create_ui_container() -> VBoxContainer:
	_clear_ui()
	ui_root = Control.new()
	ui_root.size = get_viewport_rect().size
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui_root)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 44)
	margin.add_theme_constant_override("margin_bottom", 32)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(vb)
	return vb


func _show_title_ui() -> void:
	state = State.TITLE
	var vb := _create_ui_container()

	vb.add_child(_make_label("MUDA MENDUNIA ARCADE", 13, ORBIT_GOLD))

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_style(WARM_IVORY, 22))
	vb.add_child(card)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 10)
	card.add_child(cvb)

	cvb.add_child(_make_label("あ  い  う  え  お", 24, GLOBAL_BLUE))
	cvb.add_child(_make_label("NINJA KANA", 38, DEEP_NAVY))
	cvb.add_child(_make_label("Pecahkan gelembung huruf Hiragana sesuai bacaan target sebelum melayang lewat!\n\n60 detik • 3 nyawa • Kejar Combo!", 15, Color("#475569")))

	var best_pill := PanelContainer.new()
	best_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	best_pill.add_theme_stylebox_override("panel", _make_style(Color("#EEF6FD"), 99))
	best_pill.add_child(_make_label("Rekor Terbaik: %d" % high_score, 14, DEEP_NAVY))
	cvb.add_child(best_pill)

	var btn_beginner := _make_button("Mulai • Pemula (A – O / K / S)", ORBIT_GOLD, DEEP_NAVY, 56, 16)
	btn_beginner.pressed.connect(func(): _start_game(false))
	vb.add_child(btn_beginner)

	var btn_full := _make_button("Tantangan • Semua Hiragana (46)", GLOBAL_BLUE, Color.WHITE, 52, 15)
	btn_full.pressed.connect(func(): _start_game(true))
	vb.add_child(btn_full)

	vb.add_child(_make_label("Pemanasan seru untuk peserta Kursus Bahasa Jepang Gratis", 12, Color(1, 1, 1, 0.72)))


func _start_game(use_full: bool) -> void:
	_clear_ui()
	mode_full = use_full
	pool = KANA_FULL if use_full else KANA_BEGINNER
	state = State.PLAYING
	time_left = GAME_DURATION
	lives = MAX_LIVES
	score = 0
	combo = 0
	max_combo = 0
	hits = 0
	attempts = 0
	missed_kana.clear()
	bubbles.clear()
	particles.clear()
	float_texts.clear()
	fever_active = false
	_pick_new_target()
	_spawn_wave()


func _pick_new_target() -> void:
	target_item = pool[randi() % pool.size()]


func _spawn_wave() -> void:
	bubbles.clear()
	var vp := get_viewport_rect().size
	var count := 3 if not mode_full else 4
	if combo >= 5:
		count = 4

	var choices: Array = [target_item]
	var safety := 0
	while choices.size() < count and safety < 60:
		safety += 1
		var cand: Dictionary = pool[randi() % pool.size()]
		var dup := false
		for c in choices:
			if c["kana"] == cand["kana"]:
				dup = true
				break
		if not dup:
			choices.append(cand)
	choices.shuffle()

	var add_bomb := randf() < 0.42
	if add_bomb:
		choices.append({"kana": "×", "romaji": "BOMB", "is_bomb": true})
		choices.shuffle()

	var total := choices.size()
	var lane_w := (vp.x - 60.0) / float(total)
	var base_speed := lerpf(115.0, 210.0, clampf(1.0 - (time_left / GAME_DURATION), 0.0, 1.0))
	if fever_active:
		base_speed *= 1.12

	var palette := [WARM_IVORY, Color("#E8F6FF"), Color("#FFF7DC")]
	for i in range(total):
		var item: Dictionary = choices[i]
		var is_bomb: bool = bool(item.get("is_bomb", false))
		var bx := 30.0 + lane_w * (float(i) + 0.5) + randf_range(-10.0, 10.0)
		var by := vp.y + 65.0 + randf_range(0.0, 95.0)
		bubbles.append({
			"pos": Vector2(bx, by),
			"base_x": bx,
			"vel_y": base_speed + randf_range(-12.0, 22.0),
			"radius": 44.0 if is_bomb else 48.0,
			"kana": item["kana"],
			"romaji": item["romaji"],
			"is_bomb": is_bomb,
			"color": DANGER_RED if is_bomb else palette[i % palette.size()],
			"drift_phase": randf_range(0.0, TAU),
			"popped": false
		})
	wave_timer = 0.0


func _spawn_pop_particles(center: Vector2, col: Color) -> void:
	for i in range(14):
		var ang := randf_range(0.0, TAU)
		var spd := randf_range(90.0, 280.0)
		particles.append({
			"pos": center,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"life": 0.45,
			"max_life": 0.45,
			"radius": randf_range(4.0, 10.0),
			"color": col
		})


func _spawn_float_text(center: Vector2, txt: String, col: Color) -> void:
	float_texts.append({
		"pos": center,
		"text": txt,
		"color": col,
		"life": 0.85,
		"max_life": 0.85
	})


func _trigger_shake(amp: float = 8.0, duration: float = 0.22) -> void:
	shake_amp = amp
	shake_time = duration


func _input(event: InputEvent) -> void:
	if state != State.PLAYING:
		return
	var click_pos := Vector2.ZERO
	var clicked := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		click_pos = event.position
		clicked = true
	elif event is InputEventScreenTouch and event.pressed:
		click_pos = event.position
		clicked = true

	if clicked:
		_handle_tap(click_pos)


func _handle_tap(pos: Vector2) -> void:
	for i in range(bubbles.size() - 1, -1, -1):
		var b: Dictionary = bubbles[i]
		if b["popped"]:
			continue
		if pos.distance_to(b["pos"]) <= float(b["radius"]) + 10.0:
			b["popped"] = true
			attempts += 1
			if b["is_bomb"]:
				_on_mistake(b["pos"], "Jebakan!")
			elif b["kana"] == target_item["kana"]:
				_on_correct(b["pos"])
			else:
				_on_mistake(b["pos"], "%s = %s" % [b["kana"], b["romaji"]])
			return


func _on_correct(pos: Vector2) -> void:
	hits += 1
	combo += 1
	if combo > max_combo:
		max_combo = combo
	fever_active = combo >= 5

	var mult := 1
	if combo >= 10:
		mult = 4
	elif combo >= 5:
		mult = 3
	elif combo >= 3:
		mult = 2
	var gained := 10 * mult
	score += gained

	_play_sfx(sfx_pop)
	_spawn_pop_particles(pos, ORBIT_GOLD if fever_active else GLOBAL_BLUE)
	var label_txt := "+%d" % gained
	if fever_active:
		label_txt = "FEVER +%d!" % gained
	elif mult > 1:
		label_txt = "x%d  +%d" % [mult, gained]
	_spawn_float_text(pos + Vector2(0, -16), label_txt, ORBIT_GOLD)

	_pick_new_target()
	_spawn_wave()


func _on_mistake(pos: Vector2, hint_txt: String) -> void:
	lives -= 1
	combo = 0
	fever_active = false
	var tk: String = target_item.get("kana", "")
	var tr: String = target_item.get("romaji", "")
	if tk != "":
		missed_kana[tk] = tr

	_play_sfx(sfx_wrong)
	_trigger_shake(10.0, 0.24)
	_spawn_pop_particles(pos, DANGER_RED)
	_spawn_float_text(pos + Vector2(0, -16), hint_txt, Color("#FFD1D1"))

	if lives <= 0:
		_end_game()
	else:
		_pick_new_target()
		_spawn_wave()


func _end_game() -> void:
	state = State.GAME_OVER
	bubbles.clear()
	_save_high_score()
	_show_game_over_ui()


func _show_game_over_ui() -> void:
	var vb := _create_ui_container()

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _make_style(WARM_IVORY, 22))
	vb.add_child(card)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 10)
	card.add_child(cvb)

	var title_txt := "WAKTU HABIS!" if lives > 0 else "NYAWA HABIS!"
	cvb.add_child(_make_label(title_txt, 14, GLOBAL_BLUE))
	cvb.add_child(_make_label("%d" % score, 52, DEEP_NAVY))

	var acc := int(round((float(hits) / float(max(attempts, 1))) * 100.0))
	var stats := "Rekor: %d  •  Max Combo: %d  •  Akurasi: %d%%" % [high_score, max_combo, acc]
	cvb.add_child(_make_label(stats, 14, Color("#475569")))

	if not missed_kana.is_empty():
		var review_parts: Array = []
		var shown := 0
		for k in missed_kana.keys():
			review_parts.append("%s (%s)" % [k, missed_kana[k]])
			shown += 1
			if shown >= 5:
				break
		var rev_box := PanelContainer.new()
		rev_box.add_theme_stylebox_override("panel", _make_style(Color("#FFF6E0"), 12))
		rev_box.add_child(_make_label("Perlu Diingat: " + "  •  ".join(review_parts), 14, Color("#8A5A00")))
		cvb.add_child(rev_box)

	var cta_btn := _make_button("Lanjut Belajar di Kursus Gratis", ORBIT_GOLD, DEEP_NAVY, 54, 16)
	cta_btn.pressed.connect(func(): OS.shell_open(CTA_URL))
	vb.add_child(cta_btn)

	var share_btn := _make_button("Salin Skor untuk Share", DEEP_NAVY_DARK, WARM_IVORY, 48, 14, ORBIT_GOLD)
	share_btn.pressed.connect(func():
		var txt := "Skorku di Ninja Kana Muda Mendunia: %d poin (Max Combo %d, Akurasi %d%%)! Coba juga: %s" % [score, max_combo, acc, CTA_URL]
		DisplayServer.clipboard_set(txt)
		share_btn.text = "Disalin! Tempel ke WA / IG Story"
	)
	vb.add_child(share_btn)

	var replay_btn := _make_button("Main Lagi", GLOBAL_BLUE, Color.WHITE, 50, 15)
	replay_btn.pressed.connect(func(): _start_game(mode_full))
	vb.add_child(replay_btn)

	var menu_btn := _make_button("Pilih Mode", Color.TRANSPARENT, WARM_IVORY, 42, 13, Color(1, 1, 1, 0.35))
	menu_btn.pressed.connect(_show_title_ui)
	vb.add_child(menu_btn)


func _process(delta: float) -> void:
	var vp := get_viewport_rect().size

	# Animate subtle background stars
	for s in bg_stars:
		s["pos"].y -= float(s["speed"]) * delta
		if s["pos"].y < -10.0:
			s["pos"].y = vp.y + 10.0
			s["pos"].x = randf_range(0.0, vp.x)

	if shake_time > 0.0:
		shake_time = maxf(0.0, shake_time - delta)
		position = Vector2(randf_range(-shake_amp, shake_amp), randf_range(-shake_amp, shake_amp))
	else:
		position = Vector2.ZERO

	# Update particles
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p["pos"] += p["vel"] * delta
		p["vel"] *= 0.94
		p["life"] -= delta
		if p["life"] <= 0.0:
			particles.remove_at(i)

	# Update floating texts
	for i in range(float_texts.size() - 1, -1, -1):
		var ft: Dictionary = float_texts[i]
		ft["pos"].y -= 55.0 * delta
		ft["life"] -= delta
		if ft["life"] <= 0.0:
			float_texts.remove_at(i)

	if state == State.PLAYING:
		time_left -= delta
		wave_timer += delta
		if time_left <= 0.0:
			time_left = 0.0
			_end_game()
			queue_redraw()
			return

		var target_escaped := false
		for b in bubbles:
			if b["popped"]:
				continue
			b["pos"].y -= float(b["vel_y"]) * delta
			b["pos"].x = float(b["base_x"]) + sin(wave_timer * 2.4 + float(b["drift_phase"])) * 14.0
			if not b["is_bomb"] and b["kana"] == target_item["kana"] and b["pos"].y < 175.0:
				target_escaped = true

		if target_escaped:
			_on_mistake(Vector2(vp.x * 0.5, 195.0), "Terlewat! %s = %s" % [target_item["kana"], target_item["romaji"]])

	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	var bg_col := Color("#16397A") if fever_active else DEEP_NAVY
	draw_rect(Rect2(Vector2.ZERO, vp), bg_col)

	# Stars
	for s in bg_stars:
		draw_circle(s["pos"], float(s["r"]), Color(1, 1, 1, float(s["alpha"])))

	# Particles
	for p in particles:
		var a := clampf(float(p["life"]) / float(p["max_life"]), 0.0, 1.0)
		var c: Color = p["color"]
		draw_circle(p["pos"], float(p["radius"]) * a, Color(c.r, c.g, c.b, a))

	if state == State.PLAYING:
		_draw_hud(vp)
		_draw_bubbles()

	# Floating feedback texts
	var font: Font = jp_font if jp_font else ThemeDB.fallback_font
	for ft in float_texts:
		var a := clampf(float(ft["life"]) / float(ft["max_life"]), 0.0, 1.0)
		var c: Color = ft["color"]
		var t_str: String = ft["text"]
		var sz := 24
		var tw := font.get_string_size(t_str, HORIZONTAL_ALIGNMENT_CENTER, -1, sz).x
		draw_string(font, ft["pos"] - Vector2(tw * 0.5, 0), t_str, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(c.r, c.g, c.b, a))


func _draw_hud(vp: Vector2) -> void:
	var font: Font = jp_font if jp_font else ThemeDB.fallback_font

	# Top panel background
	draw_rect(Rect2(0, 0, vp.x, 162), DEEP_NAVY_DARK)
	draw_rect(Rect2(0, 160, vp.x, 3), ORBIT_GOLD if fever_active else GLOBAL_BLUE)

	# Score & Timer & Lives
	draw_string(font, Vector2(24, 38), "SKOR %d" % score, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ORBIT_GOLD)

	var time_str := "%ds" % int(ceil(time_left))
	var tw := font.get_string_size(time_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var t_col := DANGER_RED if time_left <= 10.0 else WARM_IVORY
	draw_string(font, Vector2((vp.x - tw) * 0.5, 38), time_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, t_col)

	var hearts := ""
	for i in range(MAX_LIVES):
		hearts += "♥ " if i < lives else "♡ "
	var hw := font.get_string_size(hearts.strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	draw_string(font, Vector2(vp.x - hw - 24, 38), hearts.strip_edges(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, DANGER_RED)

	# Target label
	var sub_txt := "PECAHKAN HURUF:"
	var stw := font.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(font, Vector2((vp.x - stw) * 0.5, 72), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.72))

	var target_txt: String = target_item.get("romaji", "")
	var target_sz := 58
	var t_w := font.get_string_size(target_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, target_sz).x
	draw_string(font, Vector2((vp.x - t_w) * 0.5, 134), target_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, target_sz, ORBIT_GOLD if fever_active else Color.WHITE)

	if combo >= 2:
		var combo_txt := "COMBO x%d" % combo
		draw_string(font, Vector2(24, 146), combo_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ORBIT_GOLD)

	# Warning line
	draw_line(Vector2(20, 180), Vector2(vp.x - 20, 180), Color(1, 1, 1, 0.14), 2.0)


func _draw_bubbles() -> void:
	var font: Font = jp_font if jp_font else ThemeDB.fallback_font
	for b in bubbles:
		if b["popped"]:
			continue
		var pos: Vector2 = b["pos"]
		var r: float = float(b["radius"])
		var col: Color = b["color"]
		var is_bomb: bool = bool(b["is_bomb"])

		# Soft shadow
		draw_circle(pos + Vector2(0, 6), r, Color(0, 0, 0, 0.25))
		# Outer ring
		draw_circle(pos, r + 3.0, Color("#FF9A9A") if is_bomb else GLOBAL_BLUE)
		# Bubble body
		draw_circle(pos, r, col)
		# Highlight gloss
		draw_circle(pos + Vector2(-r * 0.3, -r * 0.3), r * 0.2, Color(1, 1, 1, 0.35))

		# Character
		var ch: String = b["kana"]
		var fsz := 42 if not is_bomb else 44
		var fg := Color.WHITE if is_bomb else DEEP_NAVY
		var ch_size := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
		var draw_pos := pos + Vector2(-ch_size.x * 0.5, ch_size.y * 0.32)
		draw_string(font, draw_pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, fg)
