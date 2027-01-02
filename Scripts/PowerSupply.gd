extends Node3D
class_name PowerSupply

## Интерактивный настенный лабораторный блок питания
## Управление непосредственно через 3D-модель — без больших меню
## Элементы: дисплей, регулятор напряжения, регулятор тока, кнопка, индикатор, разъёмы

# Экспортируемые параметры
@export var min_voltage: float = 0.0
@export var max_voltage: float = 30.0
@export var min_current: float = 0.0
@export var max_current: float = 5.0
@export var default_voltage: float = 5.0
@export var default_current: float = 1.0

# Состояние блока питания
var output_voltage: float = 0.0
var output_current: float = 0.0
var voltage_limit: float = 5.0
var current_limit: float = 1.0
var is_powered: bool = false
var is_output_enabled: bool = false

# UI элементы (3D) — создаются динамически
var display_label: Label3D = null
var voltage_knob: Node3D = null
var current_knob: Node3D = null
var power_button: Node3D = null
var output_button: Node3D = null
var led_indicator: MeshInstance3D = null
var positive_terminal: Node3D = null
var negative_terminal: Node3D = null

# Виртуальные кабели
var connected_cables: Array = []
var voltage_knob_rotation: float = 0.0
var current_knob_rotation: float = 0.0

# Состояние взаимодействия
var is_turning_knob: bool = false
var active_knob: Node3D = null
var interaction_distance: float = 2.0

signal voltage_changed(voltage: float)
signal current_changed(current: float)
signal power_toggled(enabled: bool)
signal output_toggled(enabled: bool)

func _ready() -> void:
	add_to_group("power_supply")
	add_to_group("interactable")
	add_to_group("device")
	
	# Начальные значения
	output_voltage = 0.0
	output_current = 0.0
	voltage_limit = default_voltage
	current_limit = default_current
	
	_update_display()
	_update_led()
	
	print("[PowerSupply] Инициализирован: ", max_voltage, "В / ", max_current, "А")

func interact() -> void:
	"""Главная точка взаимодействия"""
	# При нажатии E — включение/выключение
	toggle_power()

func toggle_power() -> void:
	is_powered = not is_powered
	
	if is_powered:
		output_voltage = voltage_limit
		print("[PowerSupply] Включен")
	else:
		output_voltage = 0.0
		output_current = 0.0
		is_output_enabled = false
		print("[PowerSupply] Выключен")
	
	_update_display()
	_update_led()
	emit_signal("power_toggled", is_powered)

func toggle_output() -> void:
	if not is_powered:
		return
	
	is_output_enabled = not is_output_enabled
	
	if is_output_enabled:
		output_voltage = voltage_limit
		print("[PowerSupply] Выход включен: ", voltage_limit, "В")
	else:
		output_voltage = 0.0
		output_current = 0.0
		print("[PowerSupply] Выход выключен")
	
	_update_display()
	_update_led()
	emit_signal("output_toggled", is_output_enabled)

func set_voltage_knob_rotation(radians: float) -> void:
	"""Поворот ручки напряжения — вызывается при перетаскивании"""
	voltage_knob_rotation = radians
	# Преобразование угла в напряжение (полный оборот ~270 градусов)
	var normalized: float = clamp(radians / (3.0 * PI / 2.0), 0.0, 1.0)
	voltage_limit = min_voltage + normalized * (max_voltage - min_voltage)
	voltage_limit = snapped(voltage_limit, 0.1)  # Шаг 0.1В
	
	if is_powered and is_output_enabled:
		output_voltage = voltage_limit
	
	# Поворот ручки
	if voltage_knob:
		voltage_knob.rotation.y = radians
	
	_update_display()
	print("[PowerSupply] Напряжение: ", voltage_limit, "В")
	emit_signal("voltage_changed", voltage_limit)

