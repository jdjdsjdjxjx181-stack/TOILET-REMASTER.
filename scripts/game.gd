extends Node2D

const WORLD_SIZE := Vector2(1280.0, 720.0)
const FIELD_RIGHT := 990.0
const FIELD_TOP := 154.0
const FIELD_BOTTOM := 555.0
const MAX_UNITS := 12
const TARGET_MODES := ["FIRST", "LAST", "STRONGEST", "WEAKEST"]

const UNIT_DATA := [
	{"name":"КАМЕРА-СТРАЖ", "short":"СТРАЖ", "cost":80, "damage":22.0, "reload":0.82, "range":218.0, "speed":650.0, "splash":0.0, "slow":0.0, "tint":Color(1.0,1.0,1.0), "size":1.0, "role":"Универсальный боец"},
	{"name":"СКОРОСТНОЙ КАМЕРАМЕН", "short":"РАШЕР", "cost":125, "damage":8.0, "reload":0.24, "range":174.0, "speed":840.0, "splash":0.0, "slow":0.0, "tint":Color(0.63,1.0,0.93), "size":0.82, "role":"Частые атаки"},
	{"name":"БРОНЕ-КАМЕРА", "short":"ТИТАН", "cost":260, "damage":76.0, "reload":1.75, "range":288.0, "speed":510.0, "splash":0.0, "slow":0.0, "tint":Color(0.82,0.72,1.0), "size":1.18, "role":"Мощный одиночный удар"},
	{"name":"ЭНЕРГО-КАМЕРА", "short":"ПУЛЬС", "cost":195, "damage":19.0, "reload":1.12, "range":196.0, "speed":455.0, "splash":54.0, "slow":0.32, "tint":Color(0.55,0.84,1.0), "size":0.98, "role":"Взрыв и замедление"}
]

var city_path := PackedVector2Array([
	Vector2(-35, 360), Vector2(145, 360), Vector2(145, 205),
	Vector2(340, 205), Vector2(340, 470), Vector2(555, 470),
	Vector2(555, 285), Vector2(760, 285), Vector2(760, 515),
	Vector2(940, 515)
])
var desert_path := PackedVector2Array([
	Vector2(-35, 495), Vector2(115, 495), Vector2(115, 245),
	Vector2(275, 245), Vector2(275, 525), Vector2(445, 525),
	Vector2(445, 180), Vector2(625, 180), Vector2(625, 440),
	Vector2(805, 440), Vector2(805, 285), Vector2(950, 285)
])

var path_points := PackedVector2Array()
var map_index := 0
var difficulty_index := 1
var enemies: Array[Dictionary] = []
var towers: Array[Dictionary] = []
var projectiles: Array[Dictionary] = []
var next_enemy_id := 1
var gold := 550
var lives := 20
var wave_number := 0
var spawn_left := 0
var spawn_timer := 0.0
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
var status_message := "Выбери бойцов внизу, расставь их рядом с маршрутом и начни волну."
var last_pointer := Vector2.ZERO

var guardian_texture: Texture2D
var toilet_texture: Texture2D

var stats_label: Label
var wave_label: Label
var status_label: Label
var detail_title: Label
var detail_info: Label
var upgrade_button: Button
var target_button: Button
var sell_button: Button
var wave_button: Button
var speed_button: Button
var pause_button: Button
var map_buttons: Array[Button] = []
var difficulty_buttons: Array[Button] = []
var unit_buttons: Array[Button] = []


func _ready() -> void:
	path_points = city_path
	guardian_texture = load("res://assets/guardian_unit.svg") as Texture2D
	toilet_texture = load("res://assets/enemy_toilet.svg") as Texture2D
	_build_interface()
	_apply_difficulty(1, false)
	_update_all_ui()
	_set_status(status_message)
	queue_redraw()


func _process(delta: float) -> void:
	animation_time += delta
	if not paused and not game_over:
		var step := delta * game_speed
		if wave_active:
			spawn_timer -= step
			if spawn_left > 0 and spawn_timer <= 0.0:
				_spawn_enemy()
				spawn_left -= 1
				spawn_timer = maxf(0.42, 1.08 - float(wave_number) * 0.035)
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
	top.position = Vector2(16, 12)
	top.size = Vector2(1248, 62)
	top.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.045, 0.105, 0.98), Color(0.10, 0.56, 0.79)))
	root.add_child(top)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 9)
	top.add_child(top_row)

	var title := Label.new()
	title.text = "TOILET REMASTER"
	title.custom_minimum_size = Vector2(205, 0)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.45, 0.88, 1.0))
	top_row.add_child(title)

	stats_label = Label.new()
	stats_label.custom_minimum_size = Vector2(205, 0)
	stats_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stats_label.add_theme_font_size_override("font_size", 16)
	stats_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	top_row.add_child(stats_label)

	wave_label = Label.new()
	wave_label.custom_minimum_size = Vector2(180, 0)
	wave_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	wave_label.add_theme_font_size_override("font_size", 16)
	wave_label.add_theme_color_override("font_color", Color(0.66, 0.88, 1.0))
	top_row.add_child(wave_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(spacer)

	wave_button = _make_button("НАЧАТЬ ВОЛНУ", Vector2(150, 44), Color(0.10, 0.48, 0.58))
	wave_button.pressed.connect(_on_wave_pressed)
	top_row.add_child(wave_button)

	speed_button = _make_button("×1", Vector2(66, 44), Color(0.20, 0.34, 0.52))
	speed_button.pressed.connect(_on_speed_pressed)
	top_row.add_child(speed_button)

	pause_button = _make_button("ПАУЗА", Vector2(82, 44), Color(0.31, 0.30, 0.56))
	pause_button.pressed.connect(_on_pause_pressed)
	top_row.add_child(pause_button)

	var reset_button := _make_button("СБРОС", Vector2(76, 44), Color(0.44, 0.22, 0.34))
	reset_button.pressed.connect(_on_reset_pressed)
	top_row.add_child(reset_button)

	_build_match_controls(root)
	_build_detail_panel(root)
	_build_hotbar(root)

	status_label = Label.new()
	status_label.position = Vector2(20, 565)
	status_label.size = Vector2(970, 32)
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 15)
	status_label.add_theme_color_override("font_color", Color(0.90, 0.94, 1.0))
	status_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.04, 0.08, 0.9))
	status_label.add_theme_constant_override("shadow_offset_x", 1)
	status_label.add_theme_constant_override("shadow_offset_y", 1)
	root.add_child(status_label)


