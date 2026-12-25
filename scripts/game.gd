extends Node2D

const WORLD_SIZE := Vector2(1280.0, 720.0)
const BUILD_COST := 50
const TOWER_DAMAGE := 14.0
const TOWER_RELOAD := 0.72
const TOWER_RANGE := 205.0
const TOWER_PROJECTILE_SPEED := 470.0

var city_path_points := PackedVector2Array([
	Vector2(-45, 390),
	Vector2(185, 390),
	Vector2(185, 220),
	Vector2(440, 220),
	Vector2(440, 500),
	Vector2(720, 500),
	Vector2(720, 330),
	Vector2(920, 330)
])

var desert_path_points := PackedVector2Array([
	Vector2(-50, 520),
	Vector2(145, 520),
	Vector2(145, 355),
	Vector2(315, 355),
	Vector2(315, 555),
	Vector2(500, 555),
	Vector2(500, 245),
	Vector2(680, 245),
	Vector2(680, 470),
	Vector2(845, 470),
	Vector2(845, 320),
	Vector2(950, 320)
])

var path_points := PackedVector2Array()
var map_index := 0

var enemies: Array[Dictionary] = []
var towers: Array[Dictionary] = []
var bullets: Array[Dictionary] = []

var gold := 120
var lives := 10
var next_enemy_id := 1
var spawn_left := 0
var spawn_timer := 0.0
var game_speed := 1.0
var animation_time := 0.0

var wave_enemy_count := 8
var enemy_base_hp := 42.0
var enemy_base_speed := 72.0
var enemy_reward := 10
var spawn_interval := 1.05

var difficulty_index := 1
var wave_started := false
var wave_active := false
var wave_complete := false
var build_mode := false
var game_over := false

var selected_tower_index := -1
var selected_enemy_id := -1

var tower_texture: Texture2D
var enemy_texture: Texture2D

var stats_label: Label
var status_label: Label
var unit_title_label: Label
var unit_info_label: Label
var build_button: Button
var wave_button: Button
var speed_button: Button
var reset_button: Button
var city_map_button: Button
var desert_map_button: Button
var difficulty_buttons: Array[Button] = []


func _ready() -> void:
	path_points = city_path_points
	tower_texture = load("res://assets/tower_guardian.svg") as Texture2D
	enemy_texture = load("res://assets/toilet_humanoid.svg") as Texture2D
	_build_ui()
	_apply_difficulty(1, false)
	_update_hud()
	_update_unit_panel()
	_set_status("База на связи. Выбери сложность, построй защиту и запускай волну.")
	queue_redraw()


func _process(delta: float) -> void:
	animation_time += delta

	if not game_over:
		var step := delta * game_speed

		if wave_active:
			spawn_timer -= step
			if spawn_left > 0 and spawn_timer <= 0.0:
				_spawn_enemy()
				spawn_left -= 1
				spawn_timer = spawn_interval

			if spawn_left == 0 and enemies.is_empty():
				wave_active = false
				wave_complete = true
				wave_button.text = "ВОЛНА ОТБИТА"
				wave_button.disabled = true
				_set_status("Победа! Первая волна отбита. Можно проверить башню и сложность заново.")

		_update_enemies(step)
		_update_towers(step)
		_update_bullets(step)

	_update_hud()
	_update_unit_panel()
	queue_redraw()


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(20, 16)
	top_panel.size = Vector2(1240, 82)
	top_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.065, 0.14, 0.97)))
	root.add_child(top_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	top_panel.add_child(row)

	var title := Label.new()
	title.text = "TOILET REMASTER"
	title.custom_minimum_size = Vector2(185, 0)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.43, 0.88, 1.0))
	row.add_child(title)

	stats_label = Label.new()
	stats_label.custom_minimum_size = Vector2(170, 0)
	stats_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stats_label.add_theme_font_size_override("font_size", 17)
	stats_label.add_theme_color_override("font_color", Color(0.91, 0.95, 1.0))
	row.add_child(stats_label)

	city_map_button = _make_button("ГОРОД", Vector2(78, 48), Color(0.12, 0.39, 0.58))
	city_map_button.toggle_mode = true
	city_map_button.button_pressed = true
	city_map_button.pressed.connect(_on_map_pressed.bind(0))
	row.add_child(city_map_button)

	desert_map_button = _make_button("ПУСТЫНЯ", Vector2(92, 48), Color(0.50, 0.30, 0.14))
	desert_map_button.toggle_mode = true
	desert_map_button.pressed.connect(_on_map_pressed.bind(1))
	row.add_child(desert_map_button)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	wave_button = _make_button("НАЧАТЬ ВОЛНУ", Vector2(145, 48), Color(0.12, 0.43, 0.62))
	wave_button.pressed.connect(_on_wave_pressed)
	row.add_child(wave_button)

	build_button = _make_button("ПОСТРОИТЬ · 50", Vector2(140, 48), Color(0.31, 0.26, 0.62))
	build_button.pressed.connect(_on_build_pressed)
	row.add_child(build_button)

	speed_button = _make_button("СКОРОСТЬ ×1", Vector2(120, 48), Color(0.13, 0.32, 0.43))
	speed_button.pressed.connect(_on_speed_pressed)
	row.add_child(speed_button)

	reset_button = _make_button("СБРОС", Vector2(88, 48), Color(0.38, 0.22, 0.34))
	reset_button.pressed.connect(_on_reset_pressed)
	row.add_child(reset_button)

	_build_difficulty_panel(root)
	_build_unit_panel(root)

	var status_panel := PanelContainer.new()
	status_panel.position = Vector2(20, 632)
	status_panel.size = Vector2(1240, 66)
	status_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.065, 0.14, 0.97)))
	root.add_child(status_panel)

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 17)
	status_label.add_theme_color_override("font_color", Color(0.84, 0.91, 1.0))
	status_panel.add_child(status_label)


