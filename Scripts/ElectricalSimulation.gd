extends Node
class_name ElectricalSimulation

## Центральная электрическая симуляция
## MNA-решатель для DC + динамические компоненты для переходных процессов
## Поддерживает: R, C, L, диоды, LED, трансформаторы, AC

# Граф электрических узлов
var nodes: Dictionary = {}
var connections: Array = []
var next_node_id: int = 0
var needs_recalc: bool = false

# Источники напряжения
var voltage_sources: Array = []

# Время для AC и динамических компонентов
var simulation_time: float = 0.0
var use_ac: bool = false

# Динамические компоненты (конденсаторы, катушки, диоды)
var dynamic_components: Array = []  # Все объекты с методом step(delta, sim)
var simulation_timestep: float = 0.001  # 1 мс фиксированный шаг
var time_accumulator: float = 0.0
var max_steps_per_frame: int = 20  # Ограничение для Android

# События
signal circuit_changed()
signal short_circuit_detected(path: Array)
signal overload_detected(source: Node, current: float)
signal simulation_step(time: float)

func _ready() -> void:
	add_to_group("electrical_simulation")
	print("[ElectricalSimulation] MNA-решатель + динамические компоненты инициализирован")

func _process(delta: float) -> void:
	# Ограничение delta для стабильности
	delta = min(delta, 0.05)
	
	if needs_recalc:
		recalculate()
	
	# AC обновление
	if use_ac:
		simulation_time += delta
		_update_ac_sources()
	
	# Динамические компоненты — фиксированный временной шаг
	if dynamic_components.size() > 0:
		time_accumulator += delta
		var steps := 0
		while time_accumulator >= simulation_timestep and steps < max_steps_per_frame:
			_step_dynamic_components(simulation_timestep)
			time_accumulator -= simulation_timestep
			steps += 1
		if steps > 0:
			emit_signal("simulation_step", simulation_time)

# ======================== УПРАВЛЕНИЕ УЗЛАМИ ========================

func create_node() -> int:
	var id := next_node_id
	next_node_id += 1
	nodes[id] = {"id": id, "voltage": 0.0, "is_ground": false, "connected_wires": [], "connected_components": []}
	_request_recalc()
	return id

func remove_node(node_id: int) -> void:
	if not nodes.has(node_id):
		return
	# Удаление всех соединений с этим узлом
	var to_remove: Array = []
	for i in range(connections.size()):
		if connections[i] != null and (connections[i]["node_a"] == node_id or connections[i]["node_b"] == node_id):
			to_remove.append(i)
	to_remove.reverse()
	for idx in to_remove:
		connections[idx] = null
	# Удаление источников
	var src_remove: Array = []
	for i in range(voltage_sources.size()):
		if voltage_sources[i]["node_plus"] == node_id or voltage_sources[i]["node_minus"] == node_id:
			src_remove.append(i)
	src_remove.reverse()
	for idx in src_remove:
		voltage_sources.remove_at(idx)
	nodes.erase(node_id)
	_request_recalc()

func merge_nodes(node_a: int, node_b: int) -> int:
	"""Объединение двух узлов (при подключении провода)"""
	if node_a == node_b:
		return node_a
	if not nodes.has(node_a) or not nodes.has(node_b):
		return -1
	# Перенаправляем все соединения из B в A
	for conn in connections:
		if conn == null:
			continue
		var c: Dictionary = conn
		if c["node_a"] == node_b:
			c["node_a"] = node_a
		if c["node_b"] == node_b:
			c["node_b"] = node_a
	for src in voltage_sources:
		var s: Dictionary = src
		if s["node_plus"] == node_b:
			s["node_plus"] = node_a
		if s["node_minus"] == node_b:
			s["node_minus"] = node_a
	# Перенос данных
	if nodes.has(node_b):
		for comp in nodes[node_b].get("connected_components", []):
			nodes[node_a]["connected_components"].append(comp)
		for wire in nodes[node_b].get("connected_wires", []):
			nodes[node_a]["connected_wires"].append(wire)
		if nodes[node_b]["is_ground"]:
			nodes[node_a]["is_ground"] = true
	nodes.erase(node_b)
	_request_recalc()
	return node_a

func set_node_ground(node_id: int, is_ground: bool = true) -> void:
	if nodes.has(node_id):
		nodes[node_id]["is_ground"] = is_ground
		_request_recalc()

func get_node_voltage(node_id: int) -> float:
	if nodes.has(node_id):
		return nodes[node_id]["voltage"]
	return 0.0

# ======================== СОЕДИНЕНИЯ ========================

