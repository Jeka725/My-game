extends Node

## Модель трансформатора — динамический компонент
## Две обмотки с магнитной связью
## V_secondary = V_primary × (N_secondary / N_primary)
## Упрощённая модель: без учёта намагничивания, только идеальный трансформатор + потери

@export var primary_turns: int = 100
@export var secondary_turns: int = 50
@export var primary_resistance: float = 10.0   # Ом (сопротивление обмотки)
@export var secondary_resistance: float = 5.0  # Ом
@export var coupling_coefficient: float = 0.95  # 0-1 (1 = идеальная связь)
@export var max_power: float = 50.0  # Вт

# Узлы симуляции
var primary_node_a: int = -1  # Вход +
var primary_node_b: int = -1  # Вход -
var secondary_node_a: int = -1  # Выход +
var secondary_node_b: int = -1  # Выход -

var primary_conn_id: int = -1
var secondary_conn_id: int = -1

# Текущие значения
var primary_voltage: float = 0.0
var secondary_voltage: float = 0.0
var primary_current: float = 0.0
var secondary_current: float = 0.0
var efficiency: float = 0.95
var is_overloaded: bool = false

signal output_voltage_changed(voltage: float)
signal overload_detected()

func _ready() -> void:
	add_to_group("dynamic_component")
	add_to_group("transformer")

func setup(primary_nodes: Array, secondary_nodes: Array, sim: Node) -> void:
	"""Инициализация: подключение обеих обмоток к узлам"""
	if primary_nodes.size() >= 2:
		primary_node_a = primary_nodes[0]
		primary_node_b = primary_nodes[1]
		primary_conn_id = sim.add_connection(primary_node_a, primary_node_b, primary_resistance, self)
	
	if secondary_nodes.size() >= 2:
		secondary_node_a = secondary_nodes[0]
		secondary_node_b = secondary_nodes[1]
		secondary_conn_id = sim.add_connection(secondary_node_a, secondary_node_b, secondary_resistance, self)
	
	sim.register_dynamic_component(self)

func step(dt: float, sim: Node) -> void:
	"""Шаг — передача энергии через трансформатор"""
	if primary_node_a < 0 or secondary_node_a < 0:
		return
	
	# Напряжение на первичной обмотке
	primary_voltage = sim.get_node_voltage(primary_node_a) - sim.get_node_voltage(primary_node_b)
	
	# Коэффициент трансформации
	var turns_ratio: float = float(secondary_turns) / float(primary_turns)
	
	# Идеальное выходное напряжение (без потерь)
	var ideal_secondary_v: float = primary_voltage * turns_ratio
	
	# Реальное выходное с учётом связи и потерь
	secondary_voltage = ideal_secondary_v * coupling_coefficient * efficiency
	
	# Ток первичной (если есть нагрузка)
	if primary_resistance > 0.001:
		primary_current = primary_voltage / primary_resistance
	else:
		primary_current = 0.0
	
	# Ток вторичной (зависит от нагрузки)
	if secondary_node_a >= 0 and secondary_node_b >= 0:
		var load_voltage: float = sim.get_node_voltage(secondary_node_a) - sim.get_node_voltage(secondary_node_b)
		if secondary_resistance > 0.001:
			secondary_current = (secondary_voltage - load_voltage) / secondary_resistance
		else:
			secondary_current = 0.0
	else:
		secondary_current = 0.0
	
	# Проверка перегрузки
	var output_power: float = abs(secondary_voltage * secondary_current)
	if output_power > max_power:
		if not is_overloaded:
			is_overloaded = true
			emit_signal("overload_detected")
		# Ограничение тока при перегрузке
		secondary_current = max_power / max(abs(secondary_voltage), 0.001)
		secondary_voltage = secondary_voltage * (max_power / max(output_power, 0.001))
	else:
		is_overloaded = false
	
	# Обновление соединений в симуляции
	_update_connections(sim)
	
	emit_signal("output_voltage_changed", secondary_voltage)

func _update_connections(sim: Node) -> void:
	"""Обновление параметров соединений"""
	# Первичная обмотка
	if primary_conn_id >= 0 and primary_conn_id < sim.connections.size() and sim.connections[primary_conn_id] != null:
		sim.connections[primary_conn_id]["current"] = primary_current
	
	# Вторичная — ведёт себя как источник напряжения с внутренним R
	if secondary_conn_id >= 0 and secondary_conn_id < sim.connections.size() and sim.connections[secondary_conn_id] != null:
		sim.connections[secondary_conn_id]["current"] = secondary_current

func get_turns_ratio() -> float:
	return float(secondary_turns) / float(primary_turns)

func get_primary_voltage() -> float:
	return primary_voltage

func get_secondary_voltage() -> float:
	return secondary_voltage

func get_primary_current() -> float:
	return primary_current

func get_secondary_current() -> float:
	return secondary_current

func get_output_power() -> float:
	return abs(secondary_voltage * secondary_current)

func get_input_power() -> float:
	return abs(primary_voltage * primary_current)

func get_efficiency() -> float:
	var p_in := get_input_power()
	var p_out := get_output_power()
	if p_in > 0.001:
		return p_out / p_in
	return 0.0

func get_save_data() -> Dictionary:
	return {
		"primary_turns": primary_turns,
		"secondary_turns": secondary_turns,
		"primary_resistance": primary_resistance,
		"secondary_resistance": secondary_resistance,
		"coupling_coefficient": coupling_coefficient,
		"primary_voltage": primary_voltage,
		"secondary_voltage": secondary_voltage,
	}

func load_save_data(data: Dictionary) -> void:
	primary_turns = data.get("primary_turns", 100)
	secondary_turns = data.get("secondary_turns", 50)
	primary_resistance = data.get("primary_resistance", 10.0)
	secondary_resistance = data.get("secondary_resistance", 5.0)
	coupling_coefficient = data.get("coupling_coefficient", 0.95)
