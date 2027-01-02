extends Node3D

## Макетная плата (breadboard) с реальной электрической интеграцией
## Каждое отверстие — электрический узел в ElectricalSimulation
## Группы по 5 отверстий (a-e, f-j) соединены внутренне
## Шины питания: верхний и нижний ряды

@export var rows: int = 30
@export var cols: int = 60
@export var hole_spacing: float = 0.00254  # 2.54мм стандарт
@export var board_width: float = 0.08
@export var board_depth: float = 0.16

# Электрические узлы для каждого отверстия
# Ключ: Vector2i(row, col), значение: int (node_id)
var hole_nodes: Dictionary = {}

# Внутренние соединения (уже смерженные узлы)
var internal_connections_made: bool = false

# Состояние отверстий: что вставлено в каждое отверстие
# Ключ: Vector2i(row, col), значение: {component, lead_index}
var occupied_holes: Dictionary = {}

# Визуальные элементы
var board_mesh: MeshInstance3D = null
var hole_indicators: Dictionary = {}  # Vector2i -> MeshInstance3D (только видимые)
var power_rail_meshes: Array = []

# Электрическая симуляция
var sim: Node = null

# Статус
var is_initialized: bool = false

signal component_placed(row: int, col: int, component: Node)
signal component_removed(row: int, col: int)
signal hole_occupied(row: int, col: int)
signal hole_freed(row: int, col: int)

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("breadboard")
	
	_build_board()
	_setup_electrical()
	_build_visual_holes()
	
	is_initialized = true
	print("[Breadboard] %dx%d плата инициализирована, %d электрических узлов" % [
		rows, cols, hole_nodes.size()
	])

func _build_board() -> void:
	"""Создание тела макетной платы"""
	board_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(board_width, 0.005, board_depth)
	board_mesh.mesh = box
	
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.95, 0.9)
	mat.roughness = 0.8
	board_mesh.set_surface_override_material(0, mat)
	board_mesh.position = Vector3(0, 0.0025, 0)
	add_child(board_mesh)
	
	# Центральная канавка
	var groove := MeshInstance3D.new()
	var groove_box := BoxMesh.new()
	groove_box.size = Vector3(board_width - 0.01, 0.002, 0.003)
	groove.mesh = groove_box
	var groove_mat := StandardMaterial3D.new()
	groove_mat.albedo_color = Color(0.7, 0.7, 0.65)
	groove.set_surface_override_material(0, groove_mat)
	groove.position = Vector3(0, 0.006, 0)
	add_child(groove)
	
	# Шины питания (красная и синяя линии)
	_create_power_rails()

func _create_power_rails() -> void:
	"""Визуальные шины питания +/-"""
	var rail_positions := [
		{"z": -board_depth * 0.45, "color": Color(0.8, 0.1, 0.1), "label": "+"},
		{"z": -board_depth * 0.38, "color": Color(0.1, 0.1, 0.8), "label": "-"},
		{"z": board_depth * 0.38, "color": Color(0.8, 0.1, 0.1), "label": "+"},
		{"z": board_depth * 0.45, "color": Color(0.1, 0.1, 0.8), "label": "-"},
	]
	
	for rp in rail_positions:
		var rail := MeshInstance3D.new()
		var rail_box := BoxMesh.new()
		rail_box.size = Vector3(board_width - 0.02, 0.001, 0.001)
		rail.mesh = rail_box
		var rail_mat := StandardMaterial3D.new()
		rail_mat.albedo_color = rp["color"]
		rail.set_surface_override_material(0, rail_mat)
		rail.position = Vector3(0, 0.006, rp["z"])
		add_child(rail)
		power_rail_meshes.append(rail)

func _setup_electrical() -> void:
	"""Создание электрических узлов для всех отверстий"""
	sim = get_tree().get_first_node_in_group("electrical_simulation")
	if not sim:
		print("[Breadboard] WARNING: ElectricalSimulation not found!")
		return
	
	# Создаём узел для каждого отверстия
	for row in range(rows):
		for col in range(cols):
			var node_id: int = sim.create_node()
			hole_nodes[Vector2i(row, col)] = node_id
	
	# Создаём внутренние соединения (группы по 5)
	_make_internal_connections()

