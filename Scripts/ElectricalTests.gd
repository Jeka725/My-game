extends Node

## Автоматизированные тесты электрической симуляции
## Проверяет корректность MNA-решателя для типичных цепей
## Запускается через add_child из Main

var sim: Node = null
var all_passed: bool = true
var test_results: Array = []
var tolerance: float = 0.01  # Допуск 1%

func _ready() -> void:
	# Ждём создания ElectricalSimulation
	await get_tree().process_frame
	await get_tree().process_frame
	
	sim = get_tree().get_first_node_in_group("electrical_simulation")
	if not sim:
		print("[ElectricalTests] ОШИБКА: ElectricalSimulation не найдена!")
		return
	
	print("[ElectricalTests] ═══════════════════════════════════")
	print("[ElectricalTests] ЗАПУСК ТЕСТОВ ЭЛЕКТРИЧЕСКОЙ СИМУЛЯЦИИ")
	print("[ElectricalTests] ═══════════════════════════════════")
	
	# Запуск всех тестов
	_test_A_simple_circuit()
	_test_B_series_resistors()
	_test_C_parallel_resistors()
	_test_D_open_circuit()
	_test_E_short_circuit()
	_test_F_voltage_divider()
	_test_G_resistance_measurement()
	_test_H_multiple_sources()
	_test_I_wire_disconnect()
	_test_J_mixed_circuit()
	
	print("")
	print("[ElectricalTests] ═══════════════════════════════════")
	if all_passed:
		print("[ElectricalTests] ВСЕ ТЕСТЫ ПРОЙДЕНЫ ✓")
	else:
		var failed := test_results.filter(func(r): var d: Dictionary = r; return not d["passed"])
		print("[ElectricalTests] ПРОВАЛЕНО: ", failed.size(), " из ", test_results.size())
	print("[ElectricalTests] ═══════════════════════════════════")

func _reset_simulation() -> void:
	"""Очистка симуляции перед тестом"""
	# Удаляем все узлы
	var node_ids: Array = []
	for id in sim.nodes:
		node_ids.append(id)
	for id in node_ids:
		sim.remove_node(id)
	sim.connections.clear()
	sim.voltage_sources.clear()
	sim.next_node_id = 0
	sim.needs_recalc = false

func _record_test(name: String, passed: bool, expected: float, actual: float, unit: String = "") -> void:
	var result := {"name": name, "passed": passed, "expected": expected, "actual": actual}
	test_results.append(result)
	if not passed:
		all_passed = false
	var status := "✓ PASS" if passed else "✗ FAIL"
	print("  ", status, " | ", name, ": ожид.=", _fmt(expected), " получ.=", _fmt(actual), " ", unit)

func _fmt(v: float) -> String:
	if abs(v) >= 1.0:
		return "%.4f" % v
	elif abs(v) >= 0.001:
		return "%.6f" % v
	else:
		return "%.2e" % v

func _approx_equal(a: float, b: float) -> bool:
	if abs(b) < 0.0001:
		return abs(a) < tolerance
	return abs(a - b) / max(abs(b), 0.0001) < tolerance

# ======================== ТЕСТ A: Простая цепь ========================

func _test_A_simple_circuit() -> void:
	"""Источник 12В → резистор 100Ω → назад
	Ожидаемый ток: I = V/R = 12/100 = 0.12А"""
	print("")
	print("[Тест A] Простая цепь: 12В → 100Ω")
	_reset_simulation()
	
	# Создание узлов
	var n_plus: int = sim.create_node()    # + источника
	var n_r1: int = sim.create_node()      # между источником и резистором
	var n_minus: int = sim.create_node()   # - источника (ground)
	
	sim.set_node_ground(n_minus)
	
	# Источник 12В
	var src_id: int = sim.add_voltage_source(n_plus, n_minus, 12.0, self)
	
	# Резистор 100Ω
	var r1_id: int = sim.add_connection(n_r1, n_minus, 100.0, null)
	
	# Провод от + источника к резистору (очень низкое сопротивление)
	sim.add_connection(n_plus, n_r1, 0.001, null)
	
	# Расчёт
	sim.recalculate()
	
	var voltage_r1: float = sim.measure_voltage(n_r1, n_minus)
	var current_r1: float = sim.measure_current_through(r1_id)
	var src_current := 0.0
	if src_id >= 0:
		src_current = sim.voltage_sources[src_id]["current"]
	
	# Проверки
	_record_test("A: Напряжение на R1", _approx_equal(voltage_r1, 12.0), 12.0, voltage_r1, "В")
	_record_test("A: Ток через R1 (0.12А)", _approx_equal(abs(current_r1), 0.12), 0.12, abs(current_r1), "А")
	_record_test("A: Ток источника (0.12А)", _approx_equal(abs(src_current), 0.12), 0.12, abs(src_current), "А")

