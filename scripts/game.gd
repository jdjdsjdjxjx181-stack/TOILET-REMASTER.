extends Node2D

const WORLD_SIZE := Vector2(1440.0, 664.0)
const FIELD_LEFT := 184.0
const FIELD_RIGHT := 1198.0
const FIELD_TOP := 72.0
const FIELD_BOTTOM := 520.0
const MAX_UNITS := 15
const MAX_LEVEL := 3
const TARGET_MODES := ["FIRST", "LAST", "STRONGEST", "WEAKEST"]
const MAP_NAMES := ["ГОРОД", "ПУСТЫНЯ", "ОРБИТА"]
const DIFFICULTY_NAMES := ["ЛЕГКО", "НОРМА", "СЛОЖНО"]

const UNIT_DATA := [
	{"name":"ТВ-КОМАНДИР","short":"ТВ-КОМАНДИР","role":"Точный дальний урон","cost":180,"damage":38.0,"reload":0.92,"range":270.0,"speed":820.0,"splash":0.0,"slow":0.0,"stun":0.0,"support":false,"size":1.0,"ability":"ФОКУС-ЛУЧ","tint":Color(0.55,0.82,1.0),"sprite":"res://assets/units/screen_captain.svg"},
	{"name":"СПИКЕР-МЕХ","short":"СПИКЕР","role":"Массовый урон","cost":230,"damage":25.0,"reload":1.18,"range":218.0,"speed":520.0,"splash":78.0,"slow":0.0,"stun":0.35,"support":false,"size":1.10,"ability":"ЗВУКОВАЯ ВОЛНА","tint":Color(1.0,0.54,0.27),"sprite":"res://assets/units/speaker_brute.svg"},
	{"name":"ХРОНО-РЫЦАРЬ","short":"ХРОНО","role":"Замедление волн","cost":255,"damage":18.0,"reload":1.05,"range":236.0,"speed":620.0,"splash":0.0,"slow":0.48,"stun":0.0,"support":false,"size":1.08,"ability":"СТОП-КАДР","tint":Color(0.54,0.86,1.0),"sprite":"res://assets/units/chrono_knight.svg"},
	{"name":"ДРОН-ИНЖЕНЕР","short":"ИНЖЕНЕР","role":"Ускорение союзников","cost":290,"damage":0.0,"reload":0.0,"range":226.0,"speed":0.0,"splash":0.0,"slow":0.0,"stun":0.0,"support":true,"size":0.98,"ability":"ПЕРЕГРУЗКА","tint":Color(0.45,1.0,0.65),"sprite":"res://assets/units/drone_engineer.svg"}
]

const ENEMY_NAMES := {
	"normal":"ТУАЛЕТ-НАРУШИТЕЛЬ",
	"fast":"ТУАЛЕТ-РЕАКТИВНИК",
	"armored":"БРОНЕ-ТУАЛЕТ",
	"astro":"АСТРО-ТУАЛЕТ",
	"boss":"ТУАЛЕТ-КОЛОСС"
}
const ENEMY_SPRITES := {
	"normal":"res://assets/enemies/toilet_basic.svg",
	"fast":"res://assets/enemies/toilet_rusher.svg",
	"armored":"res://assets/enemies/toilet_armored.svg",
	"astro":"res://assets/enemies/toilet_astro.svg",
	"boss":"res://assets/enemies/toilet_boss.svg"
}

var routes := [
	PackedVector2Array([
		Vector2(185, 338), Vector2(324, 338), Vector2(324, 164),
		Vector2(492, 164), Vector2(492, 430), Vector2(666, 430),
		Vector2(666, 250), Vector2(848, 250), Vector2(848, 477),
		Vector2(1030, 477), Vector2(1030, 310), Vector2(1185, 310)
	]),
	PackedVector2Array([
		Vector2(185, 463), Vector2(312, 463), Vector2(312, 167),
		Vector2(475, 167), Vector2(475, 492), Vector2(646, 492),
		Vector2(646, 190), Vector2(827, 190), Vector2(827, 426),
		Vector2(1002, 426), Vector2(1002, 265), Vector2(1185, 265)
	]),
	PackedVector2Array([
		Vector2(185, 245), Vector2(342, 245), Vector2(342, 468),
		Vector2(520, 468), Vector2(520, 157), Vector2(704, 157),
		Vector2(704, 418), Vector2(886, 418), Vector2(886, 256),
		Vector2(1050, 256), Vector2(1050, 476), Vector2(1185, 476)
	])
]

var path_points := PackedVector2Array()
var map_index := 0
var difficulty_index := 1
var enemies: Array[Dictionary] = []
var towers: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var unit_textures: Array[Texture2D] = []
var enemy_textures: Dictionary = {}
var map_textures: Array = []
var music_player: AudioStreamPlayer
var sfx_player: AudioStreamPlayer
var music_tracks: Array = []
var boss_music: AudioStreamOggVorbis
var boss_music_2: AudioStreamOggVorbis
var boss_music_3: AudioStreamOggVorbis
var sfx_streams: Dictionary = {}
var next_enemy_id := 1
var gold := 620
var lives := 22
var wave_number := 0
var spawn_left := 0
var spawn_timer := 0.0
var wave_total := 0
var wave_resolved := 0
var lives_at_wave_start := 22
var boss_pending := false
var boss_spawned := false
var wave_active := false
var wave_complete := false
var game_over := false
var campaign_won := false
var paused := false
var game_speed := 1.0
var animation_time := 0.0
var placing_type := -1
var selected_tower_index := -1
var selected_enemy_id := -1
var kill_streak := 0
var streak_timer := 0.0
var global_overdrive_timer := 0.0
var status_message := "Собери отряд, размести бойцов на площадках и начни волну."
var last_pointer := Vector2.ZERO

var cash_label: Label
var base_label: Label
var wave_label: Label
var enemy_label: Label
var progress_bar: ProgressBar
var status_label: Label
var detail_title: Label
var detail_role: Label
var detail_info: Label
var detail_portrait: TextureRect
var upgrade_button: Button
var ability_button: Button
var target_button: Button
var sell_button: Button
var wave_button: Button
var speed_button: Button
var pause_button: Button
var boss_label: Label
var boss_bar: ProgressBar
var map_buttons: Array[Button] = []
var difficulty_buttons: Array[Button] = []
var unit_buttons: Array[Button] = []
var combo_label: Label


func _ready() -> void:
	path_points = routes[map_index]
	_load_resources()
	_build_interface()
	_apply_difficulty(1, false)
	_update_all_ui()
	_set_status(status_message)
	_set_music_for_map()
	queue_redraw()


func _load_resources() -> void:
	for unit in UNIT_DATA:
		unit_textures.append(load(str(unit["sprite"])) as Texture2D)
	for key in ENEMY_SPRITES.keys():
		enemy_textures[key] = load(str(ENEMY_SPRITES[key])) as Texture2D
	var map_paths := [
		"res://assets/maps/city_arena.png",
		"res://assets/maps/desert_arena.png",
		"res://assets/maps/orbital_arena.png"
	]
	for path in map_paths:
		map_textures.append(load(path) as Texture2D if ResourceLoader.exists(path) else null)
	music_player = AudioStreamPlayer.new()
	music_player.volume_db = -17.0
	add_child(music_player)
	sfx_player = AudioStreamPlayer.new()
	sfx_player.volume_db = -9.0
	add_child(sfx_player)
	var music_paths := [
		"res://assets/audio/city_synthwave.ogg",
		"res://assets/audio/desert_pulse.ogg",
		"res://assets/audio/orbital_ambient.ogg"
	]
	for path in music_paths:
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStreamOggVorbis
			if stream != null:
				stream.loop = true
			music_tracks.append(stream)
		else:
			music_tracks.append(null)
	if ResourceLoader.exists("res://assets/audio/boss_theme.ogg"):
		boss_music = load("res://assets/audio/boss_theme.ogg") as AudioStreamOggVorbis
		if boss_music != null:
			boss_music.loop = true
	if ResourceLoader.exists("res://assets/audio/boss_theme_2.ogg"):
		boss_music_2 = load("res://assets/audio/boss_theme_2.ogg") as AudioStreamOggVorbis
		if boss_music_2 != null:
			boss_music_2.loop = true
	if ResourceLoader.exists("res://assets/audio/boss_theme_3.ogg"):
		boss_music_3 = load("res://assets/audio/boss_theme_3.ogg") as AudioStreamOggVorbis
		if boss_music_3 != null:
			boss_music_3.loop = true
	for key in ["ui_click", "unit_upgrade", "enemy_spawn", "enemy_stun", "boss_entrance", "credit_pickup", "wave_clear", "base_alert"]:
		var path := "res://assets/audio/%s.ogg" % key
		if ResourceLoader.exists(path):
			sfx_streams[key] = load(path)