func _build_match_controls(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 84)
	panel.size = Vector2(680, 62)
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.045, 0.105, 0.95), Color(0.12, 0.43, 0.66)))
	root.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	panel.add_child(row)

	var map_label := Label.new()
	map_label.text = "КАРТА"
	map_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	map_label.add_theme_font_size_override("font_size", 14)
	map_label.add_theme_color_override("font_color", Color(0.65, 0.83, 1.0))
	row.add_child(map_label)

	var city := _make_button("ГОРОД", Vector2(84, 40), Color(0.10, 0.40, 0.60))
	city.toggle_mode = true
	city.button_pressed = true
	city.pressed.connect(_on_map_pressed.bind(0))
	row.add_child(city)
	map_buttons.append(city)

	var desert := _make_button("ПУСТЫНЯ", Vector2(96, 40), Color(0.52, 0.32, 0.16))
	desert.toggle_mode = true
	desert.pressed.connect(_on_map_pressed.bind(1))
	row.add_child(desert)
	map_buttons.append(desert)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(2, 32)
	divider.color = Color(0.22, 0.43, 0.62, 0.8)
	row.add_child(divider)

	var diff_label := Label.new()
	diff_label.text = "СЛОЖНОСТЬ"
	diff_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	diff_label.add_theme_font_size_override("font_size", 13)
	diff_label.add_theme_color_override("font_color", Color(0.65, 0.83, 1.0))
	row.add_child(diff_label)

	var names := ["ЛЕГКО", "НОРМА", "СЛОЖНО"]
	var colors := [Color(0.12, 0.44, 0.31), Color(0.16, 0.36, 0.60), Color(0.52, 0.20, 0.34)]
	for i in range(3):
		var button := _make_button(names[i], Vector2(82, 40), colors[i])
		button.toggle_mode = true
		button.pressed.connect(_on_difficulty_pressed.bind(i))
		row.add_child(button)
		difficulty_buttons.append(button)


func _build_detail_panel(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(1012, 84)
	panel.size = Vector2(252, 520)
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.045, 0.105, 0.97), Color(0.18, 0.57, 0.78)))
	root.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	panel.add_child(column)

	detail_title = Label.new()
	detail_title.text = "ОТРЯД И ПАРАМЕТРЫ"
	detail_title.add_theme_font_size_override("font_size", 19)
	detail_title.add_theme_color_override("font_color", Color(0.47, 0.88, 1.0))
	column.add_child(detail_title)

	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 2)
	line.color = Color(0.20, 0.52, 0.76, 0.85)
	column.add_child(line)

	detail_info = Label.new()
	detail_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_info.add_theme_font_size_override("font_size", 15)
	detail_info.add_theme_color_override("font_color", Color(0.91, 0.95, 1.0))
	column.add_child(detail_info)

	upgrade_button = _make_button("УЛУЧШИТЬ", Vector2(220, 42), Color(0.10, 0.49, 0.39))
	upgrade_button.pressed.connect(_on_upgrade_pressed)
	column.add_child(upgrade_button)

	target_button = _make_button("ЦЕЛЬ: FIRST", Vector2(220, 42), Color(0.19, 0.37, 0.59))
	target_button.pressed.connect(_on_target_pressed)
	column.add_child(target_button)

	sell_button = _make_button("ПРОДАТЬ", Vector2(220, 42), Color(0.49, 0.22, 0.32))
	sell_button.pressed.connect(_on_sell_pressed)
	column.add_child(sell_button)


func _build_hotbar(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 608)
	panel.size = Vector2(980, 98)
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.045, 0.105, 0.98), Color(0.13, 0.50, 0.72)))
	root.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)

	var accents := [Color(0.10,0.48,0.67), Color(0.12,0.48,0.39), Color(0.43,0.30,0.66), Color(0.13,0.38,0.63)]
	for i in range(UNIT_DATA.size()):
		var unit: Dictionary = UNIT_DATA[i]
		var dps := float(unit["damage"]) / float(unit["reload"])
		var button := _make_button("%s\n$%d  ·  DPS %.1f\n%s" % [unit["short"], int(unit["cost"]), dps, unit["role"]], Vector2(232, 76), accents[i])
		button.toggle_mode = true
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(_on_unit_card_pressed.bind(i))
		row.add_child(button)
		unit_buttons.append(button)


