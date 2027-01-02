extends Control

## Сенсорное управление для Android
## Виртуальный джойстик (левая часть), свайп камеры (правая), кнопки действий
## Поддержка мультитач: каждое касание отслеживается по индексу
## UI виден на всех платформах — на десктопе полупрозрачен и не мешает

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
	# Control на весь экран, фоновая область не перехватывает клики
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	# UI виден ВСЕГДА — на Android для touch, на десктопе полупрозрачный
	visible = true
	
	# Создаём UI элементы
	_build_ui()
	
	print("[TouchControls] UI создан, размер экрана: ", _get_screen_size())

func _get_screen_size() -> Vector2:
	"""Безопасное получение размера экрана"""
	var vp := get_viewport()
	if vp:
		var sz: Vector2 = vp.get_visible_rect().size
		if sz.x > 0 and sz.y > 0:
			return sz
	# Fallback
	var win_sz: Vector2 = DisplayServer.window_get_size()
	if win_sz.x > 0 and win_sz.y > 0:
		return win_sz
	return Vector2(1080, 1920)

func _build_ui() -> void:
	"""Построение всех элементов управления"""
	_clear_ui()
	
	var screen: Vector2 = _get_screen_size()
	
	# Масштабирование под разрешение
	var scale_factor: float = clampf(min(screen.x / 1080.0, screen.y / 1920.0), 0.5, 3.0)
	var jr: float = joystick_radius * scale_factor
	var bs: float = button_size * scale_factor
	var mb: float = joystick_margin_bottom * scale_factor
	var ml: float = joystick_margin_left * scale_factor
	
	# === Левый джойстик ===
	joystick_base = ColorRect.new()
	joystick_base.name = "JoystickBase"
	joystick_base.color = Color(1, 1, 1, 0.08)
	joystick_base.size = Vector2(jr * 2.5, jr * 2.5)
	joystick_base.position = Vector2(ml - jr * 1.25, screen.y - mb - jr * 1.25)
	joystick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(joystick_base)
	
	joystick_knob = ColorRect.new()
	joystick_knob.name = "JoystickKnob"
	joystick_knob.color = Color(1, 1, 1, 0.35)
	joystick_knob.size = Vector2(jr * 0.9, jr * 0.9)
	joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base_center: Vector2 = joystick_base.position + joystick_base.size * 0.5
	joystick_knob.position = base_center - joystick_knob.size * 0.5
	add_child(joystick_knob)
	
	joystick_center = base_center
	
	# === Кнопки действий (правый нижний угол) ===
	var btn_margin_right: float = 20.0 * scale_factor
	var right_x: float = screen.x - bs - btn_margin_right
	
	btn_jump = _make_button("▲", Vector2(right_x, screen.y - mb - bs * 3.5 - 10 * scale_factor), bs, scale_factor)
	btn_jump.pressed.connect(_on_jump_pressed)
	
	btn_interact = _make_button("✋", Vector2(right_x, screen.y - mb - bs * 2.3), bs, scale_factor)
	btn_interact.pressed.connect(_on_interact_pressed)
	
	btn_grab = _make_button("⬡", Vector2(right_x, screen.y - mb - bs * 1.1), bs, scale_factor)
	btn_grab.pressed.connect(_on_grab_pressed)
	
	btn_run = _make_button("▶▶", Vector2(ml + jr * 2.0, screen.y - mb - bs * 2.5), bs * 1.2, scale_factor)
	btn_run.toggle_mode = true
	btn_run.toggled.connect(_on_run_toggled)

func _make_button(label_text: String, pos: Vector2, sz: float, _scale: float) -> Button:
	"""Создание полупрозрачной кнопки"""
	var btn := Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(sz, sz)
	btn.size = Vector2(sz, sz)
	btn.position = pos
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	
	var r: int = int(sz * 0.45)
	
	var style_n := StyleBoxFlat.new()
	style_n.bg_color = Color(1, 1, 1, 0.15)
	style_n.corner_radius_top_left = r
	style_n.corner_radius_top_right = r
	style_n.corner_radius_bottom_left = r
	style_n.corner_radius_bottom_right = r
	btn.add_theme_stylebox_override("normal", style_n)
	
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
	for child in get_children():
		child.queue_free()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_touch(event)
	elif event is InputEventScreenDrag:
		_handle_drag(event)

