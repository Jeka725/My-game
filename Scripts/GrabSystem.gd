extends Node3D

## Универсальная система захвата и размещения 3D-предметов
## Подключается к камере игрока и управляет взаимодействием с объектами

enum GrabMode {
	FREE,           # Свободное размещение
	SNAP_SURFACE,   # Привязка к ближайшей поверхности
}

# Настройки
@export var grab_distance: float = 3.0
@export var move_speed: float = 8.0          # Скорость перемещения к цели
@export var rotation_speed: float = 2.0      # Скорость вращения
@export var scroll_move_speed: float = 0.5   # Прокрутка — приближение/удаление
@export var min_grab_distance: float = 0.5
@export var max_grab_distance: float = 4.0

# Состояние
var grabbed_object: Node3D = null
var is_grabbing: bool = false
var grab_mode: int = GrabMode.SNAP_SURFACE
var current_grab_distance: float = 1.5
var target_position: Vector3 = Vector3.ZERO
var grab_offset: Vector3 = Vector3.ZERO

# Ссылки
var camera: Camera3D = null
var raycast: RayCast3D = null
var surface_raycast: RayCast3D = null

# Сигналы
signal object_grabbed(object: Node3D)
signal object_released(object: Node3D, position: Vector3)
signal mode_changed(mode: int)
signal hint_changed(text: String)

func _ready() -> void:
	# Поиск камеры
	camera = get_parent() as Camera3D
	if not camera:
		camera = get_node_or_null("../../Camera3D")
	
	# Луч для взаимодействия
	raycast = RayCast3D.new()
	raycast.name = "GrabRaycast"
	raycast.target_position = Vector3(0, 0, -grab_distance)
	raycast.enabled = true
	raycast.collision_mask = 5  # environment + interactable
	add_child(raycast)
	
	# Луч для определения поверхности (направлен вниз от объекта)
	surface_raycast = RayCast3D.new()
	surface_raycast.name = "SurfaceRaycast"
	surface_raycast.target_position = Vector3(0, -2.0, 0)
	surface_raycast.enabled = false
	surface_raycast.collision_mask = 1  # только environment
	add_child(surface_raycast)
	
	print("[GrabSystem] Система захвата инициализирована")

func _process(delta: float) -> void:
	if is_grabbing and grabbed_object:
		_update_grab_position(delta)
		_update_surface_snap()

func _physics_process(delta: float) -> void:
	if is_grabbing and grabbed_object:
		_update_grab_position(delta)

func _unhandled_input(event: InputEvent) -> void:
	# Захват/отпускание (RMB)
	if event.is_action("grab"):
		if event.is_pressed():
			if is_grabbing:
				release_object()
			else:
				try_grab()
	
	# Переключение режима размещения (F)
	if event.is_action_pressed("toggle_grab_mode"):
		toggle_mode()
	
	# Вращение захваченного объекта (R — по часовой, Q — против часовой)
	if is_grabbing:
		if event is InputEventKey and event.pressed:
			if event.keycode == KEY_R:
				rotate_grabbed(Vector3(0, rotation_speed * 0.5, 0))
			elif event.keycode == KEY_Q:
				rotate_grabbed(Vector3(0, -rotation_speed * 0.5, 0))
		
		# Прокрутка — приближение/удаление
		if event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
				current_grab_distance = max(current_grab_distance - scroll_move_speed, min_grab_distance)
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
				current_grab_distance = min(current_grab_distance + scroll_move_speed, max_grab_distance)
		
		# Вращение мышью при зажатом Shift
		if event is InputEventMouseMotion and Input.is_key_pressed(KEY_SHIFT):
			rotate_grabbed(Vector3(0, event.relative.x * 0.005, 0))
			rotate_grabbed(Vector3(event.relative.y * 0.005, 0, 0))