func _panel_style(fill: Color, outline: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(2)
	style.set_corner_radius_all(13)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	style.shadow_color = Color(0.0, 0.01, 0.04, 0.55)
	style.shadow_size = 5
	style.shadow_offset = Vector2(0, 3)
	return style


func _make_button(text_value: String, minimum_size: Vector2, fill: Color) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = minimum_size
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color(0.82, 0.95, 1.0))
	var normal := StyleBoxFlat.new()
	normal.bg_color = fill.darkened(0.16)
	normal.border_color = fill.lightened(0.45)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(10)
	normal.shadow_color = Color(0.0, 0.01, 0.04, 0.55)
	normal.shadow_size = 4
	normal.shadow_offset = Vector2(0, 3)
	normal.content_margin_left = 6
	normal.content_margin_right = 6
	normal.content_margin_top = 5
	normal.content_margin_bottom = 5
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill.lightened(0.06)
	hover.border_color = Color(0.60, 0.94, 1.0)
	hover.set_border_width_all(3)
	hover.shadow_size = 6
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = fill.darkened(0.30)
	pressed.shadow_size = 1
	pressed.shadow_offset = Vector2(0, 1)
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.08, 0.11, 0.17, 0.84)
	disabled.border_color = Color(0.18, 0.27, 0.39, 0.7)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", hover)
	return button


func _on_map_pressed(index: int) -> void:
	if wave_number > 0 or wave_active:
		_set_status("Карту можно сменить до запуска первой волны. Нажми «Сброс», чтобы начать заново.")
		return
	map_index = clampi(index, 0, 1)
	path_points = city_path if map_index == 0 else desert_path
	for i in range(map_buttons.size()):
		map_buttons[i].button_pressed = i == map_index
	_reset_match(false)
	_set_status("Выбрана карта: %s. Расставь отряд возле дороги." % ("ГОРОД" if map_index == 0 else "ПУСТЫНЯ"))
	queue_redraw()


func _on_difficulty_pressed(index: int) -> void:
	if wave_number > 0 or wave_active:
		_set_status("Сложность фиксируется после первой волны. Сбрось матч, чтобы изменить её.")
		return
	_apply_difficulty(index, true)


func _apply_difficulty(index: int, show_message: bool) -> void:
	difficulty_index = clampi(index, 0, 2)
	var starting_gold := [650, 550, 475]
	var starting_lives := [25, 20, 15]
	gold = starting_gold[difficulty_index]
	lives = starting_lives[difficulty_index]
	for i in range(difficulty_buttons.size()):
		difficulty_buttons[i].button_pressed = i == difficulty_index
		difficulty_buttons[i].disabled = wave_number > 0 or wave_active
	_update_hud()
	if show_message:
		_set_status("Сложность выбрана. Стартовый запас: %d кредитов · ядро: %d HP." % [gold, lives])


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
			_set_status("Не хватает кредитов для %s. Нужно %d." % [unit["name"], int(unit["cost"])])
		else:
			_set_status("Выбран %s. Коснись свободной площадки рядом с дорогой." % unit["name"])
	else:
		_set_status("Выбор бойца отменён.")
	_update_detail_panel()
	queue_redraw()


func _on_wave_pressed() -> void:
	if game_over or campaign_won or wave_active:
		return
	if wave_number >= 10:
		return
	wave_number += 1
	wave_active = true
	wave_complete = false
	spawn_left = 6 + wave_number * 2
	spawn_timer = 0.15
	boss_pending = wave_number == 5 or wave_number == 10
	boss_spawned = false
	wave_button.disabled = true
	wave_button.text = "ВОЛНА %d" % wave_number
	for button in difficulty_buttons:
		button.disabled = true
	for button in map_buttons:
		button.disabled = true
	placing_type = -1
	_set_hotbar_selection()
	_set_status("ВОЛНА %d: противники идут по маршруту. Размещай бойцов и усиливай линию обороны." % wave_number)


func _on_speed_pressed() -> void:
	game_speed = 2.0 if is_equal_approx(game_speed, 1.0) else 1.0
	speed_button.text = "×2" if game_speed > 1.0 else "×1"
	_set_status("Скорость матча: ×%d." % int(game_speed))


