extends Node

## Система монтажа компонентов на макетную плату
## Управляет размещением, перемещением и удалением компонентов
## Проверяет корректность размещения

enum MountState {
	FREE,        # Компонент свободен (не на плате)
	PLACED,      # Размещён на плате (не пропаян)
	SOLDERED,    # Пропаян
	DEFECTIVE,   # Дефектный (неправильная полярность, перегрев)
}

# Реестр смонтированных компонентов
# Ключ: компонент, значение: {state, breadboard, positions: [Vector2i], ...}
var mounted_components: Dictionary = {}

# Ссылки
var soldering_system: Node = null
var sim: Node = null

signal component_mounted(component: Node, breadboard: Node, positions: Array)
signal component_unmounted(component: Node)
signal mount_error(message: String)
signal polarity_warning(component: Node, message: String)

func _ready() -> void:
	add_to_group("mount_system")
	
	soldering_system = get_tree().get_first_node_in_group("soldering_system")
	sim = get_tree().get_first_node_in_group("electrical_simulation")
	
	print("[ComponentMountSystem] Система монтажа инициализирована")

func mount_component(component: Node, breadboard: Node, row: int, col: int, orientation: int = 0) -> bool:
	"""Размещение компонента на макетной плате
	orientation: 0 = горизонтально, 1 = вертикально"""
	
	if not component or not breadboard:
		mount_error.emit("Неверный компонент или плата")
		return false
	
	# Определяем занимаемые отверстия
	var holes := _calculate_occupied_holes(component, row, col, orientation)
	
	# Проверка на занятость
	for hole in holes:
		if breadboard.is_hole_occupied(hole.x, hole.y):
			mount_error.emit("Отверстие [%d,%d] уже занято" % [hole.x, hole.y])
			return false
	
	# Проверка полярности (для диодов, LED, конденсаторов)
	var polarity_check := _check_polarity(component, row, col, orientation)
	if not polarity_check["ok"]:
		polarity_warning.emit(component, polarity_check["message"])
		# Не блокируем — просто предупреждаем
	
	# Размещаем в каждом отверстии
	for i in range(holes.size()):
		var h: Vector2i = holes[i]
		var lead_idx: int = min(i, 1)  # 2 вывода максимум
		if not breadboard.place_component(component, h.x, h.y, lead_idx):
			# Откат при ошибке
			_unmount_from_breadboard(component, breadboard, holes, i)
			mount_error.emit("Ошибка размещения в [%d,%d]" % [h.x, h.y])
			return false
	
	# Регистрируем
	mounted_components[component] = {
		"state": MountState.PLACED,
		"breadboard": breadboard,
		"holes": holes,
		"orientation": orientation,
		"row": row,
		"col": col,
	}
	
	component_mounted.emit(component, breadboard, holes)
	print("[MountSystem] Компонент размещён: %s в [%d,%d] orientation=%d" % [
		component.name, row, col, orientation
	])
	return true

func unmount_component(component: Node) -> bool:
	"""Извлечение компонента с платы"""
	if not mounted_components.has(component):
		return false
	
	var data: Dictionary = mounted_components[component]
	var breadboard: Node = data["breadboard"]
	var holes: Array = data["holes"]
	
	# Удаляем из каждого отверстия
	for h in holes:
		breadboard.remove_component(h.x, h.y)
	
	mounted_components.erase(component)
	component_unmounted.emit(component)
	print("[MountSystem] Компонент извлечён: ", component.name)
	return true

func move_component(component: Node, new_row: int, new_col: int) -> bool:
	"""Перемещение компонента на другое место"""
	if not mounted_components.has(component):
		return false
	
	var data: Dictionary = mounted_components[component]
	var breadboard: Node = data["breadboard"]
	var orientation: int = data["orientation"]
	
	# Сначала извлекаем
	if not unmount_component(component):
		return false
	
	# Размещаем на новом месте
	return mount_component(component, breadboard, new_row, new_col, orientation)

