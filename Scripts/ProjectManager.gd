extends Node

## Система проектов — создание, сохранение, загрузка электронных проектов
## Проект включает: компоненты, соединения, состояние пайки, настройки

const PROJECTS_DIR := "user://projects/"
const PROJECT_EXT := ".elec_project"

var current_project: Dictionary = {}
var project_list: Array = []

signal project_created(name: String)
signal project_saved(name: String)
signal project_loaded(name: String)
signal project_deleted(name: String)
signal project_error(message: String)

func _ready() -> void:
	add_to_group("project_manager")
	
	# Создаём директорию проектов
	if not DirAccess.dir_exists_absolute(PROJECTS_DIR):
		DirAccess.make_dir_recursive_absolute(PROJECTS_DIR)
	
	_refresh_project_list()
	print("[ProjectManager] Инициализирован, найдено проектов: %d" % project_list.size())

func create_project(name: String) -> Dictionary:
	"""Создание нового проекта"""
	if name.is_empty():
		project_error.emit("Имя проекта не может быть пустым")
		return {}
	
	current_project = {
		"name": name,
		"version": "1.0",
		"created": Time.get_datetime_string_from_system(),
		"modified": Time.get_datetime_string_from_system(),
		"description": "",
		"components": {},
		"connections": [],
		"solder_joints": {},
		"breadboard_state": {},
		"pcb_states": {},
		"settings": {
			"author": "",
			"difficulty": "beginner",
			"target_voltage": 5.0,
		},
	}
	
	project_created.emit(name)
	print("[ProjectManager] Создан проект: ", name)
	return current_project

func save_current_project() -> bool:
	"""Сохранение текущего проекта"""
	if current_project.is_empty():
		project_error.emit("Нет активного проекта")
		return false
	
	current_project["modified"] = Time.get_datetime_string_from_system()
	
	# Собираем данные из систем
	_collect_breadboard_state()
	_collect_solder_state()
	_collect_component_state()
	
	var proj_name: String = current_project["name"]
	var filename: String = PROJECTS_DIR + proj_name + PROJECT_EXT
	var json_string := JSON.stringify(current_project, "\t")
	
	var file := FileAccess.open(filename, FileAccess.WRITE)
	if not file:
		project_error.emit("Не удалось открыть файл для записи")
		return false
	
	file.store_string(json_string)
	file.close()
	
	_refresh_project_list()
	project_saved.emit(current_project["name"])
	print("[ProjectManager] Проект сохранён: ", filename)
	return true

func load_project(name: String) -> bool:
	"""Загрузка проекта"""
	var filename := PROJECTS_DIR + name + PROJECT_EXT
	
	if not FileAccess.file_exists(filename):
		project_error.emit("Проект не найден: " + name)
		return false
	
	var file := FileAccess.open(filename, FileAccess.READ)
	if not file:
		project_error.emit("Не удалось открыть файл")
		return false
	
	var json_string := file.get_as_text()
	file.close()
	
	var json := JSON.new()
	var error := json.parse(json_string)
	if error != OK:
		project_error.emit("Ошибка парсинга: " + json.get_error_message())
		return false
	
	current_project = json.data
	
	# Применяем данные к системам
	_apply_breadboard_state()
	_apply_solder_state()
	_apply_component_state()
	
	project_loaded.emit(name)
	print("[ProjectManager] Проект загружен: ", name)
	return true

func delete_project(name: String) -> bool:
	"""Удаление проекта"""
	var filename := PROJECTS_DIR + name + PROJECT_EXT
	
	if FileAccess.file_exists(filename):
		DirAccess.remove_absolute(filename)
	
	if current_project.get("name") == name:
		current_project = {}
	
	_refresh_project_list()
	project_deleted.emit(name)
	return true

