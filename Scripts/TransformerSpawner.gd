extends Node3D

## Менеджер готовых трансформаторов
## Создание 3D-моделей трансформаторов из данных мастерской
## Размещение по комнате, хранение, перемещение

var transformer_scene: PackedScene = null
var finished_transformers: Array = []
var spawn_points: Array = []

@export var max_stored_transformers: int = 20

func _ready() -> void:
	add_to_group("transformer_storage")
	
	# Определение точек для размещения трансформаторов
	_define_spawn_points()
	
	print("[TransformerSpawner] Менеджер трансформаторов инициализирован")
	print("[TransformerSpawner] Макс. хранение: ", max_stored_transformers)

func _define_spawn_points() -> void:
	"""Точки для размещения готовых трансформаторов"""
	spawn_points = [
		Vector3(-1.0, 0.42, -1.5),   # На столе
		Vector3(-0.7, 0.42, -1.7),   # На столе
		Vector3(-0.4, 0.42, -1.5),   # На столе
		Vector3(2.0, 0.58, -1.5),    # На полке (испытательная зона)
		Vector3(2.2, 0.58, -1.5),    # На полке
		Vector3(-2.85, 1.25, 0.5),   # На нижней полке
		Vector3(-2.85, 1.65, 0.5),   # На средней полке
	]

func spawn_transformer(workshop_data: Dictionary, position: Vector3 = Vector3.ZERO) -> RigidBody3D:
	"""Создание готового трансформатора из данных мастерской"""
	if finished_transformers.size() >= max_stored_transformers:
		print("[TransformerSpawner] Хранилище заполнено!")
		return null
	
	var transformer := RigidBody3D.new()
	transformer.name = "Transformer_" + str(finished_transformers.size() + 1)
	
	# Данные трансформатора
	transformer.set_script(load("res://Scripts/FinishedTransformer.gd"))
	
	# Установка характеристик
	transformer.set("core_type", workshop_data.get("core_type", "ferrite"))
	transformer.set("wire_material", workshop_data.get("wire_material", "copper"))
	transformer.set("primary_turns", workshop_data.get("primary_turns", 100))
	transformer.set("secondary_turns", workshop_data.get("secondary_turns", 50))
	transformer.set("wire_gauge", workshop_data.get("wire_gauge", 0.5))
	transformer.set("input_voltage", workshop_data.get("input_voltage", 220.0))
	
	# Позиция
	if position == Vector3.ZERO:
		position = _find_free_spawn_point()
	transformer.position = position
	
	# Добавление в сцену
	get_tree().current_scene.add_child(transformer)
	finished_transformers.append(transformer)
	
	print("[TransformerSpawner] Создан трансформатор #", finished_transformers.size())
	print("  Сердечник: ", transformer.get("core_type"))
	print("  Выход: ", transformer.get("output_voltage"), "В")
	
	return transformer

func _find_free_spawn_point() -> Vector3:
	"""Поиск свободной точки размещения"""
	for point in spawn_points:
		var is_free := true
		for t in finished_transformers:
			if t and t.global_position.distance_to(point) < 0.1:
				is_free = false
				break
		if is_free:
			return point
	
	# Если все точки заняты — случайное смещение
	return spawn_points[0] + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2))

func remove_transformer(transformer: Node3D) -> void:
	"""Удаление трансформатора"""
	finished_transformers.erase(transformer)
	transformer.queue_free()
	print("[TransformerSpawner] Трансформатор удалён")

func get_all_transformers() -> Array:
	return finished_transformers

func get_transformer_count() -> int:
	return finished_transformers.size()

func get_save_data() -> Dictionary:
	var data: Array = []
	for t in finished_transformers:
		if t and t.has_method("get_save_data"):
			data.append(t.get_save_data())
	return {"transformers": data}

func load_save_data(data: Dictionary) -> void:
	if data.has("transformers"):
		for t_data in data["transformers"]:
			spawn_transformer(t_data, Vector3(
				t_data["position"]["x"] if t_data.has("position") else 0,
				t_data["position"]["y"] if t_data.has("position") else 0.5,
				t_data["position"]["z"] if t_data.has("position") else 0
			))