func try_grab() -> bool:
	"""Попытка захватить предмет"""
	if not raycast:
		return false
	
	raycast.target_position = Vector3(0, 0, -grab_distance)
	raycast.force_raycast_update()
	
	if not raycast.is_colliding():
		return false
	
	var collider = raycast.get_collider()
	
	# Проверяем, можно ли захватить
	if not _can_grab(collider):
		return false
	
	# Захват
	grabbed_object = collider
	is_grabbing = true
	current_grab_distance = raycast.get_collision_point().distance_to(global_position)
	current_grab_distance = clamp(current_grab_distance, min_grab_distance, max_grab_distance)
	
	# Запоминаем смещение
	grab_offset = grabbed_object.global_position - raycast.get_collision_point()
	
	# Замораживаем физику
	if grabbed_object is RigidBody3D:
		grabbed_object.freeze = true
		grabbed_object.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	
	# Устанавливаем целевую позицию
	_calculate_target_position()
	
	emit_signal("object_grabbed", grabbed_object)
	emit_signal("hint_changed", "Удерживается: " + grabbed_object.name + " | Q/E — вращение | Колесо — дистанция | F — режим")
	print("[GrabSystem] Захвачен: ", grabbed_object.name, " (режим: ", GrabMode.keys()[grab_mode], ")")
	return true

func release_object() -> void:
	"""Отпускание предмета"""
	if not grabbed_object:
		return
	
	var obj := grabbed_object
	var pos := grabbed_object.global_position
	
	# Если режим привязки — находим поверхность
	if grab_mode == GrabMode.SNAP_SURFACE:
		_snap_to_nearest_surface(grabbed_object)
	
	# Размораживаем физику
	if grabbed_object is RigidBody3D:
		grabbed_object.freeze = false
	
	# Сохраняем позицию
	_save_object_position(grabbed_object)
	
	grabbed_object = null
	is_grabbing = false
	
	emit_signal("object_released", obj, pos)
	emit_signal("hint_changed", "")
	print("[GrabSystem] Отпущен: ", obj.name, " на ", pos)

func rotate_grabbed(rotation_delta: Vector3) -> void:
	"""Вращение захваченного объекта"""
	if not grabbed_object:
		return
	
	grabbed_object.rotate_object_local(Vector3(1, 0, 0), rotation_delta.x)
	grabbed_object.rotate_object_local(Vector3(0, 1, 0), rotation_delta.y)
	grabbed_object.rotate_object_local(Vector3(0, 0, 1), rotation_delta.z)

func toggle_mode() -> void:
	"""Переключение режима размещения"""
	if grab_mode == GrabMode.FREE:
		grab_mode = GrabMode.SNAP_SURFACE
		print("[GrabSystem] Режим: привязка к поверхности")
	else:
		grab_mode = GrabMode.FREE
		print("[GrabSystem] Режим: свободное размещение")
	
	emit_signal("mode_changed", grab_mode)
	
	if is_grabbing:
		var mode_name := "Привязка" if grab_mode == GrabMode.SNAP_SURFACE else "Свободно"
		emit_signal("hint_changed", grabbed_object.name + " | " + mode_name + " | Q/E — вращение")

func _can_grab(object: Node3D) -> bool:
	"""Проверка возможности захвата"""
	if not object:
		return false
	
	# Объект должен быть в группе interactable
	if object.is_in_group("interactable"):
		return true
	
	# RigidBody3D можно хватать
	if object is RigidBody3D:
		return true
	
	return false

func _calculate_target_position() -> void:
	"""Вычисление целевой позиции для захваченного объекта"""
	if not camera:
		return
	
	# Позиция перед камерой на текущей дистанции
	var cam_transform := camera.global_transform
	target_position = cam_transform.origin + (-cam_transform.basis.z) * current_grab_distance

func _update_grab_position(delta: float) -> void:
	"""Плавное перемещение захваченного объекта к целевой позиции"""
	if not grabbed_object or not camera:
		return
	
	_calculate_target_position()
	
	# Плавное перемещение (lerp)
	var current_pos := grabbed_object.global_position
	var new_pos := current_pos.lerp(target_position + grab_offset, move_speed * delta)
	
	# В режиме привязки — корректируем по поверхности
	if grab_mode == GrabMode.SNAP_SURFACE:
		var snapped_pos := _find_surface_position(new_pos)
		if snapped_pos != Vector3.ZERO:
			new_pos = snapped_pos
	
	grabbed_object.global_position = new_pos

