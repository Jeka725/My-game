extends Node

## Тесты динамических компонентов
## Проверяет конденсаторы, катушки, диоды, трансформаторы, AC, FPS-независимость

var sim: Node = null
var all_passed: bool = true
var test_results: Array = []
var tolerance: float = 0.05  # 5% для динамических тестов

func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	
	sim = get_tree().get_first_node_in_group("electrical_simulation")
	if not sim:
		print("[DynamicTests] ОШИБКА: ElectricalSimulation не найдена!")
		return
	
	print("")
	print("[DynamicTests] ═══════════════════════════════════")
	print("[DynamicTests] ТЕСТЫ ДИНАМИЧЕСКИХ КОМПОНЕНТОВ")
	print("[DynamicTests] ═══════════════════════════════════")
	
	_test_A_capacitor_charge()
	_test_B_capacitor_discharge()
	_test_C_inductor_current_ramp()
	_test_D_diode_forward()
	_test_E_diode_reverse()
	_test_F_led_brightness()
	_test_G_transformer_ratio()
	_test_H_ac_frequency()
	_test_I_ac_rms()
	_test_J_timestep_independence()
	
	print("")
	print("[DynamicTests] ═══════════════════════════════════")
	if all_passed:
		print("[DynamicTests] ВСЕ ДИНАМИЧЕСКИЕ ТЕСТЫ ПРОЙДЕНЫ ✓")
	else:
		var failed := test_results.filter(func(r): var d: Dictionary = r; return not d["passed"])
		print("[DynamicTests] ПРОВАЛЕНО: ", failed.size(), " из ", test_results.size())
	print("[DynamicTests] ═══════════════════════════════════")

func _reset() -> void:
	var ids: Array = []
	for id in sim.nodes:
		ids.append(id)
	for id in ids:
		sim.remove_node(id)
	sim.connections.clear()
	sim.voltage_sources.clear()
	sim.dynamic_components.clear()
	sim.next_node_id = 0
	sim.needs_recalc = false
	sim.simulation_time = 0.0
	sim.time_accumulator = 0.0

func _record(name: String, passed: bool, expected: float, actual: float, unit: String = "") -> void:
	test_results.append({"name": name, "passed": passed, "expected": expected, "actual": actual})
	if not passed:
		all_passed = false
	var s := "✓" if passed else "✗"
	print("  ", s, " ", name, ": ", _fmt(actual), " ", unit, " (ожидаемо: ", _fmt(expected), ")")

func _fmt(v: float) -> String:
	if abs(v) >= 1.0: return "%.4f" % v
	elif abs(v) >= 0.001: return "%.6f" % v
	else: return "%.2e" % v

func _approx(a: float, b: float) -> bool:
	if abs(b) < 0.001: return abs(a) < tolerance
	return abs(a - b) / max(abs(b), 0.001) < tolerance

# ======================== ТЕСТ A: Заряд конденсатора ========================

func _test_A_capacitor_charge() -> void:
	"""RC-цепь: 12В → R=1kΩ → C=1mF → GND
	tau = RC = 1s
	V_c(5τ) ≈ 12В × (1 - e^-5) ≈ 11.92В"""
	print("")
	print("[Тест A] RC-заряд: 12В → 1kΩ → 1mF")
	_reset()
	
	var cap := Node.new()
	cap.set_script(load("res://Scripts/CapacitorModel.gd"))
	cap.set("capacitance", 0.001)  # 1mF
	cap.set("esr", 0.1)
	add_child(cap)
	
	var n_src: int = sim.create_node()
	var n_mid: int = sim.create_node()
	var n_gnd: int = sim.create_node()
	sim.set_node_ground(n_gnd)
	
	sim.add_voltage_source(n_src, n_gnd, 12.0, self)
	sim.add_connection(n_src, n_mid, 1000.0, null)  # 1kΩ
	cap.setup([n_mid, n_gnd], sim)
	
	# Симуляция на 5τ = 5s
	var total_time := 5.0
	var dt := 0.001
	var steps := int(total_time / dt)
	for i in range(steps):
		cap.step(dt, sim)
	
	var v_cap: float = cap.get_stored_voltage()
	var expected_v: float = 12.0 * (1.0 - exp(-5.0))  # ≈ 11.92В
	var tau: float = cap.get_time_constant(1000.0)
	
	_record("A: V конденсатора после 5τ", _approx(v_cap, expected_v), expected_v, v_cap, "В")
	_record("A: tau = RC = 1.0с", _approx(tau, 1.0), 1.0, tau, "с")
	
	cap.queue_free()