func _build_difficulty_panel(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(20, 112)
	panel.size = Vector2(310, 96)
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.065, 0.14, 0.96)))
	root.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 5)
	panel.add_child(column)

	var heading := Label.new()
	heading.text = "ВЫБОР СЛОЖНОСТИ"
	heading.add_theme_font_size_override("font_size", 15)
	heading.add_theme_color_override("font_color", Color(0.62, 0.82, 1.0))
	column.add_child(heading)

	var buttons_row := HBoxContainer.new()
	buttons_row.add_theme_constant_override("separation", 5)
	column.add_child(buttons_row)

	var names := ["ЛЁГКАЯ", "НОРМА", "СЛОЖНАЯ"]
	var colors := [Color(0.12, 0.43, 0.31), Color(0.17, 0.34, 0.58), Color(0.48, 0.20, 0.35)]
	for index in range(names.size()):
		var button := _make_button(names[index], Vector2(88, 40), colors[index])
		button.toggle_mode = true
		button.pressed.connect(_on_difficulty_pressed.bind(index))
		buttons_row.add_child(button)
		difficulty_buttons.append(button)


func _build_unit_panel(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(960, 112)
	panel.size = Vector2(300, 500)
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.065, 0.14, 0.97)))
	root.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)

	unit_title_label = Label.new()
	unit_title_label.text = "ДАННЫЕ ОБЪЕКТА"
	unit_title_label.add_theme_font_size_override("font_size", 20)
	unit_title_label.add_theme_color_override("font_color", Color(0.50, 0.88, 1.0))
	column.add_child(unit_title_label)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 2)
	divider.color = Color(0.24, 0.52, 0.82, 0.85)
	column.add_child(divider)

	unit_info_label = Label.new()
	unit_info_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	unit_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	unit_info_label.add_theme_font_size_override("font_size", 17)
	unit_info_label.add_theme_color_override("font_color", Color(0.90, 0.94, 1.0))
	column.add_child(unit_info_label)

	var hint := Label.new()
	hint.text = "Коснись башни или врага на карте, чтобы открыть его параметры."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.54, 0.68, 0.84))
	column.add_child(hint)