# ======================== ТЕСТ B: Последовательные резисторы ========================

func _test_B_series_resistors() -> void:
	"""Источник 12В → R1=100Ω → R2=100Ω → ground
	Общее R = 200Ω, I = 12/200 = 0.06А"""
	print("")
	print("[Тест B] Последовательные: 12В → 100Ω → 100Ω")
	_reset_simulation()
	
	var n_src_p: int = sim.create_node()
	var n_mid: int = sim.create_node()
	var n_src_n: int = sim.create_node()
	sim.set_node_ground(n_src_n)
	
	sim.add_voltage_source(n_src_p, n_src_n, 12.0, self)
	
	var r1_id: int = sim.add_connection(n_src_p, n_mid, 100.0, null)
	var r2_id: int = sim.add_connection(n_mid, n_src_n, 100.0, null)
	
	sim.recalculate()
	
	var v_r1: float = sim.measure_voltage(n_src_p, n_mid)
	var v_r2: float = sim.measure_voltage(n_mid, n_src_n)
	var current: float = sim.measure_current_through(r1_id)
	
	_record_test("B: V на R1 (6В)", _approx_equal(v_r1, 6.0), 6.0, v_r1, "В")
	_record_test("B: V на R2 (6В)", _approx_equal(v_r2, 6.0), 6.0, v_r2, "В")
	_record_test("B: Ток (0.06А)", _approx_equal(abs(current), 0.06), 0.06, abs(current), "А")

# ======================== ТЕСТ C: Параллельные резисторы ========================

func _test_C_parallel_resistors() -> void:
	"""Источник 12В → (R1=100Ω || R2=100Ω) → ground
	R_общ = 50Ω, I_общ = 12/50 = 0.24А, I_R1 = I_R2 = 0.12А"""
	print("")
	print("[Тест C] Параллельные: 12В → (100Ω || 100Ω)")
	_reset_simulation()
	
	var n_src_p: int = sim.create_node()
	var n_top: int = sim.create_node()   # верх параллели
	var n_bot: int = sim.create_node()   # низ параллели = ground
	sim.set_node_ground(n_bot)
	
	sim.add_voltage_source(n_src_p, n_bot, 12.0, self)
	sim.add_connection(n_src_p, n_top, 0.001, null)  # провод к точке разветвления
	
	var r1_id: int = sim.add_connection(n_top, n_bot, 100.0, null)
	var r2_id: int = sim.add_connection(n_top, n_bot, 100.0, null)
	
	sim.recalculate()
	
	var current_r1: float = sim.measure_current_through(r1_id)
	var current_r2: float = sim.measure_current_through(r2_id)
	var src_id := 0
	var src_current: float = abs(float(sim.voltage_sources[src_id]["current"])) if src_id < sim.voltage_sources.size() else 0.0
	
	_record_test("C: Ток R1 (0.12А)", _approx_equal(abs(current_r1), 0.12), 0.12, abs(current_r1), "А")
	_record_test("C: Ток R2 (0.12А)", _approx_equal(abs(current_r2), 0.12), 0.12, abs(current_r2), "А")
	_record_test("C: Общий ток (0.24А)", _approx_equal(src_current, 0.24), 0.24, src_current, "А")

# ======================== ТЕСТ D: Разомкнутая цепь ========================

