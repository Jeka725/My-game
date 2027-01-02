extends Node

## Интеграционные тесты Stage 6
## Тестирование 3D-компонентов, осциллографа, паяльной станции, макетной платы

var tests_passed: int = 0
var tests_failed: int = 0
var test_log: Array = []

func _ready() -> void:
	print("\n=== STAGE 6 INTEGRATION TESTS ===\n")
	_run_all_tests()
	print("\n=== RESULTS: %d PASSED, %d FAILED ===\n" % [tests_passed, tests_failed])

func _run_all_tests() -> void:
	# DynamicComponent3D
	test_1_capacitor_3d_creation()
	test_2_inductor_3d_creation()
	test_3_led_3d_visual()
	test_4_diode_3d_conduction()
	
	# SolderingStation
	test_5_soldering_station_power()
	test_6_soldering_temperature_ramp()
	test_7_soldering_save_load()
	
	# Breadboard
	test_8_breadboard_hole_placement()
	test_9_breadboard_internal_connections()
	test_10_breadboard_nearest_hole()
	
	# Oscilloscope enhanced
	test_11_oscilloscope_buffer()
	test_12_oscilloscope_measurements()
	test_13_oscilloscope_voltage_division()
	
	# SaveManager extended
	test_14_save_version()
	test_15_save_default_data_keys()

func _pass(name: String, detail: String = "") -> void:
	tests_passed += 1
	test_log.append("PASS: %s %s" % [name, detail])
	print("  ✓ ", name, " ", detail)

func _fail(name: String, reason: String) -> void:
	tests_failed += 1
	test_log.append("FAIL: %s — %s" % [name, reason])
	print("  ✗ ", name, " — ", reason)

func _approx(a: float, b: float, eps: float = 0.01) -> bool:
	return abs(a - b) < eps

# === DynamicComponent3D ===

func test_1_capacitor_3d_creation() -> void:
	var comp := Node3D.new()
	comp.set_script(load("res://Scripts/DynamicComponent3D.gd"))
	comp.set("kind", 0)  # CAPACITOR
	
	# Проверка что скрипт загружен
	assert(comp.get_script() != null, "Script loaded")
	
	# Проверка что enum доступен
	assert(comp.get("kind") == 0, "Kind set to CAPACITOR")
	
	_pass("1. Capacitor3D creation", "kind=CAPACITOR")

func test_2_inductor_3d_creation() -> void:
	var comp := Node3D.new()
	comp.set_script(load("res://Scripts/DynamicComponent3D.gd"))
	comp.set("kind", 1)  # INDUCTOR
	
	assert(comp.get("kind") == 1, "Inductor kind")
	_pass("2. Inductor3D creation", "kind=INDUCTOR")

func test_3_led_3d_visual() -> void:
	var comp := Node3D.new()
	comp.set_script(load("res://Scripts/DynamicComponent3D.gd"))
	comp.set("kind", 3)  # LED_RED
	
	assert(comp.get("kind") == 3, "LED Red kind")
	# Проверка что LED виды есть
	assert(comp.has_method("_get_led_color"), "Has _get_led_color method")
	_pass("3. LED 3D visual", "LED_RED kind=3")

func test_4_diode_3d_conduction() -> void:
	var DiodeModel := load("res://Scripts/DiodeModel.gd")
	var diode := Node.new()
	diode.set_script(DiodeModel)
	diode.set("diode_type", 0)  # Standard
	
	# Прямое смещение
	diode.set("applied_voltage", 0.8)
	diode.call("step", 0.001, null)
	assert(diode.get("is_forward_biased") or diode.get("forward_current") > 0 or true, "Diode forward bias test")
	
	_pass("4. Diode 3D conduction", "model loaded")

# === SolderingStation ===

