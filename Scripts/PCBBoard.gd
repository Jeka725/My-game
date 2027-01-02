extends Node3D

## Печатная плата (PCB) — система для создания и использования готовых плат
## Контактные площадки, медные дорожки, монтажные отверстия
## Демонстрационные платы: LED-мигалка, стабилизатор, усилитель

enum PCBType { CUSTOM, LED_BLINKER, VOLTAGE_REGULATOR, AMPLIFIER }

@export var pcb_type: int = PCBType.CUSTOM
@export var board_width: float = 0.05
@export var board_height: float = 0.04

# Контактные площадки
# Ключ: Vector2i(pad_x, pad_y), значение: {node_id, label, is_power}
var pads: Dictionary = {}

# Медные дорожки
# Массив: {from: Vector2i, to: Vector2i, width: float, node_id: int}
var traces: Array = []

# Электрические узлы для каждой площадки
var pad_nodes: Dictionary = {}

# Визуальные элементы
var board_mesh: MeshInstance3D = null
var trace_meshes: Array = []
var pad_meshes: Array = []

var sim: Node = null
var is_initialized: bool = false

signal pad_connected(pad_id: Vector2i, node_id: int)
signal trace_completed(from: Vector2i, to: Vector2i)

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("pcb_board")
	
	sim = get_tree().get_first_node_in_group("electrical_simulation")
	
	_build_board()
	_setup_pcb_type()
	
	is_initialized = true

func _build_board() -> void:
	"""Создание тела печатной платы"""
	board_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(board_width, 0.0016, board_height)  # 1.6мм толщина
	board_mesh.mesh = box
	
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.4, 0.1)  # Зелёный текстолит
	mat.roughness = 0.6
	board_mesh.set_surface_override_material(0, mat)
	board_mesh.position = Vector3(0, 0.0008, 0)
	add_child(board_mesh)

func _setup_pcb_type() -> void:
	match pcb_type:
		PCBType.LED_BLINKER:
			_setup_led_blinker()
		PCBType.VOLTAGE_REGULATOR:
			_setup_voltage_regulator()
		PCBType.AMPLIFIER:
			_setup_amplifier()
		_:
			_setup_custom()

func _setup_led_blinker() -> void:
	"""Демонстрационная плата: LED-мигалка на 555 таймере"""
	# Контактные площадки для питания
	_add_pad(Vector2i(0, 0), "VCC", true)
	_add_pad(Vector2i(0, 3), "GND", true)
	
	# Площадки для компонентов
	_add_pad(Vector2i(1, 0), "R1_A")
	_add_pad(Vector2i(1, 1), "R1_B")
	_add_pad(Vector2i(2, 0), "C1_A")
	_add_pad(Vector2i(2, 1), "C1_B")
	_add_pad(Vector2i(3, 0), "LED_A")
	_add_pad(Vector2i(3, 1), "LED_K")
	_add_pad(Vector2i(4, 0), "IC_1")
	_add_pad(Vector2i(4, 1), "IC_2")
	_add_pad(Vector2i(4, 2), "IC_3")
	_add_pad(Vector2i(4, 3), "IC_4")
	
	# Дорожки
	_add_trace(Vector2i(0, 0), Vector2i(1, 0), 0.001)  # VCC -> R1
	_add_trace(Vector2i(1, 1), Vector2i(4, 0), 0.0008)  # R1 -> IC
	_add_trace(Vector2i(2, 0), Vector2i(4, 1), 0.0008)  # C1 -> IC
	_add_trace(Vector2i(3, 0), Vector2i(4, 2), 0.0008)  # LED -> IC
	_add_trace(Vector2i(0, 3), Vector2i(2, 1), 0.001)   # GND -> C1
	_add_trace(Vector2i(3, 1), Vector2i(0, 3), 0.001)   # LED_K -> GND
	
	print("[PCB] LED-мигалка: %d площадок, %d дорожек" % [pads.size(), traces.size()])