func _test_D_open_circuit() -> void:
	"""Источник 12В → разомкнутый провод → резистор → ground
	Ток = 0 (нет замкнутой цепи)"""
	print("")
	print("[Тест D] Разомкнутая цепь")
	_reset_simulation()
	
	var n_src_p: int = sim.create_node()
	var n_floating: int = sim.create_node()  # "оборванный" узел
	var n_r: int = sim.create_node()
	var n_ground: int = sim.create_node()
	sim.set_node_ground(n_ground)
	
	sim.add_voltage_source(n_src_p, n_ground, 12.0, self)
	# Нет соединения между n_src_p и n_floating!
	sim.add_connection(n_floating, n_r, 100.0, null)  # резистор на "воздухе"
	sim.add_connection(n_r, n_ground, 0.001, null)
	
	sim.recalculate()
	
	var v_source: float = sim.measure_voltage(n_src_p, n_ground)
	var v_floating: float = sim.get_node_voltage(n_floating)
	
	_record_test("D: Напряжение источника (12В)", _approx_equal(v_source, 12.0), 12.0, v_source, "В")
	_record_test("D: Плавающий узел (0В)", _approx_equal(v_floating, 0.0), 0.0, v_floating, "В")

# ======================== ТЕСТ E: Короткое замыкание ========================

func _test_E_short_circuit() -> void:
	"""Источник 12В → короткое замыкание (очень низкое R)
	Должен обнаружить КЗ"""
	print("")
	print("[Тест E] Короткое замыкание")
	_reset_simulation()
	
	var n_plus: int = sim.create_node()
	var n_minus: int = sim.create_node()
	sim.set_node_ground(n_minus)
	
	sim.add_voltage_source(n_plus, n_minus, 12.0, self)
	sim.add_connection(n_plus, n_minus, 0.001, null)  # КЗ
	
	sim.recalculate()
	
	var src_current: float = abs(float(sim.voltage_sources[0]["current"]))
	
	_record_test("E: Большой ток КЗ (>100А)", src_current > 100.0, 1200.0, src_current, "А")

# ======================== ТЕСТ F: Делитель напряжения ========================

func _test_F_voltage_divider() -> void:
	"""Источник 12В → R1=100Ω → R2=300Ω → ground
	V_mid = 12 × 300/(100+300) = 9В"""
	print("")
	print("[Тест F] Делитель: 12В → 100Ω → 300Ω")
	_reset_simulation()
	
	var n_src_p: int = sim.create_node()
	var n_mid: int = sim.create_node()
	var n_ground: int = sim.create_node()
	sim.set_node_ground(n_ground)
	
	sim.add_voltage_source(n_src_p, n_ground, 12.0, self)
	sim.add_connection(n_src_p, n_mid, 100.0, null)
	sim.add_connection(n_mid, n_ground, 300.0, null)
	
	sim.recalculate()
	
	var v_mid: float = sim.measure_voltage(n_mid, n_ground)
	var v_r1: float = sim.measure_voltage(n_src_p, n_mid)
	var v_r2: float = sim.measure_voltage(n_mid, n_ground)
	
	_record_test("F: V на среднем узле (9В)", _approx_equal(v_mid, 9.0), 9.0, v_mid, "В")
	_record_test("F: V на R1 (3В)", _approx_equal(v_r1, 3.0), 3.0, v_r1, "В")
	_record_test("F: V на R2 (9В)", _approx_equal(v_r2, 9.0), 9.0, v_r2, "В")

# ======================== ТЕСТ G: Измерение сопротивления ========================

func _test_G_resistance_measurement() -> void:
	"""Два параллельных резистора: R_eq = 50Ω"""
	print("")
	print("[Тест G] Измерение R: 100Ω || 100Ω = 50Ω")
	_reset_simulation()
	
	var n_a: int = sim.create_node()
	var n_b: int = sim.create_node()
	
	sim.add_connection(n_a, n_b, 100.0, null)
	sim.add_connection(n_a, n_b, 100.0, null)
	
	sim.recalculate()
	
	var r_eq: float = sim.measure_resistance(n_a, n_b)
	
	_record_test("G: R экв. (50Ω)", _approx_equal(r_eq, 50.0), 50.0, r_eq, "Ω")

# ======================== ТЕСТ H: Несколько источников ========================