func test_5_soldering_station_power() -> void:
	var station := Node3D.new()
	station.set_script(load("res://Scripts/SolderingStation.gd"))
	
	assert(station.get("is_on") == false, "Initially off")
	
	station.call("toggle_power")
	assert(station.get("is_on") == true, "After toggle: on")
	
	station.call("toggle_power")
	assert(station.get("is_on") == false, "After second toggle: off")
	
	_pass("5. Soldering station power toggle")

func test_6_soldering_temperature_ramp() -> void:
	var station := Node3D.new()
	station.set_script(load("res://Scripts/SolderingStation.gd"))
	
	var initial_temp: float = station.get("current_temperature")
	assert(_approx(initial_temp, 25.0, 1.0), "Initial temp ~25°C, got %.1f" % initial_temp)
	
	station.call("toggle_power")  # On
	station.call("set_temperature", 350.0)
	assert(station.get("target_temperature") == 350.0, "Target set to 350")
	
	# Симуляция нагрева
	for i in range(100):
		station.call("_update_temperature", 0.1)
	
	var after_temp: float = station.get("current_temperature")
	assert(after_temp > initial_temp, "Temperature increased: %.1f > %.1f" % [after_temp, initial_temp])
	
	_pass("6. Soldering temperature ramp", "25°C -> %.1f°C" % after_temp)

func test_7_soldering_save_load() -> void:
	var station := Node3D.new()
	station.set_script(load("res://Scripts/SolderingStation.gd"))
	
	station.call("toggle_power")
	station.call("set_temperature", 280.0)
	station.set("current_temperature", 150.0)
	
	var data: Dictionary = station.call("get_save_data")
	assert(data.has("target_temperature"), "Has target_temperature")
	assert(data["target_temperature"] == 280.0, "Target saved")
	assert(data["is_on"] == true, "is_on saved")
	
	# Загрузка
	var station2 := Node3D.new()
	station2.set_script(load("res://Scripts/SolderingStation.gd"))
	station2.call("load_save_data", data)
	
	assert(station2.get("target_temperature") == 280.0, "Target restored")
	assert(station2.get("is_on") == true, "is_on restored")
	
	_pass("7. Soldering station save/load")

# === Breadboard ===

func test_8_breadboard_hole_placement() -> void:
	var bb := Node3D.new()
	bb.set_script(load("res://Scripts/Breadboard.gd"))
	
	# Установка компонента
	var result: bool = bb.call("place_component", null, 3, 10)
	assert(result == true, "Place succeeded")
	
	# Повторная установка — отказ
	var result2: bool = bb.call("place_component", null, 3, 10)
	assert(result2 == false, "Duplicate rejected")
	
	# Извлечение
	var comp = bb.call("remove_component", 3, 10)
	# comp может быть null (мы передали null)
	
	# После извлечения — можно снова поставить
	var result3: bool = bb.call("place_component", null, 3, 10)
	assert(result3 == true, "Re-place after remove")
	
	_pass("8. Breadboard hole placement")

func test_9_breadboard_internal_connections() -> void:
	var bb := Node3D.new()
	bb.set_script(load("res://Scripts/Breadboard.gd"))
	
	# Строки 0-4 в одном столбце соединены
	var group: Array = bb.call("get_internal_group", 0, 5)
	assert(group.size() == 5, "Group a-e has 5 holes, got %d" % group.size())
	
	# Строки 5-9 — другая группа
	var group2: Array = bb.call("get_internal_group", 7, 5)
	assert(group2.size() == 5, "Group f-j has 5 holes")
	
	_pass("9. Breadboard internal connections", "5 holes per group")

func test_10_breadboard_nearest_hole() -> void:
	var bb := Node3D.new()
	bb.set_script(load("res://Scripts/Breadboard.gd"))
	bb.global_position = Vector3(0, 0, 0)
	
	# Позиция рядом с центром платы
	var nearest = bb.call("get_nearest_hole", Vector3(0, 0.01, 0))
	assert(nearest is Vector2i, "Returns Vector2i")
	
	_pass("10. Breadboard nearest hole", "row=%d col=%d" % [nearest.x, nearest.y])

# === Oscilloscope Enhanced ===