func _handle_touch(event: InputEventScreenTouch) -> void:
	"""Обработка касаний — привязка индекса к зоне"""
	var screen: Vector2 = _get_screen_size()
	var zone_x: float = screen.x * look_zone_ratio
	
	if event.pressed:
		if event.position.x < zone_x and joystick_touch_index == -1:
			# Левая зона → джойстик
			joystick_touch_index = event.index
			joystick_center = event.position
			if joystick_base:
				joystick_base.position = joystick_center - joystick_base.size * 0.5
				joystick_center = joystick_base.position + joystick_base.size * 0.5
			_update_knob(Vector2.ZERO)
			get_viewport().set_input_as_handled()
		elif event.position.x >= zone_x and look_touch_index == -1:
			# Правая зона → камера (но не если попали по кнопке)
			if not _is_on_button(event.position):
				look_touch_index = event.index
				get_viewport().set_input_as_handled()
	else:
		if event.index == joystick_touch_index:
			joystick_touch_index = -1
			joystick_output = Vector2.ZERO
			_reset_knob()
			emit_signal("move_input", Vector2.ZERO)
		
		if event.index == look_touch_index:
			look_touch_index = -1

func _handle_drag(event: InputEventScreenDrag) -> void:
	"""Обработка перетаскивания"""
	# Джойстик
	if event.index == joystick_touch_index and joystick_base:
		var offset: Vector2 = event.position - joystick_center
		var max_dist: float = (joystick_base.size.x - joystick_knob.size.x) * 0.5
		if max_dist < 1.0:
			max_dist = joystick_radius * 0.8
		
		if offset.length() > max_dist:
			offset = offset.normalized() * max_dist
		
		joystick_output = offset / max_dist
		_update_knob(joystick_output)
		emit_signal("move_input", joystick_output)
		get_viewport().set_input_as_handled()
	
	# Поворот камеры
	if event.index == look_touch_index:
		if player and player.has_method("handle_touch_look"):
			player.handle_touch_look(event.relative)
		get_viewport().set_input_as_handled()

func _update_knob(normalized: Vector2) -> void:
	"""Позиция ручки джойстика (normalized -1..1)"""
	if not joystick_knob or not joystick_base:
		return
	var base_center: Vector2 = joystick_base.position + joystick_base.size * 0.5
	var max_offset: float = (joystick_base.size.x - joystick_knob.size.x) * 0.5
	joystick_knob.position = base_center + normalized * max_offset - joystick_knob.size * 0.5

func _reset_knob() -> void:
	"""Возврат ручки в центр базы"""
	if joystick_base and joystick_knob:
		var base_center: Vector2 = joystick_base.position + joystick_base.size * 0.5
		joystick_knob.position = base_center - joystick_knob.size * 0.5

func _is_on_button(pos: Vector2) -> bool:
	"""Проверка — попало ли касание на одну из кнопок"""
	for btn in [btn_jump, btn_interact, btn_grab, btn_run]:
		if btn and btn.visible:
			var rect := Rect2(btn.global_position, btn.size)
			if rect.has_point(pos):
				return true
	return false

# === Обработчики кнопок ===

func _on_jump_pressed() -> void:
	if player:
		Input.action_press("jump")
		await get_tree().create_timer(0.1).timeout
		Input.action_release("jump")

func _on_interact_pressed() -> void:
	if player:
		Input.action_press("interact")
		await get_tree().create_timer(0.1).timeout
		Input.action_release("interact")

func _on_grab_pressed() -> void:
	if player:
		Input.action_press("grab")
		await get_tree().create_timer(0.1).timeout
		Input.action_release("grab")

func _on_run_toggled(toggled_on: bool) -> void:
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