func _set_music_for_map(use_boss_theme: bool = false) -> void:
	if not is_instance_valid(music_player):
		return
	var stream: AudioStreamOggVorbis = null
	if use_boss_theme:
		if wave_number >= 15 and boss_music_3 != null:
			stream = boss_music_3
		elif wave_number >= 10 and boss_music_2 != null:
			stream = boss_music_2
		else:
			stream = boss_music
	else:
		if map_index < music_tracks.size():
			stream = music_tracks[map_index]
	if stream == null:
		return
	if music_player.stream == stream and music_player.playing:
		return
	music_player.stream = stream
	music_player.play()


func _play_sfx(key: String) -> void:
	if not is_instance_valid(sfx_player):
		return
	var stream = sfx_streams.get(key)
	if stream != null:
		sfx_player.stream = stream
		sfx_player.play()


func _process(delta: float) -> void:
	animation_time += delta
	if streak_timer > 0.0:
		streak_timer = maxf(0.0, streak_timer - delta)
		if streak_timer <= 0.0:
			kill_streak = 0
	global_overdrive_timer = maxf(0.0, global_overdrive_timer - delta)
	if not paused and not game_over and not campaign_won:
		var step := delta * game_speed
		if wave_active:
			spawn_timer -= step
			if spawn_left > 0 and spawn_timer <= 0.0:
				_spawn_enemy()
				spawn_left -= 1
				spawn_timer = maxf(0.38, 0.98 - float(wave_number) * 0.026)
			if spawn_left <= 0 and boss_pending and not boss_spawned:
				_spawn_boss()
				boss_spawned = true
			if spawn_left <= 0 and (not boss_pending or boss_spawned) and enemies.is_empty():
				_finish_wave()
		_update_enemies(step)
		_update_towers(step)
		_update_projectiles(step)
	_update_all_ui()
	queue_redraw()


func _build_interface() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.clip_contents = true
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var top := PanelContainer.new()
	top.position = Vector2(12, 8)
	top.size = Vector2(1416, 54)
	top.add_theme_stylebox_override("panel", _panel_style(Color(0.025,0.040,0.086,0.97), Color(0.17,0.55,0.86), 15))
	root.add_child(top)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 9)
	top.add_child(top_row)

	var title := Label.new()
	title.text = "TOILET REMASTER"
	title.custom_minimum_size = Vector2(190, 0)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.48,0.86,1.0))
	top_row.add_child(title)

	cash_label = _top_stat_label(130, Color(0.70,1.0,0.68))
	top_row.add_child(cash_label)
	base_label = _top_stat_label(124, Color(1.0,0.58,0.68))
	top_row.add_child(base_label)
	wave_label = _top_stat_label(124, Color(0.72,0.84,1.0))
	top_row.add_child(wave_label)

	progress_bar = ProgressBar.new()
	progress_bar.custom_minimum_size = Vector2(160, 16)
	progress_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress_bar.show_percentage = false
	progress_bar.add_theme_stylebox_override("background", _bar_style(Color(0.08,0.12,0.20)))
	progress_bar.add_theme_stylebox_override("fill", _bar_style(Color(0.24,0.70,0.98)))
	top_row.add_child(progress_bar)

	enemy_label = _top_stat_label(112, Color(0.84,0.91,1.0))
	top_row.add_child(enemy_label)
	combo_label = _top_stat_label(92, Color(1.0,0.78,0.42))
	top_row.add_child(combo_label)

	wave_button = _make_button("НАЧАТЬ ИГРУ", Vector2(164, 40), Color(0.42, 0.19, 0.72))
	wave_button.add_theme_font_size_override("font_size", 14)
	wave_button.pressed.connect(_on_wave_pressed)
	top_row.add_child(wave_button)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)

	speed_button = _make_button("×1", Vector2(58, 38), Color(0.18,0.37,0.60))
	speed_button.pressed.connect(_on_speed_pressed)
	top_row.add_child(speed_button)
	pause_button = _make_button("Ⅱ", Vector2(54, 38), Color(0.34,0.27,0.58))
	pause_button.pressed.connect(_on_pause_pressed)
	top_row.add_child(pause_button)
	var reset_button := _make_button("↻", Vector2(48, 38), Color(0.47,0.22,0.34))
	reset_button.pressed.connect(_on_reset_pressed)
	top_row.add_child(reset_button)

	_build_left_panel(root)
	_build_detail_panel(root)
	_build_hotbar(root)

	status_label = Label.new()
	status_label.position = Vector2(186, 523)
	status_label.size = Vector2(1008, 20)
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 13)
	status_label.add_theme_color_override("font_color", Color(0.92,0.96,1.0))
	status_label.add_theme_color_override("font_shadow_color", Color(0.01,0.02,0.05,0.9))
	status_label.add_theme_constant_override("shadow_offset_x", 1)
	status_label.add_theme_constant_override("shadow_offset_y", 1)
	root.add_child(status_label)


func _top_stat_label(width: float, color: Color) -> Label:
	var label := Label.new()
	label.custom_minimum_size = Vector2(width, 0)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", color)
	return label


func _build_left_panel(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 72)
	panel.size = Vector2(162, 450)
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.025,0.043,0.095,0.96), Color(0.12,0.43,0.68), 15))
	root.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	panel.add_child(column)

	column.add_child(_section_label("КАРТА"))
	var map_titles := ["ГОРОД", "ПУСТЫНЯ", "ОРБИТА"]
	var map_colors := [Color(0.10,0.39,0.62), Color(0.54,0.34,0.19), Color(0.29,0.25,0.61)]
	for i in range(3):
		var button := _make_button(map_titles[i], Vector2(138, 32), map_colors[i])
		button.toggle_mode = true
		button.pressed.connect(_on_map_pressed.bind(i))
		column.add_child(button)
		map_buttons.append(button)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0,2)
	divider.color = Color(0.21,0.49,0.72,0.7)
	column.add_child(divider)

	column.add_child(_section_label("СЛОЖНОСТЬ"))
	var diff_names := ["ЛЕГКО", "НОРМА", "СЛОЖНО"]
	var diff_colors := [Color(0.12,0.43,0.31), Color(0.16,0.34,0.57), Color(0.50,0.19,0.31)]
	for i in range(3):
		var button := _make_button(diff_names[i], Vector2(138, 31), diff_colors[i])
		button.toggle_mode = true
		button.pressed.connect(_on_difficulty_pressed.bind(i))
		column.add_child(button)
		difficulty_buttons.append(button)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)

	boss_label = Label.new()
	boss_label.text = "БОССЫ: 5 / 10 / 15"
	boss_label.add_theme_font_size_override("font_size", 12)
	boss_label.add_theme_color_override("font_color", Color(1.0,0.70,0.76))
	column.add_child(boss_label)
	boss_bar = ProgressBar.new()
	boss_bar.custom_minimum_size = Vector2(136, 13)
	boss_bar.show_percentage = false
	boss_bar.visible = false
	boss_bar.add_theme_stylebox_override("background", _bar_style(Color(0.14,0.06,0.10)))
	boss_bar.add_theme_stylebox_override("fill", _bar_style(Color(0.94,0.19,0.38)))
	column.add_child(boss_bar)

	var hint := Label.new()
	hint.text = "УРОВЕНЬ 15
Собери отряд и переживи три босса."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.61,0.76,0.90))
	column.add_child(hint)