func _on_pause_pressed() -> void:
	paused = not paused
	pause_button.text = "ПРОДОЛЖИТЬ" if paused else "ПАУЗА"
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
	wave_button.disabled = false
	wave_button.text = "НАЧАТЬ ВОЛНУ"
	speed_button.text = "×1"
	pause_button.text = "ПАУЗА"
	for button in map_buttons:
		button.disabled = false
	for button in difficulty_buttons:
		button.disabled = false
	_set_hotbar_selection()
	_apply_difficulty(difficulty_index, false)
	if show_message:
		_set_status("Матч сброшен. Выбери сложность, размести отряд и начинай заново.")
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
	if point.x > FIELD_RIGHT or point.y < FIELD_TOP or point.y > FIELD_BOTTOM:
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
	if point.x < 22 or point.x > 970 or point.y < 164 or point.y > 552:
		_set_status("Выбери площадку на игровом поле.")
		return
	if _distance_to_path(point) < 56.0:
		_set_status("Слишком близко к маршруту. Оставь дорогу свободной.")
		return
	for tower in towers:
		if Vector2(tower["pos"]).distance_to(point) < 58.0:
			_set_status("Бойцы стоят слишком близко друг к другу.")
			return
	if towers.size() >= MAX_UNITS:
		_set_status("Лимит отряда достигнут.")
		return
	if gold < cost:
		_set_status("Не хватает кредитов. Нужно ещё %d." % (cost - gold))
		return
	gold -= cost
	towers.append({
		"pos": point,
		"type": placing_type,
		"level": 1,
		"cooldown": 0.25,
		"priority": "FIRST",
		"invested": cost,
		"angle": -PI / 2.0
	})
	selected_tower_index = towers.size() - 1
	selected_enemy_id = -1
	placing_type = -1
	_set_hotbar_selection()
	_set_status("%s размещён. Коснись бойца, чтобы открыть его прокачку." % unit["name"])
	_update_all_ui()
	queue_redraw()


func _try_select_field_object(point: Vector2) -> void:
	for i in range(towers.size() - 1, -1, -1):
		if Vector2(towers[i]["pos"]).distance_to(point) < 42.0:
			selected_tower_index = i
			selected_enemy_id = -1
			_set_status("%s выбран. Настраивай улучшения и приоритет цели." % UNIT_DATA[int(towers[i]["type"])]["name"])
			_update_detail_panel()
			return
	for enemy in enemies:
		var size := 62.0 if enemy["kind"] == "boss" else 42.0
		if Vector2(enemy["pos"]).distance_to(point) < size:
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
	for i in range(path_points.size() - 1):
		var a: Vector2 = path_points[i]
		var b: Vector2 = path_points[i + 1]
		var segment := b - a
		var t := clampf((point - a).dot(segment) / maxf(segment.length_squared(), 0.001), 0.0, 1.0)
		best = minf(best, point.distance_to(a + segment * t))
	return best


func _wave_health_multiplier() -> float:
	var difficulty := [0.78, 1.0, 1.42]
	return difficulty[difficulty_index] * (1.0 + float(wave_number - 1) * 0.22)


func _spawn_enemy() -> void:
	var kind := "normal"
	if wave_number >= 3 and next_enemy_id % 5 == 0:
		kind = "fast"
	elif wave_number >= 4 and next_enemy_id % 4 == 0:
		kind = "armored"
	var hp_scale := _wave_health_multiplier()
	var enemy_hp := (42.0 + float(wave_number) * 22.0) * hp_scale
	var enemy_speed := 72.0 + float(wave_number) * 2.7
	var reward := 10 + wave_number * 2
	if kind == "fast":
		enemy_hp *= 0.58
		enemy_speed *= 1.55
		reward += 4
	elif kind == "armored":
		enemy_hp *= 2.35
		enemy_speed *= 0.72
		reward += 10
	enemies.append({
		"id": next_enemy_id,
		"kind": kind,
		"pos": path_points[0],
		"segment": 0,
		"progress": 0.0,
		"hp": enemy_hp,
		"max_hp": enemy_hp,
		"speed": enemy_speed,
		"reward": reward,
		"slow_timer": 0.0,
		"slow_factor": 1.0
	})
	next_enemy_id += 1


func _spawn_boss() -> void:
	var hp := 1450.0 * _wave_health_multiplier() * (1.0 if wave_number == 5 else 1.55)
	enemies.append({
		"id": next_enemy_id,
		"kind": "boss",
		"pos": path_points[0],
		"segment": 0,
		"progress": 0.0,
		"hp": hp,
		"max_hp": hp,
		"speed": 42.0 + float(wave_number) * 1.4,
		"reward": 180 + wave_number * 12,
		"slow_timer": 0.0,
		"slow_factor": 1.0
	})
	next_enemy_id += 1
	_set_status("ВНИМАНИЕ: на маршрут вышел БОСС! Сфокусируй на нём сильных бойцов.")


func _update_enemies(step: float) -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var enemy: Dictionary = enemies[i]
		if float(enemy["slow_timer"]) > 0.0:
			enemy["slow_timer"] = maxf(0.0, float(enemy["slow_timer"]) - step)
			if float(enemy["slow_timer"]) <= 0.0:
				enemy["slow_factor"] = 1.0
		var movement_left := float(enemy["speed"]) * float(enemy["slow_factor"]) * step
		var moved := movement_left
		var escaped := false
		while movement_left > 0.0:
			var segment_index := int(enemy["segment"])
			if segment_index >= path_points.size() - 1:
				escaped = true
				break
			var current_pos: Vector2 = enemy["pos"]
			var destination: Vector2 = path_points[segment_index + 1]
			var direction := destination - current_pos
			var distance := direction.length()
			if distance <= movement_left:
				enemy["pos"] = destination
				enemy["segment"] = segment_index + 1
				movement_left -= distance
			else:
				enemy["pos"] = current_pos + direction.normalized() * movement_left
				movement_left = 0.0
		enemy["progress"] = float(enemy["progress"]) + moved - movement_left
		if escaped or int(enemy["segment"]) >= path_points.size() - 1:
			enemies.remove_at(i)
			lives -= 1
			if selected_enemy_id == int(enemy["id"]):
				selected_enemy_id = -1
			if lives <= 0:
				lives = 0
				game_over = true
				wave_active = false
				wave_button.disabled = true
				wave_button.text = "ПОРАЖЕНИЕ"
				_set_status("Ядро базы потеряно. Нажми «СБРОС», чтобы повторить матч.")
		else:
			enemies[i] = enemy


