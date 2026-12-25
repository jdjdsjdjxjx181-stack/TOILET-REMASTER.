extends Node2D

const WORLD_SIZE := Vector2(1280.0,720.0)
const FIELD_LEFT := 225.0
const FIELD_RIGHT := 998.0
const FIELD_TOP := 154.0
const FIELD_BOTTOM := 570.0
const MAX_UNITS := 12
const TARGET_MODES := ["FIRST","LAST","STRONGEST","WEAKEST"]
const UNIT_DATA := [
	{"name":"РЕЗОНАНС-БОЕЦ","short":"РЕЗОНАНС","cost":140,"damage":25.0,"reload":0.92,"range":218.0,"speed":610.0,"splash":76.0,"slow":0.0,"stun":0.0,"support":false,"size":1.02,"role":"Урон по группе","ability":"УДАРНАЯ ВОЛНА","color":Color(1.0,0.42,0.25),"sprite":"res://assets/resonance_brawler.svg"},
	{"name":"ПРИЗМА-СТРАЖ","short":"ПРИЗМА","cost":175,"damage":21.0,"reload":0.78,"range":252.0,"speed":790.0,"splash":0.0,"slow":0.0,"stun":0.72,"support":false,"size":0.94,"role":"Оглушение целей","ability":"ВСПЫШКА","color":Color(0.75,0.48,1.0),"sprite":"res://assets/prism_warden.svg"},
	{"name":"ХРОНО-СТРАЖ","short":"ХРОНО","cost":220,"damage":15.0,"reload":1.05,"range":222.0,"speed":520.0,"splash":0.0,"slow":0.48,"stun":0.0,"support":false,"size":1.0,"role":"Замедление врагов","ability":"СТОП-КАДР","color":Color(0.44,0.88,1.0),"sprite":"res://assets/chrono_sentinel.svg"},
	{"name":"ДРОН-ИНЖЕНЕР","short":"ИНЖЕНЕР","cost":260,"damage":0.0,"reload":0.0,"range":206.0,"speed":0.0,"splash":0.0,"slow":0.0,"stun":0.0,"support":true,"size":0.96,"role":"Ускоряет союзников","ability":"ПЕРЕГРУЗКА","color":Color(0.35,1.0,0.72),"sprite":"res://assets/drone_engineer.svg"}
]

var city_path := PackedVector2Array([
	Vector2(218,365),Vector2(320,365),Vector2(320,212),Vector2(465,212),
	Vector2(465,463),Vector2(615,463),Vector2(615,292),Vector2(790,292),
	Vector2(790,510),Vector2(955,510)
])
var desert_path := PackedVector2Array([
	Vector2(218,495),Vector2(300,495),Vector2(300,245),Vector2(410,245),
	Vector2(410,525),Vector2(550,525),Vector2(550,180),Vector2(680,180),
	Vector2(680,432),Vector2(820,432),Vector2(820,278),Vector2(955,278)
])

var path_points := PackedVector2Array()
var map_index := 0
var difficulty_index := 1
var enemies: Array[Dictionary] = []
var towers: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var unit_textures: Array[Texture2D] = []
var toilet_texture: Texture2D
var next_enemy_id := 1
var gold := 550
var lives := 20
var wave_number := 0
var spawn_left := 0
var spawn_timer := 0.0
var wave_total := 0
var wave_resolved := 0
var lives_at_wave_start := 20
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
var status_message := "Собери отряд, размести бойцов на свободных площадках и запусти первую волну."
var last_pointer := Vector2.ZERO
var kill_streak := 0
var streak_timer := 0.0
var global_overdrive_timer := 0.0

var stats_label: Label
var wave_label: Label
var enemy_count_label: Label
var streak_label: Label
var status_label: Label
var detail_title: Label
var detail_info: Label
var detail_portrait: TextureRect
var wave_progress_bar: ProgressBar
var boss_health_bar: ProgressBar
var boss_label: Label
var upgrade_button: Button
var target_button: Button
var sell_button: Button
var ability_button: Button
var wave_button: Button
var speed_button: Button
var pause_button: Button
var map_buttons: Array[Button] = []
var difficulty_buttons: Array[Button] = []
var unit_buttons: Array[Button] = []


func _ready() -> void:
	path_points = city_path
	for data in UNIT_DATA:
		unit_textures.append(load(str(data["sprite"])) as Texture2D)
	toilet_texture = load("res://assets/enemy_toilet.svg") as Texture2D
	_build_interface()
	_apply_difficulty(1,false)
	_update_all_ui()
	_set_status(status_message)
	queue_redraw()


