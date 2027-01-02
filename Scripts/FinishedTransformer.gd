extends RigidBody3D

## Готовый трансформатор — может быть размещён, испытан, сохранён
## Все характеристики рассчитываются из данных производства

# Характеристики трансформатора
@export var core_type: String = "ferrite"
@export var wire_material: String = "copper"
@export var primary_turns: int = 100
@export var secondary_turns: int = 50
@export var wire_gauge: float = 0.5
@export var input_voltage: float = 220.0

# Рассчитанные характеристики
var output_voltage: float = 0.0
var max_power: float = 0.0
var efficiency: float = 0.85
var weight: float = 0.1
var dimensions: Vector3 = Vector3(0.04, 0.03, 0.02)
var primary_resistance: float = 0.0
var secondary_resistance: float = 0.0
var max_primary_current: float = 0.0
var max_secondary_current: float = 0.0

# Визуальные элементы (создаются динамически)
var body_mesh: MeshInstance3D = null
var label: Label3D = null

# Взаимодействие
var interaction_text: String = "Трансформатор"
var is_placed_on_test: bool = false

signal transformer_placed_for_test(transformer: Node3D)
signal transformer_removed_from_test(transformer: Node3D)

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("transformer")
	add_to_group("electronic_device")
	
	# Расчёт характеристик из данных производства
	_calculate_properties()
	
	# Настройка массы
	mass = weight
	
	# Обновление визуала
	_update_visual()
	_update_label()
	
	print("[Transformer] Создан: ", core_type, " ", primary_turns, ":", secondary_turns)
	print("[Transformer] Выход: ", output_voltage, "В, Мощность: ", max_power, "Вт")

func _calculate_properties() -> void:
	"""Расчёт всех характеристик трансформатора"""
	# Напряжение
	if primary_turns > 0:
		var ratio: float = float(secondary_turns) / float(primary_turns)
		output_voltage = input_voltage * ratio
	
	# Сопротивления
	var resistivity: float = 0.0175 if wire_material == "copper" else 0.0282
	var cross_section: float = PI * pow(wire_gauge / 2.0, 2)
	var avg_turn_length: float = _get_avg_turn_length()
	
	var primary_wire_length: float = avg_turn_length * primary_turns / 1000.0
	var secondary_wire_length: float = avg_turn_length * secondary_turns / 1000.0
	
	primary_resistance = resistivity * primary_wire_length * 1000.0 / cross_section
	secondary_resistance = resistivity * secondary_wire_length * 1000.0 / cross_section
	
	# Эффективность зависит от типа сердечника
	match core_type:
		"ferrite":
			efficiency = 0.85
		"toroidal":
			efficiency = 0.92
		"e_core":
			efficiency = 0.88
	
	if wire_material == "aluminum":
		efficiency -= 0.05
	
	# Максимальная мощность
	var core_area: float = dimensions.x * dimensions.y * 10000.0
	max_power = core_area * efficiency * 1.5
	
	# Токи
	if output_voltage > 0:
		max_secondary_current = max_power / output_voltage
	if input_voltage > 0:
		max_primary_current = max_power / input_voltage
	
	# Вес
	var wire_density: float = 8.96 if wire_material == "copper" else 2.7
	var wire_volume: float = (primary_wire_length + secondary_wire_length) * cross_section / 100.0
	weight = dimensions.x * dimensions.y * dimensions.z * 7800.0 * 0.5 + wire_volume * wire_density

func _get_avg_turn_length() -> float:
	"""Средняя длина витка в зависимости от типа сердечника"""
	match core_type:
		"ferrite":
			return PI * dimensions.x * 1.5 * 100.0  # см
		"toroidal":
			return PI * (dimensions.x + dimensions.y) * 0.5 * 100.0
		"e_core":
			return (dimensions.x + dimensions.y) * 4.0 * 100.0
		_:
			return 10.0

func _update_visual() -> void:
	"""Обновление визуального представления"""
	if not body_mesh:
		return
	
	# Размер трансформатора
	var box := BoxMesh.new()
	box.size = dimensions
	body_mesh.mesh = box
	
	# Цвет зависит от типа
	var material := StandardMaterial3D.new()
	match core_type:
		"ferrite":
			material.albedo_color = Color(0.15, 0.15, 0.18)
		"toroidal":
			material.albedo_color = Color(0.2, 0.2, 0.22)
		"e_core":
			material.albedo_color = Color(0.25, 0.22, 0.2)
	body_mesh.set_surface_override_material(0, material)

