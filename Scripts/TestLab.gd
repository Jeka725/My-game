extends Node3D

## Испытательная лаборатория — зона тестирования электронных устройств
## Осциллограф, мультиметр, регулируемый источник, испытательная плата
## Показания приборов зависят от характеристик виртуальных устройств

# Ссылки на оборудование (поиск в сцене через группы)
var oscilloscope: Node3D = null
var multimeter: Node3D = null
var test_board: Node3D = null
var power_source: Node3D = null

# Подключённое устройство под испытание
var device_under_test: Node3D = null
var is_testing: bool = false

# Результаты измерений
var measurements: Dictionary = {}

# Ссылки на виртуальные кабели
var probe_connections: Array = []

# Сигналы
signal test_started(device: Node3D)
signal test_completed(results: Dictionary)
signal measurement_taken(type: String, value: float)

func _ready() -> void:
	add_to_group("test_area")
	add_to_group("interactable")
	
	# Поиск оборудования через группы
	oscilloscope = get_tree().get_first_node_in_group("oscilloscope")
	multimeter = get_tree().get_first_node_in_group("multimeter")
	
	print("[TestLab] Испытательная лаборатория инициализирована")

func place_device(device: Node3D) -> bool:
	"""Размещение трансформатора/устройства на испытательной площадке"""
	if device_under_test:
		print("[TestLab] Площадка уже занята!")
		return false
	
	device_under_test = device
	if test_board:
		device.global_position = test_board.global_position + Vector3(0, 0.05, 0)
	
	print("[TestLab] Устройство размещено: ", device.name)
	emit_signal("test_started", device)
	return true

func remove_device() -> void:
	"""Удаление устройства с площадки"""
	if device_under_test:
		print("[TestLab] Устройство удалено: ", device_under_test.name)
		device_under_test = null
		is_testing = false
		measurements.clear()
		_reset_instruments()

func connect_probes(connection_points: Array) -> void:
	"""Подключение измерительных щупов к устройству"""
	probe_connections = connection_points
	print("[TestLab] Подключено ", connection_points.size(), " щупов")

func start_test() -> void:
	"""Запуск полного тестирования"""
	if not device_under_test:
		print("[TestLab] Нет устройства для тестирования!")
		return
	
	if not device_under_test.has_method("get_transformer_data"):
		print("[TestLab] Устройство не является трансформатором!")
		return
	
	is_testing = true
	measurements.clear()
	
	var device_data: Dictionary = device_under_test.get_transformer_data()
	
	# 1. Измерение сопротивления обмоток
	_measure_resistance(device_data)
	
	# 2. Измерение напряжения на выходе
	_measure_voltage(device_data)
	
	# 3. Ток холостого хода
	_measure_idle_current(device_data)
	
	# 4. Осциллограмма выходного сигнала
	_capture_oscilloscope(device_data)
	
	# 5. Расчёт эффективности
	_calculate_efficiency(device_data)
	
	is_testing = false
	emit_signal("test_completed", measurements)
	
	print("[TestLab] Тестирование завершено!")
	_display_results()

func _measure_resistance(device_data: Dictionary) -> void:
	"""Измерение сопротивления обмоток мультиметром"""
	var wire_material: String = device_data.get("wire_material", "copper")
	var wire_gauge: float = device_data.get("wire_gauge", 0.5)
	var primary_turns: int = device_data.get("primary_turns", 0)
	var secondary_turns: int = device_data.get("secondary_turns", 0)
	var wire_length_primary: float = device_data.get("primary_wire_length", 0.0)
	var wire_length_secondary: float = device_data.get("secondary_wire_length", 0.0)
	
	# Удельное сопротивление материала (Ом·мм²/м)
	var resistivity: float
	match wire_material:
		"copper":
			resistivity = 0.0175
		"aluminum":
			resistivity = 0.0282
		_:
			resistivity = 0.0175
	
	# Площадь сечения провода (мм²)
	var cross_section: float = PI * pow(wire_gauge / 2.0, 2)
	
	# Сопротивление (Ом)
	var primary_resistance: float = resistivity * wire_length_primary * 1000.0 / cross_section
	var secondary_resistance: float = resistivity * wire_length_secondary * 1000.0 / cross_section
	
	measurements["primary_resistance"] = round(primary_resistance * 100.0) / 100.0
	measurements["secondary_resistance"] = round(secondary_resistance * 100.0) / 100.0
	
	print("[TestLab] Сопротивление первичной: ", measurements["primary_resistance"], " Ом")
	print("[TestLab] Сопротивление вторичной: ", measurements["secondary_resistance"], " Ом")
	
	emit_signal("measurement_taken", "resistance", primary_resistance + secondary_resistance)

func _measure_voltage(device_data: Dictionary) -> void:
	"""Измерение выходного напряжения"""
	var output_voltage: float = device_data.get("output_voltage", 0.0)
	var efficiency: float = device_data.get("efficiency", 0.85)
	var primary_resistance: float = measurements.get("primary_resistance", 0.0)
	var secondary_resistance: float = measurements.get("secondary_resistance", 0.0)
	
	# Напряжение холостого хода
	var no_load_voltage: float = output_voltage
	
	# Падение напряжения под нагрузкой (зависит от сопротивления обмоток)
	var voltage_drop: float = (primary_resistance + secondary_resistance) * 0.01
	var loaded_voltage: float = no_load_voltage * efficiency - voltage_drop
	
	measurements["output_voltage_no_load"] = round(no_load_voltage * 10.0) / 10.0
	measurements["output_voltage_loaded"] = round(loaded_voltage * 10.0) / 10.0
	
	print("[TestLab] Выходное напряжение (х.х.): ", measurements["output_voltage_no_load"], " В")
	print("[TestLab] Выходное напряжение (нагр.): ", measurements["output_voltage_loaded"], " В")
	
	emit_signal("measurement_taken", "voltage", loaded_voltage)

