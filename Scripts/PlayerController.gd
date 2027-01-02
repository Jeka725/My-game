extends CharacterBody3D

## Контроллер игрока от первого лица с интегрированной системой захвата
## Поддержка клавиатуры/мыши и сенсорного управления для Android

# Параметры движения
@export var walk_speed: float = 3.0
@export var run_speed: float = 5.0
@export var jump_velocity: float = 4.0
@export var mouse_sensitivity: float = 0.002
@export var touch_sensitivity: float = 0.004

# Гравитация
const GRAVITY: float = 9.8

# Ссылки на дочерние узлы
@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var raycast: RayCast3D = $Head/Camera3D/InteractionRay
@onready var grab_point: Node3D = $Head/Camera3D/GrabPoint
@onready var interaction_hint: Label3D = $Head/Camera3D/InteractionHint

# Система захвата
var grab_system: Node3D = null

# Состояние
var current_speed: float = walk_speed
var look_rotation: Vector2 = Vector2.ZERO
var gravity_multiplier: float = 1.0

# Android touch controls
var touch_move_joy: Vector2 = Vector2.ZERO

func _ready() -> void:
	# Захват мыши (только десктоп)
	if _is_desktop():
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	
	# Настройка луча взаимодействия
	raycast.target_position = Vector3(0, 0, -3.0)
	raycast.enabled = true
	
	# Скрыть подсказку
	if interaction_hint:
		interaction_hint.visible = false
	
	# Создание системы захвата
	grab_system = Node3D.new()
	grab_system.name = "GrabSystem"
	grab_system.set_script(load("res://Scripts/GrabSystem.gd"))
	camera.add_child(grab_system)
	
	# Подключение сигналов системы захвата
	if grab_system.has_signal("hint_changed"):
		grab_system.connect("hint_changed", _on_grab_hint_changed)
	
	print("[Player] Контроллер инициализирован с системой захвата")

func _unhandled_input(event: InputEvent) -> void:
	# Управление камерой мышью
	if event is InputEventMouseMotion:
		if not grab_system or not grab_system.is_grabbing:
			look_rotation.x -= event.relative.x * mouse_sensitivity
			look_rotation.y -= event.relative.y * mouse_sensitivity
			look_rotation.y = clamp(look_rotation.y, -PI/2.2, PI/2.2)
	
	# Взаимодействие (E)
	if event.is_action_pressed("interact"):
		_try_interact()
	
	# Освобождение курсора (только десктоп)
	if event.is_action_pressed("ui_cancel") and _is_desktop():
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _physics_process(delta: float) -> void:
	# Гравитация
	if not is_on_floor():
		velocity.y -= GRAVITY * gravity_multiplier * delta
	
	# Прыжок
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity
	
	# Направление движения
	var input_dir := Vector2.ZERO
	input_dir.x = Input.get_axis("move_left", "move_right")
	input_dir.y = Input.get_axis("move_forward", "move_backward")
	
	# Добавить сенсорное управление движением
	input_dir += touch_move_joy
	input_dir = input_dir.limit_length(1.0)
	
	# Бег
	if Input.is_action_pressed("sprint"):
		current_speed = run_speed
	else:
		current_speed = walk_speed
	
	# Движение относительно камеры
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	if direction:
		velocity.x = direction.x * current_speed
		velocity.z = direction.z * current_speed
	else:
		velocity.x = move_toward(velocity.x, 0, current_speed)
		velocity.z = move_toward(velocity.z, 0, current_speed)
	
	move_and_slide()
	
	# Обновление поворота камеры
	rotation.y = look_rotation.x
	head.rotation.x = look_rotation.y
	
	# Обновление подсказки взаимодействия
	_update_interaction_hint()

func _try_interact() -> void:
	"""Взаимодействие с объектом (клавиша E)"""
	if not raycast.is_colliding():
		return
	
	var collider = raycast.get_collider()
	
	# Контейнер — открыть/закрыть
	if collider.is_in_group("container"):
		if collider.has_method("toggle_open"):
			collider.toggle_open()
			return
	
	# Устройство — вызвать interact
	if collider.has_method("interact"):
		collider.interact()
		return
	
	# Если объект можно взять — захватываем
	if grab_system and collider.is_in_group("interactable"):
		if not grab_system.is_grabbing_something():
			grab_system.try_grab()

func _update_interaction_hint() -> void:
	"""Обновление подсказки взаимодействия"""
	if not interaction_hint:
		return
	
	# Если что-то захвачено — показываем подсказку от GrabSystem
	if grab_system and grab_system.is_grabbing_something():
		var hint: String = grab_system.get_hint_text()
		if hint.is_empty():
			hint = grab_system.get_grabbed().name + " | RMB — отпустить | Q/E — вращать"
		interaction_hint.text = hint
		interaction_hint.visible = true
		return
	
	# Подсказка для объекта в прицеле
	if grab_system:
		var hint: String = grab_system.get_hint_text()
		if not hint.is_empty():
			interaction_hint.text = hint
			interaction_hint.visible = true
			return
	
	interaction_hint.visible = false

func _on_grab_hint_changed(text: String) -> void:
	"""Обновление подсказки от системы захвата"""
	if interaction_hint:
		if text.is_empty():
			interaction_hint.visible = false
		else:
			interaction_hint.text = text
			interaction_hint.visible = true

# Сенсорное управление для Android
func set_touch_move(joy_vector: Vector2) -> void:
	touch_move_joy = joy_vector

func handle_touch_look(delta: Vector2) -> void:
	look_rotation.x -= delta.x * touch_sensitivity
	look_rotation.y -= delta.y * touch_sensitivity
	look_rotation.y = clamp(look_rotation.y, -PI/2.2, PI/2.2)

func get_grab_system() -> Node3D:
	return grab_system

func _is_desktop() -> bool:
	"""Проверка десктопной платформы — Godot 4.8"""
	return OS.has_feature("windows") or OS.has_feature("linux") or OS.has_feature("macos")
