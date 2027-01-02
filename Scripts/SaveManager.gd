extends Node
class_name SaveManager

## Менеджер сохранения — сохраняет состояние всей мастерской
## Позиции предметов, состояние приборов, содержимое контейнеров, трансформаторы

const SAVE_PATH := "user://electronics_lab_save.json"
const AUTO_SAVE_INTERVAL := 300.0  # 5 минут

var game_data: Dictionary = {}
var auto_save_timer: Timer

signal game_saved
signal game_loaded

func _ready() -> void:
	game_data = _get_default_data()
	
	auto_save_timer = Timer.new()
	auto_save_timer.wait_time = AUTO_SAVE_INTERVAL
	auto_save_timer.autostart = true
	auto_save_timer.timeout.connect(_on_auto_save)
	add_child(auto_save_timer)
	print("[SaveManager] Инициализирован")

func _get_default_data() -> Dictionary:
	return {
		"version": "1.3",
		"timestamp": "",
		"objects": {},
		"furniture": {},
		"power_supply": {},
		"soldering_station": {},
		"containers": {},
		"transformers": [],
		"test_results": {},
		"dynamic_components": [],
		"breadboards": [],
		"oscilloscopes": [],
		"multimeters": [],
		"solder_joints": {},
		"mount_system": {},
		"pcb_boards": [],
		"current_project": {},
	}

func save_game() -> void:
	game_data["timestamp"] = Time.get_datetime_string_from_system()
	
	# Сбор всех данных
	_save_interactable_objects()
	_save_furniture()
	_save_device_states()
	_save_containers()
	_save_transformers()
	_save_dynamic_components()
	_save_instruments()
	_save_stage7_systems()
	
	# Запись в файл
	var json_string := JSON.stringify(game_data, "\t")
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(json_string)
		file.close()
		print("[SaveManager] Сохранено: ", SAVE_PATH)
		emit_signal("game_saved")
	else:
		print("[SaveManager] Ошибка сохранения!")

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		print("[SaveManager] Сохранение не найдено — новая игра")
		return
	
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not file:
		print("[SaveManager] Ошибка открытия файла!")
		return
	
	var json_string := file.get_as_text()
	file.close()
	
	var json := JSON.new()
	var error := json.parse(json_string)
	if error != OK:
		print("[SaveManager] Ошибка парсинга JSON: ", json.get_error_message())
		return
	
	game_data = json.data
	print("[SaveManager] Загрузка от: ", game_data.get("timestamp", "unknown"))
	
	# Применение данных (с задержкой для готовности сцены)
	await get_tree().process_frame
	await get_tree().process_frame
	_apply_all_data()
	emit_signal("game_loaded")

func _save_interactable_objects() -> void:
	"""Сохранение позиций всех интерактивных объектов"""
	var objects: Dictionary = {}
	var interactables := get_tree().get_nodes_in_group("interactable")
	
	for obj in interactables:
		if not is_instance_valid(obj):
			continue
		
		var path := str(obj.get_path())
		var data := {
			"position": {"x": obj.global_position.x, "y": obj.global_position.y, "z": obj.global_position.z},
			"rotation": {"x": obj.global_rotation.x, "y": obj.global_rotation.y, "z": obj.global_rotation.z},
		}
		
		# Если объект имеет метод сохранения — используем его
		if obj.has_method("get_save_data"):
			data["custom"] = obj.get_save_data()
		
		objects[path] = data
	
	game_data["objects"] = objects

func _save_furniture() -> void:
	"""Сохранение позиций мебели"""
	var furniture: Dictionary = {}
	var furniture_nodes := get_tree().get_nodes_in_group("furniture")
	
	for obj in furniture_nodes:
		if not is_instance_valid(obj):
			continue
		
		furniture[str(obj.get_path())] = {
			"position": {"x": obj.global_position.x, "y": obj.global_position.y, "z": obj.global_position.z},
			"rotation": {"x": obj.global_rotation.x, "y": obj.global_rotation.y, "z": obj.global_rotation.z},
		}
	
	game_data["furniture"] = furniture

func _save_device_states() -> void:
	"""Сохранение состояний приборов"""
	# Блок питания
	var ps := get_tree().get_first_node_in_group("power_supply")
	if ps and ps.has_method("get_save_data"):
		game_data["power_supply"] = ps.get_save_data()
	
	# Паяльная станция
	var solder := get_tree().get_first_node_in_group("soldering_station")
	if solder and solder.has_method("get_save_data"):
		game_data["soldering_station"] = solder.get_save_data()

