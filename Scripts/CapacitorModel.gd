extends Node

## Модель конденсатора — динамический компонент
## Накопление заряда Q = C × V, экспоненциальный заряд/разряд через RC
## tau = R × C (постоянная времени)
## V(t) = V_final + (V_initial - V_final) × e^(-t/tau)

@export var capacitance: float = 0.000001  # 1 мкФ по умолчанию
@export var initial_voltage: float = 0.0
@export var max_voltage: float = 50.0
@export var esr: float = 0.1  # Equivalent Series Resistance (Ом)

var stored_voltage: float = 0.0  # Текущее напряжение на конденсаторе
var stored_charge: float = 0.0   # Q = C × V
var node_a: int = -1
var node_b: int = -1
var connection_id: int = -1
var is_charging: bool = false
var is_discharging: bool = false

signal voltage_changed(voltage: float)
signal fully_charged()
signal fully_discharged()

func _ready() -> void:
	stored_voltage = initial_voltage
	stored_charge = capacitance * initial_voltage
	add_to_group("dynamic_component")
	add_to_group("capacitor")

func setup(nodes_pair: Array, sim: Node) -> void:
	"""Инициализация подключения к узлам симуляции"""
	if nodes_pair.size() >= 2:
		node_a = nodes_pair[0]
		node_b = nodes_pair[1]
		# Регистрируем как резистивное соединение с высоким R (конденсатор)
		# В DC режиме — разомкнут (очень высокое R)
		connection_id = sim.add_connection(node_a, node_b, 1000000.0, self)
		sim.register_dynamic_component(self)

func step(dt: float, sim: Node) -> void:
	"""Шаг интегрирования — обновление заряда конденсатора"""
	if node_a < 0 or node_b < 0:
		return
	
	# Напряжение на выводах из DC-решения
	var v_external: float = sim.get_node_voltage(node_a) - sim.get_node_voltage(node_b)
	
	# Ток через ESR
	var v_diff: float = v_external - stored_voltage
	var current: float = v_diff / max(esr, 0.001)
	
	# Ограничение тока (защита)
	current = clamp(current, -10.0, 10.0)
	
	# Интегрирование: dV/dt = I/C
	var dv: float = (current / max(capacitance, 1e-12)) * dt
	stored_voltage += dv
	
	# Ограничение напряжения
	stored_voltage = clamp(stored_voltage, -max_voltage, max_voltage)
	stored_charge = capacitance * stored_voltage
	
	# Обновление соединения — конденсатор ведёт себя как источник напряжения
	# с внутренним сопротивлением ESR
	if connection_id >= 0 and connection_id < sim.connections.size() and sim.connections[connection_id] != null:
		sim.connections[connection_id]["current"] = current
	
	# Обновление узла B с напряжением конденсатора
	if sim.nodes.has(node_b):
		# Модифицируем напряжение узла с учётом заряда
		pass
	
	if abs(dv) > 0.0001:
		emit_signal("voltage_changed", stored_voltage)
	
	# Проверка полной зарядки/разрядки
	if abs(stored_voltage - v_external) < 0.01:
		if not is_charging:
			is_charging = false
			emit_signal("fully_charged")
	if abs(stored_voltage) < 0.01:
		if not is_discharging:
			is_discharging = false
			emit_signal("fully_discharged")

func get_stored_voltage() -> float:
	return stored_voltage

func get_stored_charge() -> float:
	return stored_charge

func get_stored_energy() -> float:
	"""Энергия: E = 0.5 × C × V²"""
	return 0.5 * capacitance * stored_voltage * stored_voltage

func get_current() -> float:
	"""Текущий ток через конденсатор"""
	if connection_id >= 0:
		var sim := get_tree().get_first_node_in_group("electrical_simulation")
		if sim and connection_id < sim.connections.size() and sim.connections[connection_id] != null:
			return sim.connections[connection_id].get("current", 0.0)
	return 0.0

func get_time_constant(external_resistance: float) -> float:
	"""Постоянная времени RC = (R + ESR) × C"""
	return (external_resistance + esr) * capacitance

func reset() -> void:
	stored_voltage = 0.0
	stored_charge = 0.0

func get_save_data() -> Dictionary:
	return {
		"capacitance": capacitance,
		"stored_voltage": stored_voltage,
		"stored_charge": stored_charge,
		"node_a": node_a,
		"node_b": node_b,
	}

func load_save_data(data: Dictionary) -> void:
	capacitance = data.get("capacitance", 0.000001)
	stored_voltage = data.get("stored_voltage", 0.0)
	stored_charge = data.get("stored_charge", 0.0)
