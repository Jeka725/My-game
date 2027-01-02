extends Node3D

## Виртуальный кабель — соединяет устройства
## Визуальное представление с физикой

@export var cable_length: float = 1.0
@export var cable_color: Color = Color(0.8, 0.1, 0.1)
@export var segment_count: int = 10

var start_point: Node3D = null
var end_point: Node3D = null
var is_connected: bool = false

# Визуальные сегменты
var cable_segments: Array = []
var cable_material: StandardMaterial3D

signal cable_connected(start: Node3D, end: Node3D)
signal cable_disconnected()

func _ready() -> void:
	add_to_group("cable")
	add_to_group("interactable")
	
	# Создание материала кабеля
	cable_material = StandardMaterial3D.new()
	cable_material.albedo_color = cable_color
	cable_material.roughness = 0.8
	
	_create_cable_visual()

func _create_cable_visual() -> void:
	"""Создание визуального кабеля из сегментов"""
	for i in range(segment_count):
		var segment := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.003
		cyl.bottom_radius = 0.003
		cyl.height = cable_length / segment_count
		segment.mesh = cyl
		segment.set_surface_override_material(0, cable_material)
		add_child(segment)
		cable_segments.append(segment)

func connect_to(start: Node3D, end: Node3D) -> void:
	"""Подключение кабеля между двумя точками"""
	start_point = start
	end_point = end
	is_connected = true
	
	print("[Cable] Подключен: ", start.name, " -> ", end.name)
	emit_signal("cable_connected", start, end)

func disconnect_cable() -> void:
	"""Отключение кабеля"""
	start_point = null
	end_point = null
	is_connected = false
	
	print("[Cable] Отключен")
	emit_signal("cable_disconnected")

func _process(delta: float) -> void:
	if not is_connected or not start_point or not end_point:
		return
	
	# Обновление положения сегментов кабеля (упрощённая физика провисания)
	var start_pos: Vector3 = start_point.global_position
	var end_pos: Vector3 = end_point.global_position
	var distance: float = start_pos.distance_to(end_pos)
	
	if distance > cable_length:
		# Кабель натянут — прямая линия
		for i in range(segment_count):
			var t: float = float(i + 0.5) / float(segment_count)
			var seg_pos: Vector3 = start_pos.lerp(end_pos, t)
			cable_segments[i].global_position = seg_pos
			
			# Поворот сегмента
			var direction: Vector3 = (end_pos - start_pos).normalized()
			cable_segments[i].look_at(seg_pos + direction, Vector3.UP)
	else:
		# Кабель провисает (параболическая кривая)
		for i in range(segment_count):
			var t: float = float(i + 0.5) / float(segment_count)
			var linear_pos: Vector3 = start_pos.lerp(end_pos, t)
			
			# Провисание
			var sag: float = 0.1 * (1.0 - distance / cable_length)
			var sag_amount: float = sag * 4.0 * t * (1.0 - t)  # Парабола
			linear_pos.y -= sag_amount
			
			cable_segments[i].global_position = linear_pos
			
			# Поворот по направлению следующего сегмента
			if i < segment_count - 1:
				var next_t: float = float(i + 1.5) / float(segment_count)
				var next_pos: Vector3 = start_pos.lerp(end_pos, next_t)
				var next_sag: float = sag * 4.0 * next_t * (1.0 - next_t)
				next_pos.y -= next_sag
				var direction: Vector3 = (next_pos - linear_pos).normalized()
				cable_segments[i].look_at(linear_pos + direction, Vector3.UP)

func get_save_data() -> Dictionary:
	return {
		"is_connected": is_connected,
		"start_path": start_point.get_path() if start_point else "",
		"end_path": end_point.get_path() if end_point else "",
	}

func load_save_data(data: Dictionary) -> void:
	if data.has("is_connected") and data["is_connected"]:
		if data.has("start_path") and data.has("end_path"):
			var start := get_node_or_null(data["start_path"])
			var end := get_node_or_null(data["end_path"])
			if start and end:
				connect_to(start, end)

func interact() -> void:
	if is_connected:
		disconnect_cable()
	else:
		print("[Cable] Подключите кабель к устройству")