func _update_surface_snap() -> void:
	"""Обновление привязки к поверхности"""
	if grab_mode != GrabMode.SNAP_SURFACE or not grabbed_object:
		surface_raycast.enabled = false
		return
	
	surface_raycast.enabled = true
	surface_raycast.global_position = grabbed_object.global_position + Vector3(0, 0.5, 0)
	surface_raycast.target_position = Vector3(0, -2.0, 0)
	surface_raycast.force_raycast_update()

func _find_surface_position(target_pos: Vector3) -> Vector3:
	"""Поиск ближайшей поверхности и возврат позиции на ней"""
	# Используем surface_raycast
	surface_raycast.global_position = target_pos + Vector3(0, 1.0, 0)
	surface_raycast.target_position = Vector3(0, -3.0, 0)
	surface_raycast.force_raycast_update()
	
	if surface_raycast.is_colliding():
		var surface_point := surface_raycast.get_collision_point()
		var surface_normal := surface_raycast.get_collision_normal()
		
		# Размещаем объект на поверхности с учётом его размера
		var object_height := _get_object_height()
		return surface_point + surface_normal * object_height
	
	return Vector3.ZERO

func _snap_to_nearest_surface(object: Node3D) -> void:
	"""Привязка объекта к ближайшей поверхности при отпускании"""
	surface_raycast.global_position = object.global_position + Vector3(0, 1.0, 0)
	surface_raycast.target_position = Vector3(0, -3.0, 0)
	surface_raycast.force_raycast_update()
	
	if surface_raycast.is_colliding():
		var surface_point := surface_raycast.get_collision_point()
		var surface_normal := surface_raycast.get_collision_normal()
		var object_height := _get_object_height()
		
		object.global_position = surface_point + surface_normal * object_height

func _get_object_height() -> float:
	"""Вычисление высоты объекта (для размещения на поверхности)"""
	if not grabbed_object:
		return 0.0
	
	# Ищем AABB объекта
	var aabb := AABB()
	var found_mesh := false
	
	for child in grabbed_object.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh:
			var mc: MeshInstance3D = child as MeshInstance3D
			var mesh_aabb: AABB = mc.get_aabb()
			if not found_mesh:
				aabb = mesh_aabb
				found_mesh = true
			else:
				aabb = aabb.merge(mesh_aabb)
	
	if found_mesh:
		return abs(aabb.position.y) + aabb.size.y * 0.5
	
	return 0.02  # По умолчанию — тонкий объект

func _save_object_position(object: Node3D) -> void:
	"""Сохранение позиции объекта для системы сохранения"""
	if object.has_method("get_save_data"):
		# Объект сам умеет сохраняться
		return
	
	# Для простых объектов — сохраняем через метаданные
	object.set_meta("saved_position", object.global_position)
	object.set_meta("saved_rotation", object.global_rotation)

func get_look_at_object() -> Node3D:
	"""Получить объект, на который смотрит игрок"""
	if not raycast:
		return null
	
	raycast.target_position = Vector3(0, 0, -grab_distance)
	raycast.force_raycast_update()
	
	if raycast.is_colliding():
		return raycast.get_collider()
	return null

func get_hint_text() -> String:
	"""Текст подсказки для текущего объекта в прицеле"""
	var target := get_look_at_object()
	if not target:
		return ""
	
	if target.is_in_group("container"):
		return "Открыть/Закрыть (E)"
	elif target.is_in_group("interactable"):
		if target.has_method("interact"):
			return "Взаимодействовать (E)"
		return "Взять (RMB)"
	elif target.has_method("interact"):
		return "Взаимодействовать (E)"
	
	return ""

func is_grabbing_something() -> bool:
	return is_grabbing

func get_grabbed() -> Node3D:
	return grabbed_object
