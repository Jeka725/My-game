extends RigidBody3D

## Электронный компонент — резистор, конденсатор, диод и т.д.
## Может храниться в контейнере, извлекаться, размещаться на плате

@export_enum("resistor", "capacitor", "diode", "transistor", "ic", "led", "wire", "connector", "pcb", "core", "coil", "transformer") var component_type: String = "resistor"
@export var component_value: String = "1kΩ"
@export var component_color: Color = Color(0.8, 0.6, 0.2)

# Электрические характеристики
@export var resistance: float = 1000.0    # Ом
@export var capacitance: float = 0.0      # Ф
@export var max_voltage: float = 50.0     # В
@export var max_current: float = 0.1      # А
@export var tolerance: float = 5.0        # %

# Состояние
var is_in_container: bool = false
var container_ref: Node = null
var is_placed_on_board: bool = false

# Электрические узлы компонента (два вывода)
var electrical_node_a: int = -1
var electrical_node_b: int = -1
var circuit_connection_id: int = -1

signal picked_up(component: Node3D)
signal placed_on_board(component: Node3D, board: Node3D)

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("component")
	add_to_group("electronic_component")
	
	# Настройка физики
	mass = _get_component_mass()
	gravity_scale = 1.0
	
	# Настройка коллизий
	contact_monitor = true
	max_contacts_reported = 3
	
	# Регистрация в электрической симуляции
	_register_in_simulation()

func _register_in_simulation() -> void:
	"""Создание электрических узлов компонента"""
	var sim := get_tree().get_first_node_in_group("electrical_simulation")
	if not sim:
		return
	
	electrical_node_a = sim.create_node()
	electrical_node_b = sim.create_node()
	
	# Добавляем компонент в цепь с его сопротивлением
	circuit_connection_id = sim.add_component_connection(
		electrical_node_a,
		electrical_node_b,
		self
	)

func _get_component_mass() -> float:
	match component_type:
		"resistor": return 0.002
		"capacitor": return 0.005
		"diode": return 0.001
		"transistor": return 0.003
		"ic": return 0.01
		"led": return 0.001
		"wire": return 0.005
		"connector": return 0.008
		"pcb": return 0.05
		"core": return 0.1
		"coil": return 0.05
		"transformer": return 0.2
		_: return 0.01

func interact() -> void:
	"""Взаимодействие при нажатии E"""
	if is_in_container:
		_pick_up_from_container()
	elif is_placed_on_board:
		_remove_from_board()
	else:
		_pick_up()

func _pick_up() -> void:
	is_in_container = false
	emit_signal("picked_up", self)

func _pick_up_from_container() -> void:
	if container_ref and container_ref.has_method("remove_component"):
		container_ref.remove_component(self)
	is_in_container = false
	container_ref = null

func _remove_from_board() -> void:
	is_placed_on_board = false
	emit_signal("picked_up", self)

func place_on_board(board: Node3D) -> void:
	is_placed_on_board = true
	emit_signal("placed_on_board", self, board)

func get_component_info() -> Dictionary:
	return {
		"type": component_type,
		"value": component_value,
		"resistance": resistance,
		"capacitance": capacitance,
		"max_voltage": max_voltage,
		"max_current": max_current,
		"tolerance": tolerance
	}

func get_voltage_across() -> float:
	"""Напряжение на компоненте"""
	var sim: Node = get_tree().get_first_node_in_group("electrical_simulation")
	if sim and electrical_node_a >= 0 and electrical_node_b >= 0:
		return float(sim.call("measure_voltage", electrical_node_a, electrical_node_b))
	return 0.0

func get_current_through() -> float:
	"""Ток через компонент"""
	var sim: Node = get_tree().get_first_node_in_group("electrical_simulation")
	if sim and circuit_connection_id >= 0:
		return float(sim.call("measure_current_through", circuit_connection_id))
	return 0.0

func is_overloaded() -> bool:
	"""Проверка перегрузки компонента"""
	var v: float = abs(get_voltage_across())
	var i: float = abs(get_current_through())
	return v > max_voltage * 1.5 or i > max_current * 1.5

func get_power_dissipation() -> float:
	"""Рассеиваемая мощность"""
	var v: float = abs(get_voltage_across())
	var i: float = abs(get_current_through())
	return v * i

func get_save_data() -> Dictionary:
	return {
		"type": component_type,
		"value": component_value,
		"position": {"x": global_position.x, "y": global_position.y, "z": global_position.z},
		"rotation": {"x": global_rotation.x, "y": global_rotation.y, "z": global_rotation.z},
		"is_in_container": is_in_container,
		"is_placed_on_board": is_placed_on_board,
		"container_path": container_ref.get_path() if container_ref else "",
		"resistance": resistance,
		"capacitance": capacitance,
		"max_voltage": max_voltage,
		"max_current": max_current,
	}

func load_save_data(data: Dictionary) -> void:
	if data.has("position"):
		var pos = data["position"]
		global_position = Vector3(pos["x"], pos["y"], pos["z"])
	if data.has("rotation"):
		var rot = data["rotation"]
		global_rotation = Vector3(rot["x"], rot["y"], rot["z"])
	if data.has("resistance"):
		resistance = data["resistance"]
	if data.has("capacitance"):
		capacitance = data["capacitance"]
	if data.has("max_voltage"):
		max_voltage = data["max_voltage"]
	if data.has("max_current"):
		max_current = data["max_current"]