func _panel_style(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = Color(0.22, 0.50, 0.82, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style


func _make_button(label_text: String, minimum_size: Vector2, fill: Color) -> Button:
	var button := Button.new()
	button.text = label_text
	button.custom_minimum_size = minimum_size
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color(0.78, 0.91, 1.0))

	var normal := StyleBoxFlat.new()
	normal.bg_color = fill.darkened(0.08)
	normal.border_color = fill.lightened(0.52)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(12)
	normal.shadow_color = Color(0.005, 0.01, 0.05, 0.72)
	normal.shadow_size = 6
	normal.shadow_offset = Vector2(0, 4)
	normal.content_margin_left = 7
	normal.content_margin_right = 7
	normal.content_margin_top = 5
	normal.content_margin_bottom = 5

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill.lightened(0.12)
	hover.border_color = Color(0.62, 0.91, 1.0)
	hover.set_border_width_all(3)
	hover.shadow_size = 9

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = fill.darkened(0.24)
	pressed.shadow_size = 2
	pressed.shadow_offset = Vector2(0, 1)

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.08, 0.10, 0.18, 0.8)
	disabled.border_color = Color(0.24, 0.30, 0.43, 0.7)

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", hover)
	return button


func _on_difficulty_pressed(index: int) -> void:
	if wave_started:
		return
	_apply_difficulty(index, true)


func _on_map_pressed(index: int) -> void:
	if wave_started:
		return
	_apply_map(index, true)


func _apply_map(index: int, show_message: bool) -> void:
	map_index = clampi(index, 0, 1)
	path_points = city_path_points if map_index == 0 else desert_path_points
	towers.clear()
	enemies.clear()
	bullets.clear()
	selected_tower_index = -1
	selected_enemy_id = -1
	build_mode = false
	build_button.text = "ПОСТРОИТЬ · 50"
	wave_button.disabled = false
	wave_button.text = "НАЧАТЬ ВОЛНУ"
	if is_instance_valid(city_map_button):
		city_map_button.button_pressed = map_index == 0
		city_map_button.disabled = wave_started
	if is_instance_valid(desert_map_button):
		desert_map_button.button_pressed = map_index == 1
		desert_map_button.disabled = wave_started
	_apply_difficulty(difficulty_index, false)
	_update_unit_panel()
	if show_message:
		_set_status("Выбрана карта: %s. Новая дорога длиннее и имеет больше поворотов." % ("Город" if map_index == 0 else "Пустыня"))
	queue_redraw()


func _apply_difficulty(index: int, show_message: bool) -> void:
	difficulty_index = clampi(index, 0, 2)

	match difficulty_index:
		0:
			gold = 150
			lives = 15
			wave_enemy_count = 6
			enemy_base_hp = 34.0
			enemy_base_speed = 62.0
			enemy_reward = 12
			spawn_interval = 1.15
		1:
			gold = 120
			lives = 10
			wave_enemy_count = 8
			enemy_base_hp = 42.0
			enemy_base_speed = 72.0
			enemy_reward = 10
			spawn_interval = 1.05
		2:
			gold = 100
			lives = 7
			wave_enemy_count = 10
			enemy_base_hp = 58.0
			enemy_base_speed = 88.0
			enemy_reward = 14
			spawn_interval = 0.88

	for button_index in range(difficulty_buttons.size()):
		var button := difficulty_buttons[button_index]
		button.button_pressed = button_index == difficulty_index
		button.disabled = wave_started

	_update_hud()
	if show_message:
		var difficulty_names := ["Лёгкая", "Нормальная", "Сложная"]
		_set_status("%s сложность выбрана. Кредиты: %d · Ядро: %d." % [difficulty_names[difficulty_index], gold, lives])


func _on_wave_pressed() -> void:
	if wave_started or game_over:
		return

	wave_started = true
	wave_active = true
	spawn_left = wave_enemy_count
	spawn_timer = 0.15
	wave_button.disabled = true
	wave_button.text = "ВОЛНА ИДЁТ"
	city_map_button.disabled = true
	desert_map_button.disabled = true
	for button in difficulty_buttons:
		button.disabled = true
	_set_status("ВНИМАНИЕ: туалетные нарушители приближаются к ядру базы!")


func _on_build_pressed() -> void:
	if game_over or wave_complete:
		return
	if gold < BUILD_COST:
		_set_status("Не хватает кредитов. Уничтожай врагов, чтобы заработать.")
		return

	build_mode = true
	selected_tower_index = -1
	selected_enemy_id = -1
	build_button.text = "ВЫБЕРИ МЕСТО"
	_set_status("Коснись свободной площадки слева от панели параметров. Дорогу перекрывать нельзя.")