func _process(delta: float) -> void:
	animation_time += delta
	if streak_timer > 0.0:
		streak_timer = maxf(0.0,streak_timer-delta)
		if streak_timer <= 0.0:
			kill_streak = 0
	global_overdrive_timer = maxf(0.0,global_overdrive_timer-delta)
	if not paused and not game_over and not campaign_won:
		var step := delta*game_speed
		if wave_active:
			spawn_timer -= step
			if spawn_left > 0 and spawn_timer <= 0.0:
				_spawn_enemy()
				spawn_left -= 1
				spawn_timer = maxf(0.42,1.06-float(wave_number)*0.035)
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
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var top := PanelContainer.new()
	top.position = Vector2(14,10)
	top.size = Vector2(1252,66)
	top.add_theme_stylebox_override("panel",_panel_style(Color(0.025,0.045,0.105,0.98),Color(0.13,0.68,0.94)))
	root.add_child(top)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation",8)
	top.add_child(top_row)

	var title := Label.new()
	title.text = "TOILET REMASTER"
	title.custom_minimum_size = Vector2(195,0)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",22)
	title.add_theme_color_override("font_color",Color(0.52,0.91,1.0))
	top_row.add_child(title)

	stats_label = Label.new()
	stats_label.custom_minimum_size = Vector2(225,0)
	stats_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stats_label.add_theme_font_size_override("font_size",16)
	stats_label.add_theme_color_override("font_color",Color(0.97,0.98,1.0))
	top_row.add_child(stats_label)

	wave_label = Label.new()
	wave_label.custom_minimum_size = Vector2(120,0)
	wave_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wave_label.add_theme_font_size_override("font_size",16)
	wave_label.add_theme_color_override("font_color",Color(0.66,0.90,1.0))
	top_row.add_child(wave_label)

	wave_progress_bar = ProgressBar.new()
	wave_progress_bar.custom_minimum_size = Vector2(145,18)
	wave_progress_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wave_progress_bar.show_percentage = false
	wave_progress_bar.add_theme_stylebox_override("background",_bar_style(Color(0.06,0.10,0.18)))
	wave_progress_bar.add_theme_stylebox_override("fill",_bar_style(Color(0.12,0.75,0.96)))
	top_row.add_child(wave_progress_bar)

	enemy_count_label = Label.new()
	enemy_count_label.custom_minimum_size = Vector2(92,0)
	enemy_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	enemy_count_label.add_theme_font_size_override("font_size",14)
	enemy_count_label.add_theme_color_override("font_color",Color(0.77,0.86,0.98))
	top_row.add_child(enemy_count_label)

	streak_label = Label.new()
	streak_label.custom_minimum_size = Vector2(92,0)
	streak_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	streak_label.add_theme_font_size_override("font_size",14)
	streak_label.add_theme_color_override("font_color",Color(1.0,0.78,0.36))
	top_row.add_child(streak_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)

	wave_button = _make_button("НАЧАТЬ ВОЛНУ",Vector2(142,44),Color(0.10,0.50,0.63))
	wave_button.pressed.connect(_on_wave_pressed)
	top_row.add_child(wave_button)
	speed_button = _make_button("×1",Vector2(58,44),Color(0.22,0.35,0.56))
	speed_button.pressed.connect(_on_speed_pressed)
	top_row.add_child(speed_button)
	pause_button = _make_button("ПАУЗА",Vector2(76,44),Color(0.34,0.27,0.55))
	pause_button.pressed.connect(_on_pause_pressed)
	top_row.add_child(pause_button)
	var reset_button := _make_button("↻",Vector2(50,44),Color(0.46,0.22,0.34))
	reset_button.pressed.connect(_on_reset_pressed)
	top_row.add_child(reset_button)

	_build_left_panel(root)
	_build_detail_panel(root)
	_build_hotbar(root)

	status_label = Label.new()
	status_label.position = Vector2(230,572)
	status_label.size = Vector2(770,28)
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size",14)
	status_label.add_theme_color_override("font_color",Color(0.92,0.96,1.0))
	status_label.add_theme_color_override("font_shadow_color",Color(0.02,0.04,0.08,0.9))
	status_label.add_theme_constant_override("shadow_offset_x",1)
	status_label.add_theme_constant_override("shadow_offset_y",1)
	root.add_child(status_label)


func _build_left_panel(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(14,86)
	panel.size = Vector2(200,500)
	panel.add_theme_stylebox_override("panel",_panel_style(Color(0.025,0.045,0.105,0.97),Color(0.15,0.52,0.78)))
	root.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	panel.add_child(column)
	column.add_child(_section_label("ВЫБОР КАРТЫ"))
	var city := _make_button("ГОРОД",Vector2(174,40),Color(0.10,0.40,0.62))
	city.toggle_mode = true
	city.button_pressed = true
	city.pressed.connect(_on_map_pressed.bind(0))
	column.add_child(city)
	map_buttons.append(city)
	var desert := _make_button("ПУСТЫНЯ",Vector2(174,40),Color(0.55,0.33,0.17))
	desert.toggle_mode = true
	desert.pressed.connect(_on_map_pressed.bind(1))
	column.add_child(desert)
	map_buttons.append(desert)
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0,2)
	divider.color = Color(0.20,0.45,0.66,0.75)
	column.add_child(divider)
	column.add_child(_section_label("СЛОЖНОСТЬ"))
	var names := ["ЛЕГКО","НОРМА","СЛОЖНО"]
	var colors := [Color(0.12,0.47,0.32),Color(0.16,0.38,0.61),Color(0.52,0.20,0.33)]
	for i in range(3):
		var button := _make_button(names[i],Vector2(174,38),colors[i])
		button.toggle_mode = true
		button.pressed.connect(_on_difficulty_pressed.bind(i))
		column.add_child(button)
		difficulty_buttons.append(button)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	boss_label = Label.new()
	boss_label.text = "БОСС: волны 5 и 10"
	boss_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boss_label.add_theme_font_size_override("font_size",13)
	boss_label.add_theme_color_override("font_color",Color(1.0,0.72,0.78))
	column.add_child(boss_label)
	boss_health_bar = ProgressBar.new()
	boss_health_bar.custom_minimum_size = Vector2(170,15)
	boss_health_bar.show_percentage = false
	boss_health_bar.visible = false
	boss_health_bar.add_theme_stylebox_override("background",_bar_style(Color(0.11,0.06,0.12)))
	boss_health_bar.add_theme_stylebox_override("fill",_bar_style(Color(0.92,0.20,0.42)))
	column.add_child(boss_health_bar)
	var hint := Label.new()
	hint.text = "Собери синергию: урон, контроль и поддержка."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size",12)
	hint.add_theme_color_override("font_color",Color(0.59,0.73,0.88))
	column.add_child(hint)