func _make_internal_connections() -> void:
	"""Соединение отверстий внутри групп a-e и f-j через merge_nodes"""
	if internal_connections_made:
		return
	
	for col in range(cols):
		# Группа a-e: строки 0-4
		var group_a_nodes: Array = []
		for row in range(5):
			if hole_nodes.has(Vector2i(row, col)):
				group_a_nodes.append(hole_nodes[Vector2i(row, col)])
		# Мерджим все в первый
		if group_a_nodes.size() > 1:
			for i in range(1, group_a_nodes.size()):
				sim.merge_nodes(group_a_nodes[i], group_a_nodes[0])
		
		# Группа f-j: строки 5-9
		var group_b_nodes: Array = []
		for row in range(5, 10):
			if hole_nodes.has(Vector2i(row, col)):
				group_b_nodes.append(hole_nodes[Vector2i(row, col)])
		if group_b_nodes.size() > 1:
			for i in range(1, group_b_nodes.size()):
				sim.merge_nodes(group_b_nodes[i], group_b_nodes[0])
	
	# Шины питания — каждый ряд соединён по всей длине
	# Верхняя "+" (строка -1, условно) — все столбцы
	# Для упрощения: используем первые и последние отверстия рядов
	
	internal_connections_made = true

func _build_visual_holes() -> void:
	"""Создание визуальных индикаторов отверстий (только видимые)"""
	var visual_step := 3  # Каждое 3-е отверстие видимо (производительность)
	var start_x := -(cols * hole_spacing * 0.5)
	var start_z := -(rows * hole_spacing * 0.5)
	
	for row in range(rows):
		for col in range(cols):
			if row % visual_step != 0 or col % visual_step != 0:
				continue
			
			var indicator := MeshInstance3D.new()
			var hole_cyl := CylinderMesh.new()
			hole_cyl.top_radius = 0.0008
			hole_cyl.bottom_radius = 0.0008
			hole_cyl.height = 0.001
			indicator.mesh = hole_cyl
			
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.3, 0.3, 0.35)
			mat.metallic = 0.2
			indicator.set_surface_override_material(0, mat)
			
			indicator.position = Vector3(
				start_x + col * hole_spacing,
				0.0055,
				start_z + row * hole_spacing
			)
			add_child(indicator)
			hole_indicators[Vector2i(row, col)] = indicator

func get_hole_node(row: int, col: int) -> int:
	"""Получение электрического узла отверстия"""
	var key := Vector2i(row, col)
	return hole_nodes.get(key, -1)

func get_hole_world_position(row: int, col: int) -> Vector3:
	var start_x := -(cols * hole_spacing * 0.5)
	var start_z := -(rows * hole_spacing * 0.5)
	return Vector3(
		start_x + col * hole_spacing + global_position.x,
		0.006 + global_position.y,
		start_z + row * hole_spacing + global_position.z
	)

func get_internal_group(row: int, col: int) -> Array:
	"""Возвращает все отверстия, электрически соединённые с данным"""
	if row < 0 or row >= rows or col < 0 or col >= cols:
		return []
	
	var group: Array = []
	if row < 5:
		for r in range(5):
			group.append(Vector2i(r, col))
	elif row < 10:
		for r in range(5, 10):
			group.append(Vector2i(r, col))
	else:
		group.append(Vector2i(row, col))
	
	return group

func place_component(component: Node, row: int, col: int, lead_index: int = 0) -> bool:
	"""Установка компонента в отверстие"""
	if row < 0 or row >= rows or col < 0 or col >= cols:
		return false
	
	var key := Vector2i(row, col)
	if occupied_holes.has(key):
		return false
	
	occupied_holes[key] = {"component": component, "lead_index": lead_index}
	
	# Подсветка занятого отверстия
	_highlight_hole(row, col, Color(0.2, 0.7, 0.2))
	
	# Если компонент имеет электрические узлы — подключаем к узлу отверстия
	if component and component.has_method("get_electrical_nodes"):
		var comp_nodes: Array = component.get_electrical_nodes()
		if lead_index < comp_nodes.size():
			var comp_node: int = comp_nodes[lead_index]
			var hole_node: int = get_hole_node(row, col)
			if comp_node >= 0 and hole_node >= 0 and sim:
				sim.merge_nodes(comp_node, hole_node)
	
	component_placed.emit(row, col, component)
	hole_occupied.emit(row, col)
	return true