func add_connection(node_a: int, node_b: int, resistance: float = 0.001, source: Node = null) -> int:
	if node_a == node_b:
		return -1
	if not nodes.has(node_a) or not nodes.has(node_b):
		return -1
	var conn_id := connections.size()
	connections.append({
		"id": conn_id, "node_a": node_a, "node_b": node_b,
		"resistance": max(resistance, 0.0001), "source": source, "current": 0.0,
	})
	nodes[node_a]["connected_wires"].append(conn_id)
	nodes[node_b]["connected_wires"].append(conn_id)
	_request_recalc()
	return conn_id

func remove_connection(conn_id: int) -> void:
	if conn_id < 0 or conn_id >= connections.size() or connections[conn_id] == null:
		return
	var conn: Dictionary = connections[conn_id]
	var na: int = conn["node_a"]
	var nb: int = conn["node_b"]
	if nodes.has(na):
		nodes[na]["connected_wires"].erase(conn_id)
	if nodes.has(nb):
		nodes[nb]["connected_wires"].erase(conn_id)
	connections[conn_id] = null
	_request_recalc()

func add_resistance_connection(node_a: int, node_b: int, resistance: float) -> int:
	"""Создание соединения с заданным сопротивлением (для пайки и т.д.)"""
	return add_connection(node_a, node_b, resistance, null)

func remove_connection_by_nodes(node_a: int, node_b: int) -> void:
	"""Удаление соединения между двумя узлами"""
	for i in range(connections.size()):
		if connections[i] == null:
			continue
		var conn: Dictionary = connections[i]
		if (conn["node_a"] == node_a and conn["node_b"] == node_b) or \
		   (conn["node_a"] == node_b and conn["node_b"] == node_a):
			remove_connection(conn["id"])
			return

func add_component_connection(node_a: int, node_b: int, component: Node) -> int:
	var resistance: float = _get_component_resistance(component)
	var conn_id := add_connection(node_a, node_b, resistance, component)
	if conn_id >= 0:
		if nodes.has(node_a):
			nodes[node_a]["connected_components"].append(component)
		if nodes.has(node_b):
			nodes[node_b]["connected_components"].append(component)
	return conn_id

func _get_component_resistance(component: Node) -> float:
	if component and component.get("resistance") != null:
		return max(component.get("resistance"), 0.001)
	return 1.0

# ======================== ИСТОЧНИКИ ========================

func add_voltage_source(node_plus: int, node_minus: int, voltage: float, source: Node) -> int:
	if not nodes.has(node_plus) or not nodes.has(node_minus):
		return -1
	var src_id := voltage_sources.size()
	voltage_sources.append({"id": src_id, "node_plus": node_plus, "node_minus": node_minus, "voltage": voltage, "source": source, "current": 0.0})
	_request_recalc()
	return src_id

func update_voltage_source(source: Node, voltage: float) -> void:
	for src in voltage_sources:
		if src["source"] == source:
			src["voltage"] = voltage
			_request_recalc()
			return

func remove_voltage_source(source: Node) -> void:
	for i in range(voltage_sources.size()):
		if voltage_sources[i]["source"] == source:
			voltage_sources.remove_at(i)
			_request_recalc()
			return

# ======================== MNA-РЕШАТЕЛЬ ========================

func recalculate() -> void:
	"""Пересчёт через модифицированный узловой анализ"""
	if not needs_recalc:
		return
	needs_recalc = false
	
	# Сброс
	for node_id in nodes:
		nodes[node_id]["voltage"] = 0.0
	for conn in connections:
		if conn != null:
			var c: Dictionary = conn
			c["current"] = 0.0
	for src in voltage_sources:
		var s: Dictionary = src
		s["current"] = 0.0
	
	# Проверка КЗ
	_check_short_circuits()
	
	# Решение цепи
	_solve_mna()
	
	# Расчёт токов
	_calculate_currents()
	
	emit_signal("circuit_changed")