func _on_speed_pressed() -> void:
	game_speed = 2.0 if is_equal_approx(game_speed, 1.0) else 1.0
	speed_button.text = "СКОРОСТЬ ×2" if game_speed > 1.0 else "СКОРОСТЬ ×1"
	_set_status("Скорость симуляции: ×%d." % int(game_speed))


func _on_reset_pressed() -> void:
	enemies.clear()
	towers.clear()
	bullets.clear()
	next_enemy_id = 1
	spawn_left = 0
	spawn_timer = 0.0
	game_speed = 1.0
	wave_started = false
	wave_active = false
	wave_complete = false
	build_mode = false
	game_over = false
	selected_tower_index = -1
	selected_enemy_id = -1
	wave_button.disabled = false
	wave_button.text = "НАЧАТЬ ВОЛНУ"
	build_button.text = "ПОСТРОИТЬ · 50"
	speed_button.text = "СКОРОСТЬ ×1"
	city_map_button.disabled = false
	desert_map_button.disabled = false
	city_map_button.button_pressed = map_index == 0
	desert_map_button.button_pressed = map_index == 1
	_apply_difficulty(difficulty_index, false)
	_set_status("База перезапущена. Сложность сохранена. Можно начинать снова.")
	_update_unit_panel()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_field_tap(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		_handle_field_tap(event.position)


func _handle_field_tap(point: Vector2) -> void:
	if build_mode:
		_try_place_tower(point)
	else:
		_try_select_unit(point)


func _try_select_unit(point: Vector2) -> void:
	for index in range(towers.size() - 1, -1, -1):
		var tower_position: Vector2 = towers[index]["pos"]
		if tower_position.distance_to(point) < 48.0:
			selected_tower_index = index
			selected_enemy_id = -1
			_set_status("Выбрана защитная башня №1. Параметры открыты справа.")
			return

	for enemy in enemies:
		var enemy_position: Vector2 = enemy["pos"]
		if enemy_position.distance_to(point) < 43.0:
			selected_tower_index = -1
			selected_enemy_id = int(enemy["id"])
			_set_status("Выбран противник №2. Следи за его здоровьем и скоростью.")
			return

	selected_tower_index = -1
	selected_enemy_id = -1


func _try_place_tower(point: Vector2) -> void:
	if point.x < 55.0 or point.x > 930.0 or point.y < 115.0 or point.y > 615.0:
		_set_status("Выбери площадку на поле слева от панели параметров.")
		return

	if point.x < 335.0 and point.y < 215.0:
		_set_status("Это панель сложности. Выбери место ниже неё.")
		return

	if _distance_to_path(point) < 62.0:
		_set_status("Слишком близко к дороге. Башне нужно свободное место.")
		return

	for tower in towers:
		var existing_position: Vector2 = tower["pos"]
		if existing_position.distance_to(point) < 76.0:
			_set_status("Башни стоят слишком близко друг к другу.")
			return

	if gold < BUILD_COST:
		_set_status("Не хватает кредитов для постройки.")
		return

	gold -= BUILD_COST
	towers.append({
		"pos": point,
		"cooldown": 0.25,
		"range": TOWER_RANGE,
		"damage": TOWER_DAMAGE,
		"rate": TOWER_RELOAD,
		"angle": -PI / 2.0
	})
	selected_tower_index = towers.size() - 1
	selected_enemy_id = -1
	build_mode = false
	build_button.text = "ПОСТРОИТЬ · 50"
	_set_status("Защитная башня №1 установлена. Её характеристики показаны справа.")
	_update_hud()
	_update_unit_panel()
	queue_redraw()


func _distance_to_path(point: Vector2) -> float:
	var best := INF
	for index in range(path_points.size() - 1):
		var start: Vector2 = path_points[index]
		var finish: Vector2 = path_points[index + 1]
		var segment := finish - start
		var denominator := maxf(segment.length_squared(), 0.001)
		var t := clampf((point - start).dot(segment) / denominator, 0.0, 1.0)
		var closest := start + segment * t
		best = minf(best, point.distance_to(closest))
	return best


func _spawn_enemy() -> void:
	enemies.append({
		"id": next_enemy_id,
		"pos": path_points[0],
		"segment": 0,
		"hp": enemy_base_hp,
		"max_hp": enemy_base_hp,
		"speed": enemy_base_speed,
		"reward": enemy_reward
	})
	next_enemy_id += 1


func _update_enemies(step: float) -> void:
	for index in range(enemies.size() - 1, -1, -1):
		var enemy: Dictionary = enemies[index]
		var segment_index: int = int(enemy["segment"])

		if segment_index >= path_points.size() - 1:
			var escaped_id := int(enemy["id"])
			enemies.remove_at(index)
			if selected_enemy_id == escaped_id:
				selected_enemy_id = -1
			lives -= 1
			if lives <= 0:
				lives = 0
				game_over = true
				wave_active = false
				_set_status("Ядро базы потеряно. Нажми «Сброс», чтобы попробовать снова.")
				wave_button.disabled = true
			continue

		var current_position: Vector2 = enemy["pos"]
		var destination: Vector2 = path_points[segment_index + 1]
		var direction := destination - current_position
		var movement := float(enemy["speed"]) * step

		if direction.length() <= movement:
			enemy["pos"] = destination
			enemy["segment"] = segment_index + 1
		else:
			enemy["pos"] = current_position + direction.normalized() * movement

		enemies[index] = enemy


func _update_towers(step: float) -> void:
	for tower_index in range(towers.size()):
		var tower: Dictionary = towers[tower_index]
		tower["cooldown"] = maxf(0.0, float(tower["cooldown"]) - step)

		var tower_position: Vector2 = tower["pos"]
		var best_distance := float(tower["range"])
		var target_id := -1
		var target_position := Vector2.ZERO

		for enemy in enemies:
			var enemy_position: Vector2 = enemy["pos"]
			var distance := (enemy_position - tower_position).length()
			if distance < best_distance:
				best_distance = distance
				target_id = int(enemy["id"])
				target_position = enemy_position

		if target_id >= 0:
			var direction := target_position - tower_position
			tower["angle"] = direction.angle()

			if float(tower["cooldown"]) <= 0.0:
				bullets.append({
					"pos": tower_position + direction.normalized() * 18.0,
					"target_id": target_id,
					"speed": TOWER_PROJECTILE_SPEED,
					"damage": float(tower["damage"])
				})
				tower["cooldown"] = float(tower["rate"])

		towers[tower_index] = tower


func _update_bullets(step: float) -> void:
	for bullet_index in range(bullets.size() - 1, -1, -1):
		var bullet: Dictionary = bullets[bullet_index]
		var target_index := -1
		var target_id := int(bullet["target_id"])

		for enemy_index in range(enemies.size()):
			if int(enemies[enemy_index]["id"]) == target_id:
				target_index = enemy_index
				break

		if target_index < 0:
			bullets.remove_at(bullet_index)
			continue

		var enemy: Dictionary = enemies[target_index]
		var bullet_position: Vector2 = bullet["pos"]
		var enemy_position: Vector2 = enemy["pos"]
		var direction := enemy_position - bullet_position
		var travel := float(bullet["speed"]) * step

		if direction.length() <= travel + 7.0:
			enemy["hp"] = float(enemy["hp"]) - float(bullet["damage"])
			bullets.remove_at(bullet_index)

			if float(enemy["hp"]) <= 0.0:
				var defeated_id := int(enemy["id"])
				gold += int(enemy["reward"])
				enemies.remove_at(target_index)
				if selected_enemy_id == defeated_id:
					selected_enemy_id = -1
			else:
				enemies[target_index] = enemy
		else:
			bullet["pos"] = bullet_position + direction.normalized() * travel
			bullets[bullet_index] = bullet


func _update_hud() -> void:
	if is_instance_valid(stats_label):
		stats_label.text = "КРЕДИТЫ: %d\nЯДРО: %d" % [gold, lives]


func _update_unit_panel() -> void:
	if not is_instance_valid(unit_title_label) or not is_instance_valid(unit_info_label):
		return

	if selected_tower_index >= 0 and selected_tower_index < towers.size():
		var tower: Dictionary = towers[selected_tower_index]
		var damage := float(tower["damage"])
		var reload := maxf(float(tower["rate"]), 0.01)
		var dps := damage / reload
		unit_title_label.text = "1. ЗАЩИТНАЯ БАШНЯ"
		unit_info_label.text = "КАМЕРА-СТРАЖ\n\nУрон за выстрел: %.0f\nDPS: %.1f / сек\nРадиус атаки: %.0f\nПерезарядка: %.2f сек\nСкорость снаряда: %.0f\n\nБашня автоматически выбирает ближайшего врага в радиусе действия." % [damage, dps, float(tower["range"]), reload, TOWER_PROJECTILE_SPEED]
		return

	for enemy in enemies:
		if int(enemy["id"]) == selected_enemy_id:
			unit_title_label.text = "2. ВРАГ"
			unit_info_label.text = "ТУАЛЕТ-ГУМАНОИД\n\nЗдоровье: %.0f / %.0f HP\nСкорость движения: %.0f px / сек\nНаграда: %d кредитов\n\nВраг движется по дороге к ядру базы. Уничтожь его до того, как он дойдёт до выхода." % [float(enemy["hp"]), float(enemy["max_hp"]), float(enemy["speed"]), int(enemy["reward"])]
			return

	selected_tower_index = -1
	selected_enemy_id = -1
	unit_title_label.text = "ДАННЫЕ ОБЪЕКТА"
	unit_info_label.text = "1. ЗАЩИТНАЯ БАШНЯ\nУрон: %.0f\nDPS: %.1f\nРадиус: %.0f\nПерезарядка: %.2f сек\n\n2. ВРАГ — ТУАЛЕТ-ГУМАНОИД\nЗдоровье: %.0f HP\nСкорость: %.0f px / сек\n\nКоснись башни или врага на поле, чтобы посмотреть подробные параметры." % [TOWER_DAMAGE, TOWER_DAMAGE / TOWER_RELOAD, TOWER_RANGE, TOWER_RELOAD, enemy_base_hp, enemy_base_speed]


func _set_status(message: String) -> void:
	if is_instance_valid(status_label):
		status_label.text = message


func _draw() -> void:
	if map_index == 0:
		draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color(0.025, 0.04, 0.105))
		for x in range(0, 961, 48):
			draw_line(Vector2(x, 105), Vector2(x, 620), Color(0.12, 0.22, 0.34, 0.28), 1.0)
		for y in range(110, 621, 48):
			draw_line(Vector2(0, y), Vector2(950, y), Color(0.12, 0.22, 0.34, 0.28), 1.0)
		for i in range(28):
			var star_x := float((i * 137 + 51) % 940)
			var star_y := float(112 + ((i * 83 + 17) % 500))
			draw_rect(Rect2(Vector2(star_x, star_y), Vector2(3, 3)), Color(0.40, 0.69, 0.88, 0.42))
		_draw_city_details()
	else:
		_draw_desert_details()

	var road_shadow := Color(0.12, 0.10, 0.12) if map_index == 0 else Color(0.35, 0.24, 0.18)
	var road_fill := Color(0.19, 0.27, 0.40) if map_index == 0 else Color(0.43, 0.34, 0.31)
	var road_line := Color(0.42, 0.54, 0.68) if map_index == 0 else Color(0.86, 0.72, 0.53)
	draw_polyline(path_points, road_shadow, 108.0, true)
	draw_polyline(path_points, road_fill, 88.0, true)
	draw_polyline(path_points, road_line, 4.0, true)

	for point_index in range(path_points.size() - 1):
		var midpoint: Vector2 = (path_points[point_index] + path_points[point_index + 1]) * 0.5
		draw_circle(midpoint, 3.5, Color(0.70, 0.83, 0.95, 0.42))

	draw_circle(path_points[0], 26.0, Color(0.08, 0.47, 0.68, 0.65))
	draw_circle(path_points[0], 17.0, Color(0.18, 0.82, 0.96))
	draw_circle(path_points[0], 8.0, Color(0.78, 1.0, 1.0))
	draw_circle(path_points[path_points.size() - 1], 29.0, Color(0.60, 0.18, 0.38, 0.75))
	draw_circle(path_points[path_points.size() - 1], 17.0, Color(0.97, 0.36, 0.60))

	for tower_index in range(towers.size()):
		_draw_tower(towers[tower_index], tower_index)

	for enemy in enemies:
		_draw_enemy(enemy)

	for bullet in bullets:
		draw_circle(bullet["pos"], 7.0, Color(0.15, 0.72, 1.0, 0.5))
		draw_circle(bullet["pos"], 4.0, Color(0.45, 0.95, 1.0))
		draw_circle(bullet["pos"], 2.0, Color.WHITE)

	if build_mode:
		var mouse_position := get_global_mouse_position()
		draw_circle(mouse_position, 24.0, Color(0.36, 0.85, 1.0, 0.16))
		draw_arc(mouse_position, 25.0, 0.0, TAU, 32, Color(0.48, 0.9, 1.0, 0.9), 2.0)


