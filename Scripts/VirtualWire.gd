extends Node3D

## Виртуальный провод/кабель для соединения устройств
## Участвует в электрической симуляции — создаёт соединение между терминалами

enum WireColor { RED, BLACK, YELLOW, GREEN, BLUE, WHITE }

@export var wire_color: WireColor = WireColor.RED
@export var wire_length: float = 0.5
@export var wire_gauge: float = 0.003  # радиус
@export var wire_resistance: float = 0.01  # Ом (очень низкое для провода)

var start_point: Vector3 = Vector3.ZERO
var end_point: Vector3 = Vector3.ZERO
var is_connected: bool = false
var start_terminal: Node3D = null
var end_terminal: Node3D = null

# Электрическая симуляция
var electrical_connection_id: int = -1
var start_electrical_node: int = -1
var end_electrical_node: int = -1

# Визуальные сегменты
var segments: Array = []
var segment_count: int = 8
var wire_material: StandardMaterial3D

signal connected(terminal_a: Node3D, terminal_b: Node3D)
signal disconnected()

func _ready() -> void:
	add_to_group("wire")
	add_to_group("interactable")
	
	_create_wire_material()
	_create_wire_segments()
	_create_electrical_nodes()

func _create_wire_material() -> void:
	"""Создание материала провода"""
	wire_material = StandardMaterial3D.new()
	wire_material.roughness = 0.7
	
	match wire_color:
		WireColor.RED: wire_material.albedo_color = Color(0.8, 0.1, 0.1)
		WireColor.BLACK: wire_material.albedo_color = Color(0.1, 0.1, 0.12)
		WireColor.YELLOW: wire_material.albedo_color = Color(0.8, 0.7, 0.1)
		WireColor.GREEN: wire_material.albedo_color = Color(0.1, 0.6, 0.1)
		WireColor.BLUE: wire_material.albedo_color = Color(0.1, 0.2, 0.8)
		WireColor.WHITE: wire_material.albedo_color = Color(0.85, 0.85, 0.85)

func _create_wire_segments() -> void:
	"""Создание сегментов провода"""
	for i in range(segment_count):
		var seg := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = wire_gauge
		cyl.bottom_radius = wire_gauge
		cyl.height = wire_length / segment_count
		seg.mesh = cyl
		seg.set_surface_override_material(0, wire_material)
		add_child(seg)
		segments.append(seg)

func _create_electrical_nodes() -> void:
	"""Создание электрических узлов для этого провода"""
	var sim := _get_simulation()
	if not sim:
		return
	
	start_electrical_node = sim.create_node()
	end_electrical_node = sim.create_node()

func _get_simulation() -> Node:
	return get_tree().get_first_node_in_group("electrical_simulation")

func connect_to_terminal(terminal: Node3D, is_start: bool = true) -> bool:
	"""Подключение конца провода к терминалу"""
	if not terminal or not terminal.has_method("connect_wire"):
		return false
	
	if is_start:
		if start_terminal:
			return false
		start_terminal = terminal
	else:
		if end_terminal:
			return false
		end_terminal = terminal
	
	# Проверка: оба конца подключены?
	if start_terminal and end_terminal:
		_connect_in_simulation()
		is_connected = true
		emit_signal("connected", start_terminal, end_terminal)
		print("[Wire] Подключен: ", start_terminal.get("terminal_name"), " → ", end_terminal.get("terminal_name"))
	
	return true

func _connect_in_simulation() -> void:
	"""Регистрация соединения в электрической симуляции"""
	var sim := _get_simulation()
	if not sim:
		return
	
	# Объединяем узлы провода с узлами терминалов
	if start_terminal and start_terminal.get("electrical_node_id") != null:
		if start_terminal.electrical_node_id >= 0:
			sim.merge_nodes(start_electrical_node, start_terminal.electrical_node_id)
			start_electrical_node = start_terminal.electrical_node_id
	
	if end_terminal and end_terminal.get("electrical_node_id") != null:
		if end_terminal.electrical_node_id >= 0:
			sim.merge_nodes(end_electrical_node, end_terminal.electrical_node_id)
			end_electrical_node = end_terminal.electrical_node_id
	
	# Добавляем соединение (провод с низким сопротивлением)
	electrical_connection_id = sim.add_connection(
		start_electrical_node,
		end_electrical_node,
		wire_resistance,
		self
	)