# ======================== ТЕСТ B: Разряд конденсатора ========================

func _test_B_capacitor_discharge() -> void:
	"""Заряженный конденсатор 10В разряжается через 1kΩ
	V(t) = V0 × e^(-t/RC)
	V(3τ) = 10 × e^-3 ≈ 0.498В"""
	print("")
	print("[Тест B] RC-разряд: 10В → 1kΩ")
	_reset()
	
	var cap := Node.new()
	cap.set_script(load("res://Scripts/CapacitorModel.gd"))
	cap.set("capacitance", 0.001)
	cap.set("initial_voltage", 10.0)
	cap.set("esr", 0.1)
	add_child(cap)
	
	var n_a: int = sim.create_node()
	var n_b: int = sim.create_node()
	sim.set_node_ground(n_b)
	
	cap.setup([n_a, n_b], sim)
	# Разрядный резистор
	sim.add_connection(n_a, n_b, 1000.0, null)
	
	# Симуляция 3τ = 3s
	var total_time := 3.0
	var dt := 0.001
	for i in range(int(total_time / dt)):
		cap.step(dt, sim)
	
	var v_cap: float = cap.get_stored_voltage()
	var expected_v: float = 10.0 * exp(-3.0)  # ≈ 0.498В
	
	_record("B: V после 3τ разряда", _approx(v_cap, expected_v), expected_v, v_cap, "В")
	
	cap.queue_free()

# ======================== ТЕСТ C: Нарастание тока в катушке ========================

func _test_C_inductor_current_ramp() -> void:
	"""RL-цепь: 12В → R=100Ω → L=100mH → GND
	tau = L/R = 0.001s = 1мс
	I(5τ) ≈ V/R × (1-e^-5) ≈ 0.12 × 0.993 ≈ 0.119А"""
	print("")
	print("[Тест C] RL-нарастание: 12В → 100Ω → 100mH")
	_reset()
	
	var ind := Node.new()
	ind.set_script(load("res://Scripts/InductorModel.gd"))
	ind.set("inductance", 0.1)  # 100mH
	ind.set("dc_resistance", 1.0)
	add_child(ind)
	
	var n_src: int = sim.create_node()
	var n_mid: int = sim.create_node()
	var n_gnd: int = sim.create_node()
	sim.set_node_ground(n_gnd)
	
	sim.add_voltage_source(n_src, n_gnd, 12.0, self)
	sim.add_connection(n_src, n_mid, 100.0, null)
	ind.setup([n_mid, n_gnd], sim)
	
	# Симуляция
	var tau: float = 0.1 / (100.0 + 1.0)  # L / R_total
	var total_time: float = tau * 10.0
	var dt := 0.0001
	for i in range(int(total_time / dt)):
		ind.step(dt, sim)
	
	var current: float = ind.get_stored_current()
	var expected_i: float = (12.0 / 101.0) * (1.0 - exp(-10.0))
	
	_record("C: tau = L/R", _approx(tau, 0.1 / 101.0), 0.1 / 101.0, tau, "с")
	_record("C: I после 10τ", _approx(current, expected_i), expected_i, current, "А")
	
	ind.queue_free()

# ======================== ТЕСТ D: Диод прямое включение ========================

func _test_D_diode_forward() -> void:
	"""5В → R=100Ω → диод(0.7В) → GND
	V_R = 5-0.7 = 4.3В, I = 4.3/100 = 0.043А"""
	print("")
	print("[Тест D] Диод прямое: 5В → 100Ω → D")
	_reset()
	
	var diode := Node.new()
	diode.set_script(load("res://Scripts/DiodeModel.gd"))
	diode.set("diode_type", 0)  # Standard
	diode.set("forward_voltage", 0.7)
	add_child(diode)
	
	var n_src: int = sim.create_node()
	var n_r: int = sim.create_node()
	var n_d: int = sim.create_node()
	var n_gnd: int = sim.create_node()
	sim.set_node_ground(n_gnd)
	
	sim.add_voltage_source(n_src, n_gnd, 5.0, self)
	sim.add_connection(n_src, n_r, 100.0, null)
	diode.setup([n_r, n_gnd], sim)
	
	# Несколько шагов для стабилизации
	for i in range(10):
		sim.recalculate()
		diode.step(0.001, sim)
	
	var is_conducting: bool = diode.is_conducting()
	var current: float = diode.get_current()
	
	_record("D: Диод проводит", is_conducting == true, 1.0, 1.0 if is_conducting else 0.0, "")
	_record("D: I > 0 (прямой)", current > 0.0, 0.043, current, "А")
	
	diode.queue_free()

