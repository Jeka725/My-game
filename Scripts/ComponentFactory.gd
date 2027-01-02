extends Node

## Менеджер компонентов — создаёт электронные компоненты по категориям
## Используется для заполнения контейнеров

static func create_component(component_type: String, variant: int = 0) -> Dictionary:
	"""Создание данных электронного компонента"""
	var data := {}
	
	match component_type:
		"resistor":
			data = _create_resistor(variant)
		"capacitor":
			data = _create_capacitor(variant)
		"diode":
			data = _create_diode(variant)
		"transistor":
			data = _create_transistor(variant)
		"ic":
			data = _create_ic(variant)
		"led":
			data = _create_led(variant)
		_:
			data = _create_generic(component_type)
	
	return data

static func _create_resistor(variant: int) -> Dictionary:
	var values: Array = [100.0, 220.0, 330.0, 470.0, 1000.0, 2200.0, 4700.0, 10000.0, 47000.0, 100000.0]
	var v: float = values[variant % values.size()]
	return {
		"type": "resistor",
		"value": _format_resistance(v),
		"resistance": v,
		"max_power": 0.25,
		"tolerance": 5.0,
		"max_voltage": 200.0,
	}

static func _create_capacitor(variant: int) -> Dictionary:
	var values: Array = [0.0000001, 0.000001, 0.00001, 0.0001, 0.001, 0.01]
	var v: float = values[variant % values.size()]
	return {
		"type": "capacitor",
		"value": _format_capacitance(v),
		"capacitance": v,
		"max_voltage": 50.0,
		"tolerance": 10.0,
	}

static func _create_diode(variant: int) -> Dictionary:
	var types: Array = ["1N4148", "1N4007", "1N5819", "LED_RED", "LED_GREEN"]
	var t: String = types[variant % types.size()]
	return {
		"type": "diode",
		"value": t,
		"max_voltage": 1000.0 if "4007" in t else 100.0,
		"max_current": 1.0 if "4007" in t else 0.3,
		"forward_voltage": 0.7 if "4148" in t else 0.3 if "5819" in t else 2.0,
	}

static func _create_transistor(variant: int) -> Dictionary:
	var types: Array = ["BC547", "BC557", "2N2222", "IRF540", "BD139"]
	var t: String = types[variant % types.size()]
	return {
		"type": "transistor",
		"value": t,
		"max_voltage": 45.0 if "BC5" in t else 30.0 if "2222" in t else 100.0,
		"max_current": 0.1 if "BC5" in t else 0.6 if "2222" in t else 1.5,
		"max_power": 0.625 if "BC5" in t else 0.5 if "2222" in t else 12.0,
	}

static func _create_ic(variant: int) -> Dictionary:
	var types: Array = ["NE555", "LM7805", "LM317", "ATMEGA328", "OP07"]
	var t: String = types[variant % types.size()]
	return {
		"type": "ic",
		"value": t,
		"max_voltage": 18.0 if "555" in t else 35.0 if "7805" in t else 30.0,
		"max_current": 0.2 if "555" in t else 1.5 if "7805" in t else 0.025,
	}

static func _create_led(variant: int) -> Dictionary:
	var colors: Array = ["RED", "GREEN", "BLUE", "YELLOW", "WHITE"]
	var c: String = colors[variant % colors.size()]
	return {
		"type": "led",
		"value": c,
		"forward_voltage": 1.8 if c == "RED" else 2.1 if c == "GREEN" else 3.0 if c == "BLUE" else 2.0 if c == "YELLOW" else 3.3,
		"max_current": 0.02,
	}

static func _create_generic(component_type: String) -> Dictionary:
	return {
		"type": component_type,
		"value": "generic",
	}

static func _format_resistance(value: float) -> String:
	if value >= 1000000.0:
		return str(value / 1000000.0) + "MΩ"
	elif value >= 1000.0:
		return str(value / 1000.0) + "kΩ"
	else:
		return str(value) + "Ω"

static func _format_capacitance(value: float) -> String:
	if value >= 0.001:
		return str(value * 1000.0) + "mF"
	elif value >= 0.000001:
		return str(value * 1000000.0) + "µF"
	elif value >= 0.000000001:
		return str(value * 1000000000.0) + "nF"
	else:
		return str(value * 1000000000000.0) + "pF"

static func get_category_info() -> Dictionary:
	"""Информация о категориях компонентов"""
	return {
		"resistor": {"name": "Резисторы", "count": 10, "variants": 10},
		"capacitor": {"name": "Конденсаторы", "count": 6, "variants": 6},
		"diode": {"name": "Диоды", "count": 5, "variants": 5},
		"transistor": {"name": "Транзисторы", "count": 5, "variants": 5},
		"ic": {"name": "Микросхемы", "count": 5, "variants": 5},
		"led": {"name": "Светодиоды", "count": 5, "variants": 5},
		"wire": {"name": "Провода", "count": 1, "variants": 1},
		"connector": {"name": "Разъёмы", "count": 1, "variants": 1},
	}