func _save_containers() -> void:
	"""Сохранение контейнеров и их содержимого"""
	var containers: Dictionary = {}
	var container_nodes := get_tree().get_nodes_in_group("container")
	
	for container in container_nodes:
		if not is_instance_valid(container):
			continue
		
		var data := {
			"position": {"x": container.global_position.x, "y": container.global_position.y, "z": container.global_position.z},
			"rotation": {"x": container.global_rotation.x, "y": container.global_rotation.y, "z": container.global_rotation.z},
		}
		
		if container.has_method("get_save_data"):
			data["custom"] = container.get_save_data()
		
		containers[str(container.get_path())] = data
	
	game_data["containers"] = containers

func _save_transformers() -> void:
	"""Сохранение созданных трансформаторов"""
	var transformers: Array = []
	var transformer_nodes := get_tree().get_nodes_in_group("transformer")
	
	for t in transformer_nodes:
		if not is_instance_valid(t):
			continue
		if t.has_method("get_save_data"):
			transformers.append(t.get_save_data())
	
	game_data["transformers"] = transformers

func _save_dynamic_components() -> void:
	"""Сохранение динамических компонентов (C, L, диоды, LED)"""
	var components: Array = []
	var comp_nodes := get_tree().get_nodes_in_group("dynamic_component_3d")
	
	for comp in comp_nodes:
		if not is_instance_valid(comp):
			continue
		if comp.has_method("get_save_data"):
			components.append(comp.get_save_data())
	
	game_data["dynamic_components"] = components

func _save_instruments() -> void:
	"""Сохранение приборов: осциллографы, мультиметры, макетные платы"""
	# Осциллографы
	var oscilloscopes: Array = []
	for osc in get_tree().get_nodes_in_group("oscilloscope"):
		if is_instance_valid(osc) and osc.has_method("get_save_data"):
			oscilloscopes.append({
				"path": str(osc.get_path()),
				"data": osc.get_save_data()
			})
	game_data["oscilloscopes"] = oscilloscopes
	
	# Мультиметры
	var multimeters: Array = []
	for mm in get_tree().get_nodes_in_group("multimeter"):
		if is_instance_valid(mm) and mm.has_method("get_save_data"):
			multimeters.append({
				"path": str(mm.get_path()),
				"data": mm.get_save_data()
			})
	game_data["multimeters"] = multimeters
	
	# Макетные платы
	var breadboards: Array = []
	for bb in get_tree().get_nodes_in_group("breadboard"):
		if is_instance_valid(bb) and bb.has_method("get_save_data"):
			breadboards.append({
				"path": str(bb.get_path()),
				"data": bb.get_save_data()
			})
	game_data["breadboards"] = breadboards

func _apply_all_data() -> void:
	"""Применение всех сохранённых данных"""
	_apply_positions("objects", "interactable")
	_apply_positions("furniture", "furniture")
	_apply_container_data()
	_apply_device_states()
	_apply_instruments()
	_apply_stage7_systems()
	print("[SaveManager] Все данные применены")

func _apply_positions(data_key: String, group_name: String) -> void:
	"""Применение позиций для группы объектов"""
	var saved_positions: Dictionary = game_data.get(data_key, {})
	if saved_positions.is_empty():
		return
	
	var nodes := get_tree().get_nodes_in_group(group_name)
	for node in nodes:
		if not is_instance_valid(node):
			continue
		
		var path := str(node.get_path())
		if saved_positions.has(path):
			var data: Dictionary = saved_positions[path]
			
			if data.has("position"):
				var p = data["position"]
				node.global_position = Vector3(p["x"], p["y"], p["z"])
			
			if data.has("rotation"):
				var r = data["rotation"]
				node.global_rotation = Vector3(r["x"], r["y"], r["z"])
			
			# Восстановление пользовательских данных
			if data.has("custom") and node.has_method("load_save_data"):
				node.load_save_data(data["custom"])

func _apply_container_data() -> void:
	"""Применение данных контейнеров"""
	var saved_containers: Dictionary = game_data.get("containers", {})
	if saved_containers.is_empty():
		return
	
	var container_nodes := get_tree().get_nodes_in_group("container")
	for container in container_nodes:
		if not is_instance_valid(container):
			continue
		
		var path := str(container.get_path())
		if saved_containers.has(path):
			var data: Dictionary = saved_containers[path]
			
			if data.has("position"):
				var p = data["position"]
				container.global_position = Vector3(p["x"], p["y"], p["z"])
			
			if data.has("custom") and container.has_method("load_save_data"):
				container.load_save_data(data["custom"])