func _draw_desert_details() -> void:
	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color(0.69, 0.45, 0.27))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 115), Vector2(185, 100), Vector2(330, 142), Vector2(505, 92),
		Vector2(700, 130), Vector2(920, 100), Vector2(960, 220), Vector2(0, 240)
	]), Color(0.82, 0.58, 0.35))
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 565), Vector2(170, 530), Vector2(330, 590), Vector2(515, 548),
		Vector2(720, 585), Vector2(960, 535), Vector2(960, 720), Vector2(0, 720)
	]), Color(0.78, 0.51, 0.30))

	for i in range(18):
		var x := float((i * 173 + 37) % 940)
		var y := float(115 + ((i * 97 + 61) % 490))
		var ripple := float(18 + (i % 4) * 7)
		draw_line(Vector2(x, y), Vector2(x + ripple, y - 4), Color(0.94, 0.72, 0.48, 0.34), 2.0)
		draw_line(Vector2(x + 7, y + 6), Vector2(x + ripple + 8, y + 2), Color(0.43, 0.29, 0.20, 0.24), 1.0)

	for i in range(14):
		var rock_x := float((i * 211 + 79) % 920)
		var rock_y := float(125 + ((i * 131 + 23) % 485))
		var rock_w := float(18 + (i % 3) * 9)
		var rock_h := float(11 + (i % 4) * 5)
		var rock_points := PackedVector2Array([
			Vector2(rock_x - rock_w, rock_y + rock_h * 0.4),
			Vector2(rock_x - rock_w * 0.4, rock_y - rock_h),
			Vector2(rock_x + rock_w * 0.5, rock_y - rock_h * 0.8),
			Vector2(rock_x + rock_w, rock_y + rock_h * 0.5)
		])
		draw_colored_polygon(rock_points, Color(0.48, 0.30, 0.22))
		draw_polyline(PackedVector2Array([
			rock_points[0], rock_points[1], rock_points[2], rock_points[3]
		]), Color(0.94, 0.65, 0.41, 0.75), 2.0, true)

	_draw_cactus(Vector2(80, 260))
	_draw_cactus(Vector2(405, 145))
	_draw_cactus(Vector2(800, 570))
	_draw_cactus(Vector2(885, 190))
	_draw_desert_outpost(Vector2(690, 118))
	_draw_desert_outpost(Vector2(80, 575))