func _tower_stat(tower: Dictionary, key: String) -> float:
	var unit: Dictionary = UNIT_DATA[int(tower["type"])]
	var level := int(tower["level"])
	match key:
		"damage":
			return float(unit["damage"]) * pow(1.68, float(level - 1))
		"reload":
			return maxf(0.12, float(unit["reload"]) * pow(0.91, float(level - 1)))
		"range":
			return float(unit["range"]) + float(level - 1) * 17.0
		"splash":
			return float(unit["splash"]) + float(level - 1) * 8.0
		"slow":
			return minf(0.62, float(unit["slow"]) + float(level - 1) * 0.08)
	return 0.0


func _choose_target(tower: Dictionary) -> Dictionary:
	var tower_pos: Vector2 = tower["pos"]
	var radius := _tower_stat(tower, "range")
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
		tower["cooldown"] = maxf(0.0, float(tower["cooldown"]) - step)
		var target := _choose_target(tower)
		if not target.is_empty():
			var target_pos: Vector2 = target["pos"]
			var direction := target_pos - Vector2(tower["pos"])
			tower["angle"] = direction.angle()
			if float(tower["cooldown"]) <= 0.0:
				var unit: Dictionary = UNIT_DATA[int(tower["type"])]
				projectiles.append({
					"pos": Vector2(tower["pos"]) + direction.normalized() * 18.0,
					"target_id": int(target["id"]),
					"speed": float(unit["speed"]),
					"damage": _tower_stat(tower, "damage"),
					"splash": _tower_stat(tower, "splash"),
					"slow": _tower_stat(tower, "slow"),
					"color": unit["tint"]
				})
				tower["cooldown"] = _tower_stat(tower, "reload")
		towers[i] = tower


func _find_enemy_index(enemy_id: int) -> int:
	for i in range(enemies.size()):
		if int(enemies[i]["id"]) == enemy_id:
			return i
	return -1


func _damage_enemy(index: int, amount: float, slow: float) -> void:
	if index < 0 or index >= enemies.size():
		return
	var enemy: Dictionary = enemies[index]
	enemy["hp"] = float(enemy["hp"]) - amount
	if slow > 0.0:
		enemy["slow_timer"] = 1.45
		enemy["slow_factor"] = 1.0 - slow
	if float(enemy["hp"]) <= 0.0:
		gold += int(enemy["reward"])
		if selected_enemy_id == int(enemy["id"]):
			selected_enemy_id = -1
		enemies.remove_at(index)
	else:
		enemies[index] = enemy


