extends RefCounted
class_name CircuitSolver

## Утилиты для расчёта электрических цепей
## Статические методы для типичных расчётов

# ======================== БАЗОВЫЕ ФОРМУЛЫ ========================

static func ohms_law_voltage(current: float, resistance: float) -> float:
	"""V = I × R"""
	return current * resistance

static func ohms_law_current(voltage: float, resistance: float) -> float:
	"""I = V / R"""
	if resistance <= 0.0001:
		return 0.0
	return voltage / resistance

static func ohms_law_resistance(voltage: float, current: float) -> float:
	"""R = V / I"""
	if abs(current) < 0.000001:
		return INF
	return voltage / current

static func power_watts(voltage: float, current: float) -> float:
	"""P = V × I"""
	return voltage * current

static func power_from_resistance(current: float, resistance: float) -> float:
	"""P = I² × R"""
	return current * current * resistance

# ======================== СОЕДИНЕНИЯ ========================

static func series_resistance(resistances: Array) -> float:
	"""Последовательное соединение: R_total = R1 + R2 + ..."""
	var total: float = 0.0
	for r in resistances:
		total += r
	return total

static func parallel_resistance(resistances: Array) -> float:
	"""Параллельное соединение: 1/R_total = 1/R1 + 1/R2 + ..."""
	if resistances.is_empty():
		return INF
	
	var reciprocal_sum: float = 0.0
	for r in resistances:
		if r > 0.0001:
			reciprocal_sum += 1.0 / r
	
	if reciprocal_sum < 0.000001:
		return INF
	return 1.0 / reciprocal_sum

static func series_capacitance(capacitances: Array) -> float:
	"""Последовательное соединение конденсаторов: 1/C_total = 1/C1 + 1/C2 + ..."""
	if capacitances.is_empty():
		return 0.0
	
	var reciprocal_sum: float = 0.0
	for c in capacitances:
		if c > 0.0:
			reciprocal_sum += 1.0 / c
	
	if reciprocal_sum < 0.000001:
		return 0.0
	return 1.0 / reciprocal_sum

static func parallel_capacitance(capacitances: Array) -> float:
	"""Параллельное соединение: C_total = C1 + C2 + ..."""
	var total: float = 0.0
	for c in capacitances:
		total += c
	return total

# ======================== ДЕЛИТЕЛЬ НАПРЯЖЕНИЯ ========================

static func voltage_divider(v_in: float, r1: float, r2: float) -> float:
	"""Делитель напряжения: V_out = V_in × R2 / (R1 + R2)"""
	var total_r: float = r1 + r2
	if total_r < 0.001:
		return 0.0
	return v_in * r2 / total_r

static func current_divider(i_total: float, r1: float, r2: float) -> float:
	"""Делитель тока: I_through_R1 = I_total × R2 / (R1 + R2)"""
	var total_r: float = r1 + r2
	if total_r < 0.001:
		return 0.0
	return i_total * r2 / total_r

# ======================== ТРАНСФОРМАТОР ========================

static func transformer_output_voltage(v_in: float, primary_turns: int, secondary_turns: int) -> float:
	"""Выходное напряжение трансформатора"""
	if primary_turns <= 0:
		return 0.0
	var ratio: float = float(secondary_turns) / float(primary_turns)
	return v_in * ratio

static func transformer_current(v_in: float, primary_turns: int, secondary_turns: int, load_resistance: float) -> float:
	"""Ток через нагрузку на выходе трансформатора"""
	var v_out := transformer_output_voltage(v_in, primary_turns, secondary_turns)
	if load_resistance <= 0.001:
		return 0.0
	return v_out / load_resistance

# ======================== ДИОД ========================

static func diode_voltage_drop(diode_type: String = "silicon") -> float:
	"""Падение напряжения на диоде"""
	match diode_type:
		"silicon": return 0.7
		"germanium": return 0.3
		"schottky": return 0.2
		"led_red": return 1.8
		"led_green": return 2.1
		"led_blue": return 3.0
		"led_white": return 3.3
		"led_yellow": return 2.0
		_: return 0.7

static func diode_is_forward_biased(anode_voltage: float, cathode_voltage: float, diode_type: String = "silicon") -> bool:
	"""Проверка прямого смещения диода"""
	var v_diff: float = anode_voltage - cathode_voltage
	return v_diff > diode_voltage_drop(diode_type)

# ======================== LED ========================

static func led_resistance(supply_voltage: float, led_voltage: float, led_current: float = 0.02) -> float:
	"""Расчёт ограничительного резистора для LED: R = (V_supply - V_led) / I_led"""
	if led_current <= 0.0001:
		return INF
	var v_drop: float = supply_voltage - led_voltage
	if v_drop <= 0.0:
		return 0.0
	return v_drop / led_current

# ======================== ФОРМАТИРОВАНИЕ ========================

static func format_resistance(ohms: float) -> String:
	if ohms >= 1000000.0:
		return "%.1f MΩ" % (ohms / 1000000.0)
	elif ohms >= 1000.0:
		return "%.1f kΩ" % (ohms / 1000.0)
	elif ohms >= 1.0:
		return "%.1f Ω" % ohms
	else:
		return "%.3f Ω" % ohms

static func format_voltage(volts: float) -> String:
	if abs(volts) >= 1000.0:
		return "%.1f kV" % (volts / 1000.0)
	elif abs(volts) >= 1.0:
		return "%.2f V" % volts
	elif abs(volts) >= 0.001:
		return "%.1f mV" % (volts * 1000.0)
	else:
		return "%.1f µV" % (volts * 1000000.0)

static func format_current(amps: float) -> String:
	if abs(amps) >= 1.0:
		return "%.3f A" % amps
	elif abs(amps) >= 0.001:
		return "%.1f mA" % (amps * 1000.0)
	else:
		return "%.1f µA" % (amps * 1000000.0)

static func format_capacitance(farads: float) -> String:
	if farads >= 0.001:
		return "%.1f mF" % (farads * 1000.0)
	elif farads >= 0.000001:
		return "%.1f µF" % (farads * 1000000.0)
	elif farads >= 0.000000001:
		return "%.1f nF" % (farads * 1000000000.0)
	else:
		return "%.1f pF" % (farads * 1000000000000.0)

static func format_power(watts: float) -> String:
	if watts >= 1000.0:
		return "%.1f kW" % (watts / 1000.0)
	elif watts >= 1.0:
		return "%.1f W" % watts
	elif watts >= 0.001:
		return "%.1f mW" % (watts * 1000.0)
	else:
		return "%.1f µW" % (watts * 1000000.0)