func _draw_cactus(position: Vector2) -> void:
	draw_rect(Rect2(position + Vector2(-5, -31), Vector2(10, 45)), Color(0.13, 0.35, 0.23))
	draw_rect(Rect2(position + Vector2(-13, -17), Vector2(8, 21)), Color(0.17, 0.43, 0.27))
	draw_rect(Rect2(position + Vector2(-19, -20), Vector2(8, 8)), Color(0.17, 0.43, 0.27))
	draw_rect(Rect2(position + Vector2(5, -9), Vector2(8, 18)), Color(0.17, 0.43, 0.27))
	draw_rect(Rect2(position + Vector2(9, -15), Vector2(8, 8)), Color(0.17, 0.43, 0.27))
	draw_line(position + Vector2(-1, -28), position + Vector2(-1, 8), Color(0.56, 0.72, 0.39), 2.0)
	draw_line(position + Vector2(7, -5), position + Vector2(7, 5), Color(0.56, 0.72, 0.39), 2.0)


func _draw_desert_outpost(position: Vector2) -> void:
	draw_rect(Rect2(position + Vector2(-24, -18), Vector2(50, 38)), Color(0.35, 0.25, 0.22))
	draw_rect(Rect2(position + Vector2(-28, -24), Vector2(58, 10)), Color(0.64, 0.42, 0.29))
	draw_rect(Rect2(position + Vector2(-15, -7), Vector2(15, 20)), Color(0.10, 0.25, 0.36))
	draw_rect(Rect2(position + Vector2(9, -5), Vector2(10, 8)), Color(0.30, 0.75, 0.89))
	draw_rect(Rect2(position + Vector2(-24, 15), Vector2(50, 5)), Color(0.22, 0.15, 0.14))