func _update_label() -> void:
	"""Обновление текстовой метки"""
	if not label:
		return
	
	var v_str := "%.1f" % output_voltage
	var p_str := "%.0f" % max_power
	label.text = core_type + "\n" + str(primary_turns) + ":" + str(secondary_turns) + "\n" + v_str + "V / " + p_str + "W"
	label.font_size = 16
	label.modulate = Color(0.9, 0.9, 0.9)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED

func get_transformer_data() -> Dictionary:
	"""Полные данные трансформатора для тестирования"""
	return {
		"core_type": core_type,
		"wire_material": wire_material,
		"wire_gauge": wire_gauge,
		"primary_turns": primary_turns,
		"secondary_turns": secondary_turns,
		"input_voltage": input_voltage,
		"output_voltage": output_voltage,
		"max_power": max_power,
		"efficiency": efficiency,
		"weight": weight,
		"dimensions": {"x": dimensions.x, "y": dimensions.y, "z": dimensions.z},
		"primary_resistance": primary_resistance,
		"secondary_resistance": secondary_resistance,
		"max_primary_current": max_primary_current,
		"max_secondary_current": max_secondary_current,
		"primary_wire_length": _get_avg_turn_length() * primary_turns / 100.0,
		"secondary_wire_length": _get_avg_turn_length() * secondary_turns / 100.0,
	}

func place_for_test() -> void:
	"""Размещение на испытательной площадке"""
	is_placed_on_test = true
	emit_signal("transformer_placed_for_test", self)

func remove_from_test() -> void:
	"""Удаление с испытательной площадки"""
	is_placed_on_test = false
	emit_signal("transformer_removed_from_test", self)

func interact() -> void:
	"""Взаимодействие с трансформатором"""
	print("[Transformer] ", name, " - ", core_type, " ", primary_turns, ":", secondary_turns)
	print("  Vвых: ", output_voltage, "В, P: ", max_power, "Вт, η: ", efficiency * 100, "%")

func get_save_data() -> Dictionary:
	return {
		"core_type": core_type,
		"wire_material": wire_material,
		"primary_turns": primary_turns,
		"secondary_turns": secondary_turns,
		"wire_gauge": wire_gauge,
		"input_voltage": input_voltage,
		"output_voltage": output_voltage,
		"max_power": max_power,
		"efficiency": efficiency,
		"weight": weight,
		"position": {"x": global_position.x, "y": global_position.y, "z": global_position.z},
		"rotation": {"x": global_rotation.x, "y": global_rotation.y, "z": global_rotation.z},
	}

func load_save_data(data: Dictionary) -> void:
	core_type = data.get("core_type", "ferrite")
	wire_material = data.get("wire_material", "copper")
	primary_turns = data.get("primary_turns", 100)
	secondary_turns = data.get("secondary_turns", 50)
	wire_gauge = data.get("wire_gauge", 0.5)
	input_voltage = data.get("input_voltage", 220.0)
	_calculate_properties()
	
	if data.has("position"):
		var pos = data["position"]
		global_position = Vector3(pos["x"], pos["y"], pos["z"])
	if data.has("rotation"):
		var rot = data["rotation"]
		global_rotation = Vector3(rot["x"], rot["y"], rot["z"])
	
	_update_visual()
	_update_label()

# Статический метод для создания из данных мастерской
static func create_from_workshop_data(data: Dictionary) -> Dictionary:
	"""Создание данных трансформатора из данных мастерской"""
	return {
		"core_type": data.get("core_type", "ferrite"),
		"wire_material": data.get("wire_material", "copper"),
		"wire_gauge": data.get("wire_gauge", 0.5),
		"primary_turns": data.get("primary_turns", 100),
		"secondary_turns": data.get("secondary_turns", 50),
		"input_voltage": data.get("input_voltage", 220.0),
		"output_voltage": data.get("output_voltage", 0.0),
		"max_power": data.get("max_power", 0.0),
		"efficiency": data.get("efficiency", 0.85),
		"weight": data.get("weight", 0.1),
		"dimensions": data.get("dimensions", {"x": 0.04, "y": 0.03, "z": 0.02}),
	}