func _solve_mna() -> void:
	"""Метод модифицированного узлового анализа (MNA)
	
	Для N узлов и M источников напряжения:
	Матрица G (N+M) x (N+M), вектор I (N+M)
	G * V = I
	
	Блоки:
	[G  B] [V]   [I]
	[C  D] [J] = [E]
	
	G — проводимости (N x N)
	B — связи источников с узлами (N x M)
	C — транспонированное B (M x N)
	D — нулевое (M x M)
	I — внешние токи (N)
	E — напряжения источников (M)
	"""
	
	# Сбор активных узлов (не ground)
	var active_nodes: Array = []
	var ground_nodes: Array = []
	for node_id in nodes:
		if nodes[node_id]["is_ground"]:
			ground_nodes.append(node_id)
		else:
			active_nodes.append(node_id)
	
	var n := active_nodes.size()
	var m := voltage_sources.size()
	
	if n == 0:
		# Все узлы — земля
		return
	
	if n == 1 and m == 0:
		# Один узел, нет источников
		return
	
	# Создание индексной карты
	var node_index: Dictionary = {}
	for i in range(n):
		node_index[active_nodes[i]] = i
	
	# Размеры матрицы
	var size: int = n + m
	
	# Инициализация матрицы G и вектора I
	var G: Array = []  # size x size
	var I_vec: Array = []  # size
	
	for i in range(size):
		G.append([])
		for j in range(size):
			G[i].append(0.0)
		I_vec.append(0.0)
	
	# Заполнение блока проводимостей G (резисторы)
	for conn in connections:
		if conn == null:
			continue
		var c: Dictionary = conn
		var na: int = c["node_a"]
		var nb: int = c["node_b"]
		var conductance: float = 1.0 / conn["resistance"]
		
		var idx_a: int = node_index.get(na, -1)
		var idx_b: int = node_index.get(nb, -1)
		
		if idx_a >= 0 and idx_b >= 0:
			# Оба узла активны
			G[idx_a][idx_a] += conductance
			G[idx_b][idx_b] += conductance
			G[idx_a][idx_b] -= conductance
			G[idx_b][idx_a] -= conductance
		elif idx_a >= 0:
			# nb — ground
			G[idx_a][idx_a] += conductance
		elif idx_b >= 0:
			# na — ground
			G[idx_b][idx_b] += conductance
	
	# Заполнение блоков B, C для источников напряжения
	for src_idx in range(m):
		var src: Dictionary = voltage_sources[src_idx]
		var np_idx: int = node_index.get(src["node_plus"], -1)
		var nm_idx: int = node_index.get(src["node_minus"], -1)
		var col: int = n + src_idx
		
		# B: связь источника с узлами
		if np_idx >= 0:
			G[np_idx][col] = 1.0
			G[col][np_idx] = 1.0
		if nm_idx >= 0:
			G[nm_idx][col] = -1.0
			G[col][nm_idx] = -1.0
		
		# E: напряжение источника (правая часть)
		I_vec[col] = src["voltage"]
	
	# Решение системы G * x = I
	var solution: Array = _solve_linear_system(G, I_vec, size)
	
	if solution.is_empty():
		return
	
	# Извлечение напряжений
	for i in range(n):
		nodes[active_nodes[i]]["voltage"] = solution[i]
	
	# Установка ground
	for node_id in ground_nodes:
		nodes[node_id]["voltage"] = 0.0
	
	# Извлечение токов источников
	for src_idx in range(m):
		voltage_sources[src_idx]["current"] = solution[n + src_idx]

func _solve_linear_system(A: Array, b: Array, size: int) -> Array:
	"""Решение системы линейных уравнений методом Гаусса с выбором ведущего элемента"""
	if size == 0:
		return []
	
	# Создание расширенной матрицы [A | b]
	var aug: Array = []
	for i in range(size):
		aug.append([])
		for j in range(size):
			aug[i].append(A[i][j])
		aug[i].append(b[i])
	
	# Прямой ход (приведение к треугольному виду)
	for col in range(size):
		# Выбор ведущего элемента (частичный выбор)
		var max_val: float = abs(aug[col][col])
		var max_row: int = col
		for row in range(col + 1, size):
			if abs(aug[row][col]) > max_val:
				max_val = abs(aug[row][col])
				max_row = row
		
		if max_val < 1e-12:
			# Матрица вырождена — цепь разомкнута
			# Заполняем нулями
			var result: Array = []
			for i in range(size):
				result.append(0.0)
			return result
		
		# Перестановка строк
		if max_row != col:
			var temp: Array = aug[col]
			aug[col] = aug[max_row]
			aug[max_row] = temp
		
		# Исключение
		var pivot: float = aug[col][col]
		for row in range(col + 1, size):
			var factor: float = aug[row][col] / pivot
			for j in range(col, size + 1):
				aug[row][j] -= factor * aug[col][j]
	
	# Обратный ход
	var x: Array = []
	for i in range(size):
		x.append(0.0)
	
	for i in range(size - 1, -1, -1):
		if abs(aug[i][i]) < 1e-12:
			x[i] = 0.0
			continue
		var sum: float = 0.0
		for j in range(i + 1, size):
			sum += aug[i][j] * x[j]
		x[i] = (aug[i][size] - sum) / aug[i][i]
	
	return x