func _build_detail_panel(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(1012,86)
	panel.size = Vector2(254,510)
	panel.add_theme_stylebox_override("panel",_panel_style(Color(0.025,0.045,0.105,0.98),Color(0.20,0.65,0.88)))
	root.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",7)
	panel.add_child(column)
	detail_title = Label.new()
	detail_title.text = "ШТАБ ОТРЯДА"
	detail_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail_title.add_theme_font_size_override("font_size",19)
	detail_title.add_theme_color_override("font_color",Color(0.55,0.91,1.0))
	column.add_child(detail_title)
	detail_portrait = TextureRect.new()
	detail_portrait.custom_minimum_size = Vector2(0,148)
	detail_portrait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_portrait.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	detail_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(detail_portrait)
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0,2)
	divider.color = Color(0.22,0.54,0.78,0.86)
	column.add_child(divider)
	detail_info = Label.new()
	detail_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_info.add_theme_font_size_override("font_size",14)
	detail_info.add_theme_color_override("font_color",Color(0.92,0.96,1.0))
	column.add_child(detail_info)
	upgrade_button = _make_button("УЛУЧШИТЬ",Vector2(226,38),Color(0.10,0.48,0.37))
	upgrade_button.pressed.connect(_on_upgrade_pressed)
	column.add_child(upgrade_button)
	ability_button = _make_button("СПОСОБНОСТЬ",Vector2(226,38),Color(0.40,0.28,0.65))
	ability_button.pressed.connect(_on_ability_pressed)
	column.add_child(ability_button)
	target_button = _make_button("ЦЕЛЬ: FIRST",Vector2(226,38),Color(0.17,0.38,0.60))
	target_button.pressed.connect(_on_target_pressed)
	column.add_child(target_button)
	sell_button = _make_button("ПРОДАТЬ",Vector2(226,38),Color(0.48,0.20,0.31))
	sell_button.pressed.connect(_on_sell_pressed)
	column.add_child(sell_button)


