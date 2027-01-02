extends Node

## Система пайки — создаёт паяные соединения между контактами
## Влияет на электрическую проводимость: непропай = высокое сопротивление,
## качественная пайка = низкое сопротивление (0.01-0.05 Ом)

enum SolderQuality {
	UNSOLDERED,     # Не пропаяно — высокое сопротивление
	COLD_SOLDER,    # Холодная пайка — нестабильное соединение
	GOOD_SOLDER,    # Качественная пайка — низкое сопротивление
	OVERHEATED,     # Перегрев — повреждение площадки
	REWORKED,       # Перепаяно (повторная пайка)
}

# Параметры качества пайки
const RESISTANCE_UNSOLDERED := 100000.0   # 100 кОм — практически разомкнуто
const RESISTANCE_COLD := 10.0             # 10 Ом — плохое соединение
const RESISTANCE_GOOD := 0.02             # 0.02 Ом — качественная пайка
const RESISTANCE_OVERHEATED := 50.0       # 50 Ом — повреждено

# Температура паяльника для качественной пайки
const OPTIMAL_TEMP_MIN := 300.0   # °C
const OPTIMAL_TEMP_MAX := 380.0   # °C
const OVERHEAT_TEMP := 420.0      # °C — выше = риск повреждения

# Время пайки
const SOLDER_TIME_MIN := 1.5   # сек — минимум для прогрева
const SOLDER_TIME_MAX := 4.0   # сек — дольше = перегрев

# Состояние пайки
var active_solder: bool = false
var solder_target: Node = null       # Текущая цель пайки
var solder_time: float = 0.0        # Время текущего процесса
var solder_temperature: float = 25.0

# Хранилище всех паяных соединений
# Ключ: "nodeA_nodeB", значение: {quality, resistance, timestamp}
var solder_joints: Dictionary = {}

# Ссылка на электрическую симуляцию
var sim: Node = null

signal solder_started(target: Node)
signal solder_progress(time: float, quality_hint: String)
signal solder_completed(joint_key: String, quality: int, resistance: float)
signal solder_removed(joint_key: String)
signal solder_error(message: String)

func _ready() -> void:
	add_to_group("soldering_system")
	print("[SolderingSystem] Система пайки инициализирована")

func _process(delta: float) -> void:
	if not active_solder:
		return
	
	# Получаем температуру от паяльной станции
	solder_temperature = _get_soldering_temperature()
	solder_time += delta
	
	# Подсказка по качеству
	var hint := _get_quality_hint()
	solder_progress.emit(solder_time, hint)
	
	# Автоматическое завершение при перегреве
	if solder_time > SOLDER_TIME_MAX * 1.5:
		_finish_solder(SolderQuality.OVERHEATED)
		solder_error.emit("Перегрев! Повреждение площадки")

func start_soldering(target: Node) -> bool:
	"""Начало процесса пайки"""
	if active_solder:
		solder_error.emit("Пайка уже идёт")
		return false
	
	# Проверка что паяльная станция включена
	var station := _get_soldering_station()
	if not station or not station.get("is_on"):
		solder_error.emit("Паяльная станция выключена!")
		return false
	
	solder_target = target
	active_solder = true
	solder_time = 0.0
	solder_temperature = station.get("current_temperature")
	
	solder_started.emit(target)
	print("[SolderingSystem] Пайка начата: ", target.name if target else "null")
	return true

func finish_soldering() -> Dictionary:
	"""Завершение процесса пайки — определение качества"""
	if not active_solder:
		return {}
	
	var quality := _determine_quality()
	_finish_solder(quality)
	
	var joint_key := _make_joint_key(solder_target)
	var resistance := _quality_to_resistance(quality)
	
	# Сохраняем соединение
	solder_joints[joint_key] = {
		"quality": quality,
		"resistance": resistance,
		"timestamp": Time.get_ticks_msec(),
	}
	
	# Применяем к электрической симуляции
	_apply_solder_to_circuit(joint_key, resistance)
	
	solder_completed.emit(joint_key, quality, resistance)
	print("[SolderingSystem] Пайка завершена: ", SolderQuality.keys()[quality],
		  " R=", resistance, "Ω")
	
	return {
		"quality": quality,
		"resistance": resistance,
		"joint_key": joint_key,
	}

func remove_solder(joint_key: String) -> bool:
	"""Удаление паяного соединения (демонтаж)"""
	if not solder_joints.has(joint_key):
		return false
	
	solder_joints.erase(joint_key)
	_remove_solder_from_circuit(joint_key)
	solder_removed.emit(joint_key)
	print("[SolderingSystem] Соединение удалено: ", joint_key)
	return true

func _finish_solder(quality: int) -> void:
	active_solder = false
	solder_target = null
	solder_time = 0.0