func solder_component(component: Node) -> Dictionary:
	"""Пайка компонента — пайка всех контактов"""
	if not mounted_components.has(component):
		mount_error.emit("Компонент не размещён")
		return {}
	
	if not soldering_system:
		mount_error.emit("Система пайки недоступна")
		return {}
	
	var data: Dictionary = mounted_components[component]
	var breadboard: Node = data["breadboard"]
	var holes: Array = data["holes"]
	
	# Пропаиваем все точки контакта
	var results: Array = []
	for h in holes:
		var node_id: int = breadboard.get_hole_node(h.x, h.y)
		if node_id >= 0:
			if soldering_system.start_soldering(component):
				var result: Dictionary = soldering_system.finish_soldering()
				results.append(result)
	
	# Обновляем состояние
	if results.size() > 0:
		var best_quality: int = 0
		for r in results:
			var rd: Dictionary = r
			if rd.has("quality"):
				best_quality = max(best_quality, int(rd["quality"]))
		
		if best_quality >= 2:  # GOOD_SOLDER
			data["state"] = MountState.SOLDERED
		else:
			data["state"] = MountState.DEFECTIVE
	
	return {"results": results, "state": data["state"]}

func _calculate_occupied_holes(component: Node, row: int, col: int, orientation: int) -> Array:
	"""Расчёт занимаемых отверстий для компонента"""
	var holes: Array = []
	
	# Компоненты с 2 выводами (большинство): занимают 2 отверстия в строке
	# DIP-корпуса: занимают отверстия в двух рядах (a и b сторона от канавки)
	
	if component.has_method("get_lead_count"):
		var leads: int = component.get_lead_count()
		if leads == 2:
			if orientation == 0:
				# Горизонтально: два отверстия в одной строке
				holes.append(Vector2i(row, col))
				holes.append(Vector2i(row, col + 1))
			else:
				# Вертикально: по разные стороны канавки
				holes.append(Vector2i(row, col))
				holes.append(Vector2i(row + 1, col))
		elif leads == 4:
			# DIP-8 и т.д. — занимают 2 ряда
			holes.append(Vector2i(row, col))
			holes.append(Vector2i(row, col + 1))
			holes.append(Vector2i(row + 7, col))  # По другую сторону канавки
			holes.append(Vector2i(row + 7, col + 1))
	else:
		# По умолчанию — 2 вывода
		holes.append(Vector2i(row, col))
		holes.append(Vector2i(row, col + 1))
	
	return holes

func _check_polarity(component: Node, row: int, col: int, orientation: int) -> Dictionary:
	"""Проверка полярности компонента"""
	if component.has_method("is_polarized"):
		if component.is_polarized():
			# Проверяем что анод подключён к положительному потенциалу
			if component.has_method("get_polarity_warning"):
				var warning: String = component.get_polarity_warning()
				if not warning.is_empty():
					return {"ok": false, "message": warning}
	
	return {"ok": true, "message": ""}

func _unmount_from_breadboard(component: Node, breadboard: Node, holes: Array, up_to: int) -> void:
	"""Откат размещения при ошибке"""
	for i in range(up_to):
		var h: Vector2i = holes[i]
		breadboard.remove_component(h.x, h.y)

# === Запросы ===

func get_mount_state(component: Node) -> int:
	if mounted_components.has(component):
		return mounted_components[component]["state"]
	return MountState.FREE

func get_mount_info(component: Node) -> Dictionary:
	return mounted_components.get(component, {})

func get_all_mounted() -> Dictionary:
	return mounted_components

func get_components_on_board(breadboard: Node) -> Array:
	var result: Array = []
	for comp in mounted_components:
		if mounted_components[comp]["breadboard"] == breadboard:
			result.append(comp)
	return result

# === Save/Load ===

func get_save_data() -> Dictionary:
	var data := {}
	for comp in mounted_components:
		var info = mounted_components[comp]
		data[comp.name] = {
			"state": info["state"],
			"orientation": info["orientation"],
			"row": info["row"],
			"col": info["col"],
			"holes": info["holes"],
		}
	return data

func load_save_data(data: Dictionary) -> void:
	# Восстановление будет выполнено при загрузке компонентов
	pass