func _update_projectiles(step: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var projectile: Dictionary = projectiles[i]
		var target_index := _find_enemy_index(int(projectile["target_id"]))
		if target_index < 0:
			projectiles.remove_at(i)
			continue
		var target_pos: Vector2 = enemies[target_index]["pos"]
		var position: Vector2 = projectile["pos"]
		var direction := target_pos - position
		var travel := float(projectile["speed"]) * step
		if direction.length() <= travel + 8.0:
			var splash := float(projectile["splash"])
			var damage := float(projectile["damage"])
			var slow := float(projectile["slow"])
			if splash > 0.0:
				var impact := target_pos
				for e in range(enemies.size() - 1, -1, -1):
					if Vector2(enemies[e]["pos"]).distance_to(impact) <= splash:
						_damage_enemy(e, damage, slow)
			else:
				_damage_enemy(target_index, damage, slow)
			projectiles.remove_at(i)
		else:
			projectile["pos"] = position + direction.normalized() * travel
			projectiles[i] = projectile


func _finish_wave() -> void:
	wave_active = false
	wave_complete = true
	var bonus := 45 + wave_number * 22
	gold += bonus
	if wave_number >= 10:
		campaign_won = true
		wave_button.disabled = true
		wave_button.text = "ПОБЕДА!"
		_set_status("КАМПАНИЯ ПРОЙДЕНА! Босс повержен. Бонус за финальную волну: %d кредитов." % bonus)
	else:
		wave_button.disabled = false
		wave_button.text = "СЛЕДУЮЩАЯ ВОЛНА"
		_set_status("Волна %d отбита! Бонус: %d кредитов. Улучши отряд и продолжай." % [wave_number, bonus])


func _on_upgrade_pressed() -> void:
	if selected_tower_index < 0 or selected_tower_index >= towers.size():
		return
	var tower: Dictionary = towers[selected_tower_index]
	var level := int(tower["level"])
	if level >= 3:
		_set_status("Этот боец уже достиг максимального уровня.")
		return
	var unit: Dictionary = UNIT_DATA[int(tower["type"])]
	var cost := int(ceil(float(unit["cost"]) * (1.30 if level == 1 else 2.05)))
	if gold < cost:
		_set_status("Для улучшения нужно ещё %d кредитов." % (cost - gold))
		return
	gold -= cost
	tower["level"] = level + 1
	tower["invested"] = int(tower["invested"]) + cost
	towers[selected_tower_index] = tower
	_set_status("%s улучшен до уровня %d." % [unit["name"], level + 1])
	_update_all_ui()
	queue_redraw()


func _on_target_pressed() -> void:
	if selected_tower_index < 0 or selected_tower_index >= towers.size():
		return
	var tower: Dictionary = towers[selected_tower_index]
	var idx := TARGET_MODES.find(str(tower["priority"]))
	idx = (idx + 1) % TARGET_MODES.size()
	tower["priority"] = TARGET_MODES[idx]
	towers[selected_tower_index] = tower
	_set_status("Приоритет цели: %s." % TARGET_MODES[idx])
	_update_detail_panel()


func _on_sell_pressed() -> void:
	if selected_tower_index < 0 or selected_tower_index >= towers.size():
		return
	var tower: Dictionary = towers[selected_tower_index]
	var refund := int(floor(float(tower["invested"]) * 0.70))
	var unit: Dictionary = UNIT_DATA[int(tower["type"])]
	gold += refund
	towers.remove_at(selected_tower_index)
	selected_tower_index = -1
	_set_status("%s продан. Возвращено %d кредитов." % [unit["name"], refund])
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
		stats_label.text = "◆ %d    ❤ %d    ОТРЯД %d/%d" % [gold, lives, towers.size(), MAX_UNITS]
	if is_instance_valid(wave_label):
		var state := "ПАУЗА" if paused else ("БОЙ" if wave_active else ("ПОБЕДА" if campaign_won else "ПОДГОТОВКА"))
		wave_label.text = "ВОЛНА %d/10  ·  %s" % [wave_number, state]


func _update_detail_panel() -> void:
	if not is_instance_valid(detail_title) or not is_instance_valid(detail_info):
		return
	if selected_tower_index >= 0 and selected_tower_index < towers.size():
		var tower: Dictionary = towers[selected_tower_index]
		var unit: Dictionary = UNIT_DATA[int(tower["type"])]
		var damage := _tower_stat(tower, "damage")
		var reload := _tower_stat(tower, "reload")
		var radius := _tower_stat(tower, "range")
		var dps := damage / reload
		var level := int(tower["level"])
		detail_title.text = "%s  ·  LV.%d" % [unit["short"], level]
		detail_info.text = "%s\n%s\n\nУРОН: %.1f\nDPS: %.1f / сек\nРАДИУС: %.0f\nПЕРЕЗАРЯДКА: %.2f сек\n\nПРИОРИТЕТ: %s\nВложено: %d кредитов" % [unit["name"], unit["role"], damage, dps, radius, reload, tower["priority"], int(tower["invested"])]
		upgrade_button.visible = true
		target_button.visible = true
		sell_button.visible = true
		if level < 3:
			var cost := int(ceil(float(unit["cost"]) * (1.30 if level == 1 else 2.05)))
			upgrade_button.text = "УЛУЧШИТЬ · %d" % cost
			upgrade_button.disabled = gold < cost or game_over
		else:
			upgrade_button.text = "МАКСИМАЛЬНЫЙ УРОВЕНЬ"
			upgrade_button.disabled = true
		target_button.text = "ЦЕЛЬ: %s" % tower["priority"]
		sell_button.text = "ПРОДАТЬ · +%d" % int(floor(float(tower["invested"]) * 0.70))
		sell_button.disabled = game_over
		return
	for enemy in enemies:
		if int(enemy["id"]) == selected_enemy_id:
			var kind_names := {"normal":"ОБЫЧНЫЙ ТУАЛЕТ","fast":"БЫСТРЫЙ ТУАЛЕТ","armored":"БРОНИРОВАННЫЙ ТУАЛЕТ","boss":"БОСС"}
			detail_title.text = str(kind_names.get(str(enemy["kind"]), "ПРОТИВНИК"))
			detail_info.text = "ЗДОРОВЬЕ\n%.0f / %.0f HP\n\nСКОРОСТЬ: %.0f\nНАГРАДА: %d кредитов\n\nПротивник движется по маршруту к базе. Не дай ему добраться до ядра." % [float(enemy["hp"]), float(enemy["max_hp"]), float(enemy["speed"]), int(enemy["reward"])]
			upgrade_button.visible = false
			target_button.visible = false
			sell_button.visible = false
			return
	detail_title.text = "ОТРЯД И ПАРАМЕТРЫ"
	detail_info.text = "ВЫБЕРИ БОЙЦА ВНИЗУ\n\n1. Коснись карточки, чтобы взять юнита.\n2. Размести его на свободной площадке рядом с дорогой.\n3. Коснись бойца на поле для прокачки.\n\nУлучшения усиливают урон и радиус. Продажа возвращает 70% вложенных кредитов.\n\nБОССЫ: волны 5 и 10."
	upgrade_button.visible = false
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
	for tower in towers:
		_draw_tower(tower)
	for enemy in enemies:
		_draw_enemy(enemy)
	for projectile in projectiles:
		var p: Vector2 = projectile["pos"]
		var color: Color = projectile["color"]
		draw_circle(p, 8.0, Color(color.r, color.g, color.b, 0.22))
		draw_circle(p, 4.5, color)
		draw_circle(p, 2.0, Color.WHITE)
	if placing_type >= 0:
		var pointer := last_pointer
		if pointer == Vector2.ZERO:
			pointer = get_global_mouse_position()
		draw_circle(pointer, 26.0, Color(0.25, 0.82, 1.0, 0.14))
		draw_arc(pointer, 28.0, 0.0, TAU, 40, Color(0.48, 0.92, 1.0, 0.88), 2.0)


func _draw_city_background() -> void:
	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color(0.035, 0.065, 0.12))
	for x in range(0, 1000, 42):
		draw_line(Vector2(x, 150), Vector2(x, 560), Color(0.12, 0.27, 0.38, 0.30), 1.0)
	for y in range(150, 570, 42):
		draw_line(Vector2(0, y), Vector2(1000, y), Color(0.12, 0.27, 0.38, 0.30), 1.0)
	for i in range(18):
		var x := float((i * 181 + 33) % 970)
		var y := float(160 + ((i * 97 + 23) % 400))
		var w := float(34 + (i % 3) * 17)
		var h := float(28 + (i % 4) * 12)
		var rect := Rect2(x, y, w, h)
		draw_rect(rect, Color(0.035, 0.10, 0.18, 0.92))
		draw_rect(rect, Color(0.12, 0.32, 0.46, 0.8), false, 2.0)
		for wx in range(2):
			draw_rect(Rect2(x + 7 + wx * 15, y + 7, 7, 6), Color(0.17, 0.67, 0.84, 0.70))
			draw_rect(Rect2(x + 7 + wx * 15, y + 19, 7, 6), Color(0.48, 0.35, 0.80, 0.60))
	for i in range(12):
		var sx := float((i * 79 + 19) % 970)
		var sy := float(160 + ((i * 61 + 38) % 390))
		draw_circle(Vector2(sx, sy), 2.0, Color(0.38, 0.78, 0.95, 0.42))


