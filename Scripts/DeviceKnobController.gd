extends Node3D

## Контроллер взаимодействия с приборами
## Обработка вращения ручек, нажатия кнопок, подключения кабелей
## Работает через прямое взаимодействие с 3D-объектами

# Ссылки на приборы (находятся динамически в _ready)
var power_supply: Node3D = null
var oscilloscope: Node3D = null
var multimeter: Node3D = null

# Состояние взаимодействия
var active_device: Node3D = null
var active_knob: Node3D = null
var is_interacting: bool = false

# Настройки
@export var interaction_range: float = 3.0
@export var knob_sensitivity: float = 2.0

signal knob_turned(knob: Node3D, value: float)
signal button_pressed(device: Node3D, button_name: String)
signal cable_plugged(cable: Node3D, port: Node3D)

func _ready() -> void:
	# Поиск приборов
	power_supply = get_tree().get_first_node_in_group("power_supply")
	oscilloscope = get_tree().get_first_node_in_group("oscilloscope")
	multimeter = get_tree().get_first_node_in_group("multimeter")
	
	print("[DeviceController] Контроллер устройств инициализирован")

func interact_with_device(device: Node3D) -> void:
	"""Взаимодействие с устройством"""
	if not device:
		return
	
	if device.is_in_group("power_supply"):
		_interact_power_supply(device)
	elif device.is_in_group("oscilloscope"):
		_interact_oscilloscope(device)
	elif device.is_in_group("multimeter"):
		_interact_multimeter(device)
	elif device.is_in_group("knob"):
		_interact_knob(device)

func _interact_power_supply(device: Node3D) -> void:
	"""Взаимодействие с блоком питания"""
	if device.has_method("interact"):
		device.interact()

func _interact_oscilloscope(device: Node3D) -> void:
	"""Взаимодействие с осциллографом"""
	if device.has_method("interact"):
		device.interact()

func _interact_multimeter(device: Node3D) -> void:
	"""Взаимодействие с мультиметром"""
	if device.has_method("interact"):
		device.interact()

func _interact_knob(knob: Node3D) -> void:
	"""Взаимодействие с ручкой регулятора"""
	active_knob = knob
	is_interacting = true
	knob.interact()

func rotate_active_knob(mouse_delta: Vector2) -> void:
	"""Вращение активной ручки при движении мыши"""
	if not is_interacting or not active_knob:
		return
	
	var rotation_amount: float = mouse_delta.x * knob_sensitivity
	if active_knob.has_method("rotate_by"):
		active_knob.rotate_by(rotation_amount)
	
	# Передача значения в родительское устройство
	var value: float = 0.0
	if active_knob.has_method("get_value"):
		value = active_knob.get_value()
	
	emit_signal("knob_turned", active_knob, value)
	
	# Обновление блока питания если ручка от него
	var parent := active_knob.get_parent()
	if parent and parent.is_in_group("power_supply"):
		if active_knob.name.contains("Voltage"):
			if parent.has_method("set_voltage_knob_rotation"):
				parent.set_voltage_knob_rotation(deg_to_rad(active_knob.current_angle))
		elif active_knob.name.contains("Current"):
			if parent.has_method("set_current_knob_rotation"):
				parent.set_current_knob_rotation(deg_to_rad(active_knob.current_angle))

func stop_interacting() -> void:
	"""Завершение взаимодействия"""
	if active_knob and active_knob.has_method("stop_interaction"):
		active_knob.stop_interaction()
	
	active_knob = null
	is_interacting = false

func connect_cable_to_port(cable: Node3D, port: Node3D) -> void:
	"""Подключение кабеля к порту"""
	var device := port.get_parent()
	if device and device.has_method("connect_cable"):
		device.connect_cable(cable, port.name)
	
	emit_signal("cable_plugged", cable, port)

func disconnect_cable(cable: Node3D) -> void:
	"""Отключение кабеля"""
	if cable.has_method("disconnect_cable"):
		cable.disconnect_cable()
