extends Node3D

## Контейнер для хранения электронных компонентов
## Прозрачный пластиковый контейнер с открывающейся крышкой
## Категории: резисторы, конденсаторы, диоды, транзисторы, микросхемы,
##            светодиоды, провода, разъёмы, платы, сердечники, катушки, трансформаторы

@export_enum("resistor", "capacitor", "diode", "transistor", "ic", "led", "wire", "connector", "pcb", "core", "coil", "transformer") var container_category: String = "resistor"
@export var max_capacity: int = 50
@export var container_color: Color = Color(0.9, 0.9, 0.95, 0.3)  # Полупрозрачный

# Состояние
var is_open: bool = false
var contents: Array = []  # Массив электронных компонентов
var open_animation_progress: float = 0.0
var interaction_text: String = ""

# Ссылки на анимацию
var lid_node: Node3D = null
var lid_open_angle: float = -110.0  # Угол открытия крышки

signal container_opened(container: Node3D)
signal container_closed(container: Node3D)
signal component_added(component: Node3D, container: Node3D)
signal component_removed(component: Node3D, container: Node3D)

func _ready() -> void:
	add_to_group("container")
	add_to_group("interactable")
	
	# Поиск крышки
	lid_node = get_node_or_null("Lid")
	
	# Взаимодействие
	interaction_text = "Контейнер: " + _get_category_name()

func toggle_open() -> void:
	if is_open:
		close()
	else:
		open()

func open() -> void:
	if is_open:
		return
	is_open = true
	
	# Анимация открытия крышки
	if lid_node:
		var tween := create_tween()
		tween.tween_property(lid_node, "rotation_degrees:x", lid_open_angle, 0.3)
	
	emit_signal("container_opened", self)
	print("[Container] Открыт: ", _get_category_name())

func close() -> void:
	if not is_open:
		return
	
	# Проверить, не извлекается ли компонент
	var extracting := false
	for comp in contents:
		if comp and comp.get("is_grabbed") == true:
			extracting = true
			break
	
	if extracting:
		return
	
	is_open = false
	
	# Анимация закрытия крышки
	if lid_node:
		var tween := create_tween()
		tween.tween_property(lid_node, "rotation_degrees:x", 0.0, 0.3)
	
	emit_signal("container_closed", self)
	print("[Container] Закрыт: ", _get_category_name())

func add_component(component: Node3D) -> bool:
	if contents.size() >= max_capacity:
		print("[Container] Контейнер полон!")
		return false
	
	contents.append(component)
	component.is_in_container = true
	component.container_ref = self
	
	# Размещение компонента внутри контейнера
	var slot_index := contents.size() - 1
	var slot_position := _get_slot_position(slot_index)
	component.global_position = slot_position
	
	emit_signal("component_added", component, self)
	print("[Container] Добавлен компонент в ", _get_category_name(), " (", contents.size(), "/", max_capacity, ")")
	return true

func remove_component(component: Node3D) -> void:
	contents.erase(component)
	if component:
		component.is_in_container = false
		component.container_ref = null
	
	# Переупорядочивание оставшихся компонентов
	_rearrange_contents()
	
	emit_signal("component_removed", component, self)
	print("[Container] Удалён компонент из ", _get_category_name())

func get_contents() -> Array:
	return contents

func get_count() -> int:
	return contents.size()

func _get_slot_position(index: int) -> Vector3:
	"""Расчёт позиции слота для компонента в контейнере (сетка 5x10)"""
	var row := index / 5
	var col := index % 5
	var spacing := 0.02  # 2 см между компонентами
	var offset_x := -0.04 + col * spacing
	var offset_z := -0.08 + row * spacing
	return Vector3(offset_x, 0.01, offset_z)

func _rearrange_contents() -> void:
	for i in range(contents.size()):
		var comp = contents[i]
		if comp:
			var target_pos := _get_slot_position(i)
			if comp.has_node("AnimationPlayer"):
				pass  # Можно добавить плавное перемещение
			else:
				comp.position = target_pos

func _get_category_name() -> String:
	match container_category:
		"resistor": return "Резисторы"
		"capacitor": return "Конденсаторы"
		"diode": return "Диоды"
		"transistor": return "Транзисторы"
		"ic": return "Микросхемы"
		"led": return "Светодиоды"
		"wire": return "Провода"
		"connector": return "Разъёмы"
		"pcb": return "Печатные платы"
		"core": return "Магнитные сердечники"
		"coil": return "Катушки"
		"transformer": return "Трансформаторы"
		_: return "Неизвестно"

func interact() -> void:
	toggle_open()

func get_save_data() -> Dictionary:
	var component_data: Array = []
	for comp in contents:
		if comp and comp.has_method("get_save_data"):
			component_data.append(comp.get_save_data())
	
	return {
		"category": container_category,
		"is_open": is_open,
		"position": {"x": global_position.x, "y": global_position.y, "z": global_position.z},
		"rotation": {"x": global_rotation.x, "y": global_rotation.y, "z": global_rotation.z},
		"components": component_data
	}

func load_save_data(data: Dictionary) -> void:
	if data.has("position"):
		var pos = data["position"]
		global_position = Vector3(pos["x"], pos["y"], pos["z"])
	if data.has("rotation"):
		var rot = data["rotation"]
		global_rotation = Vector3(rot["x"], rot["y"], rot["z"])
	if data.has("is_open") and data["is_open"]:
		open()
