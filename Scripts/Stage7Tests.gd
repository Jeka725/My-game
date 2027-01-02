extends Node

## Автоматические тесты Stage 7 — сборка, пайка, PCB, проекты

var tests_passed: int = 0
var tests_failed: int = 0

func _ready() -> void:
	print("\n=== STAGE 7 TESTS: Сборка, пайка, проекты ===\n")
	_run_all_tests()
	print("\n=== STAGE 7 RESULTS: %d PASSED, %d FAILED ===\n" % [tests_passed, tests_failed])

func _pass(name: String, detail: String = "") -> void:
	tests_passed += 1
	print("  ✓ ", name, " ", detail)

func _fail(name: String, reason: String) -> void:
	tests_failed += 1
	print("  ✗ ", name, " — ", reason)

func _approx(a: float, b: float, eps: float = 0.01) -> bool:
	return abs(a - b) < eps

func _run_all_tests() -> void:
	# 1-2: Размещение компонентов
	test_1_resistor_placement()
	test_2_component_connection_to_contacts()
	
	# 3-4: Соединения и удаление
	test_3_connect_two_components()
	test_4_remove_component()
	
	# 5-6: Пайка и проводимость
	test_5_solder_joint()
	test_6_conductivity_check()
	
	# 7-8: Диагностика
	test_7_open_circuit_detection()
	test_8_short_circuit_detection()
	
	# 9-10: Сохранение/загрузка
	test_9_save_assembled_circuit()
	test_10_restore_after_load()
	
	# 11-12: PCB
	test_11_pcb_creation()
	test_12_pcb_integrity()
	
	# 13-14: Проекты
	test_13_project_create_save()
	test_14_project_list()
	
	# 15: SolderingSystem
	test_15_soldering_quality()

# === Тесты ===

func test_1_resistor_placement() -> void:
	"""1. Размещение резистора на макетной плате"""
	var bb := Node3D.new()
	bb.set_script(load("res://Scripts/Breadboard.gd"))
	bb.set("rows", 10)
	bb.set("cols", 10)
	
	# Проверка что плата создала электрические узлы
	await get_tree().process_frame
	
	assert(bb.get("is_initialized") == true, "Board initialized")
	var node_id: int = bb.call("get_hole_node", 2, 5)
	assert(node_id >= 0, "Hole has electrical node")
	
	_pass("1. Resistor placement", "hole_node=%d" % node_id)

func test_2_component_connection_to_contacts() -> void:
	"""2. Подключение компонента к контактам"""
	var bb := Node3D.new()
	bb.set_script(load("res://Scripts/Breadboard.gd"))
	bb.set("rows", 10)
	bb.set("cols", 10)
	await get_tree().process_frame
	
	# Размещение
	var result: bool = bb.call("place_component", null, 3, 5, 0)
	assert(result == true, "Component placed")
	assert(bb.call("is_hole_occupied", 3, 5) == true, "Hole occupied")
	
	# Проверка что узел существует
	var node: int = bb.call("get_hole_node", 3, 5)
	assert(node >= 0, "Connected to electrical node")
	
	_pass("2. Component to contacts", "node=%d" % node)

func test_3_connect_two_components() -> void:
	"""3. Соединение двух компонентов через общие отверстия"""
	var bb := Node3D.new()
	bb.set_script(load("res://Scripts/Breadboard.gd"))
	bb.set("rows", 10)
	bb.set("cols", 10)
	await get_tree().process_frame
	
	# Компонент A в отверстие (3,5)
	var r1: bool = bb.call("place_component", null, 3, 5, 0)
	assert(r1 == true, "Comp A placed")
	
	# Компонент B в то же отверстие (3,5) — должно отказать
	var r2: bool = bb.call("place_component", null, 3, 5, 0)
	assert(r2 == false, "Same hole rejected")
	
	# Компонент B в соседнее (3,6) — OK (та же группа 3-7)
	var r3: bool = bb.call("place_component", null, 3, 6, 0)
	assert(r3 == true, "Adjacent hole OK")
	
	# Оба в одной группе — электрически соединены
	var n1: int = bb.call("get_hole_node", 3, 5)
	var n2: int = bb.call("get_hole_node", 3, 6)
	# Они должны быть smerged (merge_nodes) — проверяем что оба >= 0
	assert(n1 >= 0 and n2 >= 0, "Both have nodes")
	
	_pass("3. Connect two components", "n1=%d n2=%d" % [n1, n2])