func disconnect_wire() -> void:
	"""Отключение провода"""
	if is_connected:
		_disconnect_from_simulation()
	
	if start_terminal and start_terminal.has_method("disconnect_wire"):
		start_terminal.disconnect_wire(self)
	if end_terminal and end_terminal.has_method("disconnect_wire"):
		end_terminal.disconnect_wire(self)
	
	start_terminal = null
	end_terminal = null
	is_connected = false
	emit_signal("disconnected")
	print("[Wire] Отключен")

func _disconnect_from_simulation() -> void:
	"""Удаление соединения из электрической симуляции"""
	var sim := _get_simulation()
	if not sim:
		return
	
	if electrical_connection_id >= 0:
		sim.remove_connection(electrical_connection_id)
		electrical_connection_id = -1
	
	# Создаём новые электрические узлы для провода
	_create_electrical_nodes()

func connect_to(start_dev: Node3D, end_dev: Node3D) -> void:
	"""Старый метод подключения (совместимость)"""
	start_device = start_dev
	end_device = end_dev
	is_connected = true
	emit_signal("connected", start_dev, end_dev)

# Совместимость
var start_device: Node3D = null
var end_device: Node3D = null

func _process(delta: float) -> void:
	"""Обновление положения сегментов"""
	if not is_connected:
		return
	
	# Определяем точки подключения
	var point_a: Vector3 = Vector3.ZERO
	var point_b: Vector3 = Vector3.ZERO
	
	if start_terminal:
		point_a = start_terminal.global_position
	elif start_device:
		point_a = start_device.global_position
	
	if end_terminal:
		point_b = end_terminal.global_position
	elif end_device:
		point_b = end_device.global_position
	
	if point_a == Vector3.ZERO and point_b == Vector3.ZERO:
		return
	
	start_point = point_a
	end_point = point_b
	var distance: float = start_point.distance_to(end_point)
	
	for i in range(segment_count):
		var t: float = float(i + 0.5) / float(segment_count)
		var pos: Vector3 = start_point.lerp(end_point, t)
		
		# Провисание (парабола)
		var sag_amount: float = 0.0
		if distance < wire_length and distance > 0.01:
			var sag: float = 0.08 * (1.0 - distance / wire_length)
			sag_amount = sag * 4.0 * t * (1.0 - t)
		pos.y -= sag_amount
		
		segments[i].global_position = pos
		
		# Ориентация сегмента
		if i < segment_count - 1:
			var next_t: float = float(i + 1.5) / float(segment_count)
			var next_pos: Vector3 = start_point.lerp(end_point, next_t)
			if distance < wire_length and distance > 0.01:
				var sag: float = 0.08 * (1.0 - distance / wire_length)
				next_pos.y -= sag * 4.0 * next_t * (1.0 - next_t)
			var dir := (next_pos - pos).normalized()
			if dir.length() > 0.01:
				segments[i].look_at(pos + dir, Vector3.UP)

func interact() -> void:
	"""Взаимодействие — отключение"""
	if is_connected:
		disconnect_wire()

func get_electrical_nodes() -> Array:
	"""Получение электрических узлов провода"""
	return [start_electrical_node, end_electrical_node]

func get_current() -> float:
	"""Получение тока через провод"""
	var sim := _get_simulation()
	if sim and electrical_connection_id >= 0:
		return sim.measure_current_through(electrical_connection_id)
	return 0.0

func get_save_data() -> Dictionary:
	return {
		"is_connected": is_connected,
		"color": wire_color,
		"start_terminal_path": str(start_terminal.get_path()) if start_terminal else "",
		"end_terminal_path": str(end_terminal.get_path()) if end_terminal else "",
	}