func _test_H_multiple_sources() -> void:
	"""Два источника: 10В и 5В через R=100Ω
	Ток = (10-5)/100 = 0.05А"""
	print("")
	print("[Тест H] Два источника: 10В -[100Ω]- 5В")
	_reset_simulation()
	
	var n1: int = sim.create_node()
	var n_mid: int = sim.create_node()
	var n2: int = sim.create_node()
	sim.set_node_ground(n2)
	
	sim.add_voltage_source(n1, n2, 10.0, self)
	sim.add_voltage_source(n2, n_mid, -5.0, self)  # n_mid = +5В относительно ground
	# Или: второй источник от ground к n_mid = 5В
	
	# Переделаем проще: два источника на двух концах резистора
	_reset_simulation()
	
	var na: int = sim.create_node()
	var nmid: int = sim.create_node()
	var nb: int = sim.create_node()
	sim.set_node_ground(nb)
	
	# Источник 1: +10В между na и nb
	sim.add_voltage_source(na, nb, 10.0, self)
	# Источник 2: +5В между nb и nmid (nmid = -5В относительно ground)
	# Или проще: источник между nmid и nb = 5В
	sim.add_voltage_source(nmid, nb, 5.0, self)
	
	# Резистор между na и nmid
	var r_id: int = sim.add_connection(na, nmid, 100.0, null)
	
	sim.recalculate()
	
	var v_na: float = sim.get_node_voltage(na)
	var v_nmid: float = sim.get_node_voltage(nmid)
	var current: float = sim.measure_current_through(r_id)
	
	_record_test("H: V node_a (10В)", _approx_equal(v_na, 10.0), 10.0, v_na, "В")
	_record_test("H: V node_mid (5В)", _approx_equal(v_nmid, 5.0), 5.0, v_nmid, "В")
	_record_test("H: Ток (0.05А)", _approx_equal(abs(current), 0.05), 0.05, abs(current), "А")

# ======================== ТЕСТ I: Отключение провода ========================

func _test_I_wire_disconnect() -> void:
	"""Создать цепь, затем удалить провод — ток должен стать 0"""
	print("")
	print("[Тест I] Отключение провода")
	_reset_simulation()
	
	var n1: int = sim.create_node()
	var n2: int = sim.create_node()
	var n3: int = sim.create_node()
	sim.set_node_ground(n3)
	
	sim.add_voltage_source(n1, n3, 12.0, self)
	var wire_id: int = sim.add_connection(n1, n2, 0.001, null)
	var r_id: int = sim.add_connection(n2, n3, 100.0, null)
	
	sim.recalculate()
	var current_before: float = abs(float(sim.measure_current_through(r_id)))
	
	# Удаляем провод
	sim.remove_connection(wire_id)
	sim.recalculate()
	var current_after: float = abs(float(sim.measure_current_through(r_id)))
	
	_record_test("I: Ток до отключения (0.12А)", _approx_equal(current_before, 0.12), 0.12, current_before, "А")
	_record_test("I: Ток после отключения (0А)", _approx_equal(current_after, 0.0), 0.0, current_after, "А")

# ======================== ТЕСТ J: Смешанная цепь ========================

func _test_J_mixed_circuit() -> void:
	"""Источник 12В → R1=100Ω → (R2=200Ω || R3=200Ω) → ground
	R23 = 100Ω, R_total = 200Ω, I_total = 0.06А
	V_mid = 12 - 0.06*100 = 6В"""
	print("")
	print("[Тест J] Смешанная: 12В → 100Ω → (200Ω || 200Ω)")
	_reset_simulation()
	
	var n_src: int = sim.create_node()
	var n_mid: int = sim.create_node()
	var n_gnd: int = sim.create_node()
	sim.set_node_ground(n_gnd)
	
	sim.add_voltage_source(n_src, n_gnd, 12.0, self)
	var r1_id: int = sim.add_connection(n_src, n_mid, 100.0, null)
	sim.add_connection(n_mid, n_gnd, 200.0, null)
	sim.add_connection(n_mid, n_gnd, 200.0, null)
	
	sim.recalculate()
	
	var v_mid: float = sim.get_node_voltage(n_mid)
	var current_r1: float = abs(float(sim.measure_current_through(r1_id)))
	
	_record_test("J: V средний (6В)", _approx_equal(v_mid, 6.0), 6.0, v_mid, "В")
	_record_test("J: Общий ток (0.06А)", _approx_equal(current_r1, 0.06), 0.06, current_r1, "А")