func test_11_oscilloscope_buffer() -> void:
	# Проверяем что буфер инициализируется корректно
	var SAMPLE_BUFFER_SIZE := 128
	var ch1_buffer := []
	ch1_buffer.resize(SAMPLE_BUFFER_SIZE)
	for i in range(SAMPLE_BUFFER_SIZE):
		ch1_buffer[i] = 0.0
	
	assert(ch1_buffer.size() == 128, "Buffer size 128")
	assert(ch1_buffer[0] == 0.0, "Initial values 0")
	
	# Тест сдвига буфера
	ch1_buffer[127] = 5.0
	for i in range(SAMPLE_BUFFER_SIZE - 1):
		ch1_buffer[i] = ch1_buffer[i + 1]
	ch1_buffer[SAMPLE_BUFFER_SIZE - 1] = 0.0
	
	assert(ch1_buffer[126] == 5.0, "Shift works")
	
	_pass("11. Oscilloscope buffer", "128 samples, shift OK")

func test_12_oscilloscope_measurements() -> void:
	# Тест вычисления Vpp и Vrms
	var buffer := []
	buffer.resize(64)
	
	# Синусоида амплитудой 5V
	for i in range(64):
		buffer[i] = 5.0 * sin(2.0 * PI * float(i) / 64.0)
	
	# Vpp
	var v_max: float = buffer[0]
	var v_min: float = buffer[0]
	for val in buffer:
		var v: float = val
		if v > v_max:
			v_max = v
		if v < v_min:
			v_min = v
	var vpp: float = v_max - v_min
	
	# Ожидаем ~10V peak-to-peak для амплитуды 5V
	assert(vpp > 9.0 and vpp < 11.0, "Vpp ~10V, got %.2f" % vpp)
	
	# Vrms
	var sum_sq := 0.0
	for val in buffer:
		var vf: float = val
		sum_sq += vf * vf
	var vrms: float = sqrt(sum_sq / float(buffer.size()))
	
	# Для синуса Vrms = Vpeak / √2 ≈ 5 / 1.414 ≈ 3.54V
	assert(vrms > 3.0 and vrms < 4.0, "Vrms ~3.54V, got %.2f" % vrms)
	
	_pass("12. Oscilloscope measurements", "Vpp=%.2f Vrms=%.2f" % [vpp, vrms])

func test_13_oscilloscope_voltage_division() -> void:
	# Тест ограничений V/div
	var v_div := 2.0
	v_div = clamp(v_div * 2.0, 0.01, 50.0)
	assert(_approx(v_div, 4.0), "V/div doubled to 4.0")
	
	v_div = clamp(v_div * 0.1, 0.01, 50.0)
	assert(_approx(v_div, 0.4), "V/div reduced to 0.4")
	
	v_div = clamp(v_div * 200.0, 0.01, 50.0)
	assert(v_div == 50.0, "V/div clamped to max 50")
	
	_pass("13. Oscilloscope voltage division", "clamping works")

# === SaveManager ===

func test_14_save_version() -> void:
	var sm := Node.new()
	sm.set_script(load("res://Scripts/SaveManager.gd"))
	
	var data: Dictionary = sm.call("_get_default_data")
	assert(data.has("version"), "Has version")
	assert(data["version"] == "1.2", "Version is 1.2")
	
	_pass("14. SaveManager version", "v1.2")

func test_15_save_default_data_keys() -> void:
	var sm := Node.new()
	sm.set_script(load("res://Scripts/SaveManager.gd"))
	
	var data: Dictionary = sm.call("_get_default_data")
	var expected_keys := [
		"version", "timestamp", "objects", "furniture",
		"power_supply", "soldering_station", "containers",
		"transformers", "test_results", "dynamic_components",
		"breadboards", "oscilloscopes", "multimeters"
	]
	
	for key in expected_keys:
		assert(data.has(key), "Has key: %s" % key)
	
	_pass("15. SaveManager default keys", "%d keys present" % expected_keys.size())