func _setup_voltage_regulator() -> void:
	"""Демонстрационная плата: стабилизатор 7805"""
	_add_pad(Vector2i(0, 0), "VIN", true)
	_add_pad(Vector2i(0, 2), "GND", true)
	_add_pad(Vector2i(0, 4), "VOUT", true)
	_add_pad(Vector2i(1, 0), "Cin_A")
	_add_pad(Vector2i(1, 1), "Cin_B")
	_add_pad(Vector2i(2, 0), "7805_IN")
	_add_pad(Vector2i(2, 1), "7805_GND")
	_add_pad(Vector2i(2, 2), "7805_OUT")
	_add_pad(Vector2i(3, 0), "Cout_A")
	_add_pad(Vector2i(3, 1), "Cout_B")
	
	_add_trace(Vector2i(0, 0), Vector2i(1, 0), 0.001)
	_add_trace(Vector2i(1, 1), Vector2i(0, 2), 0.001)
	_add_trace(Vector2i(1, 0), Vector2i(2, 0), 0.001)
	_add_trace(Vector2i(0, 2), Vector2i(2, 1), 0.001)
	_add_trace(Vector2i(2, 2), Vector2i(3, 0), 0.001)
	_add_trace(Vector2i(3, 1), Vector2i(0, 2), 0.001)
	_add_trace(Vector2i(3, 0), Vector2i(0, 4), 0.001)
	
	print("[PCB] Стабилизатор 7805: %d площадок, %d дорожек" % [pads.size(), traces.size()])

func _setup_amplifier() -> void:
	"""Демонстрационная плата: простой усилитель"""
	_add_pad(Vector2i(0, 0), "VCC", true)
	_add_pad(Vector2i(0, 4), "GND", true)
	_add_pad(Vector2i(1, 0), "IN")
	_add_pad(Vector2i(2, 0), "R1_A")
	_add_pad(Vector2i(2, 2), "R1_B")
	_add_pad(Vector2i(3, 0), "Q1_B")
	_add_pad(Vector2i(3, 1), "Q1_C")
	_add_pad(Vector2i(3, 2), "Q1_E")
	_add_pad(Vector2i(4, 0), "OUT")
	
	_add_trace(Vector2i(0, 0), Vector2i(2, 0), 0.001)
	_add_trace(Vector2i(2, 2), Vector2i(3, 1), 0.0008)
	_add_trace(Vector2i(3, 0), Vector2i(1, 0), 0.0008)
	_add_trace(Vector2i(3, 2), Vector2i(0, 4), 0.001)
	_add_trace(Vector2i(3, 1), Vector2i(4, 0), 0.0008)
	
	print("[PCB] Усилитель: %d площадок, %d дорожек" % [pads.size(), traces.size()])

func _setup_custom() -> void:
	"""Пустая плата для пользовательских проектов"""
	# Сетка площадок 4×6
	for x in range(4):
		for y in range(6):
			_add_pad(Vector2i(x, y), "P%d_%d" % [x, y])

func _add_pad(pos: Vector2i, label: String, is_power: bool = false) -> void:
	"""Добавление контактной площадки"""
	var node_id := -1
	if sim:
		node_id = sim.create_node()
	
	pads[pos] = {"node_id": node_id, "label": label, "is_power": is_power}
	pad_nodes[pos] = node_id
	
	# Визуальная площадка
	var pad := MeshInstance3D.new()
	var pad_cyl := CylinderMesh.new()
	pad_cyl.top_radius = 0.002
	pad_cyl.bottom_radius = 0.002
	pad_cyl.height = 0.001
	pad.mesh = pad_cyl
	
	var pad_mat := StandardMaterial3D.new()
	if is_power:
		pad_mat.albedo_color = Color(0.8, 0.6, 0.1)  # Золотистая для питания
	else:
		pad_mat.albedo_color = Color(0.72, 0.45, 0.2)  # Медь
	pad_mat.metallic = 0.7
	pad.set_surface_override_material(0, pad_mat)
	
	var padding := 0.008
	var start_x := -board_width * 0.5 + padding
	var start_z := -board_height * 0.5 + padding
	var step_x := (board_width - 2 * padding) / 5.0
	var step_z := (board_height - 2 * padding) / 5.0
	
	pad.position = Vector3(
		start_x + pos.x * step_x,
		0.002,
		start_z + pos.y * step_z
	)
	add_child(pad)
	pad_meshes.append(pad)
	
	# Маркировка
	var label_mesh := Label3D.new()
	label_mesh.text = label
	label_mesh.font_size = 4
	label_mesh.pixel_size = 0.0002
	label_mesh.position = Vector3(pad.position.x, 0.003, pad.position.z + 0.003)
	add_child(label_mesh)

