extends Control

## Сенсорное управление для Android
## Виртуальный джойстик для движения, зона свайпа для камеры, кнопки действий

# Настройки
@export var joystick_radius: float = 100.0
@export var joystick_margin: float = 80.0
@export var button_size: float = 60.0

# Ссылки на дочерние элементы
var joystick_base: TextureRect
var joystick_knob: TextureRect
var btn_grab: Button
var btn_interact: Button
var btn_rotate: Button
var btn_run: Button

# Состояние джойстика
var joystick_active: bool = false
var joystick_center: Vector2 = Vector2.ZERO
var joystick_position: Vector2 = Vector2.ZERO
var joystick_output: Vector2 = Vector2.ZERO

# Touch look
var look_touch_index: int = -1
var look_touch_start: Vector2 = Vector2.ZERO

# Ссылка на игрока
var player: Node3D = null

signal move_input(direction: Vector2)
signal grab_pressed
signal interact_pressed
signal rotate_pressed

func _ready() -> void:
	# Создаём UI-элементы для сенсорного управления
	_create_joystick()
	_create_action_buttons()
	
	# Видимость только на мобильных устройствах
	if OS.has_feature("mobile") or OS.has_feature("android"):
		visible = true
		print("[TouchControls] Сенсорное управление активно")
	else:
		visible = false
		print("[TouchControls] Сенсорное управление скрыто (десктоп)")

func _create_joystick() -> void:
	"""Создание виртуального джойстика"""
	# База джойстика (фон)
	joystick_base = TextureRect.new()
	joystick_base.name = "JoystickBase"
	joystick_base.custom_minimum_size = Vector2(joystick_radius * 2, joystick_radius * 2)
	joystick_base.position = Vector2(joystick_margin, -joystick_radius * 2 - joystick_margin)
	
	# Рисуем круглую базу
	var base_style := StyleBoxFlat.new()
	base_style.bg_color = Color(1, 1, 1, 0.15)
	base_style.corner_radius_top_left = int(joystick_radius)
	base_style.corner_radius_top_right = int(joystick_radius)
	base_style.corner_radius_bottom_left = int(joystick_radius)
	base_style.corner_radius_bottom_right = int(joystick_radius)
	joystick_base.add_theme_stylebox_override("normal", base_style)
	add_child(joystick_base)
	
	# Ручка джойстика
	joystick_knob = TextureRect.new()
	joystick_knob.name = "JoystickKnob"
	joystick_knob.custom_minimum_size = Vector2(joystick_radius * 0.8, joystick_radius * 0.8)
	
	var knob_style := StyleBoxFlat.new()
	knob_style.bg_color = Color(1, 1, 1, 0.4)
	var knob_r: int = int(joystick_radius * 0.4)
	knob_style.corner_radius_top_left = knob_r
	knob_style.corner_radius_top_right = knob_r
	knob_style.corner_radius_bottom_left = knob_r
	knob_style.corner_radius_bottom_right = knob_r
	joystick_knob.add_theme_stylebox_override("normal", knob_style)
	
	joystick_knob.position = Vector2(joystick_radius * 0.1, joystick_radius * 0.1)
	joystick_base.add_child(joystick_knob)
	
	# Начальная позиция базы
	joystick_center = Vector2(joystick_margin + joystick_radius, get_viewport().get_visible_rect().size.y - joystick_margin - joystick_radius)
	joystick_base.position = joystick_center - Vector2(joystick_radius, joystick_radius)