# ======================== ТЕСТ E: Диод обратное включение ========================

func _test_E_diode_reverse() -> void:
	"""Диод в обратном направлении — ток ≈ 0"""
	print("")
	print("[Тест E] Диод обратное: -5В на аноде")
	_reset()
	
	var diode := Node.new()
	diode.set_script(load("res://Scripts/DiodeModel.gd"))
	diode.set("diode_type", 0)
	add_child(diode)
	
	var n_src: int = sim.create_node()
	var n_gnd: int = sim.create_node()
	sim.set_node_ground(n_gnd)
	
	# -5В (минус на аноде)
	sim.add_voltage_source(n_gnd, n_src, 5.0, self)
	diode.setup([n_src, n_gnd], sim)  # Анод на минусе
	
	sim.recalculate()
	diode.step(0.001, sim)
	
	var is_conducting: bool = diode.is_conducting()
	var current: float = diode.get_current()
	
	_record("E: Диод НЕ проводит", is_conducting == false, 0.0, 1.0 if is_conducting else 0.0, "")
	_record("E: I ≈ 0 (обратный)", _approx(current, 0.0), 0.0, current, "А")
	
	diode.queue_free()

# ======================== ТЕСТ F: LED яркость ========================

func _test_F_led_brightness() -> void:
	"""LED красный: Vf=1.8В, Imax=20мА
	12В → R=510Ω → LED → GND
	I ≈ (12-1.8)/510 ≈ 0.02А = 20мА
	Brightness ≈ 1.0"""
	print("")
	print("[Тест F] LED красный: яркость от тока")
	_reset()
	
	var led := Node.new()
	led.set_script(load("res://Scripts/DiodeModel.gd"))
	led.set("diode_type", 3)  # LED_RED
	add_child(led)
	
	var n_src: int = sim.create_node()
	var n_gnd: int = sim.create_node()
	sim.set_node_ground(n_gnd)
	
	sim.add_voltage_source(n_src, n_gnd, 12.0, self)
	sim.add_connection(n_src, n_gnd, 510.0, null)  # R=510Ω
	led.setup([n_src, n_gnd], sim)
	
	for i in range(10):
		sim.recalculate()
		led.step(0.001, sim)
	
	var brightness: float = led.get_brightness()
	var is_conducting: bool = led.is_conducting()
	
	_record("F: LED проводит", is_conducting == true, 1.0, 1.0 if is_conducting else 0.0, "")
	_record("F: Яркость > 0", brightness > 0.0, 0.5, brightness, "")
	
	led.queue_free()

# ======================== ТЕСТ G: Коэффициент трансформации ========================

func _test_G_transformer_ratio() -> void:
	"""Трансформатор 100:50 → V_out = V_in × 0.5
	V_in = 12В → V_out ≈ 6В"""
	print("")
	print("[Тест G] Трансформатор 100:50")
	_reset()
	
	var xfmr := Node.new()
	xfmr.set_script(load("res://Scripts/TransformerModel.gd"))
	xfmr.set("primary_turns", 100)
	xfmr.set("secondary_turns", 50)
	xfmr.set("coupling_coefficient", 0.95)
	add_child(xfmr)
	
	var n_p1: int = sim.create_node()
	var n_p2: int = sim.create_node()
	var n_s1: int = sim.create_node()
	var n_s2: int = sim.create_node()
	sim.set_node_ground(n_p2)
	sim.set_node_ground(n_s2)
	
	sim.add_voltage_source(n_p1, n_p2, 12.0, self)
	xfmr.setup([n_p1, n_p2], [n_s1, n_s2], sim)
	
	sim.recalculate()
	xfmr.step(0.001, sim)
	
	var v_out: float = xfmr.get_secondary_voltage()
	var ratio: float = xfmr.get_turns_ratio()
	var expected_v: float = 12.0 * ratio * 0.95  # с учётом coupling
	
	_record("G: Коэффициент = 0.5", _approx(ratio, 0.5), 0.5, ratio, "")
	_record("G: V_out ≈ 5.7В", _approx(v_out, expected_v), expected_v, v_out, "В")
	
	xfmr.queue_free()