func _draw_desert_background() -> void:
	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color(0.68, 0.43, 0.26))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 155), Vector2(175, 150), Vector2(330, 190), Vector2(510, 142),
		Vector2(700, 184), Vector2(1000, 135), Vector2(1000, 310), Vector2(0, 310)
	]), Color(0.79, 0.55, 0.34))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 470), Vector2(180, 430), Vector2(360, 480), Vector2(570, 438),
		Vector2(770, 480), Vector2(1000, 430), Vector2(1000, 600), Vector2(0, 600)
	]), Color(0.77, 0.49, 0.29))
	for i in range(30):
		var x := float((i * 137 + 27) % 990)
		var y := float(160 + ((i * 89 + 43) % 400))
		draw_line(Vector2(x, y), Vector2(x + 24, y - 4), Color(0.98, 0.75, 0.50, 0.28), 2.0)
	for i in range(14):
		var x := float((i * 211 + 61) % 960)
		var y := float(165 + ((i * 127 + 17) % 390))
		draw_colored_polygon(PackedVector2Array([
			Vector2(x - 20, y + 8), Vector2(x - 10, y - 13),
			Vector2(x + 7, y - 18), Vector2(x + 20, y + 9)
		]), Color(0.43, 0.28, 0.21))
	_draw_cactus(Vector2(72, 254))
	_draw_cactus(Vector2(405, 148))
	_draw_cactus(Vector2(890, 550))
	_draw_cactus(Vector2(930, 210))
	_draw_desert_ruin(Vector2(710, 150))


func _draw_cactus(p: Vector2) -> void:
	draw_rect(Rect2(p + Vector2(-5, -28), Vector2(10, 43)), Color(0.15, 0.36, 0.24))
	draw_rect(Rect2(p + Vector2(-15, -16), Vector2(9, 20)), Color(0.18, 0.44, 0.28))
	draw_rect(Rect2(p + Vector2(-20, -20), Vector2(8, 8)), Color(0.18, 0.44, 0.28))
	draw_rect(Rect2(p + Vector2(6, -7), Vector2(9, 18)), Color(0.18, 0.44, 0.28))
	draw_rect(Rect2(p + Vector2(10, -14), Vector2(8, 8)), Color(0.18, 0.44, 0.28))
	draw_line(p + Vector2(0, -25), p + Vector2(0, 11), Color(0.56, 0.75, 0.42), 2.0)


func _draw_desert_ruin(p: Vector2) -> void:
	draw_rect(Rect2(p + Vector2(-33, -22), Vector2(68, 43)), Color(0.40, 0.27, 0.21))
	draw_rect(Rect2(p + Vector2(-39, -28), Vector2(80, 10)), Color(0.63, 0.41, 0.28))
	draw_rect(Rect2(p + Vector2(-15, -8), Vector2(17, 28)), Color(0.14, 0.27, 0.34))
	draw_rect(Rect2(p + Vector2(11, -7), Vector2(13, 9)), Color(0.28, 0.72, 0.85))