func _build_detail_panel(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(1204, 72)
	panel.size = Vector2(224, 450)
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.025,0.043,0.095,0.98), Color(0.22,0.55,0.84), 15))
	root.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)

	detail_title = Label.new()
	detail_title.text = "ШТАБ ОТРЯДА"
	detail_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail_title.add_theme_font_size_override("font_size", 16)
	detail_title.add_theme_color_override("font_color", Color(0.56,0.90,1.0))
	column.add_child(detail_title)

	detail_portrait = TextureRect.new()
	detail_portrait.custom_minimum_size = Vector2(0, 118)
	detail_portrait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_portrait.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	detail_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(detail_portrait)

	detail_role = Label.new()
	detail_role.text = "ВЫБЕРИ БОЙЦА"
	detail_role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail_role.add_theme_font_size_override("font_size", 11)
	detail_role.add_theme_color_override("font_color", Color(0.70,0.80,0.94))
	column.add_child(detail_role)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0,2)
	divider.color = Color(0.20,0.51,0.77,0.8)
	column.add_child(divider)

	detail_info = Label.new()
	detail_info.custom_minimum_size = Vector2(0, 91)
	detail_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_info.add_theme_font_size_override("font_size", 11)
	detail_info.add_theme_color_override("font_color", Color(0.92,0.96,1.0))
	column.add_child(detail_info)

	upgrade_button = _make_button("УЛУЧШИТЬ", Vector2(196, 33), Color(0.11,0.48,0.35))
	upgrade_button.pressed.connect(_on_upgrade_pressed)
	column.add_child(upgrade_button)
	ability_button = _make_button("СПОСОБНОСТЬ", Vector2(196, 33), Color(0.34,0.24,0.60))
	ability_button.pressed.connect(_on_ability_pressed)
	column.add_child(ability_button)
	target_button = _make_button("ЦЕЛЬ: FIRST", Vector2(196, 32), Color(0.17,0.36,0.57))
	target_button.pressed.connect(_on_target_pressed)
	column.add_child(target_button)
	sell_button = _make_button("ПРОДАТЬ", Vector2(196, 33), Color(0.48,0.20,0.31))
	sell_button.pressed.connect(_on_sell_pressed)
	column.add_child(sell_button)


func _build_hotbar(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(184, 548)
	panel.size = Vector2(1014, 104)
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.025,0.043,0.095,0.98), Color(0.15,0.51,0.78), 15))
	root.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	panel.add_child(row)

	var accents := [
		Color(0.12,0.43,0.78),
		Color(0.83,0.34,0.14),
		Color(0.42,0.34,0.72),
		Color(0.15,0.52,0.39)
	]
	for i in range(UNIT_DATA.size()):
		var unit: Dictionary = UNIT_DATA[i]
		var button := Button.new()
		button.custom_minimum_size = Vector2(243, 84)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		button.text = ""
		button.toggle_mode = true
		button.add_theme_stylebox_override("normal", _card_style(accents[i], false))
		button.add_theme_stylebox_override("hover", _card_style(accents[i], true))
		button.add_theme_stylebox_override("pressed", _card_style(accents[i].lightened(0.12), true))
		button.add_theme_stylebox_override("focus", _card_style(accents[i], true))
		var content := HBoxContainer.new()
		content.add_theme_constant_override("separation", 8)
		content.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(content)

		var portrait := TextureRect.new()
		portrait.custom_minimum_size = Vector2(68, 76)
		portrait.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.texture = unit_textures[i]
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(portrait)

		var labels := VBoxContainer.new()
		labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		labels.alignment = BoxContainer.ALIGNMENT_CENTER
		labels.add_theme_constant_override("separation", 3)
		labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(labels)

		var name_label := Label.new()
		name_label.text = str(unit["short"])
		name_label.add_theme_font_size_override("font_size", 12)
		name_label.add_theme_color_override("font_color", Color(0.96,0.98,1.0))
		labels.add_child(name_label)

		var price_label := Label.new()
		price_label.text = "◆ %d" % int(unit["cost"])
		price_label.add_theme_font_size_override("font_size", 14)
		price_label.add_theme_color_override("font_color", Color(0.76,1.0,0.70))
		labels.add_child(price_label)

		var role_label := Label.new()
		role_label.text = "ПОДДЕРЖКА" if bool(unit["support"]) else "DPS %.1f" % (float(unit["damage"])/maxf(float(unit["reload"]),0.01))
		role_label.add_theme_font_size_override("font_size", 10)
		role_label.add_theme_color_override("font_color", Color(0.67,0.81,0.95))
		labels.add_child(role_label)

		button.pressed.connect(_on_unit_card_pressed.bind(i))
		row.add_child(button)
		unit_buttons.append(button)


func _section_label(value: String) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(0.66,0.86,1.0))
	return label


func _panel_style(fill: Color, outline: Color, radius: int = 14) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	style.shadow_color = Color(0.0,0.01,0.04,0.55)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0,2)
	return style


func _bar_style(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(7)
	return style


func _card_style(accent: Color, highlighted: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045,0.075,0.14,0.97) if not highlighted else Color(0.075,0.13,0.22,0.99)
	style.border_color = accent.lightened(0.25) if highlighted else accent
	style.set_border_width_all(2 if not highlighted else 3)
	style.set_corner_radius_all(13)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	style.shadow_color = Color(0,0,0,0.35)
	style.shadow_size = 3 if not highlighted else 5
	style.shadow_offset = Vector2(0,2)
	return style


func _make_button(text_value: String, minimum_size: Vector2, fill: Color) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = minimum_size
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 12)
	button.add_theme_color_override("font_color", Color(0.97,0.98,1.0))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color(0.84,0.94,1.0))
	var normal := StyleBoxFlat.new()
	normal.bg_color = fill.darkened(0.22)
	normal.border_color = fill.lightened(0.32)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 4
	normal.content_margin_right = 4
	normal.content_margin_top = 3
	normal.content_margin_bottom = 3
	normal.shadow_color = Color(0.0,0.01,0.04,0.45)
	normal.shadow_size = 3
	normal.shadow_offset = Vector2(0,2)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill.darkened(0.02)
	hover.border_color = fill.lightened(0.62)
	hover.set_border_width_all(3)
	hover.shadow_size = 4
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = fill.darkened(0.34)
	pressed.shadow_size = 1
	pressed.shadow_offset = Vector2(0,1)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.07,0.09,0.14,0.9)
	disabled.border_color = Color(0.17,0.24,0.34,0.8)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", hover)
	button.pressed.connect(_on_generic_button_click)
	return button




func _on_generic_button_click() -> void:
	_play_sfx("ui_click")

func _on_map_pressed(index: int) -> void:
	if wave_number > 0 or wave_active:
		_set_status("Карту можно сменить только до первой волны. Нажми сброс матча.")
		return
	map_index = clampi(index,0,2)
	path_points = routes[map_index]
	_reset_match(false)
	_set_music_for_map()
	_set_status("Карта «%s» выбрана. Размести отряд." % MAP_NAMES[map_index])
	queue_redraw()


func _on_difficulty_pressed(index: int) -> void:
	if wave_number > 0 or wave_active:
		_set_status("Сложность фиксируется после первой волны. Сбрось матч, чтобы изменить её.")
		return
	_apply_difficulty(index, true)


func _apply_difficulty(index: int, show_message: bool) -> void:
	difficulty_index = clampi(index,0,2)
	var starting_gold := [760,620,520]
	var starting_lives := [30,22,16]
	gold = starting_gold[difficulty_index]
	lives = starting_lives[difficulty_index]
	for i in range(difficulty_buttons.size()):
		difficulty_buttons[i].button_pressed = i == difficulty_index
		difficulty_buttons[i].disabled = wave_number > 0 or wave_active
	_update_hud()
	if show_message:
		_set_status("Сложность %s: %d кредитов и %d HP базы." % [DIFFICULTY_NAMES[difficulty_index],gold,lives])