func _calculate_currents() -> void:
	"""Расчёт токов через соединения по закону Ома"""
	for conn in connections:
		if conn == null:
			continue
		var c: Dictionary = conn
		var na: int = c["node_a"]
		var nb: int = c["node_b"]
		if not nodes.has(na) or not nodes.has(nb):
			continue
		var v_diff: float = nodes[na]["voltage"] - nodes[nb]["voltage"]
		if c["resistance"] > 0.00001:
			c["current"] = v_diff / c["resistance"]
		else:
			conn["current"] = 0.0

# ======================== КЗ ========================

func _check_short_circuits() -> void:
	for src in voltage_sources:
		var s: Dictionary = src
		var np: int = s["node_plus"]
		var nm: int = s["node_minus"]
		if _are_nodes_connected_with_low_resistance(np, nm):
			var path: Array = _find_path(np, nm)
			emit_signal("short_circuit_detected", path)
			s["current"] = float(s["voltage"]) / 0.01
			var s_source = s["source"]
			if s_source and s_source.has_method("on_overload"):
				s_source.on_overload(float(s["current"]))
			emit_signal("overload_detected", s_source, float(s["current"]))

func _are_nodes_connected_with_low_resistance(node_a: int, node_b: int, threshold: float = 0.1) -> bool:
	if node_a == node_b:
		return false
	var visited: Dictionary = {}
	var queue: Array = [{"node": node_a, "r": 0.0}]
	while queue.size() > 0:
		var cur = queue.pop_front()
		if cur["node"] in visited:
			continue
		visited[cur["node"]] = true
		if cur["node"] == node_b and cur["r"] < threshold:
			return true
		for conn in connections:
			if conn == null:
				continue
			var cd: Dictionary = conn
			var other: int = -1
			if cd["node_a"] == cur["node"]:
				other = cd["node_b"]
			elif cd["node_b"] == cur["node"]:
				other = cd["node_a"]
			if other >= 0 and other not in visited:
				queue.append({"node": other, "r": float(cur["r"]) + float(cd["resistance"])})
	return false

func _find_path(from_node: int, to_node: int) -> Array:
	var visited: Dictionary = {}
	var parent: Dictionary = {}
	var queue: Array = [from_node]
	visited[from_node] = true
	while queue.size() > 0:
		var cur: int = queue.pop_front()
		if cur == to_node:
			var path: Array = []
			var n: int = to_node
			while n != from_node:
				path.push_front(n)
				n = parent[n]
			path.push_front(from_node)
			return path
		for conn in connections:
			if conn == null:
				continue
			var cd: Dictionary = conn
			var other: int = -1
			if cd["node_a"] == cur:
				other = cd["node_b"]
			elif cd["node_b"] == cur:
				other = cd["node_a"]
			if other >= 0 and other not in visited:
				visited[other] = true
				parent[other] = cur
				queue.append(other)
	return []

# ======================== API ДЛЯ ПРИБОРОВ ========================

func measure_voltage(node_a: int, node_b: int) -> float:
	recalculate()
	return get_node_voltage(node_a) - get_node_voltage(node_b)

func measure_current_through(connection_id: int) -> float:
	recalculate()
	if connection_id >= 0 and connection_id < connections.size() and connections[connection_id] != null:
		return connections[connection_id].get("current", 0.0)
	return 0.0

func measure_resistance(node_a: int, node_b: int) -> float:
	"""Измерение эквивалентного сопротивления (без источников)"""
	if node_a == node_b:
		return 0.0
	if not nodes.has(node_a) or not nodes.has(node_b):
		return INF
	# Проверка连通ности
	if not _are_nodes_connected(node_a, node_b):
		return INF
	return _find_equivalent_resistance(node_a, node_b)

func _are_nodes_connected(node_a: int, node_b: int) -> bool:
	if node_a == node_b:
		return true
	var visited: Dictionary = {}
	var stack: Array = [node_a]
	while stack.size() > 0:
		var cur: int = stack.pop_back()
		if cur == node_b:
			return true
		if cur in visited:
			continue
		visited[cur] = true
		for conn in connections:
			if conn == null:
				continue
			var cd: Dictionary = conn
			var other: int = -1
			if cd["node_a"] == cur:
				other = cd["node_b"]
			elif cd["node_b"] == cur:
				other = cd["node_a"]
			if other >= 0 and other not in visited:
				stack.append(other)
	return false