func _measure_idle_current(device_data: Dictionary) -> void:
	"""Измерение тока холостого хода"""
	var input_voltage: float = device_data.get("input_voltage", 220.0)
	var primary_turns: int = device_data.get("primary_turns", 0)
	var core_type: String = device_data.get("core_type", "ferrite")
	var efficiency: float = device_data.get("efficiency", 0.85)
	
	# Ток холостого хода зависит от типа сердечника
	var core_factor: float
	match core_type:
		"ferrite":
			core_factor = 0.05
		"toroidal":
			core_factor = 0.02
		"e_core":
			core_factor = 0.08
		_:
			core_factor = 0.05
	
	# Чем больше витков, тем меньше ток х.х.
	var turn_factor: float = 100.0 / max(primary_turns, 1)
	var idle_current: float = core_factor * turn_factor * (1.0 - efficiency + 0.1)
	
	measurements["idle_current"] = round(idle_current * 1000.0) / 1000.0
	print("[TestLab] Ток холостого хода: ", measurements["idle_current"], " А")
	
	emit_signal("measurement_taken", "current", idle_current)

func _capture_oscilloscope(device_data: Dictionary) -> void:
	"""Захват осциллограммы выходного сигнала"""
	var frequency: float = 50.0  # 50 Гц (стандартная сеть)
	var output_voltage: float = device_data.get("output_voltage", 0.0)
	var efficiency: float = device_data.get("efficiency", 0.85)
	
	# Генерация точек синусоиды с учётом искажений
	var waveform: Array = []
	var samples: int = 100
	var amplitude: float = output_voltage * sqrt(2) * efficiency
	
	for i in range(samples):
		var t: float = float(i) / float(samples) * 2.0 * PI
		var value: float = amplitude * sin(t)
		# Добавление небольшого искажения (зависит от качества сердечника)
		var distortion: float = 0.02 * (1.0 - efficiency) * sin(3.0 * t)
		waveform.append(value + value * distortion)
	
	measurements["waveform"] = waveform
	measurements["frequency"] = frequency
	measurements["amplitude"] = amplitude
	
	# Обновление осциллографа
	if oscilloscope and oscilloscope.has_method("display_waveform"):
		oscilloscope.display_waveform(waveform, frequency, amplitude)
	
	print("[TestLab] Осциллограмма захвачена: ", samples, " точек")

func _calculate_efficiency(device_data: Dictionary) -> void:
	"""Расчёт реальной эффективности"""
	var input_power: float = 220.0 * measurements.get("idle_current", 0.05) + \
		measurements.get("primary_resistance", 0.0) * pow(220.0 / max(device_data.get("primary_turns", 100) * 0.5, 1.0), 2)
	
	var output_power: float = pow(measurements.get("output_voltage_loaded", 0.0), 2) / \
		max(measurements.get("secondary_resistance", 1.0) + 10.0, 0.1)
	
	var calculated_efficiency: float = 0.0
	if input_power > 0:
		calculated_efficiency = clamp(output_power / input_power, 0.0, 1.0)
	
	measurements["calculated_efficiency"] = round(calculated_efficiency * 1000.0) / 10.0
	measurements["input_power"] = round(input_power * 10.0) / 10.0
	measurements["output_power"] = round(output_power * 10.0) / 10.0
	
	print("[TestLab] Эффективность: ", measurements["calculated_efficiency"], "%")
	print("[TestLab] Входная мощность: ", measurements["input_power"], " Вт")
	print("[TestLab] Выходная мощность: ", measurements["output_power"], " Вт")

func _reset_instruments() -> void:
	"""Сброс показаний приборов"""
	if oscilloscope and oscilloscope.has_method("clear_display"):
		oscilloscope.clear_display()
	if multimeter and multimeter.has_method("reset_display"):
		multimeter.reset_display()

func _display_results() -> void:
	"""Вывод результатов на экраны приборов"""
	if multimeter and multimeter.has_method("display_reading"):
		# Показать основное измерение
		multimeter.display_reading(
			measurements.get("output_voltage_loaded", 0.0),
			measurements.get("secondary_resistance", 0.0),
			measurements.get("idle_current", 0.0)
		)

func get_save_data() -> Dictionary:
	return {
		"measurements": measurements,
		"device_under_test": device_under_test.get_path() if device_under_test else ""
	}

func load_save_data(data: Dictionary) -> void:
	if data.has("measurements"):
		measurements = data["measurements"]
		if not measurements.is_empty():
			_display_results()

func interact() -> void:
	"""Взаимодействие с испытательной площадкой"""
	if device_under_test and not is_testing:
		start_test()
	elif not device_under_test:
		print("[TestLab] Разместите устройство для тестирования")