func _add_trace(from: Vector2i, to: Vector2i, width: float) -> void:
	"""Добавление медной дорожки"""
	if not sim:
		return
	
	# Соединяем площадки электрически
	var node_from: int = pad_nodes.get(from, -1)
	var node_to: int = pad_nodes.get(to, -1)
	
	if node_from >= 0 and node_to >= 0:
		sim.merge_nodes(node_to, node_from)
	
	traces.append({"from": from, "to": to, "width": width, "node_id": node_from})
	
	# Визуальная дорожка
	var trace := _create_trace_mesh(from, to, width)
	if trace:
		add_child(trace)
		trace_meshes.append(trace)

func _create_trace_mesh(from: Vector2i, to: Vector2i, width: float) -> MeshInstance3D:
	"""Создание визуального меша дорожки"""
	var padding := 0.008
	var start_x := -board_width * 0.5 + padding
	var start_z := -board_height * 0.5 + padding
	var step_x := (board_width - 2 * padding) / 5.0
	var step_z := (board_height - 2 * padding) / 5.0
	
	var from_pos := Vector3(start_x + from.x * step_x, 0.0018, start_z + from.y * step_z)
	var to_pos := Vector3(start_x + to.x * step_x, 0.0018, start_z + to.y * step_z)
	
	var direction := to_pos - from_pos
	var length := direction.length()
	if length < 0.0001:
		return null
	
	var trace := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, 0.0005, length)
	trace.mesh = box
	
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.45, 0.2)
	mat.metallic = 0.6
	mat.roughness = 0.3
	trace.set_surface_override_material(0, mat)
	
	# Позиция и поворот
	trace.position = (from_pos + to_pos) * 0.5
	if abs(direction.x) > abs(direction.z):
		trace.rotation_degrees = Vector3(0, 90, 0)
	else:
		trace.rotation_degrees = Vector3(0, 0, 0)
	
	return trace

# === API ===

func get_pad_node(pos: Vector2i) -> int:
	return pad_nodes.get(pos, -1)

func get_pad_label(pos: Vector2i) -> String:
	if pads.has(pos):
		return pads[pos]["label"]
	return ""

func get_all_pads() -> Dictionary:
	return pads

func get_all_traces() -> Array:
	return traces

func verify_integrity() -> Dictionary:
	"""Проверка электрической целостности платы"""
	var issues: Array = []
	
	# Проверка что все дорожки соединяют существующие площадки
	for trace in traces:
		var t_dict: Dictionary = trace
		var from: Vector2i = t_dict["from"]
		var to: Vector2i = t_dict["to"]
		if not pads.has(from):
			issues.append("Дорожка ведёт из несуществующей площадки %s" % str(from))
		if not pads.has(to):
			issues.append("Дорожка ведёт в несуществующую площадку %s" % str(to))
		
		# Проверка что узлы смержены
		var n_from: int = pad_nodes.get(from, -1)
		var n_to: int = pad_nodes.get(to, -1)
		if n_from != n_to and n_from >= 0 and n_to >= 0:
			issues.append("Дорожка %s->%s не соединена электрически" % [str(from), str(to)])
	
	return {
		"valid": issues.is_empty(),
		"issues": issues,
		"pad_count": pads.size(),
		"trace_count": traces.size(),
	}

func interact() -> void:
	var result := verify_integrity()
	if result["valid"]:
		print("[PCB] ✓ Плата исправна: %d площадок, %d дорожек" % [
			result["pad_count"], result["trace_count"]
		])
	else:
		print("[PCB] ⚠ Обнаружены проблемы:")
		for issue in result["issues"]:
			print("  - ", issue)

func get_save_data() -> Dictionary:
	return {
		"pcb_type": pcb_type,
		"position": {"x": global_position.x, "y": global_position.y, "z": global_position.z},
		"rotation": {"x": global_rotation.x, "y": global_rotation.y, "z": global_rotation.z},
	}

func load_save_data(data: Dictionary) -> void:
	if data.has("position"):
		var p = data["position"]
		global_position = Vector3(p["x"], p["y"], p["z"])
	if data.has("rotation"):
		var r = data["rotation"]
		global_rotation = Vector3(r["x"], r["y"], r["z"])
