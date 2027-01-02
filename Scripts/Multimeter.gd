extends Node3D

## Виртуальный мультиметр
## Измерение напряжения, тока, сопротивления
## Показания зависят от характеристик тестируемого устройства

enum MeasureMode {
	VOLTAGE_DC,
	VOLTAGE_AC,
	CURRENT_DC,
	CURRENT_AC,
	RESISTANCE,
	CONTINUITY,
	DIODE_TEST
}

# Текущий режим
var mode: int = MeasureMode.VOLTAGE_DC
var current_reading: float = 0.0
var unit: String = "V"
var auto_range: bool = true
var range_index: int = 2

# Визуальные элементы (создаются динамически)
var display_label: Label3D = null
var mode_selector: Node3D = null
var range_selector: Node3D = null

# Диапазоны измерений
var voltage_ranges: Array = [0.2, 2.0, 20.0, 200.0, 1000.0]
var current_ranges: Array = [0.002, 0.02, 0.2, 2.0, 10.0]
var resistance_ranges: Array = [200.0, 2000.0, 20000.0, 200000.0, 2000000.0]

func _ready() -> void:
	add_to_group("instrument")
	add_to_group("interactable")
	add_to_group("multimeter")
	
	_update_display()
	print("[Multimeter] Инициализирован")

func measure_voltage(voltage: float, is_ac: bool = false) -> void:
	"""Измерение напряжения"""
	if is_ac:
		mode = MeasureMode.VOLTAGE_AC
		current_reading = abs(voltage)
		unit = "V~"
	else:
		mode = MeasureMode.VOLTAGE_DC
		current_reading = voltage
		unit = "V"
	
	_auto_select_range(current_reading, voltage_ranges)
	_update_display()

func measure_current(current: float, is_ac: bool = false) -> void:
	"""Измерение тока"""
	if is_ac:
		mode = MeasureMode.CURRENT_AC
		current_reading = abs(current)
		unit = "A~"
	else:
		mode = MeasureMode.CURRENT_DC
		current_reading = current
		unit = "A"
	
	_auto_select_range(current_reading, current_ranges)
	_update_display()

func measure_resistance(resistance: float) -> void:
	"""Измерение сопротивления"""
	mode = MeasureMode.RESISTANCE
	current_reading = resistance
	
	if resistance < 200.0:
		unit = "Ω"
	elif resistance < 200000.0:
		current_reading = resistance / 1000.0
		unit = "kΩ"
	else:
		current_reading = resistance / 1000000.0
		unit = "MΩ"
	
	_auto_select_range(resistance, resistance_ranges)
	_update_display()

func display_reading(voltage: float, resistance: float, current: float) -> void:
	"""Отображение комбинированного показания"""
	# По умолчанию показываем напряжение
	measure_voltage(voltage)
	print("[Multimeter] V:", voltage, "В R:", resistance, "Ом I:", current, "А")

func reset_display() -> void:
	"""Сброс показаний"""
	current_reading = 0.0
	_update_display()

func set_mode(new_mode: int) -> void:
	"""Переключение режима измерения"""
	mode = new_mode
	
	match mode:
		MeasureMode.VOLTAGE_DC:
			unit = "V"
		MeasureMode.VOLTAGE_AC:
			unit = "V~"
		MeasureMode.CURRENT_DC:
			unit = "A"
		MeasureMode.CURRENT_AC:
			unit = "A~"
		MeasureMode.RESISTANCE:
			unit = "Ω"
		MeasureMode.CONTINUITY:
			unit = "Ω"
		MeasureMode.DIODE_TEST:
			unit = "V"
	
	current_reading = 0.0
	_update_display()
	print("[Multimeter] Режим: ", MeasureMode.keys()[mode])

func cycle_mode() -> void:
	"""Переключение в следующий режим"""
	mode = (mode + 1) % MeasureMode.size()
	set_mode(mode)

func _auto_select_range(value: float, ranges: Array) -> void:
	"""Автоматический выбор диапазона"""
	if not auto_range:
		return
	
	for i in range(ranges.size()):
		if abs(value) < ranges[i]:
			range_index = i
			break

func _update_display() -> void:
	"""Обновление дисплея мультиметра"""
	if not display_label:
		return
	
	var reading_str: String
	var abs_reading: float = abs(current_reading)
	
	if abs_reading >= 1000.0:
		reading_str = "  %7.1f" % abs_reading
	elif abs_reading >= 100.0:
		reading_str = "  %7.2f" % abs_reading
	elif abs_reading >= 10.0:
		reading_str = "  %7.3f" % abs_reading
	else:
		reading_str = "  %7.4f" % abs_reading
	
	var sign_str: String = "-" if current_reading < 0 else " "
	
	display_label.text = reading_str + " " + unit
	display_label.modulate = Color(0.1, 1.0, 0.3)  # Зелёный ЖК-дисплей
	
	# Показать режим
	if mode == MeasureMode.VOLTAGE_AC:
		display_label.text += "\n  AC"
	elif mode == MeasureMode.RESISTANCE:
		display_label.text += "\n  Ω"

func interact() -> void:
	"""Взаимодействие — переключение режима"""
	cycle_mode()

func get_save_data() -> Dictionary:
	return {
		"mode": mode,
		"auto_range": auto_range,
		"range_index": range_index
	}

func load_save_data(data: Dictionary) -> void:
	if data.has("mode"):
		set_mode(data["mode"])
	if data.has("auto_range"):
		auto_range = data["auto_range"]