func _on_unit_card_pressed(index: int) -> void:
	if game_over or campaign_won:
		return
	if towers.size() >= MAX_UNITS:
		_set_status("Лимит отряда — %d бойцов." % MAX_UNITS)
		return
	placing_type = index if placing_type != index else -1
	for i in range(unit_buttons.size()):
		unit_buttons[i].button_pressed = i == placing_type
	selected_tower_index = -1
	selected_enemy_id = -1
	if placing_type >= 0:
		var unit: Dictionary = UNIT_DATA[placing_type]
		if gold < int(unit["cost"]):
			_set_status("Не хватает кредитов для %s. Стоимость: %d." % [unit["name"],int(unit["cost"])])
		else:
			_set_status("Выбран %s. Коснись площадки рядом с дорогой." % unit["name"])
	else:
		_set_status("Размещение отменено.")
	_update_detail_panel()
	queue_redraw()


func _on_wave_pressed() -> void:
	if game_over or campaign_won or wave_active or wave_number >= 15:
		return
	wave_number += 1
	wave_active = true
	wave_complete = false
	spawn_left = 6 + wave_number * 2
	boss_pending = wave_number == 5 or wave_number == 10 or wave_number == 15
	boss_spawned = false
	wave_total = spawn_left + (1 if boss_pending else 0)
	wave_resolved = 0
	lives_at_wave_start = lives
	spawn_timer = 0.1
	wave_button.disabled = true
	wave_button.text = "ВОЛНА %d" % wave_number
	for button in difficulty_buttons:
		button.disabled = true
	for button in map_buttons:
		button.disabled = true
	placing_type = -1
	_set_hotbar_selection()
	_set_status("ВОЛНА %d/15: держи оборону. Босс появится на контрольных волнах." % wave_number)


func _on_speed_pressed() -> void:
	game_speed = 2.0 if is_equal_approx(game_speed,1.0) else 1.0
	speed_button.text = "×2" if game_speed > 1.0 else "×1"
	_set_status("Скорость матча: ×%d." % int(game_speed))


func _on_pause_pressed() -> void:
	paused = not paused
	pause_button.text = "▶" if paused else "Ⅱ"
	_set_status("Матч на паузе." if paused else "Матч продолжается.")


func _on_reset_pressed() -> void:
	_reset_match(true)


func _reset_match(show_message: bool) -> void:
	enemies.clear()
	towers.clear()
	projectiles.clear()
	next_enemy_id = 1
	wave_number = 0
	spawn_left = 0
	spawn_timer = 0.0
	wave_total = 0
	wave_resolved = 0
	boss_pending = false
	boss_spawned = false
	wave_active = false
	wave_complete = false
	game_over = false
	campaign_won = false
	paused = false
	game_speed = 1.0
	placing_type = -1
	selected_tower_index = -1
	selected_enemy_id = -1
	kill_streak = 0
	streak_timer = 0.0
	global_overdrive_timer = 0.0
	wave_button.disabled = false
	wave_button.text = "НАЧАТЬ ИГРУ"
	speed_button.text = "×1"
	pause_button.text = "Ⅱ"
	for button in map_buttons:
		button.disabled = false
	for button in difficulty_buttons:
		button.disabled = false
	_set_hotbar_selection()
	_apply_difficulty(difficulty_index,false)
	if show_message:
		_set_music_for_map()
	_set_status("Матч перезапущен. Подготовь оборону.")
	_update_all_ui()
	queue_redraw()