func _draw_city_details() -> void:
	var building_color := Color(0.045, 0.075, 0.15)
	var edge_color := Color(0.13, 0.23, 0.40)
	for rect in [
		Rect2(350, 118, 70, 50),
		Rect2(485, 118, 110, 45),
		Rect2(770, 120, 130, 58),
		Rect2(30, 550, 108, 48),
		Rect2(510, 555, 130, 46),
		Rect2(760, 555, 150, 45)
	]:
		draw_rect(rect, building_color)
		draw_rect(rect, edge_color, false, 3.0)
		draw_rect(Rect2(rect.position + Vector2(10, 10), Vector2(12, 8)), Color(0.25, 0.50, 0.83))
		draw_rect(Rect2(rect.position + Vector2(32, 10), Vector2(12, 8)), Color(0.42, 0.22, 0.78))
		draw_rect(Rect2(rect.position + Vector2(10, 27), Vector2(12, 8)), Color(0.20, 0.69, 0.84, 0.8))


func _draw_tower(tower: Dictionary, tower_index: int) -> void:
	var position: Vector2 = tower["pos"]
	var selected := tower_index == selected_tower_index
	var bob := sin(animation_time * 2.8 + float(tower_index)) * 1.8
	var pulse := 0.65 + 0.35 * sin(animation_time * 3.2 + float(tower_index))

	draw_circle(position + Vector2(0, 5), 30.0, Color(0.01, 0.02, 0.05, 0.55))
	draw_circle(position, 27.0, Color(0.10, 0.24, 0.40))
	draw_arc(position, 29.0 + pulse * 2.0, 0.0, TAU, 40, Color(0.10, 0.72, 1.0, 0.52 + pulse * 0.3), 3.0)

	if selected:
		draw_arc(position, float(tower["range"]), 0.0, TAU, 72, Color(0.25, 0.78, 1.0, 0.24), 2.0)
		draw_arc(position, 36.0, 0.0, TAU, 40, Color(0.70, 0.95, 1.0, 0.95), 2.5)

	if tower_texture != null:
		draw_texture_rect(tower_texture, Rect2(position + Vector2(-49, -126 + bob), Vector2(98, 126)), false)
	else:
		draw_circle(position + Vector2(0, -55 + bob), 23.0, Color(0.20, 0.78, 0.91))


