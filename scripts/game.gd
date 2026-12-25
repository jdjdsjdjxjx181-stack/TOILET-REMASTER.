extends Node2D

const WORLD_SIZE := Vector2(1280.0, 720.0)
const BUILD_COST := 50
const STARTING_GOLD := 120
const STARTING_LIVES := 10
const WAVE_ENEMIES := 8

var path_points := PackedVector2Array([
	Vector2(-45, 360),
	Vector2(245, 360),
	Vector2(245, 170),
	Vector2(610, 170),
	Vector2(610, 535),
	Vector2(990, 535),
	Vector2(990, 300),
	Vector2(1325, 300)
])

var enemies: Array[Dictionary] = []
var towers: Array[Dictionary] = []
var bullets: Array[Dictionary] = []

var gold := STARTING_GOLD
var lives := STARTING_LIVES
var next_enemy_id := 1
var spawn_left := 0
var spawn_timer := 0.0
var game_speed := 1.0

var wave_started := false
var wave_active := false
var wave_complete := false
var build_mode := false
var game_over := false

var stats_label: Label
var status_label: Label
var build_button: Button
var wave_button: Button
var speed_button: Button
var reset_button: Button


func _ready() -> void:
	_build_ui()
	_update_hud()
	_set_status("База на связи. Построй защиту и запусти первую волну.")
	queue_redraw()


func _process(delta: float) -> void:
	if game_over:
		return

	var step := delta * game_speed

	if wave_active:
		spawn_timer -= step
		if spawn_left > 0 and spawn_timer <= 0.0:
			_spawn_enemy()
			spawn_left -= 1
			spawn_timer = 1.05

		if spawn_left == 0 and enemies.is_empty():
			wave_active = false
			wave_complete = true
			wave_button.text = "ВОЛНА ПРОЙДЕНА"
			_set_status("Победа! Первая волна отбита. Это первый игровой прототип.")

	_update_enemies(step)
	_update_towers(step)
	_update_bullets(step)
	_update_hud()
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
	top_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.065, 0.14, 0.96)))
	root.add_child(top_panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	top_panel.add_child(row)

	var title := Label.new()
	title.text = "TOILET REMASTER"
	title.custom_minimum_size = Vector2(220, 0)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.43, 0.88, 1.0))
	row.add_child(title)

	stats_label = Label.new()
	stats_label.custom_minimum_size = Vector2(220, 0)
	stats_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stats_label.add_theme_font_size_override("font_size", 17)
	stats_label.add_theme_color_override("font_color", Color(0.91, 0.95, 1.0))
	row.add_child(stats_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	wave_button = _make_button("НАЧАТЬ ВОЛНУ", Vector2(190, 52), Color(0.12, 0.43, 0.62))
	wave_button.pressed.connect(_on_wave_pressed)
	row.add_child(wave_button)

	build_button = _make_button("ПОСТРОИТЬ · 50", Vector2(185, 52), Color(0.31, 0.26, 0.62))
	build_button.pressed.connect(_on_build_pressed)
	row.add_child(build_button)

	speed_button = _make_button("СКОРОСТЬ ×1", Vector2(145, 52), Color(0.13, 0.32, 0.43))
	speed_button.pressed.connect(_on_speed_pressed)
	row.add_child(speed_button)

	reset_button = _make_button("СБРОС", Vector2(110, 52), Color(0.38, 0.22, 0.34))
	reset_button.pressed.connect(_on_reset_pressed)
	row.add_child(reset_button)

	var status_panel := PanelContainer.new()
	status_panel.position = Vector2(20, 632)
	status_panel.size = Vector2(1240, 66)
	status_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.065, 0.14, 0.96)))
	root.add_child(status_panel)

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 18)
	status_label.add_theme_color_override("font_color", Color(0.84, 0.91, 1.0))
	status_panel.add_child(status_label)