func _find_equivalent_resistance(from_node: int, to_node: int) -> float:
	"""Поиск эквивалентного сопротивления между двумя узлами"""
	# Используем простой метод: инжектируем ток 1А и измеряем напряжение
	# Для упрощения — используем суммирование параллельных/последовательных путей
	
	# BFS для нахождения всех путей и их сопротивлений
	var all_paths: Array = _find_all_paths(from_node, to_node)
	if all_paths.is_empty():
		return INF
	
	# Все пути параллельны
	var total_conductance: float = 0.0
	for path_r in all_paths:
		if path_r > 0.0001:
			total_conductance += 1.0 / path_r
	
	if total_conductance < 1e-12:
		return INF
	return 1.0 / total_conductance

func _find_all_paths(from_node: int, to_node: int, max_paths: int = 20) -> Array:
	"""Поиск всех простых путей между узлами (для расчёта R)"""
	var results: Array = []
	var visited: Dictionary = {}
	_dfs_paths(from_node, to_node, visited, 0.0, results, max_paths)
	return results

func _dfs_paths(current: int, target: int, visited: Dictionary, accumulated_r: float, results: Array, max_paths: int) -> void:
	if results.size() >= max_paths:
		return
	if current == target:
		results.append(accumulated_r)
		return
	visited[current] = true
	for conn in connections:
		if conn == null:
			continue
		var cd: Dictionary = conn
		var other: int = -1
		if cd["node_a"] == current:
			other = cd["node_b"]
		elif cd["node_b"] == current:
			other = cd["node_a"]
		if other >= 0 and other not in visited:
			_dfs_paths(other, target, visited, accumulated_r + conn["resistance"], results, max_paths)
	visited.erase(current)

func check_continuity(node_a: int, node_b: int) -> bool:
	return _are_nodes_connected(node_a, node_b)

# ======================== AC ПОДДЕРЖКА ========================

func add_ac_voltage_source(node_plus: int, node_minus: int, amplitude: float, frequency: float, phase: float, source: Node) -> int:
	"""Добавление источника переменного напряжения"""
	var src_id := add_voltage_source(node_plus, node_minus, amplitude, source)
	if src_id >= 0:
		voltage_sources[src_id]["is_ac"] = true
		voltage_sources[src_id]["frequency"] = frequency
		voltage_sources[src_id]["phase"] = phase
		voltage_sources[src_id]["amplitude"] = amplitude
		use_ac = true
	return src_id

func _update_ac_sources() -> void:
	"""Обновление мгновенных значений AC источников"""
	var changed := false
	for src in voltage_sources:
		var s: Dictionary = src
		if s.get("is_ac", false):
			var freq: float = s.get("frequency", 50.0)
			var amp: float = s.get("amplitude", s["voltage"])
			var phase: float = s.get("phase", 0.0)
			var instant_v: float = amp * sin(2.0 * PI * freq * simulation_time + phase)
			if abs(instant_v - float(s["voltage"])) > 0.001:
				s["voltage"] = instant_v
				changed = true
	if changed:
		needs_recalc = true

# ======================== ДИНАМИЧЕСКИЕ КОМПОНЕНТЫ ========================

func register_dynamic_component(component: Node) -> void:
	"""Регистрация динамического компонента (конденсатор, катушка, диод)"""
	if component not in dynamic_components:
		dynamic_components.append(component)
		_request_recalc()

func unregister_dynamic_component(component: Node) -> void:
	"""Удаление динамического компонента"""
	dynamic_components.erase(component)
	_request_recalc()

func _step_dynamic_components(dt: float) -> void:
	"""Шаг интегрирования динамических компонентов"""
	# Сначала пересчитываем DC состояние
	if needs_recalc:
		recalculate()
	
	# Затем обновляем каждый динамический компонент
	for comp in dynamic_components:
		if is_instance_valid(comp) and comp.has_method("step"):
			comp.step(dt, self)

func get_simulation_time() -> float:
	return simulation_time

func set_simulation_timestep(timestep: float) -> void:
	simulation_timestep = clamp(timestep, 0.0001, 0.01)

func get_ac_rms_voltage(node_plus: int, node_minus: int) -> float:
	"""Получение RMS напряжения AC"""
	var peak := measure_voltage(node_plus, node_minus)
	return abs(peak) / sqrt(2.0)

# ======================== ПЕРЕЗАПРОС ========================

func _request_recalc() -> void:
	needs_recalc = true

# ======================== СОХРАНЕНИЕ ========================

func get_save_data() -> Dictionary:
	var wire_data: Array = []
	for conn in connections:
		if conn == null:
			continue
		var cd: Dictionary = conn
		if cd.get("source") and cd["source"].is_in_group("wire"):
			wire_data.append({
				"node_a": cd["node_a"], "node_b": cd["node_b"],
				"resistance": cd["resistance"],
				"source_path": str(cd["source"].get_path()),
			})
	return {"next_node_id": next_node_id, "wire_connections": wire_data}