func _build_hotbar(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(226,605)
	panel.size = Vector2(774,101)
	panel.add_theme_stylebox_override("panel",_panel_style(Color(0.025,0.045,0.105,0.98),Color(0.13,0.55,0.80)))
	root.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",7)
	panel.add_child(row)
	var accents := [Color(0.62,0.23,0.19),Color(0.38,0.22,0.64),Color(0.12,0.42,0.62),Color(0.10,0.46,0.36)]
	for i in range(UNIT_DATA.size()):
		var unit: Dictionary = UNIT_DATA[i]
		var dps := float(unit["damage"])/maxf(float(unit["reload"]),0.01)
		var lower := "AURA · +20%" if bool(unit["support"]) else "DPS %.1f" % dps
		var text_value := "%s\n$%d  ·  %s\n%s" % [unit["short"],int(unit["cost"]),lower,unit["role"]]
		var button := _make_button(text_value,Vector2(182,78),accents[i])
		button.toggle_mode = true
		button.add_theme_font_size_override("font_size",12)
		button.pressed.connect(_on_unit_card_pressed.bind(i))
		row.add_child(button)
		unit_buttons.append(button)


func _section_label(value: String) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",13)
	label.add_theme_color_override("font_color",Color(0.66,0.86,1.0))
	return label


func _bar_style(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(7)
	return style


func _panel_style(fill: Color, outline: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(2)
	style.set_corner_radius_all(13)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	style.shadow_color = Color(0.0,0.01,0.05,0.6)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0,3)
	return style


func _make_button(text_value: String, minimum_size: Vector2, fill: Color) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = minimum_size
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size",14)
	button.add_theme_color_override("font_color",Color(0.97,0.98,1.0))
	button.add_theme_color_override("font_hover_color",Color.WHITE)
	button.add_theme_color_override("font_pressed_color",Color(0.82,0.95,1.0))
	var normal := StyleBoxFlat.new()
	normal.bg_color = fill.darkened(0.17)
	normal.border_color = fill.lightened(0.48)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(11)
	normal.shadow_color = Color(0.0,0.01,0.04,0.58)
	normal.shadow_size = 4
	normal.shadow_offset = Vector2(0,3)
	normal.content_margin_left = 5
	normal.content_margin_right = 5
	normal.content_margin_top = 4
	normal.content_margin_bottom = 4
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill.lightened(0.07)
	hover.border_color = Color(0.62,0.95,1.0)
	hover.set_border_width_all(3)
	hover.shadow_size = 7
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = fill.darkened(0.32)
	pressed.shadow_size = 1
	pressed.shadow_offset = Vector2(0,1)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.07,0.10,0.16,0.85)
	disabled.border_color = Color(0.18,0.28,0.42,0.7)
	button.add_theme_stylebox_override("normal",normal)
	button.add_theme_stylebox_override("hover",hover)
	button.add_theme_stylebox_override("pressed",pressed)
	button.add_theme_stylebox_override("disabled",disabled)
	button.add_theme_stylebox_override("focus",hover)
	return button


func _on_map_pressed(index: int) -> void:
	if wave_number > 0 or wave_active:
		_set_status("Чтобы сменить карту, нажми сброс матча.")
		return
	map_index = clampi(index,0,1)
	path_points = city_path if map_index == 0 else desert_path
	_reset_match(false)
	_set_status("Маршрут изменён. Собери подходящий отряд.")
	queue_redraw()


func _on_difficulty_pressed(index: int) -> void:
	if wave_number > 0 or wave_active:
		_set_status("Сложность фиксируется после первой волны. Сбрось матч, чтобы изменить её.")
		return
	_apply_difficulty(index,true)


func _apply_difficulty(index: int, show_message: bool) -> void:
	difficulty_index = clampi(index,0,2)
	var starting_gold := [720,610,520]
	var starting_lives := [28,22,16]
	gold = starting_gold[difficulty_index]
	lives = starting_lives[difficulty_index]
	for i in range(difficulty_buttons.size()):
		difficulty_buttons[i].button_pressed = i == difficulty_index
		difficulty_buttons[i].disabled = wave_number > 0 or wave_active
	_update_hud()
	if show_message:
		_set_status("Сложность выбрана. Запас: %d кредитов · ядро: %d HP." % [gold,lives])


func _on_unit_card_pressed(index: int) -> void:
	if game_over or campaign_won:
		return
	if towers.size() >= MAX_UNITS:
		_set_status("Лимит отряда: %d бойцов." % MAX_UNITS)
		return
	placing_type = index if placing_type != index else -1
	for i in range(unit_buttons.size()):
		unit_buttons[i].button_pressed = i == placing_type
	selected_tower_index = -1
	selected_enemy_id = -1
	if placing_type >= 0:
		var unit: Dictionary = UNIT_DATA[placing_type]
		if gold < int(unit["cost"]):
			_set_status("Не хватает кредитов для %s. Нужно %d." % [unit["name"],int(unit["cost"])])
		else:
			_set_status("Выбран %s. Коснись свободной площадки." % unit["name"])
	else:
		_set_status("Размещение отменено.")
	_update_detail_panel()
	queue_redraw()


func _on_wave_pressed() -> void:
	if game_over or campaign_won or wave_active or wave_number >= 10:
		return
	wave_number += 1
	wave_active = true
	wave_complete = false
	spawn_left = 6+wave_number*2
	boss_pending = wave_number == 5 or wave_number == 10
	boss_spawned = false
	wave_total = spawn_left+(1 if boss_pending else 0)
	wave_resolved = 0
	lives_at_wave_start = lives
	spawn_timer = 0.15
	wave_button.disabled = true
	wave_button.text = "ВОЛНА %d" % wave_number
	for button in difficulty_buttons:
		button.disabled = true
	for button in map_buttons:
		button.disabled = true
	placing_type = -1
	_set_hotbar_selection()
	_set_status("ВОЛНА %d: держи линию! Безупречная оборона даст бонус." % wave_number)


func _on_speed_pressed() -> void:
	game_speed = 2.0 if is_equal_approx(game_speed,1.0) else 1.0
	speed_button.text = "×2" if game_speed > 1.0 else "×1"
	_set_status("Скорость матча: ×%d." % int(game_speed))


func _on_pause_pressed() -> void:
	paused = not paused
	pause_button.text = "ДАЛЕЕ" if paused else "ПАУЗА"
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
	wave_button.text = "НАЧАТЬ ВОЛНУ"
	speed_button.text = "×1"
	pause_button.text = "ПАУЗА"
	for button in map_buttons:
		button.disabled = false
	for button in difficulty_buttons:
		button.disabled = false
	_set_hotbar_selection()
	_apply_difficulty(difficulty_index,false)
	if show_message:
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
			_set_status("Слишком близко к другому бойцу.")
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
	_set_status("%s вступил в отряд. Коснись его для улучшений и способности." % unit["name"])
	_update_all_ui()
	queue_redraw()


func _try_select_field_object(point: Vector2) -> void:
	for i in range(towers.size()-1,-1,-1):
		if Vector2(towers[i]["pos"]).distance_to(point) < 43.0:
			selected_tower_index = i
			selected_enemy_id = -1
			_set_status("%s выбран." % UNIT_DATA[int(towers[i]["type"])]["name"])
			_update_detail_panel()
			return
	for enemy in enemies:
		var radius := 66.0 if enemy["kind"] == "boss" else 42.0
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
	var difficulty := [0.78,1.0,1.40]
	return difficulty[difficulty_index]*(1.0+float(wave_number-1)*0.20)


func _spawn_enemy() -> void:
	var kind := "normal"
	if wave_number >= 3 and next_enemy_id%5 == 0:
		kind = "fast"
	elif wave_number >= 4 and next_enemy_id%4 == 0:
		kind = "armored"
	var hp_scale := _wave_health_multiplier()
	var enemy_hp := (42.0+float(wave_number)*21.0)*hp_scale
	var enemy_speed := 70.0+float(wave_number)*2.8
	var reward := 12+wave_number*2
	if kind == "fast":
		enemy_hp *= 0.58
		enemy_speed *= 1.52
		reward += 4
	elif kind == "armored":
		enemy_hp *= 2.15
		enemy_speed *= 0.72
		reward += 9
	enemies.append({"id":next_enemy_id,"kind":kind,"pos":path_points[0],"segment":0,"progress":0.0,"hp":enemy_hp,"max_hp":enemy_hp,"speed":enemy_speed,"reward":reward,"slow_timer":0.0,"slow_factor":1.0,"stun_timer":0.0})
	next_enemy_id += 1


func _spawn_boss() -> void:
	var hp := 1650.0*_wave_health_multiplier()*(1.0 if wave_number == 5 else 1.6)
	enemies.append({"id":next_enemy_id,"kind":"boss","pos":path_points[0],"segment":0,"progress":0.0,"hp":hp,"max_hp":hp,"speed":42.0+float(wave_number)*1.3,"reward":210+wave_number*14,"slow_timer":0.0,"slow_factor":1.0,"stun_timer":0.0})
	next_enemy_id += 1
	_set_status("БОСС НА ЛИНИИ! Используй способности бойцов и приоритет цели.")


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
				_set_status("Ядро потеряно. Перезапусти матч и измени состав отряда.")
		else:
			enemies[i] = enemy


func _tower_stat(tower: Dictionary, key: String) -> float:
	var unit: Dictionary = UNIT_DATA[int(tower["type"])]
	var level := int(tower["level"])
	match key:
		"damage":
			return float(unit["damage"])*pow(1.72,float(level-1))
		"reload":
			return maxf(0.14,float(unit["reload"])*pow(0.90,float(level-1)))
		"range":
			return float(unit["range"])+float(level-1)*17.0
		"splash":
			return float(unit["splash"])+float(level-1)*9.0
		"slow":
			return minf(0.70,float(unit["slow"])+float(level-1)*0.07)
		"stun":
			return float(unit["stun"])+float(level-1)*0.14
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
		reload *= 0.80
	if global_overdrive_timer > 0.0:
		reload *= 0.65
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
				projectiles.append({"pos":Vector2(tower["pos"])+direction.normalized()*18.0,"target_id":int(target["id"]),"speed":float(unit["speed"]),"damage":_tower_stat(tower,"damage"),"splash":_tower_stat(tower,"splash"),"slow":_tower_stat(tower,"slow"),"stun":_tower_stat(tower,"stun"),"color":unit["color"],"kind":int(tower["type"])})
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
	streak_timer = 3.2
	gold += maxi(0,kill_streak-2)


func _damage_enemy(index: int, amount: float, slow: float, stun: float) -> void:
	if index < 0 or index >= enemies.size():
		return
	var enemy: Dictionary = enemies[index]
	enemy["hp"] = float(enemy["hp"])-amount
	if slow > 0.0:
		enemy["slow_timer"] = 1.65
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
	var bonus := 55+wave_number*24
	var perfect_bonus := 35 if lives == lives_at_wave_start else 0
	gold += bonus+perfect_bonus
	if wave_number >= 10:
		campaign_won = true
		wave_button.disabled = true
		wave_button.text = "КАМПАНИЯ ПРОЙДЕНА"
		_set_status("ПОБЕДА! Босс повержен. Награда: %d кредитов." % (bonus+perfect_bonus))
	else:
		wave_button.disabled = false
		wave_button.text = "СЛЕДУЮЩАЯ ВОЛНА"
		var extra := " · БЕЗ ПОТЕРЬ +%d" % perfect_bonus if perfect_bonus > 0 else ""
		_set_status("Волна %d отбита! Бонус: %d%s. Подготовься к следующей." % [wave_number,bonus,extra])


func _on_upgrade_pressed() -> void:
	if selected_tower_index < 0 or selected_tower_index >= towers.size():
		return
	var tower: Dictionary = towers[selected_tower_index]
	var level := int(tower["level"])
	if level >= 3:
		_set_status("Достигнут максимальный уровень.")
		return
	var unit: Dictionary = UNIT_DATA[int(tower["type"])]
	var cost := int(ceil(float(unit["cost"])*(1.32 if level == 1 else 2.08)))
	if gold < cost:
		_set_status("Для улучшения нужно ещё %d кредитов." % (cost-gold))
		return
	gold -= cost
	tower["level"] = level+1
	tower["invested"] = int(tower["invested"])+cost
	towers[selected_tower_index] = tower
	_set_status("%s улучшен до уровня %d." % [unit["name"],level+1])
	_update_all_ui()
	queue_redraw()


func _on_ability_pressed() -> void:
	if selected_tower_index < 0 or selected_tower_index >= towers.size():
		return
	var tower: Dictionary = towers[selected_tower_index]
	if float(tower["ability_cd"]) > 0.0:
		_set_status("Способность перезаряжается: %.1f сек." % float(tower["ability_cd"]))
		return
	var unit_type := int(tower["type"])
	var position: Vector2 = tower["pos"]
	var damage := _tower_stat(tower,"damage")
	match unit_type:
		0:
			for i in range(enemies.size()-1,-1,-1):
				if Vector2(enemies[i]["pos"]).distance_to(position) <= 116.0:
					_damage_enemy(i,damage*2.2,0.0,0.0)
			_set_status("РЕЗОНАНС: ударная волна прошла по области вокруг бойца.")
		1:
			for i in range(enemies.size()-1,-1,-1):
				if Vector2(enemies[i]["pos"]).distance_to(position) <= 235.0:
					_damage_enemy(i,damage*0.55,0.0,1.8)
			_set_status("ПРИЗМА: вспышка остановила врагов в радиусе.")
		2:
			for i in range(enemies.size()):
				var target: Dictionary = enemies[i]
				target["slow_timer"] = 4.5
				target["slow_factor"] = 0.30
				enemies[i] = target
			_set_status("ХРОНО: время замедлено для всех противников.")
		3:
			global_overdrive_timer = 7.0
			_set_status("ИНЖЕНЕР: перегрузка! Все атакующие бойцы ускорены на 7 секунд.")
	tower["ability_cd"] = 20.0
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
	_set_status("Приоритет: %s." % TARGET_MODES[idx])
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
	_set_status("%s возвращён в запас. Возврат: %d кредитов." % [unit["name"],refund])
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
	if is_instance_valid(stats_label):
		stats_label.text = "◆ %d    ♥ %d    ОТРЯД %d/%d" % [gold,lives,towers.size(),MAX_UNITS]
	if is_instance_valid(wave_label):
		wave_label.text = "ВОЛНА %d/10" % wave_number
	if is_instance_valid(wave_progress_bar):
		wave_progress_bar.value = 100.0 if wave_complete else float(wave_resolved)/maxf(float(wave_total),1.0)*100.0
	if is_instance_valid(enemy_count_label):
		enemy_count_label.text = "ВРАГИ %d" % (enemies.size()+spawn_left)
	if is_instance_valid(streak_label):
		streak_label.text = "КОМБО ×%d" % kill_streak if kill_streak > 1 and streak_timer > 0.0 else ""
	if is_instance_valid(boss_health_bar):
		var boss: Dictionary = {}
		for enemy in enemies:
			if enemy["kind"] == "boss":
				boss = enemy
				break
		boss_health_bar.visible = not boss.is_empty()
		if not boss.is_empty():
			boss_health_bar.value = clampf(float(boss["hp"])/maxf(float(boss["max_hp"]),1.0)*100.0,0.0,100.0)
			boss_label.text = "БОСС · %.0f HP" % float(boss["hp"])
		else:
			boss_label.text = "БОСС: волны 5 и 10"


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
		detail_title.text = "%s  ·  LV.%d" % [unit["short"],level]
		detail_portrait.texture = unit_textures[int(tower["type"])]
		detail_info.text = "%s\n%s\n\nУРОН: %.1f\nDPS: %s\nРАДИУС: %.0f\nПЕРЕЗАРЯДКА: %s\n\nЦЕЛЬ: %s" % [
			unit["name"],unit["role"],damage,
			"AURA +20% к скорости атаки" if bool(unit["support"]) else "%.1f" % (damage/reload),
			radius,"ПОДДЕРЖКА" if bool(unit["support"]) else "%.2f сек" % reload,tower["priority"]
		]
		upgrade_button.visible = true
		ability_button.visible = true
		target_button.visible = true
		sell_button.visible = true
		if level < 3:
			var cost := int(ceil(float(unit["cost"])*(1.32 if level == 1 else 2.08)))
			upgrade_button.text = "УЛУЧШИТЬ · %d" % cost
			upgrade_button.disabled = gold < cost or game_over
		else:
			upgrade_button.text = "МАКСИМАЛЬНЫЙ УРОВЕНЬ"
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
			var names := {"normal":"ТУАЛЕТ-НАРУШИТЕЛЬ","fast":"БЫСТРЫЙ НАРУШИТЕЛЬ","armored":"БРОНИРОВАННЫЙ ТУАЛЕТ","boss":"БОСС"}
			detail_title.text = str(names.get(str(enemy["kind"]),"ПРОТИВНИК"))
			detail_portrait.texture = toilet_texture
			detail_info.text = "ЗДОРОВЬЕ\n%.0f / %.0f HP\n\nСКОРОСТЬ: %.0f\nНАГРАДА: %d КРЕДИТОВ\n\n%s" % [
				float(enemy["hp"]),float(enemy["max_hp"]),float(enemy["speed"]),int(enemy["reward"]),
				"ОСТАНОВЛЕН" if float(enemy["stun_timer"]) > 0.0 else ("ЗАМЕДЛЕН" if float(enemy["slow_timer"]) > 0.0 else "ДВИЖЕТСЯ К БАЗЕ")
			]
			upgrade_button.visible = false
			ability_button.visible = false
			target_button.visible = false
			sell_button.visible = false
			return
	detail_title.text = "ШТАБ ОТРЯДА"
	detail_portrait.texture = null
	detail_info.text = "СОБЕРИ СБАЛАНСИРОВАННУЮ КОМАНДУ\n\nРЕЗОНАНС — массовый урон.\nПРИЗМА — оглушение.\nХРОНО — замедление.\nИНЖЕНЕР — ускорение союзников.\n\nКарточка снизу → место на карте → улучшение и способность.\n\nИдеальная волна без потери HP даёт бонус."
	upgrade_button.visible = false
	ability_button.visible = false
	target_button.visible = false
	sell_button.visible = false


func _set_status(message: String) -> void:
	status_message = message
	if is_instance_valid(status_label):
		status_label.text = message


func _draw() -> void:
	if map_index == 0:
		_draw_city_background()
	else:
		_draw_desert_background()
	_draw_road()
	for i in range(towers.size()):
		_draw_tower(towers[i],i)
	for enemy in enemies:
		_draw_enemy(enemy)
	for projectile in projectiles:
		var p: Vector2 = projectile["pos"]
		var color: Color = projectile["color"]
		draw_circle(p,9.0,Color(color.r,color.g,color.b,0.25))
		draw_circle(p,4.7,color)
		draw_circle(p,2.0,Color.WHITE)
	if placing_type >= 0:
		var pointer := last_pointer
		if pointer == Vector2.ZERO:
			pointer = get_global_mouse_position()
		draw_circle(pointer,28.0,Color(0.25,0.82,1.0,0.14))
		draw_arc(pointer,29.0,0.0,TAU,40,Color(0.48,0.92,1.0,0.9),2.0)


func _draw_city_background() -> void:
	draw_rect(Rect2(Vector2.ZERO,WORLD_SIZE),Color(0.035,0.065,0.12))
	for x in range(220,1000,42):
		draw_line(Vector2(x,150),Vector2(x,570),Color(0.12,0.27,0.38,0.30),1.0)
	for y in range(150,575,42):
		draw_line(Vector2(218,y),Vector2(1000,y),Color(0.12,0.27,0.38,0.30),1.0)
	for i in range(22):
		var x := float(230+(i*181+33)%755)
		var y := float(160+((i*97+23)%395))
		var w := float(35+(i%3)*15)
		var h := float(27+(i%4)*12)
		var rect := Rect2(x,y,w,h)
		draw_rect(rect,Color(0.035,0.10,0.18,0.94))
		draw_rect(rect,Color(0.12,0.32,0.46,0.82),false,2.0)
		for wx in range(2):
			draw_rect(Rect2(x+7+wx*15,y+7,7,6),Color(0.17,0.67,0.84,0.72))
			draw_rect(Rect2(x+7+wx*15,y+19,7,6),Color(0.48,0.35,0.80,0.62))
	for i in range(15):
		var sx := float(230+(i*79+19)%750)
		var sy := float(160+((i*61+38)%390))
		draw_circle(Vector2(sx,sy),2.0,Color(0.38,0.78,0.95,0.42))


func _draw_desert_background() -> void:
	draw_rect(Rect2(Vector2.ZERO,WORLD_SIZE),Color(0.68,0.43,0.26))
	draw_colored_polygon(PackedVector2Array([
		Vector2(215,155),Vector2(365,145),Vector2(505,185),Vector2(670,140),
		Vector2(820,180),Vector2(1000,135),Vector2(1000,315),Vector2(215,315)
	]),Color(0.80,0.56,0.35))
	draw_colored_polygon(PackedVector2Array([
		Vector2(215,475),Vector2(360,435),Vector2(520,480),Vector2(690,438),
		Vector2(850,480),Vector2(1000,430),Vector2(1000,600),Vector2(215,600)
	]),Color(0.77,0.49,0.29))
	for i in range(35):
		var x := float(220+(i*137+27)%770)
		var y := float(160+((i*89+43)%400))
		draw_line(Vector2(x,y),Vector2(x+24,y-4),Color(0.98,0.75,0.50,0.28),2.0)
	for i in range(16):
		var x := float(235+(i*211+61)%740)
		var y := float(165+((i*127+17)%390))
		draw_colored_polygon(PackedVector2Array([
			Vector2(x-20,y+8),Vector2(x-10,y-13),Vector2(x+7,y-18),Vector2(x+20,y+9)
		]),Color(0.43,0.28,0.21))
	_draw_cactus(Vector2(252,255))
	_draw_cactus(Vector2(472,160))
	_draw_cactus(Vector2(900,555))
	_draw_cactus(Vector2(938,205))
	_draw_desert_ruin(Vector2(730,155))


func _draw_cactus(p: Vector2) -> void:
	draw_rect(Rect2(p+Vector2(-5,-28),Vector2(10,43)),Color(0.15,0.36,0.24))
	draw_rect(Rect2(p+Vector2(-15,-16),Vector2(9,20)),Color(0.18,0.44,0.28))
	draw_rect(Rect2(p+Vector2(-20,-20),Vector2(8,8)),Color(0.18,0.44,0.28))
	draw_rect(Rect2(p+Vector2(6,-7),Vector2(9,18)),Color(0.18,0.44,0.28))
	draw_rect(Rect2(p+Vector2(10,-14),Vector2(8,8)),Color(0.18,0.44,0.28))
	draw_line(p+Vector2(0,-25),p+Vector2(0,11),Color(0.56,0.75,0.42),2.0)


func _draw_desert_ruin(p: Vector2) -> void:
	draw_rect(Rect2(p+Vector2(-33,-22),Vector2(68,43)),Color(0.40,0.27,0.21))
	draw_rect(Rect2(p+Vector2(-39,-28),Vector2(80,10)),Color(0.63,0.41,0.28))
	draw_rect(Rect2(p+Vector2(-15,-8),Vector2(17,28)),Color(0.14,0.27,0.34))
	draw_rect(Rect2(p+Vector2(11,-7),Vector2(13,9)),Color(0.28,0.72,0.85))


func _draw_road() -> void:
	var shadow := Color(0.07,0.09,0.15) if map_index == 0 else Color(0.34,0.23,0.18)
	var road := Color(0.20,0.29,0.41) if map_index == 0 else Color(0.49,0.36,0.27)
	var edge := Color(0.43,0.67,0.80) if map_index == 0 else Color(0.94,0.73,0.49)
	draw_polyline(path_points,shadow,98.0,true)
	draw_polyline(path_points,road,80.0,true)
	draw_polyline(path_points,edge,3.0,true)
	for i in range(path_points.size()-1):
		var a: Vector2 = path_points[i]
		var b: Vector2 = path_points[i+1]
		var count := int(a.distance_to(b)/38.0)
		for j in range(1,count):
			draw_circle(a.lerp(b,float(j)/float(count)),2.0,Color(0.84,0.91,1.0,0.42))
	draw_circle(path_points[0],25.0,Color(0.12,0.57,0.83,0.7))
	draw_circle(path_points[0],14.0,Color(0.25,0.87,1.0))
	draw_circle(path_points[path_points.size()-1],29.0,Color(0.74,0.18,0.36,0.78))
	draw_circle(path_points[path_points.size()-1],17.0,Color(1.0,0.34,0.52))
	draw_arc(path_points[path_points.size()-1],35.0,0.0,TAU,36,Color(1.0,0.64,0.74,0.85),2.0)


func _draw_tower(tower: Dictionary, tower_index: int) -> void:
	var p: Vector2 = tower["pos"]
	var unit: Dictionary = UNIT_DATA[int(tower["type"])]
	var size_scale := float(unit["size"])
	var bob := sin(animation_time*2.5+float(tower["type"])*2.0)*2.0
	var pulse := 0.58+0.42*sin(animation_time*3.0+float(tower["type"]))
	draw_ellipse(p+Vector2(0,7),Vector2(28,9)*size_scale,Color(0.01,0.02,0.05,0.52))
	draw_circle(p,25.0*size_scale,Color(0.09,0.17,0.29))
	draw_arc(p,28.0*size_scale,0.0,TAU,36,Color(0.16,0.70,0.98,0.50+pulse*0.35),2.5)
	if tower_index == selected_tower_index:
		draw_arc(p,_tower_stat(tower,"range"),0.0,TAU,60,Color(0.31,0.83,1.0,0.19),2.0)
		draw_arc(p,35.0*size_scale,0.0,TAU,36,Color(0.72,0.96,1.0,0.95),2.5)
	if bool(unit["support"]):
		draw_arc(p,_tower_stat(tower,"range"),0.0,TAU,64,Color(0.24,1.0,0.62,0.15+pulse*0.10),3.0)
	if int(tower["type"]) == 0:
		draw_arc(p,42.0+pulse*10.0,animation_time*1.2,animation_time*1.2+PI*1.55,40,Color(1.0,0.43,0.20,0.70),2.0)
	if int(tower["type"]) == 2:
		draw_arc(p,34.0+pulse*6.0,0.0,TAU,40,Color(0.34,0.82,1.0,0.52),2.0)
	if unit_textures[int(tower["type"])] != null:
		var sprite_size := Vector2(84.0,110.0)*size_scale
		draw_texture_rect(unit_textures[int(tower["type"])],Rect2(p+Vector2(-sprite_size.x*0.5,-sprite_size.y+bob),sprite_size),false)
	for i in range(int(tower["level"])):
		draw_circle(p+Vector2(-10+i*10,28),3.3,Color(0.40,0.93,1.0))
	if bool(unit["support"]):
		for drone in range(3):
			var angle := animation_time*1.6+float(drone)*TAU/3.0
			draw_circle(p+Vector2(cos(angle)*42.0,sin(angle)*16.0-62.0),4.0,Color(0.34,1.0,0.68))


func _draw_enemy(enemy: Dictionary) -> void:
	var p: Vector2 = enemy["pos"]
	var kind := str(enemy["kind"])
	var bob := sin(animation_time*(4.8 if kind != "boss" else 2.5)+float(enemy["id"]))*2.0
	var tint := Color(1.0,1.0,1.0)
	var enemy_scale := 1.0
	match kind:
		"fast":
			tint = Color(0.78,1.0,0.77)
			enemy_scale = 0.76
		"armored":
			tint = Color(0.70,0.79,0.94)
			enemy_scale = 1.12
		"boss":
			tint = Color(1.0,0.69,0.77)
			enemy_scale = 1.65
	draw_ellipse(p+Vector2(0,4),Vector2(25,7)*enemy_scale,Color(0.02,0.02,0.04,0.50))
	if int(enemy["id"]) == selected_enemy_id:
		draw_arc(p,44.0*enemy_scale,0.0,TAU,36,Color(1.0,0.34,0.54,0.95),2.5)
	if toilet_texture != null:
		var sprite_size := Vector2(68.0,96.0)*enemy_scale
		draw_texture_rect(toilet_texture,Rect2(p+Vector2(-sprite_size.x*0.5,-sprite_size.y+bob),sprite_size),false,tint)
	var bar_w := 50.0*enemy_scale
	var ratio := clampf(float(enemy["hp"])/maxf(float(enemy["max_hp"]),1.0),0.0,1.0)
	draw_rect(Rect2(p+Vector2(-bar_w*0.5,-108.0*enemy_scale+bob),Vector2(bar_w,6)),Color(0.07,0.07,0.12))
	draw_rect(Rect2(p+Vector2(-bar_w*0.5,-108.0*enemy_scale+bob),Vector2(bar_w*ratio,6)),Color(0.26,0.93,0.65))
	draw_rect(Rect2(p+Vector2(-bar_w*0.5,-108.0*enemy_scale+bob),Vector2(bar_w,6)),Color(0.80,0.88,0.98,0.70),false,1.0)
	if float(enemy["stun_timer"]) > 0.0:
		draw_arc(p+Vector2(0,-68),25.0,animation_time,animation_time+TAU,24,Color(0.76,0.50,1.0,0.85),3.0)
	elif float(enemy["slow_timer"]) > 0.0:
		draw_arc(p+Vector2(0,-60),24.0,0.0,TAU,24,Color(0.37,0.86,1.0,0.72),2.0)
	if kind == "boss":
		draw_string(ThemeDB.fallback_font,p+Vector2(-18,-122),"BOSS",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color(1.0,0.82,0.86))


func draw_ellipse(center: Vector2, radii: Vector2, fill: Color) -> void:
	var points := PackedVector2Array()
	for i in range(20):
		var angle := TAU*float(i)/20.0
		points.append(center+Vector2(cos(angle)*radii.x,sin(angle)*radii.y))
	draw_colored_polygon(points,fill)