func _set_hotbar_selection() -> void:
	for i in range(unit_buttons.size()):
		unit_buttons[i].button_pressed = i == placing_type


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		last_pointer = event.position
		_handle_field_tap(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		last_pointer = event.position
		_handle_field_tap(event.position)


func _handle_field_tap(point: Vector2) -> void:
	if point.x < FIELD_LEFT or point.x > FIELD_RIGHT or point.y < FIELD_TOP or point.y > FIELD_BOTTOM:
		return
	if placing_type >= 0:
		_try_place_unit(point)
	else:
		_try_select_field_object(point)


func _try_place_unit(point: Vector2) -> void:
	if placing_type < 0:
		return
	var unit: Dictionary = UNIT_DATA[placing_type]
	var cost := int(unit["cost"])
	if _distance_to_path(point) < 56.0:
		_set_status("Оставь маршрут свободным — размести бойца на площадке рядом.")
		return
	for tower in towers:
		if Vector2(tower["pos"]).distance_to(point) < 62.0:
			_set_status("Площадка слишком близко к другому бойцу.")
			return
	if towers.size() >= MAX_UNITS:
		_set_status("Лимит отряда достигнут.")
		return
	if gold < cost:
		_set_status("Не хватает %d кредитов." % (cost-gold))
		return
	gold -= cost
	towers.append({"pos":point,"type":placing_type,"level":1,"cooldown":0.25,"priority":"FIRST","invested":cost,"angle":-PI/2.0,"ability_cd":0.0})
	selected_tower_index = towers.size()-1
	selected_enemy_id = -1
	placing_type = -1
	_set_hotbar_selection()
	_set_status("%s вступил в отряд. Коснись бойца для прокачки и навыка." % unit["name"])
	_update_all_ui()
	queue_redraw()


func _try_select_field_object(point: Vector2) -> void:
	for i in range(towers.size()-1,-1,-1):
		if Vector2(towers[i]["pos"]).distance_to(point) < 44.0:
			selected_tower_index = i
			selected_enemy_id = -1
			_set_status("%s выбран." % UNIT_DATA[int(towers[i]["type"])]["name"])
			_update_detail_panel()
			return
	for enemy in enemies:
		var radius := 72.0 if enemy["kind"] == "boss" else 42.0
		if Vector2(enemy["pos"]).distance_to(point) < radius:
			selected_tower_index = -1
			selected_enemy_id = int(enemy["id"])
			_set_status("Противник выбран. Его параметры показаны справа.")
			_update_detail_panel()
			return
	selected_tower_index = -1
	selected_enemy_id = -1
	_update_detail_panel()


func _distance_to_path(point: Vector2) -> float:
	var best := INF
	for i in range(path_points.size()-1):
		var a: Vector2 = path_points[i]
		var b: Vector2 = path_points[i+1]
		var segment := b-a
		var t := clampf((point-a).dot(segment)/maxf(segment.length_squared(),0.001),0.0,1.0)
		best = minf(best,point.distance_to(a+segment*t))
	return best


func _wave_health_multiplier() -> float:
	var difficulty := [0.76,1.0,1.42]
	return difficulty[difficulty_index]*(1.0+float(wave_number-1)*0.17)


func _spawn_enemy() -> void:
	var kind := "normal"
	if wave_number >= 3 and next_enemy_id%5 == 0:
		kind = "fast"
	elif wave_number >= 4 and next_enemy_id%4 == 0:
		kind = "armored"
	elif wave_number >= 7 and next_enemy_id%7 == 0:
		kind = "astro"
	var hp_scale := _wave_health_multiplier()
	var enemy_hp := (48.0+float(wave_number)*20.0)*hp_scale
	var enemy_speed := 70.0+float(wave_number)*2.5
	var reward := 12+wave_number*2
	if kind == "fast":
		enemy_hp *= 0.58
		enemy_speed *= 1.58
		reward += 5
	elif kind == "armored":
		enemy_hp *= 2.20
		enemy_speed *= 0.70
		reward += 10
	elif kind == "astro":
		enemy_hp *= 1.40
		enemy_speed *= 1.26
		reward += 15
	enemies.append({"id":next_enemy_id,"kind":kind,"pos":path_points[0],"segment":0,"progress":0.0,"hp":enemy_hp,"max_hp":enemy_hp,"speed":enemy_speed,"reward":reward,"slow_timer":0.0,"slow_factor":1.0,"stun_timer":0.0})
	next_enemy_id += 1


func _spawn_boss() -> void:
	var hp := 1900.0*_wave_health_multiplier()*(1.0+float(wave_number/5)*0.38)
	enemies.append({"id":next_enemy_id,"kind":"boss","pos":path_points[0],"segment":0,"progress":0.0,"hp":hp,"max_hp":hp,"speed":38.0+float(wave_number)*0.9,"reward":240+wave_number*16,"slow_timer":0.0,"slow_factor":1.0,"stun_timer":0.0})
	next_enemy_id += 1
	_set_music_for_map(true)
	_play_sfx("boss_entrance")
	_set_status("БОСС НА ЛИНИИ! Переключи сильных бойцов на самую опасную цель.")


func _update_enemies(step: float) -> void:
	for i in range(enemies.size()-1,-1,-1):
		var enemy: Dictionary = enemies[i]
		if float(enemy["slow_timer"]) > 0.0:
			enemy["slow_timer"] = maxf(0.0,float(enemy["slow_timer"])-step)
			if float(enemy["slow_timer"]) <= 0.0:
				enemy["slow_factor"] = 1.0
		if float(enemy["stun_timer"]) > 0.0:
			enemy["stun_timer"] = maxf(0.0,float(enemy["stun_timer"])-step)
			enemies[i] = enemy
			continue
		var movement_left := float(enemy["speed"])*float(enemy["slow_factor"])*step
		var moved := movement_left
		var escaped := false
		while movement_left > 0.0:
			var segment_index := int(enemy["segment"])
			if segment_index >= path_points.size()-1:
				escaped = true
				break
			var current_pos: Vector2 = enemy["pos"]
			var destination: Vector2 = path_points[segment_index+1]
			var direction := destination-current_pos
			var distance := direction.length()
			if distance <= movement_left:
				enemy["pos"] = destination
				enemy["segment"] = segment_index+1
				movement_left -= distance
			else:
				enemy["pos"] = current_pos+direction.normalized()*movement_left
				movement_left = 0.0
		enemy["progress"] = float(enemy["progress"])+moved-movement_left
		if escaped or int(enemy["segment"]) >= path_points.size()-1:
			enemies.remove_at(i)
			lives -= 1
			wave_resolved += 1
			if selected_enemy_id == int(enemy["id"]):
				selected_enemy_id = -1
			if lives <= 0:
				lives = 0
				game_over = true
				wave_active = false
				wave_button.disabled = true
				wave_button.text = "ПОРАЖЕНИЕ"
				_play_sfx("base_alert")
				_set_status("Ядро базы потеряно. Перезапусти матч и измени состав отряда.")
		else:
			enemies[i] = enemy


func _tower_stat(tower: Dictionary, key: String) -> float:
	var unit: Dictionary = UNIT_DATA[int(tower["type"])]
	var level := int(tower["level"])
	match key:
		"damage":
			return float(unit["damage"])*pow(1.62,float(level-1))
		"reload":
			return maxf(0.14,float(unit["reload"])*pow(0.90,float(level-1)))
		"range":
			return float(unit["range"])+float(level-1)*18.0
		"splash":
			return float(unit["splash"])+float(level-1)*10.0
		"slow":
			return minf(0.72,float(unit["slow"])+float(level-1)*0.08)
		"stun":
			return float(unit["stun"])+float(level-1)*0.12
	return 0.0


func _is_supported(tower_index: int) -> bool:
	if tower_index < 0 or tower_index >= towers.size():
		return false
	var position: Vector2 = towers[tower_index]["pos"]
	for i in range(towers.size()):
		if i == tower_index:
			continue
		var other: Dictionary = towers[i]
		if int(other["type"]) == 3 and position.distance_to(Vector2(other["pos"])) <= _tower_stat(other,"range"):
			return true
	return false


func _effective_reload(tower_index: int) -> float:
	var tower: Dictionary = towers[tower_index]
	var reload := _tower_stat(tower,"reload")
	if _is_supported(tower_index):
		reload *= 0.78
	if global_overdrive_timer > 0.0:
		reload *= 0.64
	return maxf(0.12,reload)


func _choose_target(tower: Dictionary) -> Dictionary:
	var tower_pos: Vector2 = tower["pos"]
	var radius := _tower_stat(tower,"range")
	var chosen: Dictionary = {}
	for enemy in enemies:
		if tower_pos.distance_to(Vector2(enemy["pos"])) > radius:
			continue
		if chosen.is_empty():
			chosen = enemy
			continue
		match str(tower["priority"]):
			"FIRST":
				if float(enemy["progress"]) > float(chosen["progress"]):
					chosen = enemy
			"LAST":
				if float(enemy["progress"]) < float(chosen["progress"]):
					chosen = enemy
			"STRONGEST":
				if float(enemy["hp"]) > float(chosen["hp"]):
					chosen = enemy
			"WEAKEST":
				if float(enemy["hp"]) < float(chosen["hp"]):
					chosen = enemy
	return chosen


func _update_towers(step: float) -> void:
	for i in range(towers.size()):
		var tower: Dictionary = towers[i]
		tower["ability_cd"] = maxf(0.0,float(tower["ability_cd"])-step)
		if bool(UNIT_DATA[int(tower["type"])]["support"]):
			towers[i] = tower
			continue
		tower["cooldown"] = maxf(0.0,float(tower["cooldown"])-step)
		var target := _choose_target(tower)
		if not target.is_empty():
			var target_pos: Vector2 = target["pos"]
			var direction := target_pos-Vector2(tower["pos"])
			tower["angle"] = direction.angle()
			if float(tower["cooldown"]) <= 0.0:
				var unit: Dictionary = UNIT_DATA[int(tower["type"])]
				projectiles.append({"pos":Vector2(tower["pos"])+direction.normalized()*20.0,"target_id":int(target["id"]),"speed":float(unit["speed"]),"damage":_tower_stat(tower,"damage"),"splash":_tower_stat(tower,"splash"),"slow":_tower_stat(tower,"slow"),"stun":_tower_stat(tower,"stun"),"color":unit["tint"],"kind":int(tower["type"])})
				tower["cooldown"] = _effective_reload(i)
		towers[i] = tower


func _find_enemy_index(enemy_id: int) -> int:
	for i in range(enemies.size()):
		if int(enemies[i]["id"]) == enemy_id:
			return i
	return -1


func _record_kill() -> void:
	if streak_timer <= 0.0:
		kill_streak = 0
	kill_streak += 1
	streak_timer = 3.0
	gold += maxi(0,kill_streak-2)


func _damage_enemy(index: int, amount: float, slow: float, stun: float) -> void:
	if index < 0 or index >= enemies.size():
		return
	var enemy: Dictionary = enemies[index]
	var final_damage := amount * (0.78 if enemy["kind"] == "armored" else 1.0)
	enemy["hp"] = float(enemy["hp"])-final_damage
	if slow > 0.0:
		enemy["slow_timer"] = 1.7
		enemy["slow_factor"] = 1.0-slow
	if stun > 0.0:
		enemy["stun_timer"] = maxf(float(enemy["stun_timer"]),stun)
	if float(enemy["hp"]) <= 0.0:
		gold += int(enemy["reward"])
		wave_resolved += 1
		_record_kill()
		if selected_enemy_id == int(enemy["id"]):
			selected_enemy_id = -1
		enemies.remove_at(index)
	else:
		enemies[index] = enemy


func _update_projectiles(step: float) -> void:
	for i in range(projectiles.size()-1,-1,-1):
		var projectile: Dictionary = projectiles[i]
		var target_index := _find_enemy_index(int(projectile["target_id"]))
		if target_index < 0:
			projectiles.remove_at(i)
			continue
		var target_pos: Vector2 = enemies[target_index]["pos"]
		var position: Vector2 = projectile["pos"]
		var direction := target_pos-position
		var travel := float(projectile["speed"])*step
		if direction.length() <= travel+8.0:
			var splash := float(projectile["splash"])
			var damage := float(projectile["damage"])
			var slow := float(projectile["slow"])
			var stun := float(projectile["stun"])
			if splash > 0.0:
				for e in range(enemies.size()-1,-1,-1):
					if Vector2(enemies[e]["pos"]).distance_to(target_pos) <= splash:
						_damage_enemy(e,damage,slow,stun)
			else:
				_damage_enemy(target_index,damage,slow,stun)
			projectiles.remove_at(i)
		else:
			projectile["pos"] = position+direction.normalized()*travel
			projectiles[i] = projectile


func _finish_wave() -> void:
	wave_active = false
	wave_complete = true
	_set_music_for_map()
	_play_sfx("wave_clear")
	var bonus := 60+wave_number*20
	var perfect_bonus := 50 if lives == lives_at_wave_start else 0
	gold += bonus+perfect_bonus
	if wave_number >= 15:
		campaign_won = true
		wave_button.disabled = true
		wave_button.text = "ПОБЕДА"
		_set_status("КАМПАНИЯ ПРОЙДЕНА! Последний босс повержен. Награда: %d кредитов." % (bonus+perfect_bonus))
	else:
		wave_button.disabled = false
		wave_button.text = "СЛЕДУЮЩАЯ ВОЛНА"
		var extra := " · БЕЗ ПОТЕРЬ +%d" % perfect_bonus if perfect_bonus > 0 else ""
		_set_status("Волна %d отбита! Бонус: %d%s." % [wave_number,bonus,extra])


func _on_upgrade_pressed() -> void:
	if selected_tower_index < 0 or selected_tower_index >= towers.size():
		return
	var tower: Dictionary = towers[selected_tower_index]
	var level := int(tower["level"])
	if level >= MAX_LEVEL:
		_set_status("Этот боец уже достиг максимального уровня.")
		return
	var unit: Dictionary = UNIT_DATA[int(tower["type"])]
	var cost := int(ceil(float(unit["cost"])*(1.35 if level == 1 else 2.10)))
	if gold < cost:
		_set_status("Для улучшения нужно ещё %d кредитов." % (cost-gold))
		return
	gold -= cost
	tower["level"] = level+1
	tower["invested"] = int(tower["invested"])+cost
	towers[selected_tower_index] = tower
	_play_sfx("unit_upgrade")
	_set_status("%s улучшен до уровня %d." % [unit["name"],level+1])
	_update_all_ui()
	queue_redraw()


func _on_ability_pressed() -> void:
	if selected_tower_index < 0 or selected_tower_index >= towers.size():
		return
	var tower: Dictionary = towers[selected_tower_index]
	if float(tower["ability_cd"]) > 0.0:
		_set_status("Навык перезаряжается: %.1f сек." % float(tower["ability_cd"]))
		return
	var unit_type := int(tower["type"])
	var position: Vector2 = tower["pos"]
	var damage := _tower_stat(tower,"damage")
	match unit_type:
		0:
			var strongest_index := -1
			var strongest_hp := -1.0
			for i in range(enemies.size()):
				if Vector2(enemies[i]["pos"]).distance_to(position) <= 320.0 and float(enemies[i]["hp"]) > strongest_hp:
					strongest_hp = float(enemies[i]["hp"])
					strongest_index = i
			if strongest_index >= 0:
				_damage_enemy(strongest_index,damage*3.4,0.0,0.0)
			_set_status("ТВ-КОМАНДИР: фокусированный импульс по самой крепкой цели.")
		1:
			for i in range(enemies.size()-1,-1,-1):
				if Vector2(enemies[i]["pos"]).distance_to(position) <= 168.0:
					_damage_enemy(i,damage*2.0,0.0,1.1)
			_set_status("СПИКЕР-МЕХ: ударная звуковая волна!")
		2:
			for i in range(enemies.size()):
				var target: Dictionary = enemies[i]
				target["slow_timer"] = 5.0
				target["slow_factor"] = 0.28
				enemies[i] = target
			_set_status("ХРОНО-РЫЦАРЬ: вся волна замедлена.")
		3:
			global_overdrive_timer = 8.0
			_set_status("ДРОН-ИНЖЕНЕР: перегрузка! Все бойцы атакуют быстрее 8 секунд.")
	tower["ability_cd"] = 22.0
	towers[selected_tower_index] = tower
	_update_all_ui()
	queue_redraw()


func _on_target_pressed() -> void:
	if selected_tower_index < 0 or selected_tower_index >= towers.size():
		return
	var tower: Dictionary = towers[selected_tower_index]
	var idx := TARGET_MODES.find(str(tower["priority"]))
	idx = (idx+1)%TARGET_MODES.size()
	tower["priority"] = TARGET_MODES[idx]
	towers[selected_tower_index] = tower
	_play_sfx("ui_click")
	_set_status("Приоритет цели: %s." % TARGET_MODES[idx])
	_update_detail_panel()


func _on_sell_pressed() -> void:
	if selected_tower_index < 0 or selected_tower_index >= towers.size():
		return
	var tower: Dictionary = towers[selected_tower_index]
	var refund := int(floor(float(tower["invested"])*0.70))
	var unit: Dictionary = UNIT_DATA[int(tower["type"])]
	gold += refund
	towers.remove_at(selected_tower_index)
	selected_tower_index = -1
	_play_sfx("credit_pickup")
	_set_status("%s продан. Возвращено %d кредитов." % [unit["name"],refund])
	_update_all_ui()
	queue_redraw()


func _update_all_ui() -> void:
	_update_hud()
	_update_detail_panel()
	for i in range(map_buttons.size()):
		map_buttons[i].button_pressed = i == map_index
		map_buttons[i].disabled = wave_number > 0 or wave_active
	for i in range(difficulty_buttons.size()):
		difficulty_buttons[i].button_pressed = i == difficulty_index
		difficulty_buttons[i].disabled = wave_number > 0 or wave_active
	for i in range(unit_buttons.size()):
		unit_buttons[i].button_pressed = i == placing_type
		unit_buttons[i].disabled = game_over or campaign_won or towers.size() >= MAX_UNITS


func _update_hud() -> void:
	if is_instance_valid(cash_label):
		cash_label.text = "◆ %d" % gold
	if is_instance_valid(base_label):
		base_label.text = "♥ %d HP" % lives
	if is_instance_valid(wave_label):
		wave_label.text = "ВОЛНА %d/15" % wave_number
	if is_instance_valid(progress_bar):
		progress_bar.value = 100.0 if wave_complete else float(wave_resolved)/maxf(float(wave_total),1.0)*100.0
	if is_instance_valid(enemy_label):
		enemy_label.text = "ВРАГИ %d" % (enemies.size()+spawn_left)
	if is_instance_valid(combo_label):
		combo_label.text = "КОМБО ×%d" % kill_streak if kill_streak > 1 and streak_timer > 0.0 else ""
	if is_instance_valid(boss_bar):
		var boss: Dictionary = {}
		for enemy in enemies:
			if enemy["kind"] == "boss":
				boss = enemy
				break
		boss_bar.visible = not boss.is_empty()
		if not boss.is_empty():
			boss_bar.value = clampf(float(boss["hp"])/maxf(float(boss["max_hp"]),1.0)*100.0,0.0,100.0)
			boss_label.text = "БОСС: %.0f HP" % float(boss["hp"])
		else:
			boss_label.text = "БОССЫ: 5 / 10 / 15"


func _update_detail_panel() -> void:
	if not is_instance_valid(detail_title) or not is_instance_valid(detail_info):
		return
	if selected_tower_index >= 0 and selected_tower_index < towers.size():
		var tower: Dictionary = towers[selected_tower_index]
		var unit: Dictionary = UNIT_DATA[int(tower["type"])]
		var damage := _tower_stat(tower,"damage")
		var reload := _tower_stat(tower,"reload")
		if not bool(unit["support"]):
			reload = _effective_reload(selected_tower_index)
		var radius := _tower_stat(tower,"range")
		var level := int(tower["level"])
		detail_title.text = "%s · LV.%d" % [unit["short"],level]
		detail_role.text = str(unit["role"])
		detail_portrait.texture = unit_textures[int(tower["type"])]
		var dps := "АУРА +22%" if bool(unit["support"]) else "%.1f" % (damage/reload)
		var reload_text := "ПОДДЕРЖКА" if bool(unit["support"]) else "%.2f сек" % reload
		detail_info.text = "УРОН  %.1f\nDPS  %s\nРАДИУС  %.0f\nПЕРЕЗАРЯДКА  %s" % [damage,dps,radius,reload_text]
		upgrade_button.visible = true
		ability_button.visible = true
		target_button.visible = true
		sell_button.visible = true
		if level < MAX_LEVEL:
			var cost := int(ceil(float(unit["cost"])*(1.35 if level == 1 else 2.10)))
			upgrade_button.text = "УЛУЧШИТЬ · %d" % cost
			upgrade_button.disabled = gold < cost or game_over
		else:
			upgrade_button.text = "МАКС. УРОВЕНЬ"
			upgrade_button.disabled = true
		var cooldown := float(tower["ability_cd"])
		ability_button.text = str(unit["ability"]) if cooldown <= 0.0 else "НАВЫК · %.1F С" % cooldown
		ability_button.disabled = cooldown > 0.0 or game_over or paused
		target_button.text = "ЦЕЛЬ: %s" % tower["priority"]
		sell_button.text = "ПРОДАТЬ · +%d" % int(floor(float(tower["invested"])*0.70))
		sell_button.disabled = game_over
		return
	for enemy in enemies:
		if int(enemy["id"]) == selected_enemy_id:
			detail_title.text = str(ENEMY_NAMES.get(str(enemy["kind"]),"ПРОТИВНИК"))
			detail_role.text = "ПРОТИВНИК"
			detail_portrait.texture = enemy_textures.get(str(enemy["kind"]))
			detail_info.text = "ЗДОРОВЬЕ  %.0f / %.0f\nСКОРОСТЬ  %.0f\nНАГРАДА  %d\nСТАТУС  %s" % [
				float(enemy["hp"]),float(enemy["max_hp"]),float(enemy["speed"]),int(enemy["reward"]),
				"ОГЛУШЁН" if float(enemy["stun_timer"]) > 0.0 else ("ЗАМЕДЛЕН" if float(enemy["slow_timer"]) > 0.0 else "ИДЁТ К БАЗЕ")
			]
			upgrade_button.visible = false
			ability_button.visible = false
			target_button.visible = false
			sell_button.visible = false
			return
	detail_title.text = "ШТАБ ОТРЯДА"
	detail_role.text = "СОБЕРИ СБАЛАНСИРОВАННУЮ КОМАНДУ"
	detail_portrait.texture = null
	detail_info.text = "ТВ-КОМАНДИР — точный урон.\nСПИКЕР-МЕХ — атака по области.\nХРОНО-РЫЦАРЬ — замедление.\nДРОН-ИНЖЕНЕР — поддержка.\n\nТапни карточку, затем свободную площадку."
	upgrade_button.visible = false
	ability_button.visible = false
	target_button.visible = false
	sell_button.visible = false


func _set_status(message: String) -> void:
	status_message = message
	if is_instance_valid(status_label):
		status_label.text = message


func _draw() -> void:
	_draw_background()
	_draw_road()
	for i in range(towers.size()):
		_draw_tower(towers[i],i)
	for enemy in enemies:
		_draw_enemy(enemy)
	for projectile in projectiles:
		var p: Vector2 = projectile["pos"]
		var color: Color = projectile["color"]
		draw_circle(p,9.0,Color(color.r,color.g,color.b,0.24))
		draw_circle(p,4.7,color)
		draw_circle(p,2.0,Color.WHITE)
	if placing_type >= 0:
		var pointer := last_pointer
		if pointer == Vector2.ZERO:
			pointer = get_global_mouse_position()
		draw_circle(pointer,28.0,Color(0.25,0.82,1.0,0.14))
		draw_arc(pointer,30.0,0.0,TAU,40,Color(0.48,0.92,1.0,0.9),2.0)


func _draw_background() -> void:
	if map_index < map_textures.size() and map_textures[map_index] != null:
		draw_texture_rect(map_textures[map_index], Rect2(Vector2.ZERO, WORLD_SIZE), false)
		draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color(0.01,0.02,0.05,0.15))
		return
	match map_index:
		0:
			_draw_city_background()
		1:
			_draw_desert_background()
		2:
			_draw_orbital_background()