# ======================== ТЕСТ H: AC частота ========================

func _test_H_ac_frequency() -> void:
	"""AC источник: A=10В, f=50Гц
	Через 10мс (полпериода) напряжение должно сменить знак"""
	print("")
	print("[Тест H] AC 50Гц")
	_reset()
	
	var n_a: int = sim.create_node()
	var n_b: int = sim.create_node()
	sim.set_node_ground(n_b)
	
	sim.add_ac_voltage_source(n_a, n_b, 10.0, 50.0, 0.0, self)
	
	# Проверяем через четверть периода (5мс)
	sim.simulation_time = 0.005  # 5мс = T/4
	sim._update_ac_sources()
	
	var v_quarter: float = sim.get_node_voltage(n_a)
	var expected_quarter: float = 10.0 * sin(2.0 * PI * 50.0 * 0.005)  # = 10 sin(π/2) = 10В
	
	_record("H: V через T/4 (≈10В)", _approx(v_quarter, expected_quarter), expected_quarter, v_quarter, "В")
	
	# Через полпериода (10мс) — напряжение = 0
	sim.simulation_time = 0.01
	sim._update_ac_sources()
	var v_half: float = sim.get_node_voltage(n_a)
	
	_record("H: V через T/2 (≈0В)", _approx(v_half, 0.0), 0.0, v_half, "В")

# ======================== ТЕСТ I: AC RMS ========================

func _test_I_ac_rms() -> void:
	"""AC амплитуда 10В → RMS = 10/√2 ≈ 7.07В"""
	print("")
	print("[Тест I] AC RMS")
	_reset()
	
	var n_a: int = sim.create_node()
	var n_b: int = sim.create_node()
	sim.set_node_ground(n_b)
	
	sim.add_ac_voltage_source(n_a, n_b, 10.0, 50.0, 0.0, self)
	sim.recalculate()
	
	var rms: float = sim.get_ac_rms_voltage(n_a, n_b)
	var expected_rms: float = 10.0 / sqrt(2.0)
	
	_record("I: RMS = A/√2", _approx(rms, expected_rms), expected_rms, rms, "В")

# ======================== ТЕСТ J: Независимость от временного шага ========================

func _test_J_timestep_independence() -> void:
	"""RC-цепь при разных dt должна дать одинаковый результат"""
	print("")
	print("[Тест J] Независимость от FPS")
	
	# Тест 1: dt = 1мс
	var v_1ms := _run_rc_test(0.001)
	
	# Тест 2: dt = 0.1мс
	_reset()
	var v_01ms := _run_rc_test(0.0001)
	
	# Тест 3: dt = 5мс
	_reset()
	var v_5ms := _run_rc_test(0.005)
	
	_record("J: dt=1мс vs dt=0.1мс", _approx(v_1ms, v_01ms), v_01ms, v_1ms, "В")
	_record("J: dt=5мс vs dt=0.1мс", abs(v_5ms - v_01ms) < 0.5, v_01ms, v_5ms, "В")

func _run_rc_test(dt: float) -> float:
	"""Запуск RC-теста с заданным dt"""
	_reset()
	
	var cap := Node.new()
	cap.set_script(load("res://Scripts/CapacitorModel.gd"))
	cap.set("capacitance", 0.001)
	cap.set("esr", 0.1)
	add_child(cap)
	
	var n_src: int = sim.create_node()
	var n_mid: int = sim.create_node()
	var n_gnd: int = sim.create_node()
	sim.set_node_ground(n_gnd)
	
	sim.add_voltage_source(n_src, n_gnd, 12.0, self)
	sim.add_connection(n_src, n_mid, 1000.0, null)
	cap.setup([n_mid, n_gnd], sim)
	
	var total_time := 2.0
	var steps := int(total_time / dt)
	for i in range(steps):
		cap.step(dt, sim)
	
	var result: float = cap.get_stored_voltage()
	cap.queue_free()
	return result