func _apply_device_states() -> void:
	"""Применение состояний приборов"""
	# Блок питания
	var ps := get_tree().get_first_node_in_group("power_supply")
	if ps and ps.has_method("load_save_data"):
		var ps_data: Dictionary = game_data.get("power_supply", {})
		if not ps_data.is_empty():
			ps.load_save_data(ps_data)
	
	# Паяльная станция
	var solder := get_tree().get_first_node_in_group("soldering_station")
	if solder and solder.has_method("load_save_data"):
		var solder_data: Dictionary = game_data.get("soldering_station", {})
		if not solder_data.is_empty():
			solder.load_save_data(solder_data)

func _apply_instruments() -> void:
	"""Применение данных приборов"""
	# Осциллографы
	var saved_oscs: Array = game_data.get("oscilloscopes", [])
	for entry in saved_oscs:
		if not entry is Dictionary:
			continue
		var path_str: String = entry.get("path", "")
		var data: Dictionary = entry.get("data", {})
		if path_str.is_empty():
			continue
		var node := get_node_or_null(path_str)
		if node and node.has_method("load_save_data"):
			node.load_save_data(data)
	
	# Мультиметры
	var saved_mms: Array = game_data.get("multimeters", [])
	for entry in saved_mms:
		if not entry is Dictionary:
			continue
		var path_str: String = entry.get("path", "")
		var data: Dictionary = entry.get("data", {})
		if path_str.is_empty():
			continue
		var node := get_node_or_null(path_str)
		if node and node.has_method("load_save_data"):
			node.load_save_data(data)
	
	# Макетные платы
	var saved_bbs: Array = game_data.get("breadboards", [])
	for entry in saved_bbs:
		if not entry is Dictionary:
			continue
		var path_str: String = entry.get("path", "")
		var data: Dictionary = entry.get("data", {})
		if path_str.is_empty():
			continue
		var node := get_node_or_null(path_str)
		if node and node.has_method("load_save_data"):
			node.load_save_data(data)
	
	# Динамические компоненты
	var saved_comps: Array = game_data.get("dynamic_components", [])
	var comp_nodes := get_tree().get_nodes_in_group("dynamic_component_3d")
	for i in range(min(saved_comps.size(), comp_nodes.size())):
		if comp_nodes[i].has_method("load_save_data"):
			comp_nodes[i].load_save_data(saved_comps[i])

func _save_stage7_systems() -> void:
	"""Сохранение систем Stage 7: пайка, монтаж, PCB, проекты"""
	# Паяные соединения
	var solder_sys := get_tree().get_first_node_in_group("soldering_system")
	if solder_sys and solder_sys.has_method("get_save_data"):
		game_data["solder_joints"] = solder_sys.get_save_data()
	
	# Система монтажа
	var mount_sys := get_tree().get_first_node_in_group("mount_system")
	if mount_sys and mount_sys.has_method("get_save_data"):
		game_data["mount_system"] = mount_sys.get_save_data()
	
	# PCB платы
	var pcbs: Array = []
	for pcb in get_tree().get_nodes_in_group("pcb_board"):
		if is_instance_valid(pcb) and pcb.has_method("get_save_data"):
			pcbs.append({"path": str(pcb.get_path()), "data": pcb.get_save_data()})
	game_data["pcb_boards"] = pcbs
	
	# Текущий проект
	var proj_mgr := get_tree().get_first_node_in_group("project_manager")
	if proj_mgr:
		game_data["current_project"] = proj_mgr.get_current_project()

func _apply_stage7_systems() -> void:
	"""Применение данных Stage 7"""
	# Паяные соединения
	var solder_sys := get_tree().get_first_node_in_group("soldering_system")
	if solder_sys and solder_sys.has_method("load_save_data"):
		var sj: Dictionary = game_data.get("solder_joints", {})
		if not sj.is_empty():
			solder_sys.load_save_data(sj)
	
	# Система монтажа
	var mount_sys := get_tree().get_first_node_in_group("mount_system")
	if mount_sys and mount_sys.has_method("load_save_data"):
		var ms: Dictionary = game_data.get("mount_system", {})
		if not ms.is_empty():
			mount_sys.load_save_data(ms)
	
	# PCB платы
	var saved_pcbs: Array = game_data.get("pcb_boards", [])
	for entry in saved_pcbs:
		if not entry is Dictionary:
			continue
		var path_str: String = entry.get("path", "")
		var data: Dictionary = entry.get("data", {})
		if path_str.is_empty():
			continue
		var node := get_node_or_null(path_str)
		if node and node.has_method("load_save_data"):
			node.load_save_data(data)

func update_object_position(object_name: String, data: Dictionary) -> void:
	"""Обновление позиции конкретного объекта"""
	game_data["objects"][object_name] = data

func get_game_data() -> Dictionary:
	return game_data

func reset_game() -> void:
	"""Сброс сохранения"""
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)
	game_data = _get_default_data()
	print("[SaveManager] Игра сброшена")

func _on_auto_save() -> void:
	save_game()