func _create_action_buttons() -> void:
	"""Создание кнопок действий"""
	var screen_size := get_viewport().get_visible_rect().size
	
	# Кнопка взаимодействия (E)
	btn_interact = _create_button("⬡", Vector2(screen_size.x - button_size * 1.5 - 20, screen_size.y - button_size * 3 - 20))
	btn_interact.pressed.connect(_on_interact_pressed)
	
	# Кнопка захвата (RMB)
	btn_grab = _create_button("✊", Vector2(screen_size.x - button_size * 1.5 - 20, screen_size.y - button_size * 2 - 10))
	btn_grab.pressed.connect(_on_grab_pressed)
	
	# Кнопка поворота
	btn_rotate = _create_button("↻", Vector2(screen_size.x - button_size * 2.5 - 30, screen_size.y - button_size * 2 - 10))
	btn_rotate.pressed.connect(_on_rotate_pressed)
	
	# Кнопка бега
	btn_run = _create_button("»", Vector2(joystick_margin + joystick_radius * 2 + 20, screen_size.y - button_size - joystick_margin))
	btn_run.pressed.connect(_on_run_pressed)

func _create_button(text: String, pos: Vector2) -> Button:
	"""Создание круглой кнопки"""
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(button_size, button_size)
	btn.position = pos
	
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.2)
	style.corner_radius_top_left = int(button_size / 2)
	style.corner_radius_top_right = int(button_size / 2)
	style.corner_radius_bottom_left = int(button_size / 2)
	style.corner_radius_bottom_right = int(button_size / 2)
	btn.add_theme_stylebox_override("normal", style)
	
	var style_pressed := StyleBoxFlat.new()
	style_pressed.bg_color = Color(1, 1, 1, 0.4)
	style_pressed.corner_radius_top_left = int(button_size / 2)
	style_pressed.corner_radius_top_right = int(button_size / 2)
	style_pressed.corner_radius_bottom_left = int(button_size / 2)
	style_pressed.corner_radius_bottom_right = int(button_size / 2)
	btn.add_theme_stylebox_override("pressed", style_pressed)
	
	btn.add_theme_font_size_override("font_size", 24)
	btn.add_theme_color_override("font_color", Color(1, 1, 1, 0.8))
	
	add_child(btn)
	return btn

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_screen_touch(event)
	elif event is InputEventScreenDrag:
		_handle_screen_drag(event)

func _handle_screen_touch(event: InputEventScreenTouch) -> void:
	"""Обработка касаний экрана"""
	if event.pressed:
		# Определение области касания (левая часть — джойстик)
		var screen_width := get_viewport().get_visible_rect().size.x
		if event.position.x < screen_width * 0.4:
			joystick_active = true
			joystick_center = event.position
			joystick_base.global_position = joystick_center - Vector2(joystick_radius, joystick_radius)
		else:
			# Правая часть — поворот камеры
			look_touch_index = event.index
			look_touch_start = event.position
	else:
		if joystick_active:
			joystick_active = false
			joystick_output = Vector2.ZERO
			joystick_knob.position = Vector2(joystick_radius * 0.1, joystick_radius * 0.1)
			emit_signal("move_input", Vector2.ZERO)
		
		if event.index == look_touch_index:
			look_touch_index = -1

func _handle_screen_drag(event: InputEventScreenDrag) -> void:
	"""Обработка перетаскивания"""
	# Джойстик
	if joystick_active and event.index != look_touch_index:
		var offset := event.position - joystick_center
		var max_dist: float = joystick_radius * 0.8
		
		if offset.length() > max_dist:
			offset = offset.normalized() * max_dist
		
		joystick_knob.position = Vector2(joystick_radius, joystick_radius) + offset - Vector2(joystick_radius * 0.4, joystick_radius * 0.4)
		joystick_output = offset / max_dist
		
		emit_signal("move_input", joystick_output)
	
	# Поворот камеры (правая часть экрана)
	if event.index == look_touch_index and player:
		var delta := event.relative
		if player.has_method("handle_touch_look"):
			player.handle_touch_look(delta)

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

func _on_rotate_pressed() -> void:
	if player:
		Input.action_press("rotate_object")
		await get_tree().create_timer(0.1).timeout
		Input.action_release("rotate_object")

func _on_run_pressed() -> void:
	if player:
		Input.action_press("sprint")

func set_player(p: Node3D) -> void:
	player = p

func get_joystick_output() -> Vector2:
	return joystick_output
