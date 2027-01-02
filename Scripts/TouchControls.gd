extends Control

## Сенсорное управление для Android
## Виртуальный джойстик (левая часть), свайп камеры (правая), кнопки действий
## Поддержка мультитач: каждое касание отслеживается по индексу

# Настройки
@export var joystick_radius: float = 70.0
@export var joystick_margin_bottom: float = 60.0
@export var joystick_margin_left: float = 70.0
@export var button_size: float = 65.0
@export var look_zone_ratio: float = 0.4  # Левые 40% — джойстик, правые 60% — камера

# Ссылки на дочерние элементы
var joystick_base: ColorRect
var joystick_knob: ColorRect
var btn_jump: Button
var btn_interact: Button
var btn_grab: Button
var btn_run: Button

# Состояние джойстика
var joystick_touch_index: int = -1
var joystick_center: Vector2 = Vector2.ZERO
var joystick_output: Vector2 = Vector2.ZERO

# Поворот камеры (свайп по правой части)
var look_touch_index: int = -1

# Ссылка на игрока
var player: Node3D = null

signal move_input(direction: Vector2)

func _ready() -> void:
	# Настройка самого Control — на весь экран, ловим все события
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	# Определяем, показывать ли сенсорное управление
	if _is_touch_platform():
		visible = true
		set_process_input(true)
		# Создаём UI после того, как размер viewport будет известен
		await get_tree().process_frame
		_build_ui()
		print("[TouchControls] Сенсорное управление активно (", _get_screen_size(), ")")
	else:
		visible = false
		set_process_input(false)
		print("[TouchControls] Скрыто (десктоп)")

func _is_touch_platform() -> bool:
	"""Определение сенсорной платформы — Godot 4.8"""
	if OS.has_feature("android"):
		return true
	if OS.has_feature("ios"):
		return true
	if OS.has_feature("web_android"):
		return true
	if OS.has_feature("web_ios"):
		return true
	return false

func _get_screen_size() -> Vector2:
	"""Безопасное получение размера экрана"""
	var vp := get_viewport()
	if vp:
		return vp.get_visible_rect().size
	return Vector2(1080, 1920)

func _build_ui() -> void:
	"""Построение всех элементов управления"""
	_clear_ui()
	
	var screen: Vector2 = _get_screen_size()
	if screen.x < 1.0 or screen.y < 1.0:
		screen = Vector2(1080, 1920)
	
	# Масштабирование под разрешение
	var scale_factor: float = min(screen.x / 1080.0, screen.y / 1920.0)
	var jr: float = joystick_radius * scale_factor
	var bs: float = button_size * scale_factor
	var mb: float = joystick_margin_bottom * scale_factor
	var ml: float = joystick_margin_left * scale_factor
	
	# === Левый джойстик ===
	# База (полупрозрачный круг)
	joystick_base = ColorRect.new()
	joystick_base.name = "JoystickBase"
	joystick_base.color = Color(1, 1, 1, 0.08)
	joystick_base.size = Vector2(jr * 2.5, jr * 2.5)
	joystick_base.position = Vector2(ml - jr * 1.25, screen.y - mb - jr * 1.25)
	joystick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(joystick_base)
	
	# Ручка джойстика
	joystick_knob = ColorRect.new()
	joystick_knob.name = "JoystickKnob"
	joystick_knob.color = Color(1, 1, 1, 0.35)
	joystick_knob.size = Vector2(jr * 0.9, jr * 0.9)
	joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Центр базы → центр ручки
	var base_center: Vector2 = joystick_base.position + joystick_base.size * 0.5
	joystick_knob.position = base_center - joystick_knob.size * 0.5
	add_child(joystick_knob)
	
	# Сохраняем начальный центр джойстика
	joystick_center = base_center
	
	# === Кнопки действий (правый нижний угол) ===
	var btn_margin_right: float = 20.0 * scale_factor
	var right_x: float = screen.x - bs - btn_margin_right
	
	# Кнопка прыжка (верхний ряд, справа)
	btn_jump = _make_button("▲", Vector2(right_x, screen.y - mb - bs * 3.5 - 10 * scale_factor), bs, scale_factor)
	btn_jump.pressed.connect(_on_jump_pressed)
	
	# Кнопка взаимодействия (средний ряд)
	btn_interact = _make_button("✋", Vector2(right_x, screen.y - mb - bs * 2.3), bs, scale_factor)
	btn_interact.pressed.connect(_on_interact_pressed)
	
	# Кнопка захвата (нижний ряд)
	btn_grab = _make_button("⬡", Vector2(right_x, screen.y - mb - bs * 1.1), bs, scale_factor)
	btn_grab.pressed.connect(_on_grab_pressed)
	
	# Кнопка бега (слева от джойстика, сверху)
	btn_run = _make_button("▶▶", Vector2(ml + jr * 2.0, screen.y - mb - bs * 2.5), bs * 1.2, scale_factor)
	btn_run.toggle_mode = true
	btn_run.toggled.connect(_on_run_toggled)