func _draw_city_background() -> void:
	draw_rect(Rect2(Vector2.ZERO,WORLD_SIZE),Color(0.025,0.045,0.095))
	for i in range(22):
		var x := float((i*97+21)%1440)
		var h := float(90+(i*73)%215)
		var w := float(42+(i%3)*18)
		var y := 72.0+h*0.08
		var rect := Rect2(x,y,w,h)
		draw_rect(rect,Color(0.035,0.085,0.16,0.96))
		draw_rect(rect,Color(0.10,0.27,0.42,0.92),false,2.0)
		for wy in range(3):
			for wx in range(2):
				draw_rect(Rect2(x+8+wx*16,y+12+wy*26,8,11),Color(0.12,0.61,0.82,0.62) if (i+wx+wy)%2==0 else Color(0.44,0.24,0.72,0.58))
	draw_rect(Rect2(184,72,1014,448),Color(0.05,0.09,0.15,0.38))
	for x in range(195,1200,48):
		draw_line(Vector2(x,82),Vector2(x,515),Color(0.19,0.36,0.49,0.15),1.0)
	for y in range(88,520,48):
		draw_line(Vector2(186,y),Vector2(1197,y),Color(0.19,0.36,0.49,0.15),1.0)
	for i in range(42):
		var x := float(185+(i*167+31)%1010)
		var y := float(84+(i*93+11)%420)
		draw_circle(Vector2(x,y),2.0,Color(0.35,0.78,0.98,0.36))
	for i in range(13):
		var x := float(190+(i*91)%995)
		var y := 90.0 if i%2==0 else 494.0
		draw_rect(Rect2(x,y,34,8),Color(0.18,0.72,0.96,0.62))
		draw_circle(Vector2(x+17,y+4),9,Color(0.10,0.62,0.97,0.14))


