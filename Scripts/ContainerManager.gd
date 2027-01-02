extends Node3D

## Менеджер взаимодействия с контейнерами
## Открывание, извлечение компонентов, возврат

var active_container: Node3D = null
var extraction_ui_visible: bool = false

signal container_opened(container: Node3D)
signal component_extracted(component: Node3D, container: Node3D)
signal component_returned(component: Node3D, container: Node3D)

func _ready() -> void:
	print("[ContainerManager] Инициализирован")

func open_container(container: Node3D) -> void:
	"""Открытие контейнера"""
	if active_container and active_container != container:
		close_active_container()
	
	active_container = container
	extraction_ui_visible = true
	
	if container.has_method("open"):
		container.open()
	
	emit_signal("container_opened", container)
	print("[ContainerManager] Открыт контейнер: ", container.name)

func close_active_container() -> void:
	"""Закрытие активного контейнера"""
	if active_container and active_container.has_method("close"):
		active_container.close()
	
	active_container = null
	extraction_ui_visible = false

func extract_component(container: Node3D, component_index: int) -> Node3D:
	"""Извлечение компонента из контейнера"""
	if not container or not container.has_method("get_contents"):
		return null
	
	var contents: Array = container.get_contents()
	if component_index < 0 or component_index >= contents.size():
		return null
	
	var component: Node3D = contents[component_index]
	if component:
		container.remove_component(component)
		emit_signal("component_extracted", component, container)
		print("[ContainerManager] Извлечён: ", component.name)
	
	return component

func return_component(component: Node3D, container: Node3D) -> bool:
	"""Возврат компонента в контейнер"""
	if container and container.has_method("add_component"):
		var success: bool = container.add_component(component)
		if success:
			emit_signal("component_returned", component, container)
			print("[ContainerManager] Возвращён: ", component.name)
		return success
	return false

func find_nearest_container(category: String, from_position: Vector3) -> Node3D:
	"""Поиск ближайшего контейнера нужной категории"""
	var containers := get_tree().get_nodes_in_group("container")
	var nearest: Node3D = null
	var min_dist: float = INF
	
	for c in containers:
		if c.get("container_category") == category:
			var dist := from_position.distance_to(c.global_position)
			if dist < min_dist:
				min_dist = dist
				nearest = c
	
	return nearest

func get_all_container_categories() -> Dictionary:
	"""Получить список контейнеров по категориям"""
	var result: Dictionary = {}
	var containers := get_tree().get_nodes_in_group("container")
	for c in containers:
		var cat: String = c.get("container_category")
		if not result.has(cat):
			result[cat] = []
		result[cat].append(c)
	return result
