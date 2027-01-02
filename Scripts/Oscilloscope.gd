extends Node3D
class_name Oscilloscope

## Виртуальный осциллограф
## Отображает осциллограмму сигнала на экране
## Показания зависят от характеристик тестируемого устройства

@export var screen_width: float = 0.2
@export var screen_height: float = 0.15

# Состояние осциллографа
var waveform_data: Array = []
var frequency: float = 50.0
var amplitude: float = 12.0
var time_division: float = 5.0   # мс/дел
var voltage_division: float = 2.0  # В/дел
var trigger_level: float = 0.0
var is_running: bool = true
var is_single_shot: bool = false

# Визуальные элементы (создаются динамически, если нет в сцене)
var screen: MeshInstance3D = null
var screen_material: StandardMaterial3D = null
var display_label: Label3D = null

# Настройки осциллографа
var horizontal_offset: float = 0.0
var vertical_offset: float = 0.0

func _ready() -> void:
	add_to_group("instrument")
	add_to_group("interactable")
	add_to_group("oscilloscope")
	
	print("[Oscilloscope] Инициализирован")
	_update_display()

func _process(delta: float) -> void:
	if is_running and not waveform_data.is_empty():
		_update_display()

func display_waveform(data: Array, freq: float = 50.0, amp: float = 12.0) -> void:
	"""Отображение осциллограммы"""
	waveform_data = data
	frequency = freq
	amplitude = amp
	
	print("[Oscilloscope] Сигнал: ", freq, " Гц, амплитуда: ", amp, " В")
	_update_display()

func clear_display() -> void:
	"""Очистка экрана"""
	waveform_data.clear()
	_update_display()

func set_time_division(value: float) -> void:
	"""Установка развёртки по времени"""
	time_division = clamp(value, 0.001, 100.0)
	print("[Oscilloscope] Развёртка: ", time_division, " мс/дел")

func set_voltage_division(value: float) -> void:
	"""Установка развёртки по напряжению"""
	voltage_division = clamp(value, 0.01, 100.0)
	print("[Oscilloscope] Чувствительность: ", voltage_division, " В/дел")

func set_trigger(value: float) -> void:
	"""Установка уровня триггера"""
	trigger_level = value

func toggle_run() -> void:
	"""Запуск/остановка развёртки"""
	is_running = not is_running
	print("[Oscilloscope] ", "RUN" if is_running else "STOP")

func _update_display() -> void:
	"""Обновление текстового дисплея осциллографа"""
	if not display_label:
		return
	
	if waveform_data.is_empty():
		display_label.text = "NO SIGNAL\nFREQ: --- Hz\nVpp: --- V"
		display_label.modulate = Color(0.0, 0.8, 0.0, 0.8)
		return
	
	var vpp: float = amplitude * 2.0
	var freq_str := "%.1f" % frequency
	var vpp_str := "%.1f" % vpp
	
	display_label.text = "FREQ: " + freq_str + " Hz\nVpp: " + vpp_str + " V\nT/D: " + "%.1f" % time_division + " ms"
	display_label.modulate = Color(0.0, 1.0, 0.2)

func get_save_data() -> Dictionary:
	return {
		"time_division": time_division,
		"voltage_division": voltage_division,
		"trigger_level": trigger_level,
		"is_running": is_running
	}

func load_save_data(data: Dictionary) -> void:
	if data.has("time_division"):
		time_division = data["time_division"]
	if data.has("voltage_division"):
		voltage_division = data["voltage_division"]
	if data.has("trigger_level"):
		trigger_level = data["trigger_level"]
	if data.has("is_running"):
		is_running = data["is_running"]
	_update_display()

func interact() -> void:
	"""Взаимодействие — переключение Run/Stop"""
	toggle_run()