func _panel_style(fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = Color(0.18, 0.48, 0.68, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


func _make_button(label_text: String, minimum_size: Vector2, fill: Color) -> Button:
	var button := Button.new()
	button.text = label_text
	button.custom_minimum_size = minimum_size
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Color.WHITE)

	var normal := StyleBoxFlat.new()
	normal.bg_color = fill
	normal.border_color = Color(0.43, 0.82, 1.0, 0.9)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(11)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = fill.lightened(0.16)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = fill.darkened(0.18)

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", normal)
	return button


func _on_wave_pressed() -> void:
	if wave_started or game_over:
		return

	wave_started = true
	wave_active = true
	spawn_left = WAVE_ENEMIES
	spawn_timer = 0.15
	wave_button.disabled = true
	wave_button.text = "ВОЛНА ИДЁТ"
	_set_status("ВНИМАНИЕ: первая волна приближается!")


func _on_build_pressed() -> void:
	if game_over or wave_complete:
		return
	if gold < BUILD_COST:
		_set_status("Не хватает кредитов. Уничтожай врагов, чтобы заработать.")
		return

	build_mode = true
	build_button.text = "ВЫБЕРИ МЕСТО"
	_set_status("Коснись свободной земли вдали от дороги, чтобы поставить башню.")


func _on_speed_pressed() -> void:
	game_speed = 2.0 if is_equal_approx(game_speed, 1.0) else 1.0
	speed_button.text = "СКОРОСТЬ ×2" if game_speed > 1.0 else "СКОРОСТЬ ×1"
	_set_status("Скорость симуляции: ×%d." % int(game_speed))


func _on_reset_pressed() -> void:
	enemies.clear()
	towers.clear()
	bullets.clear()
	gold = STARTING_GOLD
	lives = STARTING_LIVES
	next_enemy_id = 1
	spawn_left = 0
	spawn_timer = 0.0
	game_speed = 1.0
	wave_started = false
	wave_active = false
	wave_complete = false
	build_mode = false
	game_over = false
	wave_button.disabled = false
	wave_button.text = "НАЧАТЬ ВОЛНУ"
	build_button.text = "ПОСТРОИТЬ · 50"
	speed_button.text = "СКОРОСТЬ ×1"
	_set_status("База перезапущена. Построй защиту и начинай заново.")
	_update_hud()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not build_mode:
		return

	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_try_place_tower(event.position)
	elif event is InputEventScreenTouch:
		if event.pressed:
			_try_place_tower(event.position)


func _try_place_tower(point: Vector2) -> void:
	if point.x < 55.0 or point.x > 1225.0 or point.y < 115.0 or point.y > 615.0:
		_set_status("Выбери место внутри поля.")
		return

	if _distance_to_path(point) < 70.0:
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
		"range": 205.0,
		"damage": 14.0,
		"rate": 0.72,
		"angle": -PI / 2.0
	})
	build_mode = false
	build_button.text = "ПОСТРОИТЬ · 50"
	_set_status("Башня установлена. Запускай волну!")
	_update_hud()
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
		"hp": 42.0,
		"max_hp": 42.0,
		"speed": 72.0
	})
	next_enemy_id += 1


func _update_enemies(step: float) -> void:
	for index in range(enemies.size() - 1, -1, -1):
		var enemy: Dictionary = enemies[index]
		var segment_index: int = int(enemy["segment"])

		if segment_index >= path_points.size() - 1:
			enemies.remove_at(index)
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
					"speed": 470.0,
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
				enemies.remove_at(target_index)
				gold += 10
			else:
				enemies[target_index] = enemy
		else:
			bullet["pos"] = bullet_position + direction.normalized() * travel
			bullets[bullet_index] = bullet


func _update_hud() -> void:
	if is_instance_valid(stats_label):
		stats_label.text = "КРЕДИТЫ: %d     ЯДРО: %d" % [gold, lives]