func _draw_desert_background() -> void:
	draw_rect(Rect2(Vector2.ZERO,WORLD_SIZE),Color(0.47,0.27,0.19))
	draw_colored_polygon(PackedVector2Array([Vector2(0,120),Vector2(190,72),Vector2(420,122),Vector2(670,72),Vector2(930,128),Vector2(1200,72),Vector2(1440,118),Vector2(1440,520),Vector2(0,520)]),Color(0.75,0.47,0.28))
	draw_colored_polygon(PackedVector2Array([Vector2(0,340),Vector2(180,275),Vector2(410,336),Vector2(660,275),Vector2(900,344),Vector2(1200,280),Vector2(1440,345),Vector2(1440,520),Vector2(0,520)]),Color(0.62,0.37,0.24))
	for i in range(36):
		var x := float((i*139+17)%1440)
		var y := float(78+(i*73+39)%430)
		draw_line(Vector2(x,y),Vector2(x+18,y-3),Color(1.0,0.77,0.49,0.22),2.0)
	for i in range(12):
		var x := float(192+(i*211+43)%980)
		var y := float(92+(i*127+13)%410)
		draw_colored_polygon(PackedVector2Array([Vector2(x-16,y+8),Vector2(x-9,y-14),Vector2(x+7,y-18),Vector2(x+20,y+10)]),Color(0.40,0.28,0.21))
	_draw_cactus(Vector2(224,170))
	_draw_cactus(Vector2(460,476))
	_draw_cactus(Vector2(922,130))
	_draw_cactus(Vector2(1120,485))
	_draw_desert_ruin(Vector2(760,125))
	_draw_desert_ruin(Vector2(1060,390))


func _draw_cactus(p: Vector2) -> void:
	draw_rect(Rect2(p+Vector2(-5,-28),Vector2(10,43)),Color(0.13,0.32,0.21))
	draw_rect(Rect2(p+Vector2(-15,-16),Vector2(9,20)),Color(0.17,0.42,0.27))
	draw_rect(Rect2(p+Vector2(-20,-20),Vector2(8,8)),Color(0.17,0.42,0.27))
	draw_rect(Rect2(p+Vector2(6,-7),Vector2(9,18)),Color(0.17,0.42,0.27))
	draw_rect(Rect2(p+Vector2(10,-14),Vector2(8,8)),Color(0.17,0.42,0.27))
	draw_line(p+Vector2(0,-25),p+Vector2(0,11),Color(0.56,0.75,0.42),2.0)


func _draw_desert_ruin(p: Vector2) -> void:
	draw_rect(Rect2(p+Vector2(-32,-22),Vector2(65,44)),Color(0.36,0.24,0.19))
	draw_rect(Rect2(p+Vector2(-39,-28),Vector2(80,10)),Color(0.58,0.36,0.24))
	draw_rect(Rect2(p+Vector2(-15,-8),Vector2(17,28)),Color(0.13,0.23,0.28))
	draw_rect(Rect2(p+Vector2(11,-7),Vector2(13,9)),Color(0.26,0.68,0.82))