func _draw_enemy(enemy: Dictionary) -> void:
	var position: Vector2 = enemy["pos"]
	var bob := sin(animation_time * 5.2 + float(enemy["id"])) * 2.2
	var is_selected := int(enemy["id"]) == selected_enemy_id

	draw_ellipse(position + Vector2(0, 5), Vector2(25, 7), Color(0.01, 0.02, 0.05, 0.48))

	if is_selected:
		draw_arc(position, 48.0, 0.0, TAU, 40, Color(1.0, 0.35, 0.57, 0.95), 2.5)

	if enemy_texture != null:
		draw_texture_rect(enemy_texture, Rect2(position + Vector2(-46, -118 + bob), Vector2(92, 118)), false)
	else:
		draw_circle(position + Vector2(0, -55 + bob), 24.0, Color(0.88, 0.95, 1.0))

	var hp_ratio := clampf(float(enemy["hp"]) / float(enemy["max_hp"]), 0.0, 1.0)
	draw_rect(Rect2(position + Vector2(-24, -125 + bob), Vector2(48, 6)), Color(0.08, 0.10, 0.16))
	draw_rect(Rect2(position + Vector2(-24, -125 + bob), Vector2(48.0 * hp_ratio, 6)), Color(0.26, 0.92, 0.64))
	draw_rect(Rect2(position + Vector2(-24, -125 + bob), Vector2(48, 6)), Color(0.70, 0.84, 0.95, 0.8), false, 1.0)


func draw_ellipse(center: Vector2, radii: Vector2, fill: Color) -> void:
	var points := PackedVector2Array()
	for i in range(16):
		var angle := TAU * float(i) / 16.0
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	draw_colored_polygon(points, fill)