func set_current_knob_rotation(radians: float) -> void:
	"""Поворот ручки ограничения тока"""
	current_knob_rotation = radians
	var normalized: float = clamp(radians / (3.0 * PI / 2.0), 0.0, 1.0)
	current_limit = min_current + normalized * (max_current - min_current)
	current_limit = snapped(current_limit, 0.01)  # Шаг 0.01А
	
	if is_powered and is_output_enabled:
		# Ограничение тока
		output_current = min(output_current, current_limit)
	
	# Поворот ручки
	if current_knob:
		current_knob.rotation.y = radians
	
	_update_display()
	print("[PowerSupply] Ограничение тока: ", current_limit, "А")
	emit_signal("current_changed", current_limit)

func _update_display() -> void:
	if not display_label:
		return
	
	if is_powered:
		var v_str := "%5.1f" % output_voltage
		var a_str := "%5.3f" % output_current
		display_label.text = "V: " + v_str + "V\nA: " + a_str + "A"
		
		if is_output_enabled:
			display_label.modulate = Color(0.0, 1.0, 0.3)  # Зелёный
		else:
			display_label.modulate = Color(1.0, 0.8, 0.0)  # Жёлтый (ожидание)
	else:
		display_label.text = "OFF"
		display_label.modulate = Color(0.3, 0.3, 0.3)  # Тёмный

func _update_led() -> void:
	if not led_indicator:
		return
	
	var mat = led_indicator.get_surface_override_material(0)
	if not mat:
		return
	
	if is_powered:
		if is_output_enabled:
			# Зелёный — выход активен
			mat.set("albedo_color", Color(0.0, 1.0, 0.0))
		else:
			# Жёлтый — питание есть, но выход выключен
			mat.set("albedo_color", Color(1.0, 1.0, 0.0))
	else:
		# Красный — выключен
		mat.set("albedo_color", Color(0.2, 0.0, 0.0))

func connect_cable(cable: Node3D, terminal: String) -> void:
	"""Подключение кабеля к разъёму"""
	connected_cables.append({"cable": cable, "terminal": terminal})
	print("[PowerSupply] Кабель подключен к: ", terminal)

func disconnect_cable(cable: Node3D) -> void:
	"""Отключение кабеля"""
	for i in range(connected_cables.size()):
		if connected_cables[i]["cable"] == cable:
			connected_cables.remove_at(i)
			break
	print("[PowerSupply] Кабель отключен")

func get_output_voltage() -> float:
	if is_powered and is_output_enabled:
		return output_voltage
	return 0.0

func get_output_current() -> float:
	if is_powered and is_output_enabled:
		return output_current
	return 0.0

func get_current_limit() -> float:
	return current_limit

func simulate_load(load_resistance: float) -> float:
	"""Симуляция нагрузки — расчёт тока по закону Ома"""
	if not is_powered or not is_output_enabled or load_resistance <= 0:
		return 0.0
	
	var calculated_current := output_voltage / load_resistance
	
	if calculated_current > current_limit:
		# Срабатывает ограничение тока (режим CV/CC)
		output_current = current_limit
		output_voltage = current_limit * load_resistance
		return current_limit
	else:
		output_current = calculated_current
		output_voltage = output_voltage  # Режим CV
		_update_display()
		return calculated_current

func get_save_data() -> Dictionary:
	return {
		"is_powered": is_powered,
		"is_output_enabled": is_output_enabled,
		"voltage_limit": voltage_limit,
		"current_limit": current_limit,
		"output_voltage": output_voltage,
		"output_current": output_current,
		"voltage_knob_rotation": voltage_knob_rotation,
		"current_knob_rotation": current_knob_rotation,
	}

func load_save_data(data: Dictionary) -> void:
	if data.has("is_powered"):
		is_powered = data["is_powered"]
	if data.has("is_output_enabled"):
		is_output_enabled = data["is_output_enabled"]
	if data.has("voltage_limit"):
		voltage_limit = data["voltage_limit"]
	if data.has("current_limit"):
		current_limit = data["current_limit"]
	if data.has("output_voltage"):
		output_voltage = data["output_voltage"]
	if data.has("output_current"):
		output_current = data["output_current"]
	if data.has("voltage_knob_rotation"):
		set_voltage_knob_rotation(data["voltage_knob_rotation"])
	if data.has("current_knob_rotation"):
		set_current_knob_rotation(data["current_knob_rotation"])
	
	_update_display()
	_update_led()
