extends Node

## Модель катушки индуктивности — динамический компонент
## V = L × dI/dt, энергия E = 0.5 × L × I²
## tau = L/R (постоянная времени RL)
## I(t) = I_final + (I_initial - I_final) × e^(-t/tau)

@export var inductance: float = 0.001  # 1 мГн по умолчанию
@export var dc_resistance: float = 1.0  # Сопротивление провода (Ом)
@export var max_current: float = 5.0
@export var initial_current: float = 0.0

var stored_current: float = 0.0  # Текущий ток через катушку
var stored_energy: float = 0.0   # Магнитная энергия
var node_a: int = -1
var node_b: int = -1
var connection_id: int = -1

signal current_changed(current: float)
signal saturated()

func _ready() -> void:
	stored_current = initial_current
	add_to_group("dynamic_component")
	add_to_group("inductor")

func setup(nodes_pair: Array, sim: Node) -> void:
	"""Инициализация подключения"""
	if nodes_pair.size() >= 2:
		node_a = nodes_pair[0]
		node_b = nodes_pair[1]
		# Катушка в DC — как резистор с сопротивлением провода
		connection_id = sim.add_connection(node_a, node_b, dc_resistance, self)
		sim.register_dynamic_component(self)

func step(dt: float, sim: Node) -> void:
	"""Шаг интегрирования — обновление тока через катушку"""
	if node_a < 0 or node_b < 0:
		return
	
	# Напряжение на катушке из DC-решения
	var v_coil: float = sim.get_node_voltage(node_a) - sim.get_node_voltage(node_b)
	
	# dI/dt = V/L
	var di: float = (v_coil / max(inductance, 1e-9)) * dt
	stored_current += di
	
	# Ограничение тока
	var prev_current := stored_current
	stored_current = clamp(stored_current, -max_current, max_current)
	
	# Насыщение
	if abs(stored_current) >= max_current and abs(prev_current) < max_current:
		emit_signal("saturated")
	
	# Энергия
	stored_energy = 0.5 * inductance * stored_current * stored_current
	
	# Обновление тока в соединении
	if connection_id >= 0 and connection_id < sim.connections.size() and sim.connections[connection_id] != null:
		sim.connections[connection_id]["current"] = stored_current
	
	if abs(di) > 0.00001:
		emit_signal("current_changed", stored_current)
	
	# Запрос пересчёта DC при изменении тока
	sim.needs_recalc = true

func get_stored_current() -> float:
	return stored_current

func get_stored_energy() -> float:
	return stored_energy

func get_time_constant(external_resistance: float) -> float:
	"""Постоянная времени RL = L / (R + dc_resistance)"""
	var total_r: float = external_resistance + dc_resistance
	if total_r < 0.0001:
		return INF
	return inductance / total_r

func reset() -> void:
	stored_current = 0.0
	stored_energy = 0.0

func get_save_data() -> Dictionary:
	return {
		"inductance": inductance,
		"dc_resistance": dc_resistance,
		"stored_current": stored_current,
		"node_a": node_a,
		"node_b": node_b,
	}

func load_save_data(data: Dictionary) -> void:
	inductance = data.get("inductance", 0.001)
	dc_resistance = data.get("dc_resistance", 1.0)
	stored_current = data.get("stored_current", 0.0)
	stored_energy = 0.5 * inductance * stored_current * stored_current