func duplicate_project(source_name: String, new_name: String) -> bool:
	"""Дублирование проекта"""
	if not load_project(source_name):
		return false
	
	current_project["name"] = new_name
	current_project["created"] = Time.get_datetime_string_from_system()
	current_project["modified"] = Time.get_datetime_string_from_system()
	
	return save_current_project()

func rename_project(old_name: String, new_name: String) -> bool:
	"""Переименование проекта"""
	if not load_project(old_name):
		return false
	
	# Удаляем старый файл
	var old_filename := PROJECTS_DIR + old_name + PROJECT_EXT
	if FileAccess.file_exists(old_filename):
		DirAccess.remove_absolute(old_filename)
	
	current_project["name"] = new_name
	return save_current_project()

func get_project_list() -> Array:
	return project_list

func get_current_project() -> Dictionary:
	return current_project

func set_project_field(field: String, value) -> void:
	if current_project.is_empty():
		return
	current_project[field] = value
	current_project["modified"] = Time.get_datetime_string_from_system()

# === Сбор данных из систем ===

func _collect_breadboard_state() -> void:
	var boards := get_tree().get_nodes_in_group("breadboard")
	for board in boards:
		if board.has_method("get_save_data"):
			current_project["breadboard_state"][str(board.get_path())] = board.get_save_data()

func _collect_solder_state() -> void:
	var solder_sys := get_tree().get_first_node_in_group("soldering_system")
	if solder_sys and solder_sys.has_method("get_save_data"):
		current_project["solder_joints"] = solder_sys.get_save_data()

func _collect_component_state() -> void:
	var mount_sys := get_tree().get_first_node_in_group("mount_system")
	if mount_sys and mount_sys.has_method("get_save_data"):
		current_project["components"] = mount_sys.get_save_data()

# === Применение данных к системам ===

func _apply_breadboard_state() -> void:
	var boards := get_tree().get_nodes_in_group("breadboard")
	for board in boards:
		var path := str(board.get_path())
		if current_project["breadboard_state"].has(path):
			if board.has_method("load_save_data"):
				board.load_save_data(current_project["breadboard_state"][path])

func _apply_solder_state() -> void:
	var solder_sys := get_tree().get_first_node_in_group("soldering_system")
	if solder_sys and solder_sys.has_method("load_save_data"):
		if not current_project["solder_joints"].is_empty():
			solder_sys.load_save_data(current_project["solder_joints"])

func _apply_component_state() -> void:
	var mount_sys := get_tree().get_first_node_in_group("mount_system")
	if mount_sys and mount_sys.has_method("load_save_data"):
		if not current_project["components"].is_empty():
			mount_sys.load_save_data(current_project["components"])

# === Вспомогательные ===

func _refresh_project_list() -> void:
	project_list.clear()
	var dir := DirAccess.open(PROJECTS_DIR)
	if dir:
		dir.list_dir_begin()
		var file_name := dir.get_next()
		while file_name != "":
			if file_name.ends_with(PROJECT_EXT):
				project_list.append(file_name.replace(PROJECT_EXT, ""))
			file_name = dir.get_next()
		dir.list_dir_end()

func verify_project() -> Dictionary:
	"""Проверка целостности текущего проекта"""
	var issues: Array = []
	
	if current_project.is_empty():
		issues.append("Нет активного проекта")
		return {"valid": false, "issues": issues}
	
	# Проверка breadboard
	var boards := get_tree().get_nodes_in_group("breadboard")
	for board in boards:
		if board.has_method("diagnose_circuit"):
			var diag: Dictionary = board.diagnose_circuit()
			issues.append_array(diag.get("issues", []))
	
	# Проверка PCB
	var pcbs := get_tree().get_nodes_in_group("pcb_board")
	for pcb in pcbs:
		if pcb.has_method("verify_integrity"):
			var result: Dictionary = pcb.verify_integrity()
			issues.append_array(result.get("issues", []))
	
	return {
		"valid": issues.is_empty(),
		"issues": issues,
		"project_name": current_project.get("name", ""),
	}