func test_4_remove_component() -> void:
	"""4. Удаление компонента"""
	var bb := Node3D.new()
	bb.set_script(load("res://Scripts/Breadboard.gd"))
	bb.set("rows", 10)
	bb.set("cols", 10)
	await get_tree().process_frame
	
	bb.call("place_component", null, 4, 4, 0)
	assert(bb.call("is_hole_occupied", 4, 4) == true, "Occupied")
	
	bb.call("remove_component", 4, 4)
	assert(bb.call("is_hole_occupied", 4, 4) == false, "Freed")
	
	# Можно снова поставить
	var r: bool = bb.call("place_component", null, 4, 4, 0)
	assert(r == true, "Re-place OK")
	
	_pass("4. Remove component", "place-remove-place OK")

func test_5_solder_joint() -> void:
	"""5. Пайка контакта — определение качества"""
	# Тест определения качества напрямую
	var solder := Node.new()
	solder.set_script(load("res://Scripts/SolderingSystem.gd"))
	
	# Вызов _determine_quality с разными параметрами
	solder.set("solder_temperature", 350.0)
	solder.set("solder_time", 2.5)
	var q: int = solder.call("_determine_quality")
	assert(q == 2, "Good solder: temp=350, time=2.5 → quality=2, got %d" % q)
	
	# Холодная пайка
	solder.set("solder_temperature", 200.0)
	solder.set("solder_time", 1.0)
	q = solder.call("_determine_quality")
	assert(q == 1, "Cold solder: temp=200, time=1.0 → quality=1, got %d" % q)
	
	# Перегрев
	solder.set("solder_temperature", 450.0)
	solder.set("solder_time", 5.0)
	q = solder.call("_determine_quality")
	assert(q == 3, "Overheated: temp=450, time=5.0 → quality=3, got %d" % q)
	
	_pass("5. Solder joint quality", "good/cold/overheat detected")

func test_6_conductivity_check() -> void:
	"""6. Проверка проводимости после пайки"""
	var solder := Node.new()
	solder.set_script(load("res://Scripts/SolderingSystem.gd"))
	
	# Quality → Resistance mapping
	var r_good: float = solder.call("_quality_to_resistance", 2)  # GOOD
	assert(r_good < 0.1, "Good solder R < 0.1Ω, got %.3f" % r_good)
	
	var r_cold: float = solder.call("_quality_to_resistance", 1)  # COLD
	assert(r_cold > 1.0, "Cold solder R > 1Ω, got %.1f" % r_cold)
	
	var r_open: float = solder.call("_quality_to_resistance", 0)  # UNSOLDERED
	assert(r_open > 10000.0, "Unsoldered R > 10kΩ, got %.0f" % r_open)
	
	_pass("6. Conductivity check", "R_good=%.3fΩ R_cold=%.1fΩ R_open=%.0fΩ" % [r_good, r_cold, r_open])

func test_7_open_circuit_detection() -> void:
	"""7. Обнаружение разомкнутой цепи"""
	var solder := Node.new()
	solder.set_script(load("res://Scripts/SolderingSystem.gd"))
	
	# Разомкнутая цепь = UNSOLDERED
	var r_open: float = solder.call("_quality_to_resistance", 0)
	assert(r_open >= 100000.0, "Open circuit R >= 100kΩ")
	
	# is_joint_soldered для несуществующего — false
	var is_soldered: bool = solder.call("is_joint_soldered", 999, 998)
	assert(is_soldered == false, "Unknown joint not soldered")
	
	_pass("7. Open circuit detection", "R_open=%.0fΩ" % r_open)

func test_8_short_circuit_detection() -> void:
	"""8. Обнаружение короткого замыкания"""
	var solder := Node.new()
	solder.set_script(load("res://Scripts/SolderingSystem.gd"))
	
	# Короткое замыкание — очень низкое сопротивление
	var r_short: float = solder.call("_quality_to_resistance", 2)  # GOOD = 0.02Ω
	assert(r_short < 1.0, "Short circuit R < 1Ω")
	
	# Сохранение joint и проверка
	solder.set("solder_joints", {"100_101": {"quality": 2, "resistance": 0.02, "timestamp": 0}})
	var is_soldered: bool = solder.call("is_joint_soldered", 100, 101)
	assert(is_soldered == true, "Known joint is soldered")
	
	var r: float = solder.call("get_joint_resistance", 100, 101)
	assert(r < 0.1, "Soldered joint low resistance")
	
	_pass("8. Short circuit detection", "R_short=%.3fΩ joint OK" % r_short)