func _make_button(label_text: String, pos: Vector2, sz: float, _scale: float) -> Button:
	"""Создание круглой полупрозрачной кнопки"""
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(sz, sz)
	btn.size = Vector2(sz, sz)
	btn.position = pos
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	
	# Стиль: полупрозрачный фон
	var style_n := StyleBoxFlat.new()
	style_n.bg_color = Color(1, 1, 1, 0.15)
	var r: int = int(sz * 0.45)
	style_n.corner_radius_top_left = r
	style_n.corner_radius_top_right = r
	style_n.corner_radius_bottom_left = r
	style_n.corner_radius_bottom_right = r
	btn.add_theme_stylebox_override("normal", style_n)
	
	var style_h := StyleBoxFlat.new()
	style_h.bg_color = Color(1, 1, 1, 0.25)
	style_h.corner_radius_top_left = r
	style_h.corner_radius_top_right = r
	style_h.corner_radius_bottom_left = r
	style_h.corner_radius_bottom_right = r
	btn.add_theme_stylebox_override("hover", style_h)
	
	var style_p := StyleBoxFlat.new()
	style_p.bg_color = Color(1, 1, 1, 0.4)
	style_p.corner_radius_top_left = r
	style_p.corner_radius_top_right = r
	style_p.corner_radius_bottom_left = r
	style_p.corner_radius_bottom_right = r
	btn.add_theme_stylebox_override("pressed", style_p)
	
	btn.add_theme_font_size_override("font_size", int(sz * 0.38))
	btn.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	
	add_child(btn)
	return btn

func _clear_ui() -> void:
	"""Удаление старых UI-элементов"""
	for child in get_children():
		child.queue_free()

func _input(event: InputEvent) -> void:
	if not visible:
		return
	
	if event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag:
		_handle_drag(event)

func _handle_touch(event: InputEventScreenTouch) -> void:
	"""Обработка касаний — определение зоны и привязка индекса"""
	var screen: Vector2 = _get_screen_size()
	var zone_x: float = screen.x * look_zone_ratio
	
	if event.pressed:
		# Касание началось
		if event.position.x < zone_x and joystick_touch_index == -1:
			# Левая зона → джойстик (первое касание)
			joystick_touch_index = event.index
			joystick_center = event.position
			# Перемещаем базу джойстика под палец
			if joystick_base:
				joystick_base.position = joystick_center - joystick_base.size * 0.5
			_update_knob(Vector2.ZERO)
		elif event.position.x >= zone_x and look_touch_index == -1:
			# Правая зона → камера
			look_touch_index = event.index
	else:
		# Касание отпущено
		if event.index == joystick_touch_index:
			joystick_touch_index = -1
			joystick_output = Vector2.ZERO
			# Возвращаем ручку в центр базы
			if joystick_base and joystick_knob:
				var base_center: Vector2 = joystick_base.position + joystick_base.size * 0.5
				joystick_knob.position = base_center - joystick_knob.size * 0.5
			emit_signal("move_input", Vector2.ZERO)
		
		if event.index == look_touch_index:
			look_touch_index = -1

func _handle_drag(event: InputEventScreenDrag) -> void:
	"""Обработка перетаскивания — джойстик или камера"""
	# Джойстик
	if event.index == joystick_touch_index and joystick_base:
		var offset: Vector2 = event.position - joystick_center
		# Максимальная дистанция — радиус базы минус половина ручки
		var max_dist: float = joystick_base.size.x * 0.38
		
		if offset.length() > max_dist:
			offset = offset.normalized() * max_dist
		
		joystick_output = offset / max_dist
		_update_knob(joystick_output)
		emit_signal("move_input", joystick_output)
	
	# Поворот камеры
	if event.index == look_touch_index:
		if player and player.has_method("handle_touch_look"):
			player.handle_touch_look(event.relative)

func _update_knob(normalized: Vector2) -> void:
	"""Обновление позиции ручки джойстика (normalized -1..1)"""
	if not joystick_knob or not joystick_base:
		return
	var base_center: Vector2 = joystick_base.position + joystick_base.size * 0.5
	# Максимальное смещение — в пределах базы, минус половина ручки
	var max_offset: float = (joystick_base.size.x - joystick_knob.size.x) * 0.5
	var knob_offset: Vector2 = normalized * max_offset
	joystick_knob.position = base_center + knob_offset - joystick_knob.size * 0.5

# === Обработчики кнопок ===

func _on_jump_pressed() -> void:
	"""Прыжок — однократное нажатие"""
	if player:
		Input.action_press("jump")
		await get_tree().create_timer(0.1).timeout
		Input.action_release("jump")

func _on_interact_pressed() -> void:
	"""Взаимодействие — однократное нажатие"""
	if player:
		Input.action_press("interact")
		await get_tree().create_timer(0.1).timeout
		Input.action_release("interact")

func _on_grab_pressed() -> void:
	"""Захват — однократное нажатие"""
	if player:
		Input.action_press("grab")
		await get_tree().create_timer(0.1).timeout
		Input.action_release("grab")

func _on_run_toggled(toggled_on: bool) -> void:
	"""Бег — переключатель"""
	if player:
		if toggled_on:
			Input.action_press("sprint")
		else:
			Input.action_release("sprint")

# === Публичные методы ===

func set_player(p: Node3D) -> void:
	player = p

func get_joystick_output() -> Vector2:
	return joystick_output