func _determine_quality() -> int:
	"""Определение качества пайки по температуре и времени"""
	var temp := solder_temperature
	var time := solder_time
	
	# Перегрев
	if temp > OVERHEAT_TEMP:
		return SolderQuality.OVERHEATED
	
	# Слишком короткое время — холодная пайка
	if time < SOLDER_TIME_MIN:
		return SolderQuality.COLD_SOLDER
	
	# Оптимальный диапазон
	if temp >= OPTIMAL_TEMP_MIN and temp <= OPTIMAL_TEMP_MAX:
		if time >= SOLDER_TIME_MIN and time <= SOLDER_TIME_MAX:
			return SolderQuality.GOOD_SOLDER
	
	# Температура ниже нормы
	if temp < OPTIMAL_TEMP_MIN:
		return SolderQuality.COLD_SOLDER
	
	# Температура выше нормы, но не перегрев
	if time > SOLDER_TIME_MAX:
		return SolderQuality.OVERHEATED
	
	return SolderQuality.GOOD_SOLDER

func _get_quality_hint() -> String:
	"""Подсказка для пользователя во время пайки"""
	var temp := solder_temperature
	var time := solder_time
	
	if temp < OPTIMAL_TEMP_MIN:
		return "Низкая температура! Подождите..."
	if temp > OVERHEAT_TEMP:
		return "ПЕРЕГРЕВ! Уберите паяльник!"
	if time < SOLDER_TIME_MIN:
		return "Держите... %.1f сек" % time
	if time <= SOLDER_TIME_MAX:
		return "✓ Хорошо! Отпустите"
	return "Долго! Уберите паяльник!"

func _quality_to_resistance(quality: int) -> float:
	match quality:
		SolderQuality.UNSOLDERED: return RESISTANCE_UNSOLDERED
		SolderQuality.COLD_SOLDER: return RESISTANCE_COLD
		SolderQuality.GOOD_SOLDER: return RESISTANCE_GOOD
		SolderQuality.OVERHEATED: return RESISTANCE_OVERHEATED
		SolderQuality.REWORKED: return RESISTANCE_COLD * 2.0
		_: return RESISTANCE_UNSOLDERED

func _apply_solder_to_circuit(joint_key: String, resistance: float) -> void:
	"""Применение паяного соединения к электрической цепи"""
	if not sim:
		sim = get_tree().get_first_node_in_group("electrical_simulation")
	if not sim:
		return
	
	# Парсим ключ для получения узлов
	var parts := joint_key.split("_")
	if parts.size() < 2:
		return
	
	var node_a := int(parts[0])
	var node_b := int(parts[1])
	
	# Создаём резистивное соединение с сопротивлением пайки
	if sim.has_method("add_resistance_connection"):
		sim.add_resistance_connection(node_a, node_b, resistance)
	else:
		# Fallback: обычное соединение (для совместимости)
		sim.add_connection(node_a, node_b)

func _remove_solder_from_circuit(joint_key: String) -> void:
	"""Удаление паяного соединения из цепи"""
	if not sim:
		sim = get_tree().get_first_node_in_group("electrical_simulation")
	if not sim:
		return
	
	var parts := joint_key.split("_")
	if parts.size() < 2:
		return
	
	var node_a := int(parts[0])
	var node_b := int(parts[1])
	
	sim.remove_connection_by_nodes(node_a, node_b)

func _make_joint_key(target: Node) -> String:
	"""Создание уникального ключа для соединения"""
	if target and target.has_method("get_electrical_nodes"):
		var nodes: Array = target.get_electrical_nodes()
		if nodes.size() >= 2:
			return "%d_%d" % [nodes[0], nodes[1]]
	return "unknown_%d" % Time.get_ticks_msec()

func _get_soldering_station() -> Node:
	return get_tree().get_first_node_in_group("soldering_station")

func _get_soldering_temperature() -> float:
	var station := _get_soldering_station()
	if station:
		return station.get("current_temperature")
	return 25.0

# === Запрос информации ===

func get_joint_info(joint_key: String) -> Dictionary:
	if solder_joints.has(joint_key):
		return solder_joints[joint_key]
	return {}

func get_all_joints() -> Dictionary:
	return solder_joints

func is_joint_soldered(node_a: int, node_b: int) -> bool:
	var key := "%d_%d" % [node_a, node_b]
	return solder_joints.has(key)

func get_joint_resistance(node_a: int, node_b: int) -> float:
	var key := "%d_%d" % [node_a, node_b]
	if solder_joints.has(key):
		return solder_joints[key].get("resistance", RESISTANCE_UNSOLDERED)
	return RESISTANCE_UNSOLDERED

# === Save/Load ===

func get_save_data() -> Dictionary:
	return {
		"solder_joints": solder_joints.duplicate(true),
	}

func load_save_data(data: Dictionary) -> void:
	if data.has("solder_joints"):
		solder_joints = data["solder_joints"]
		# Восстанавливаем все соединения в цепи
		if not sim:
			sim = get_tree().get_first_node_in_group("electrical_simulation")
		if sim:
			for key in solder_joints:
				var joint = solder_joints[key]
				_apply_solder_to_circuit(key, joint.get("resistance", 0.1))