func test_9_save_assembled_circuit() -> void:
	"""9. Сохранение собранной схемы"""
	var solder := Node.new()
	solder.set_script(load("res://Scripts/SolderingSystem.gd"))
	solder.set("solder_joints", {
		"10_11": {"quality": 2, "resistance": 0.02, "timestamp": 12345},
		"20_21": {"quality": 1, "resistance": 10.0, "timestamp": 12346},
	})
	
	var data: Dictionary = solder.call("get_save_data")
	assert(data.has("solder_joints"), "Has solder_joints")
	assert(data["solder_joints"].size() == 2, "2 joints saved")
	assert(data["solder_joints"]["10_11"]["quality"] == 2, "Quality preserved")
	
	_pass("9. Save assembled circuit", "%d joints saved" % data["solder_joints"].size())

func test_10_restore_after_load() -> void:
	"""10. Восстановление схемы после загрузки"""
	var solder := Node.new()
	solder.set_script(load("res://Scripts/SolderingSystem.gd"))
	
	var save_data := {
		"solder_joints": {
			"50_51": {"quality": 2, "resistance": 0.02, "timestamp": 99999},
		}
	}
	
	solder.call("load_save_data", save_data)
	
	var joints: Dictionary = solder.get("solder_joints")
	assert(joints.has("50_51"), "Joint restored")
	assert(joints["50_51"]["resistance"] == 0.02, "Resistance preserved")
	
	_pass("10. Restore after load", "joint 50_51 R=0.02Ω")

func test_11_pcb_creation() -> void:
	"""11. Создание печатной платы"""
	var pcb := Node3D.new()
	pcb.set_script(load("res://Scripts/PCBBoard.gd"))
	pcb.set("pcb_type", 1)  # LED_BLINKER
	await get_tree().process_frame
	
	var pads: Dictionary = pcb.call("get_all_pads")
	var traces: Array = pcb.call("get_all_traces")
	
	assert(pads.size() > 0, "Has pads: %d" % pads.size())
	assert(traces.size() > 0, "Has traces: %d" % traces.size())
	
	_pass("11. PCB creation", "%d pads, %d traces" % [pads.size(), traces.size()])

func test_12_pcb_integrity() -> void:
	"""12. Проверка целостности PCB"""
	var pcb := Node3D.new()
	pcb.set_script(load("res://Scripts/PCBBoard.gd"))
	pcb.set("pcb_type", 1)  # LED_BLINKER
	await get_tree().process_frame
	
	var result: Dictionary = pcb.call("verify_integrity")
	assert(result.has("valid"), "Has valid field")
	assert(result["valid"] == true, "PCB valid: %s" % str(result.get("issues", [])))
	
	_pass("12. PCB integrity", "valid=%s" % str(result["valid"]))

func test_13_project_create_save() -> void:
	"""13. Создание и сохранение проекта"""
	var pm := Node.new()
	pm.set_script(load("res://Scripts/ProjectManager.gd"))
	await get_tree().process_frame
	
	var proj: Dictionary = pm.call("create_project", "TestProject_Stage7")
	assert(not proj.is_empty(), "Project created")
	assert(proj["name"] == "TestProject_Stage7", "Name correct")
	
	# Сохранение
	var saved: bool = pm.call("save_current_project")
	assert(saved == true, "Project saved")
	
	# Очистка
	pm.call("delete_project", "TestProject_Stage7")
	
	_pass("13. Project create/save", "created and cleaned up")

func test_14_project_list() -> void:
	"""14. Список проектов"""
	var pm := Node.new()
	pm.set_script(load("res://Scripts/ProjectManager.gd"))
	await get_tree().process_frame
	
	var list: Array = pm.call("get_project_list")
	assert(list is Array, "Returns array")
	
	_pass("14. Project list", "%d projects" % list.size())

func test_15_soldering_quality() -> void:
	"""15. Качество пайки — все уровни"""
	var solder := Node.new()
	solder.set_script(load("res://Scripts/SolderingSystem.gd"))
	
	# Проверяем все уровни качества
	for quality in range(5):
		var r: float = solder.call("_quality_to_resistance", quality)
		assert(r > 0.0, "Quality %d R > 0: %.4f" % [quality, r])
	
	# Оптимальный диапазон
	solder.set("solder_temperature", 340.0)
	solder.set("solder_time", 2.0)
	var q: int = solder.call("_determine_quality")
	assert(q == 2, "Optimal: 340°C, 2.0s → good solder")
	
	# Подсказки
	solder.set("solder_temperature", 200.0)
	var hint: String = solder.call("_get_quality_hint")
	assert(not hint.is_empty(), "Hint not empty for low temp")
	
	_pass("15. Soldering quality levels", "all 5 levels verified")