func _set_status(message: String) -> void:
	if is_instance_valid(status_label):
		status_label.text = message


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, WORLD_SIZE), Color(0.025, 0.04, 0.105))

	for x in range(0, 1281, 48):
		draw_line(Vector2(x, 105), Vector2(x, 620), Color(0.12, 0.22, 0.34, 0.28), 1.0)
	for y in range(110, 621, 48):
		draw_line(Vector2(0, y), Vector2(1280, y), Color(0.12, 0.22, 0.34, 0.28), 1.0)

	for i in range(32):
		var star_x := float((i * 137 + 51) % 1260)
		var star_y := float(112 + ((i * 83 + 17) % 500))
		draw_rect(Rect2(Vector2(star_x, star_y), Vector2(3, 3)), Color(0.40, 0.69, 0.88, 0.42))

	draw_polyline(path_points, Color(0.025, 0.045, 0.075), 104.0, true)
	draw_polyline(path_points, Color(0.22, 0.29, 0.39), 88.0, true)
	draw_polyline(path_points, Color(0.39, 0.48, 0.59), 4.0, true)

	for point_index in range(path_points.size() - 1):
		var midpoint: Vector2 = (path_points[point_index] + path_points[point_index + 1]) * 0.5
		draw_circle(midpoint, 4.0, Color(0.73, 0.80, 0.88, 0.5))

	draw_circle(path_points[0], 24.0, Color(0.18, 0.74, 0.65))
	draw_circle(path_points[0], 13.0, Color(0.70, 1.0, 0.88))
	draw_circle(path_points[path_points.size() - 1], 28.0, Color(0.70, 0.31, 0.40))
	draw_circle(path_points[path_points.size() - 1], 16.0, Color(1.0, 0.66, 0.59))

	for tower in towers:
		_draw_tower(tower)

	for enemy in enemies:
		_draw_enemy(enemy)

	for bullet in bullets:
		draw_circle(bullet["pos"], 6.0, Color(0.45, 0.95, 1.0))
		draw_circle(bullet["pos"], 2.5, Color.WHITE)

	if build_mode:
		var mouse_position := get_global_mouse_position()
		draw_circle(mouse_position, 24.0, Color(0.36, 0.85, 1.0, 0.16))
		draw_arc(mouse_position, 25.0, 0.0, TAU, 32, Color(0.48, 0.9, 1.0, 0.9), 2.0)


func _draw_tower(tower: Dictionary) -> void:
	var position: Vector2 = tower["pos"]
	draw_circle(position + Vector2(0, 7), 27.0, Color(0.01, 0.02, 0.05, 0.45))
	draw_circle(position, 26.0, Color(0.13, 0.23, 0.36))
	draw_circle(position, 20.0, Color(0.22, 0.42, 0.58))
	draw_circle(position, 14.0, Color(0.34, 0.76, 0.86))
	draw_rect(Rect2(position + Vector2(-9, -17), Vector2(18, 32)), Color(0.78, 0.89, 0.95))
	draw_rect(Rect2(position + Vector2(-6, -23), Vector2(12, 12)), Color(0.48, 0.68, 0.79))
	var barrel_end := position + Vector2(cos(float(tower["angle"])), sin(float(tower["angle"]))) * 31.0
	draw_line(position + Vector2(0, -6), barrel_end, Color(0.84, 0.96, 1.0), 7.0)
	draw_circle(position + Vector2(0, -6), 5.0, Color(0.12, 0.22, 0.32))


func _draw_enemy(enemy: Dictionary) -> void:
	var position: Vector2 = enemy["pos"]
	draw_ellipse(position + Vector2(0, 19), Vector2(18, 7), Color(0.01, 0.02, 0.05, 0.42))
	draw_rect(Rect2(position + Vector2(-12, 1), Vector2(24, 23)), Color(0.30, 0.39, 0.51))
	draw_rect(Rect2(position + Vector2(-17, 7), Vector2(7, 17)), Color(0.22, 0.30, 0.42))
	draw_rect(Rect2(position + Vector2(10, 7), Vector2(7, 17)), Color(0.22, 0.30, 0.42))
	draw_rect(Rect2(position + Vector2(-9, 20), Vector2(7, 9)), Color(0.46, 0.56, 0.67))
	draw_rect(Rect2(position + Vector2(2, 20), Vector2(7, 9)), Color(0.46, 0.56, 0.67))
	draw_circle(position + Vector2(0, -9), 16.0, Color(0.82, 0.90, 0.93))
	draw_rect(Rect2(position + Vector2(-15, -13), Vector2(30, 9)), Color(0.94, 0.98, 1.0))
	draw_circle(position + Vector2(0, -13), 7.0, Color(0.035, 0.07, 0.12))
	draw_circle(position + Vector2(-5, -4), 2.2, Color(0.14, 0.76, 0.92))
	draw_circle(position + Vector2(5, -4), 2.2, Color(0.14, 0.76, 0.92))

	var hp_ratio := clampf(float(enemy["hp"]) / float(enemy["max_hp"]), 0.0, 1.0)
	draw_rect(Rect2(position + Vector2(-17, -34), Vector2(34, 5)), Color(0.10, 0.12, 0.18))
	draw_rect(Rect2(position + Vector2(-17, -34), Vector2(34.0 * hp_ratio, 5)), Color(0.26, 0.92, 0.64))


func draw_ellipse(center: Vector2, radii: Vector2, fill: Color) -> void:
	var points := PackedVector2Array()
	for i in range(16):
		var angle := TAU * float(i) / 16.0
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	draw_colored_polygon(points, fill)