func _draw_orbital_background() -> void:
	draw_rect(Rect2(Vector2.ZERO,WORLD_SIZE),Color(0.012,0.025,0.065))
	for i in range(90):
		var x := float((i*113+27)%1440)
		var y := float((i*79+19)%664)
		var r := 1.0+float(i%3)*0.5
		draw_circle(Vector2(x,y),r,Color(0.50,0.77,1.0,0.48))
	for x in range(184,1200,56):
		draw_line(Vector2(x,72),Vector2(x,520),Color(0.15,0.37,0.56,0.18),1.0)
	for y in range(72,521,56):
		draw_line(Vector2(184,y),Vector2(1200,y),Color(0.15,0.37,0.56,0.18),1.0)
	for i in range(16):
		var x := float(192+(i*211+47)%980)
		var y := float(84+(i*131+22)%420)
		draw_rect(Rect2(x,y,46,26),Color(0.035,0.10,0.19,0.90))
		draw_rect(Rect2(x+5,y+5,36,5),Color(0.15,0.65,0.90,0.65))
		draw_rect(Rect2(x+5,y+15,18,4),Color(0.45,0.26,0.76,0.70))
	draw_circle(Vector2(1090,132),88,Color(0.22,0.16,0.55,0.12))
	draw_arc(Vector2(1090,132),86,0.0,TAU,64,Color(0.47,0.30,0.92,0.34),4.0)
	draw_arc(Vector2(1090,132),100,0.0,TAU,64,Color(0.20,0.78,1.0,0.22),2.0)


func _draw_road() -> void:
	var shadow := Color(0.055,0.07,0.11) if map_index != 1 else Color(0.31,0.20,0.15)
	var road := Color(0.19,0.27,0.38) if map_index != 1 else Color(0.48,0.34,0.25)
	var edge := Color(0.40,0.66,0.85) if map_index != 1 else Color(0.92,0.70,0.46)
	draw_polyline(path_points,shadow,100.0,true)
	draw_polyline(path_points,road,83.0,true)
	draw_polyline(path_points,edge,3.0,true)
	for i in range(path_points.size()-1):
		var a: Vector2 = path_points[i]
		var b: Vector2 = path_points[i+1]
		var count := int(a.distance_to(b)/38.0)
		for j in range(1,count):
			var t := float(j)/float(count)
			draw_line(a.lerp(b,t)-Vector2(0,3),a.lerp(b,t)+Vector2(0,3),Color(0.86,0.93,1.0,0.42),2.0)
	draw_circle(path_points[0],26.0,Color(0.10,0.58,0.91,0.72))
	draw_circle(path_points[0],14.0,Color(0.36,0.91,1.0))
	draw_arc(path_points[0],34.0,0.0,TAU,40,Color(0.42,0.91,1.0,0.55),2.5)
	var finish := path_points[path_points.size()-1]
	draw_circle(finish,30.0,Color(0.72,0.14,0.30,0.80))
	draw_circle(finish,17.0,Color(1.0,0.36,0.52))
	draw_arc(finish,36.0,0.0,TAU,40,Color(1.0,0.69,0.78,0.85),2.5)


func _draw_tower(tower: Dictionary, tower_index: int) -> void:
	var p: Vector2 = tower["pos"]
	var unit: Dictionary = UNIT_DATA[int(tower["type"])]
	var scale_factor := float(unit["size"])
	var bob := sin(animation_time*2.8+float(tower["type"])*1.7)*2.2
	var pulse := 0.55+0.45*sin(animation_time*3.1+float(tower["type"]))
	draw_ellipse(p+Vector2(0,8),Vector2(30,10)*scale_factor,Color(0.01,0.02,0.05,0.52))
	draw_circle(p,27.0*scale_factor,Color(0.08,0.15,0.25))
	draw_arc(p,29.0*scale_factor,0.0,TAU,40,Color(0.18,0.67,0.98,0.45+pulse*0.35),2.5)
	if tower_index == selected_tower_index:
		draw_arc(p,_tower_stat(tower,"range"),0.0,TAU,64,Color(0.36,0.84,1.0,0.18),2.0)
		draw_arc(p,35.0*scale_factor,0.0,TAU,40,Color(0.78,0.98,1.0,0.96),2.5)
	if bool(unit["support"]):
		draw_arc(p,_tower_stat(tower,"range"),0.0,TAU,64,Color(0.24,1.0,0.62,0.12+pulse*0.08),3.0)
	if unit_textures[int(tower["type"])] != null:
		var sprite_size := Vector2(82.0,112.0)*scale_factor
		draw_texture_rect(unit_textures[int(tower["type"])],Rect2(p+Vector2(-sprite_size.x*0.5,-sprite_size.y+bob),sprite_size),false)
	for i in range(int(tower["level"])):
		draw_circle(p+Vector2(-11+i*11,29),3.4,Color(0.41,0.94,1.0))
	if bool(unit["support"]):
		for drone in range(3):
			var angle := animation_time*1.6+float(drone)*TAU/3.0
			draw_circle(p+Vector2(cos(angle)*41.0,sin(angle)*16.0-61.0),4.5,Color(0.36,1.0,0.70))


func _draw_enemy(enemy: Dictionary) -> void:
	var p: Vector2 = enemy["pos"]
	var kind := str(enemy["kind"])
	var bob := sin(animation_time*(4.7 if kind != "boss" else 2.0)+float(enemy["id"]))*2.2
	var enemy_scale := 1.0
	match kind:
		"fast":
			enemy_scale = 0.78
		"armored":
			enemy_scale = 1.12
		"astro":
			enemy_scale = 0.98
		"boss":
			enemy_scale = 1.63
	draw_ellipse(p+Vector2(0,5),Vector2(27,8)*enemy_scale,Color(0.01,0.01,0.03,0.50))
	if int(enemy["id"]) == selected_enemy_id:
		draw_arc(p,46.0*enemy_scale,0.0,TAU,40,Color(1.0,0.36,0.54,0.96),2.5)
	if kind == "astro":
		draw_arc(p+Vector2(0,-43),35.0,animation_time,animation_time+TAU,36,Color(0.52,0.34,1.0,0.8),3.0)
	var texture: Texture2D = enemy_textures.get(kind)
	if texture != null:
		var sprite_size := Vector2(80.0,100.0)*enemy_scale
		draw_texture_rect(texture,Rect2(p+Vector2(-sprite_size.x*0.5,-sprite_size.y+bob),sprite_size),false)
	var bar_w := 54.0*enemy_scale
	var ratio := clampf(float(enemy["hp"])/maxf(float(enemy["max_hp"]),1.0),0.0,1.0)
	var bar_y := -112.0*enemy_scale+bob
	draw_rect(Rect2(p+Vector2(-bar_w*0.5,bar_y),Vector2(bar_w,7)),Color(0.06,0.05,0.09))
	draw_rect(Rect2(p+Vector2(-bar_w*0.5,bar_y),Vector2(bar_w*ratio,7)),Color(0.31,0.95,0.62))
	draw_rect(Rect2(p+Vector2(-bar_w*0.5,bar_y),Vector2(bar_w,7)),Color(0.84,0.93,1.0,0.70),false,1.0)
	if float(enemy["stun_timer"]) > 0.0:
		draw_arc(p+Vector2(0,-70),29.0,animation_time,animation_time+TAU,28,Color(0.77,0.48,1.0,0.9),3.0)
	elif float(enemy["slow_timer"]) > 0.0:
		draw_arc(p+Vector2(0,-63),26.0,0.0,TAU,28,Color(0.36,0.87,1.0,0.74),2.0)
	if kind == "boss":
		draw_string(ThemeDB.fallback_font,p+Vector2(-23,-128),"BOSS",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color(1.0,0.80,0.87))


func draw_ellipse(center: Vector2, radii: Vector2, fill: Color) -> void:
	var points := PackedVector2Array()
	for i in range(24):
		var angle := TAU*float(i)/24.0
		points.append(center+Vector2(cos(angle)*radii.x,sin(angle)*radii.y))
	draw_colored_polygon(points,fill)
