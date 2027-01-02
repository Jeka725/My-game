extends Node

## Модель диода — динамический компонент
## Упрощённая модель Шокли: I = Is × (e^(Vd/nVt) - 1)
## В прямом направлении: проводимость при V > V_threshold
## В обратном направлении: очень высокое сопротивление

enum DiodeType { STANDARD, SCHOTTKY, ZENER, LED_RED, LED_GREEN, LED_BLUE, LED_YELLOW, LED_WHITE }

@export var diode_type: int = DiodeType.STANDARD
@export var forward_voltage: float = 0.7  # Пороговое напряжение
@export var max_forward_current: float = 1.0  # Макс прямой ток
@export var reverse_breakdown_voltage: float = -50.0  # Напряжение пробоя
@export var dynamic_resistance: float = 1.0  # Динамическое сопротивление в прямом направлении

var is_forward_biased: bool = false
var current: float = 0.0
var voltage_drop: float = 0.0
var node_a: int = -1  # Анод
var node_b: int = -1  # Катод
var connection_id: int = -1

# Для LED
var brightness: float = 0.0  # 0.0 - 1.0
var visual_node: Node3D = null

signal conduction_changed(is_forward: bool)
signal breakdown()

func _ready() -> void:
	_setup_diode_params()
	add_to_group("dynamic_component")
	add_to_group("diode")
	if diode_type >= DiodeType.LED_RED:
		add_to_group("led")

func _setup_diode_params() -> void:
	"""Настройка параметров по типу диода"""
	match diode_type:
		DiodeType.STANDARD:
			forward_voltage = 0.7
			max_forward_current = 1.0
			reverse_breakdown_voltage = -50.0
		DiodeType.SCHOTTKY:
			forward_voltage = 0.2
			max_forward_current = 3.0
			reverse_breakdown_voltage = -30.0
		DiodeType.ZENER:
			forward_voltage = 0.7
			max_forward_current = 0.2
			reverse_breakdown_voltage = -5.1  # Стабилитрон 5.1В
		DiodeType.LED_RED:
			forward_voltage = 1.8
			max_forward_current = 0.02
		DiodeType.LED_GREEN:
			forward_voltage = 2.1
			max_forward_current = 0.02
		DiodeType.LED_BLUE:
			forward_voltage = 3.0
			max_forward_current = 0.02
		DiodeType.LED_YELLOW:
			forward_voltage = 2.0
			max_forward_current = 0.02
		DiodeType.LED_WHITE:
			forward_voltage = 3.3
			max_forward_current = 0.02

func setup(nodes_pair: Array, sim: Node) -> void:
	"""Инициализация: node_a = анод (+), node_b = катод (-)"""
	if nodes_pair.size() >= 2:
		node_a = nodes_pair[0]
		node_b = nodes_pair[1]
		# Начальное высокое сопротивление (диод заперт)
		connection_id = sim.add_connection(node_a, node_b, 1000000.0, self)
		sim.register_dynamic_component(self)

func step(dt: float, sim: Node) -> void:
	"""Шаг — обновление состояния диода"""
	if node_a < 0 or node_b < 0:
		return
	
	# Напряжение на диоде (анод - катод)
	var v_diode: float = sim.get_node_voltage(node_a) - sim.get_node_voltage(node_b)
	
	var prev_forward := is_forward_biased
	var new_resistance: float
	
	if v_diode > forward_voltage:
		# Прямое направление — проводимость
		is_forward_biased = true
		voltage_drop = forward_voltage
		# Ток ограничен динамическим сопротивлением
		var excess_voltage: float = v_diode - forward_voltage
		current = excess_voltage / max(dynamic_resistance, 0.001)
		current = min(current, max_forward_current)
		new_resistance = max(dynamic_resistance, 0.01)
		
		# LED яркость
		if diode_type >= DiodeType.LED_RED:
			brightness = clamp(current / max_forward_current, 0.0, 1.0)
			_update_led_visual()
	else:
		# Обратное направление
		is_forward_biased = false
		current = 0.0
		voltage_drop = v_diode
		new_resistance = 1000000.0  # Очень высокое R
		
		# Проверка пробоя
		if v_diode < reverse_breakdown_voltage:
			emit_signal("breakdown")
			# В пробое — проводимость (для стабилитронов)
			if diode_type == DiodeType.ZENER:
				new_resistance = 10.0  # Стабилитрон стабилизирует
				current = abs(v_diode - reverse_breakdown_voltage) / 10.0
				is_forward_biased = true
		else:
			brightness = 0.0
			if diode_type >= DiodeType.LED_RED:
				_update_led_visual()
	
	# Обновление сопротивления в соединении
	if connection_id >= 0 and connection_id < sim.connections.size() and sim.connections[connection_id] != null:
		sim.connections[connection_id]["resistance"] = new_resistance
		sim.connections[connection_id]["current"] = current
	
	if prev_forward != is_forward_biased:
		emit_signal("conduction_changed", is_forward_biased)
	
	# Запрос пересчёта
	sim.needs_recalc = true

func _update_led_visual() -> void:
	"""Обновление визуального свечения LED"""
	# Визуальное обновление будет выполнено через родительский узел
	pass

func get_led_color() -> Color:
	"""Получение цвета LED"""
	match diode_type:
		DiodeType.LED_RED: return Color(1.0, 0.1, 0.1)
		DiodeType.LED_GREEN: return Color(0.1, 0.9, 0.1)
		DiodeType.LED_BLUE: return Color(0.1, 0.3, 1.0)
		DiodeType.LED_YELLOW: return Color(1.0, 0.9, 0.1)
		DiodeType.LED_WHITE: return Color(0.95, 0.95, 0.9)
		_: return Color(0.5, 0.5, 0.5)

func get_current() -> float:
	return current

func get_voltage_drop() -> float:
	return voltage_drop

func get_brightness() -> float:
	return brightness

func is_conducting() -> bool:
	return is_forward_biased

func get_save_data() -> Dictionary:
	return {
		"diode_type": diode_type,
		"node_a": node_a,
		"node_b": node_b,
		"current": current,
		"voltage_drop": voltage_drop,
		"is_forward_biased": is_forward_biased,
	}

func load_save_data(data: Dictionary) -> void:
	diode_type = data.get("diode_type", DiodeType.STANDARD)
	current = data.get("current", 0.0)
	voltage_drop = data.get("voltage_drop", 0.0)
	is_forward_biased = data.get("is_forward_biased", false)
	_setup_diode_params()