func remove_component(row: int, col: int) -> Node:
	"""Извлечение компонента"""
	var key := Vector2i(row, col)
	if not occupied_holes.has(key):
		return null
	
	var data: Dictionary = occupied_holes[key]
	var comp = data.get("component")
	occupied_holes.erase(key)
	
	_highlight_hole(row, col, Color(0.3, 0.3, 0.35))
	
	component_removed.emit(row, col)
	hole_freed.emit(row, col)
	return comp

func get_component_at(row: int, col: int) -> Node:
	var key := Vector2i(row, col)
	if occupied_holes.has(key):
		return occupied_holes[key].get("component")
	return null

func is_hole_occupied(row: int, col: int) -> bool:
	return occupied_holes.has(Vector2i(row, col))

func get_nearest_hole(world_pos: Vector3) -> Vector2i:
	var local_pos := world_pos - global_position
	var start_x := -(cols * hole_spacing * 0.5)
	var start_z := -(rows * hole_spacing * 0.5)
	
	var col := int(round((local_pos.x - start_x) / hole_spacing))
	var row := int(round((local_pos.z - start_z) / hole_spacing))
	
	col = clamp(col, 0, cols - 1)
	row = clamp(row, 0, rows - 1)
	
	return Vector2i(row, col)

func _highlight_hole(row: int, col: int, color: Color) -> void:
	var visual_step := 3
	if row % visual_step != 0 or col % visual_step != 0:
		return
	var key := Vector2i(row, col)
	if hole_indicators.has(key):
		var mat: StandardMaterial3D = hole_indicators[key].get_surface_override_material(0)
		if mat:
			mat.albedo_color = color

# === Диагностика ===

func diagnose_circuit() -> Dictionary:
	"""Диагностика схемы на плате"""
	var issues: Array = []
	var stats := {
		"total_holes": rows * cols,
		"occupied_holes": occupied_holes.size(),
		"free_holes": rows * cols - occupied_holes.size(),
		"electrical_nodes": hole_nodes.size(),
		"components": 0,
	}
	
	# Подсчёт уникальных компонентов
	var unique_comps: Dictionary = {}
	for key in occupied_holes:
		var comp = occupied_holes[key].get("component")
		if comp:
			unique_comps[comp.name] = comp
	
	stats["components"] = unique_comps.size()
	
	# Проверка на изолированные компоненты
	for comp_name in unique_comps:
		var comp = unique_comps[comp_name]
		if comp.has_method("get_electrical_nodes"):
			var nodes: Array = comp.get_electrical_nodes()
			var all_connected := true
			for n in nodes:
				if n < 0:
					all_connected = false
			if not all_connected:
				issues.append("Компонент %s не подключён полностью" % comp_name)
	
	return {"stats": stats, "issues": issues}

# === Save/Load ===

func get_save_data() -> Dictionary:
	var holes_data := {}
	for key in occupied_holes:
		var data = occupied_holes[key]
		var comp = data.get("component")
		holes_data["%d_%d" % [key.x, key.y]] = {
			"component_name": comp.name if comp else "",
			"lead_index": data.get("lead_index", 0),
		}
	
	return {
		"occupied_holes": holes_data,
		"position": {"x": global_position.x, "y": global_position.y, "z": global_position.z},
		"rotation": {"x": global_rotation.x, "y": global_rotation.y, "z": global_rotation.z},
	}

func load_save_data(data: Dictionary) -> void:
	if data.has("position"):
		var p = data["position"]
		global_position = Vector3(p["x"], p["y"], p["z"])
	if data.has("rotation"):
		var r = data["rotation"]
		global_rotation = Vector3(r["x"], r["y"], r["z"])
	# occupied_holes восстанавливаются при загрузке компонентов

func interact() -> void:
	var diag := diagnose_circuit()
	var s = diag["stats"]
	print("[Breadboard] %dx%d | Занято: %d | Компонентов: %d | Узлов: %d" % [
		rows, cols, s["occupied_holes"], s["components"], s["electrical_nodes"]
	])
	if diag["issues"].size() > 0:
		for issue in diag["issues"]:
			print("  ⚠ ", issue)
	else:
		print("  ✓ Схема без замечаний")
