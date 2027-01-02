extends Node3D

## Электрический терминал — точка подключения на устройстве
## Размещается на блоке питания, осциллографе, тестовой плате и т.д.
## Провода подключаются к терминалам

@export var terminal_name: String = "Terminal"
@export var terminal_type: String = "generic"  # power_plus, power_minus, signal, ground
@export var max_voltage: float = 50.0
@export var max_current: float = 2.0

var electrical_node_id: int = -1
var is_connected: bool = false
var connected_wire: Node3D = null
var parent_device: Node3D = null

# Визуальный индикатор подключения
var indicator_mesh: MeshInstance3D = null
var indicator_material: StandardMaterial3D = null

signal wire_connected(wire: Node3D, terminal: Node3D)
signal wire_disconnected(wire: Node3D, terminal: Node3D)

func _ready() -> void:
	add_to_group("terminal")
	add_to_group("connector")
	
	# Визуальный индикатор — маленькая сфера
	indicator_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.008
	sphere.height = 0.016
	indicator_mesh.mesh = sphere
	
	indicator_material = StandardMaterial3D.new()
	indicator_material.albedo_color = Color(0.5, 0.5, 0.55)
	indicator_material.metallic = 0.7
	indicator_material.roughness = 0.2
	indicator_mesh.set_surface_override_material(0, indicator_material)
	add_child(indicator_mesh)
	
	# Поиск устройства-родителя
	parent_device = get_parent()
	
	# Регистрация в электрической симуляции
	_register_in_simulation()

func _register_in_simulation() -> void:
	"""Регистрация терминала в электрической симуляции"""
	var sim := _get_simulation()
	if sim:
		electrical_node_id = sim.create_node()
		
		# Если это земля — помечаем
		if terminal_type == "ground" or terminal_type == "power_minus":
			sim.set_node_ground(electrical_node_id, true)

func _get_simulation() -> Node:
	"""Поиск ElectricalSimulation в сцене"""
	return get_tree().get_first_node_in_group("electrical_simulation")

func connect_wire(wire: Node3D) -> bool:
	"""Подключение провода к терминалу"""
	if is_connected:
		print("[Terminal] ", terminal_name, " уже занят")
		return false
	
	is_connected = true
	connected_wire = wire
	
	# Обновление индикатора
	if indicator_material:
		indicator_material.albedo_color = Color(0.0, 0.8, 0.0)
		indicator_material.emission_enabled = true
		indicator_material.emission = Color(0.0, 0.4, 0.0)
		indicator_material.emission_energy_multiplier = 1.0
	
	# Подключение в электрической симуляции
	var sim := _get_simulation()
	if sim and wire.has_method("get_electrical_nodes"):
		var wire_nodes: Array = wire.get_electrical_nodes()
		if wire_nodes.size() >= 1:
			# Определяем какой конец провода подключается
			var wire_node: int = wire_nodes[0]
			if wire_nodes[0] == wire.get("end_electrical_node"):
				wire_node = wire_nodes[1] if wire_nodes.size() > 1 else wire_nodes[0]
			sim.merge_nodes(wire_node, electrical_node_id)
	
	emit_signal("wire_connected", wire, self)
	print("[Terminal] ", terminal_name, " — провод подключен")
	return true

func disconnect_wire(wire: Node3D = null) -> void:
	"""Отключение провода"""
	if not is_connected:
		return
	
	var disconnected_wire := connected_wire
	is_connected = false
	connected_wire = null
	
	# Обновление индикатора
	if indicator_material:
		indicator_material.albedo_color = Color(0.5, 0.5, 0.55)
		indicator_material.emission_enabled = false
	
	emit_signal("wire_disconnected", disconnected_wire, self)
	print("[Terminal] ", terminal_name, " — провод отключен")

func get_voltage() -> float:
	"""Получение напряжения на терминале"""
	var sim := _get_simulation()
	if sim and electrical_node_id >= 0:
		return sim.get_node_voltage(electrical_node_id)
	return 0.0

func get_current_to(other_terminal: Node3D) -> float:
	"""Получение тока между этим и другим терминалом"""
	var sim := _get_simulation()
	if sim and electrical_node_id >= 0 and other_terminal.electrical_node_id >= 0:
		# Находим соединение между узлами
		for conn in sim.connections:
			if conn == null:
				continue
			if (conn["node_a"] == electrical_node_id and conn["node_b"] == other_terminal.electrical_node_id) or \
			   (conn["node_b"] == electrical_node_id and conn["node_a"] == other_terminal.electrical_node_id):
				return conn.get("current", 0.0)
	return 0.0

func is_compatible_with(other_terminal: Node3D) -> bool:
	"""Проверка совместимости терминалов"""
	if not other_terminal:
		return false
	
	# Проверка типов
	match terminal_type:
		"power_plus":
			return other_terminal.terminal_type in ["power_minus", "signal", "generic"]
		"power_minus":
			return other_terminal.terminal_type in ["power_plus", "signal", "ground", "generic"]
		"signal":
			return other_terminal.terminal_type in ["signal", "power_plus", "power_minus", "generic"]
		"ground":
			return other_terminal.terminal_type in ["power_minus", "ground", "generic"]
		_:
			return true

func get_save_data() -> Dictionary:
	return {
		"terminal_name": terminal_name,
		"terminal_type": terminal_type,
		"electrical_node_id": electrical_node_id,
		"is_connected": is_connected,
		"connected_wire_path": str(connected_wire.get_path()) if connected_wire else "",
	}