func _draw_road() -> void:
	var shadow := Color(0.07, 0.09, 0.15) if map_index == 0 else Color(0.34, 0.23, 0.18)
	var road := Color(0.20, 0.29, 0.41) if map_index == 0 else Color(0.49, 0.36, 0.27)
	var edge := Color(0.43, 0.67, 0.80) if map_index == 0 else Color(0.94, 0.73, 0.49)
	draw_polyline(path_points, shadow, 100.0, true)
	draw_polyline(path_points, road, 82.0, true)
	draw_polyline(path_points, edge, 3.0, true)
	for i in range(path_points.size() - 1):
		var a: Vector2 = path_points[i]
		var b: Vector2 = path_points[i + 1]
		var distance := a.distance_to(b)
		var count := int(distance / 42.0)
		for j in range(1, count):
			var t := float(j) / float(count)
			draw_circle(a.lerp(b, t), 2.2, Color(0.84, 0.91, 1.0, 0.42))
	draw_circle(path_points[0], 24.0, Color(0.12, 0.57, 0.83, 0.7))
	draw_circle(path_points[0], 13.0, Color(0.25, 0.87, 1.0))
	draw_circle(path_points[path_points.size() - 1], 29.0, Color(0.74, 0.18, 0.36, 0.78))
	draw_circle(path_points[path_points.size() - 1], 17.0, Color(1.0, 0.34, 0.52))
	draw_arc(path_points[path_points.size() - 1], 34.0, 0.0, TAU, 36, Color(1.0, 0.64, 0.74, 0.85), 2.0)


func _draw_tower(tower: Dictionary) -> void:
	var p: Vector2 = tower["pos"]
	var unit: Dictionary = UNIT_DATA[int(tower["type"])]
	var size_scale := float(unit["size"])
	var bob := sin(animation_time * 2.5 + float(tower["type"]) * 2.0) * 1.7
	var pulse := 0.58 + 0.42 * sin(animation_time * 3.0 + float(tower["type"]))
	draw_circle(p + Vector2(0, 6), 28.0 * size_scale, Color(0.01, 0.02, 0.05, 0.50))
	draw_circle(p, 25.0 * size_scale, Color(0.09, 0.17, 0.29))
	draw_arc(p, 27.0 * size_scale, 0.0, TAU, 36, Color(0.16, 0.70, 0.98, 0.50 + pulse * 0.35), 2.5)
	if towers.find(tower) == selected_tower_index:
		draw_arc(p, _tower_stat(tower, "range"), 0.0, TAU, 60, Color(0.31, 0.83, 1.0, 0.20), 2.0)
		draw_arc(p, 33.0 * size_scale, 0.0, TAU, 36, Color(0.72, 0.96, 1.0, 0.95), 2.5)
	if guardian_texture != null:
		var sprite_size := Vector2(76.0, 92.0) * size_scale
		draw_texture_rect(guardian_texture, Rect2(p + Vector2(-sprite_size.x * 0.5, -sprite_size.y + bob), sprite_size), false, unit["tint"])
	else:
		draw_circle(p + Vector2(0, -42 + bob), 21, unit["tint"])
	var level := int(tower["level"])
	for i in range(level):
		draw_circle(p + Vector2(-10 + i * 10, 27), 3.0, Color(0.40, 0.93, 1.0))


func _draw_enemy(enemy: Dictionary) -> void:
	var p: Vector2 = enemy["pos"]
	var kind := str(enemy["kind"])
	var bob := sin(animation_time * (4.8 if kind != "boss" else 2.5) + float(enemy["id"])) * 2.0
	var tint := Color(1.0, 1.0, 1.0)
	var enemy_scale := 1.0
	match kind:
		"fast":
			tint = Color(0.78, 1.0, 0.77)
			enemy_scale = 0.76
		"armored":
			tint = Color(0.70, 0.79, 0.94)
			enemy_scale = 1.12
		"boss":
			tint = Color(1.0, 0.69, 0.77)
			enemy_scale = 1.65
	draw_ellipse(p + Vector2(0, 4), Vector2(25, 7) * enemy_scale, Color(0.02, 0.02, 0.04, 0.50))
	if int(enemy["id"]) == selected_enemy_id:
		draw_arc(p, 43.0 * enemy_scale, 0.0, TAU, 36, Color(1.0, 0.34, 0.54, 0.95), 2.5)
	if toilet_texture != null:
		var sprite_size := Vector2(66.0, 94.0) * enemy_scale
		draw_texture_rect(toilet_texture, Rect2(p + Vector2(-sprite_size.x * 0.5, -sprite_size.y + bob), sprite_size), false, tint)
	else:
		draw_circle(p + Vector2(0, -40), 22.0 * enemy_scale, Color(0.94, 0.95, 1.0))
	var bar_w := 48.0 * enemy_scale
	var ratio := clampf(float(enemy["hp"]) / maxf(float(enemy["max_hp"]), 1.0), 0.0, 1.0)
	draw_rect(Rect2(p + Vector2(-bar_w * 0.5, -105.0 * enemy_scale + bob), Vector2(bar_w, 6)), Color(0.07, 0.07, 0.12))
	draw_rect(Rect2(p + Vector2(-bar_w * 0.5, -105.0 * enemy_scale + bob), Vector2(bar_w * ratio, 6)), Color(0.26, 0.93, 0.65))
	draw_rect(Rect2(p + Vector2(-bar_w * 0.5, -105.0 * enemy_scale + bob), Vector2(bar_w, 6)), Color(0.80, 0.88, 0.98, 0.70), false, 1.0)
	if kind == "boss":
		draw_string(ThemeDB.fallback_font, p + Vector2(-18, -119), "BOSS", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.82, 0.86))


func draw_ellipse(center: Vector2, radii: Vector2, fill: Color) -> void:
	var points := PackedVector2Array()
	for i in range(20):
		var angle := TAU * float(i) / 20.0
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	draw_colored_polygon(points, fill)
