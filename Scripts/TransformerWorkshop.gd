extends Node3D
class_name TransformerWorkshop

## Система создания трансформаторов
## Полная игровая механика: сердечник → провод → намотка → корпус → эпоксидка → готовый трансформатор
## Этапы:
## 1. Выбор сердечника
## 2. Выбор материала провода
## 3. Подготовка каркаса
## 4. Анимация намотки обмоток
## 5. Подготовка корпуса
## 6. Заливка эпоксидной смолой
## 7. Анимация затвердевания
## 8. Получение готового трансформатора

enum TransformerStage {
	NOT_STARTED,
	CORE_SELECTED,
	FRAME_READY,
	WINDING_PRIMARY,
	WINDING_SECONDARY,
	HOUSING_READY,
	EPOXY_POURING,
	EPOXY_CURING,
	COMPLETED
}

# Экспорт параметров
@export var max_primary_turns: int = 500
@export var max_secondary_turns: int = 200

# Текущее состояние
var stage: int = TransformerStage.NOT_STARTED
var core_type: String = ""       # ferrite, toroidal, e_core
var wire_material: String = ""   # copper, aluminum
var wire_gauge: float = 0.0     # мм (диаметр провода)
var primary_turns: int = 0
var secondary_turns: int = 0
var primary_wire_length: float = 0.0
var secondary_wire_length: float = 0.0
var epoxy_amount: float = 0.0
var curing_progress: float = 0.0
var is_curing: bool = false
var curing_time: float = 30.0  # секунды игрового времени

# Характеристики готового трансформатора
var input_voltage: float = 220.0
var output_voltage: float = 0.0
var max_power: float = 0.0
var efficiency: float = 0.0
var weight: float = 0.0
var dimensions: Vector3 = Vector3.ZERO

# Визуальные ссылки
var core_mesh: MeshInstance3D = null
var winding_mesh_primary: MeshInstance3D = null
var winding_mesh_secondary: MeshInstance3D = null
var housing_mesh: MeshInstance3D = null
var epoxy_mesh: MeshInstance3D = null

# Анимация намотки
var winding_animation_speed: float = 10.0  # витков в секунду
var is_winding: bool = false
var winding_target: int = 0
var current_winding: int = 0
var is_primary_winding: bool = true

signal stage_changed(new_stage: int)
signal winding_progress(current: int, target: int)
signal curing_progress_update(progress: float)
signal transformer_completed(transformer_data: Dictionary)

func _ready() -> void:
	add_to_group("transformer_workshop")
	add_to_group("interactable")
	print("[TransformerWorkshop] Мастерская инициализирована")

func _process(delta: float) -> void:
	# Анимация намотки
	if is_winding:
		_update_winding_animation(delta)
	
	# Анимация затвердевания эпоксидки
	if is_curing:
		_update_curing_animation(delta)

# ==================== ЭТАП 1: Выбор сердечника ====================

func select_core(type: String, core_dimensions: Vector3 = Vector3(0.04, 0.03, 0.02)) -> bool:
	"""Выбор типа сердечника: ferrite, toroidal, e_core"""
	if stage != TransformerStage.NOT_STARTED:
		print("[Workshop] Уже начата работа")
		return false
	
	core_type = type
	dimensions = core_dimensions
	
	match type:
		"ferrite":
			max_primary_turns = 500
			max_secondary_turns = 200
			weight = 0.05
			efficiency = 0.85
		"toroidal":
			max_primary_turns = 800
			max_secondary_turns = 300
			weight = 0.08
			efficiency = 0.92
		"e_core":
			max_primary_turns = 600
			max_secondary_turns = 250
			weight = 0.12
			efficiency = 0.88
	
	print("[Workshop] Выбран сердечник: ", type)
	_create_core_visual(type)
	stage = TransformerStage.CORE_SELECTED
	emit_signal("stage_changed", stage)
	return true

# ==================== ЭТАП 2: Выбор материала провода ====================

func select_wire_material(material: String, gauge: float = 0.5) -> bool:
	"""Выбор материала и диаметра провода"""
	if stage != TransformerStage.CORE_SELECTED:
		return false
	
	wire_material = material
	wire_gauge = gauge
	
	match material:
		"copper":
			efficiency += 0.05
		"aluminum":
			efficiency -= 0.05
			weight *= 0.6
	
	print("[Workshop] Выбран провод: ", material, " Ø", gauge, "мм")
	
	stage = TransformerStage.FRAME_READY
	emit_signal("stage_changed", stage)
	return true

# ==================== ЭТАП 3-4: Намотка обмоток ====================

func start_primary_winding(target_turns: int) -> bool:
	"""Начало намотки первичной обмотки"""
	if stage != TransformerStage.FRAME_READY:
		return false
	
	if target_turns > max_primary_turns:
		print("[Workshop] Слишком много витков! Макс: ", max_primary_turns)
		return false
	
	primary_turns = target_turns
	winding_target = target_turns
	current_winding = 0
	is_winding = true
	is_primary_winding = true
	
	# Расчёт длины провода
	primary_wire_length = _calculate_wire_length(target_turns)
	
	print("[Workshop] Начало намотки первичной обмотки: ", target_turns, " витков")
	return true

func start_secondary_winding(target_turns: int) -> bool:
	"""Начало намотки вторичной обмотки"""
	if stage != TransformerStage.WINDING_PRIMARY:
		return false
	
	if target_turns > max_secondary_turns:
		print("[Workshop] Слишком много витков! Макс: ", max_secondary_turns)
		return false
	
	secondary_turns = target_turns
	winding_target = target_turns
	current_winding = 0
	is_winding = true
	is_primary_winding = false
	
	secondary_wire_length = _calculate_wire_length(target_turns)
	
	print("[Workshop] Начало намотки вторичной обмотки: ", target_turns, " витков")
	return true

func _update_winding_animation(delta: float) -> void:
	"""Анимация постепенной намотки"""
	current_winding += int(winding_animation_speed * delta)
	
	if current_winding >= winding_target:
		current_winding = winding_target
		is_winding = false
		_on_winding_completed()
	else:
		# Обновление визуализации намотки
		var progress: float = float(current_winding) / float(winding_target)
		_update_winding_visual(progress)
	
	emit_signal("winding_progress", current_winding, winding_target)

func _on_winding_completed() -> void:
	if is_primary_winding:
		print("[Workshop] Первичная обмотка готова: ", primary_turns, " витков")
		stage = TransformerStage.WINDING_PRIMARY
	else:
		print("[Workshop] Вторичная обмотка готова: ", secondary_turns, " витков")
		stage = TransformerStage.WINDING_SECONDARY
		_calculate_transformer_specs()
	
	emit_signal("stage_changed", stage)

func _calculate_wire_length(turns: int) -> float:
	"""Расчёт необходимой длины провода"""
	var avg_turn_length: float
	match core_type:
		"ferrite":
			avg_turn_length = PI * dimensions.x * 1.5
		"toroidal":
			avg_turn_length = PI * (dimensions.x + dimensions.y) * 0.5
		"e_core":
			avg_turn_length = (dimensions.x + dimensions.y) * 4.0
		_:
			avg_turn_length = 0.1
	
	return avg_turn_length * turns / 1000.0  # В метрах

func _calculate_transformer_specs() -> void:
	"""Расчёт характеристик трансформатора"""
	if primary_turns > 0 and secondary_turns > 0:
		# Коэффициент трансформации
		var ratio: float = float(secondary_turns) / float(primary_turns)
		output_voltage = input_voltage * ratio
		
		# Максимальная мощность (зависит от сердечника и провода)
		var core_area: float = dimensions.x * dimensions.y * 10000.0  # см²
		max_power = core_area * efficiency * 1.5  # Вт
		
		# Вес с учётом обмоток
		var wire_density: float = 8.96 if wire_material == "copper" else 2.7  # г/см³
		var wire_volume: float = (primary_wire_length + secondary_wire_length) * (PI * pow(wire_gauge / 200.0, 2))
		weight += wire_volume * wire_density * 1000.0
		
		print("[Workshop] Характеристики трансформатора:")
		print("  Выходное напряжение: ", output_voltage, "В")
		print("  Макс. мощность: ", max_power, "Вт")
		print("  Эффективность: ", efficiency * 100.0, "%")
		print("  Вес: ", weight, "кг")

# ==================== ЭТАП 5-6: Корпус и эпоксидка ====================

func prepare_housing() -> bool:
	"""Подготовка корпуса"""
	if stage != TransformerStage.WINDING_SECONDARY:
		return false
	
	weight += 0.03  # Вес корпуса
	print("[Workshop] Корпус подготовлен")
	_create_housing_visual()
	stage = TransformerStage.HOUSING_READY
	emit_signal("stage_changed", stage)
	return true

func start_epoxy_pour(amount: float = 50.0) -> bool:
	"""Заливка эпоксидной смолой"""
	if stage != TransformerStage.HOUSING_READY:
		return false
	
	epoxy_amount = amount
	is_curing = true
	curing_progress = 0.0
	weight += epoxy_amount * 0.0012  # Плотность эпоксидки ~1.2 г/см³
	
	print("[Workshop] Заливка эпоксидной смолой...")
	_create_epoxy_visual()
	stage = TransformerStage.EPOXY_POURING
	emit_signal("stage_changed", stage)
	return true

func _update_curing_animation(delta: float) -> void:
	"""Анимация затвердевания эпоксидки"""
	curing_progress += delta / curing_time
	
	if curing_progress >= 1.0:
		curing_progress = 1.0
		is_curing = false
		_on_curing_completed()
	
	emit_signal("curing_progress_update", curing_progress)

func _on_curing_completed() -> void:
	"""Затвердевание завершено — трансформатор готов"""
	stage = TransformerStage.COMPLETED
	print("[Workshop] Трансформатор готов!")
	print("  Напряжение: ", output_voltage, "В")
	print("  Мощность: ", max_power, "Вт")
	
	# Уведомление
	var data := get_transformer_data()
	emit_signal("transformer_completed", data)
	emit_signal("stage_changed", stage)

# ==================== Визуальные методы ====================

func _create_core_visual(type: String) -> void:
	"""Создание визуальной модели сердечника"""
	# Будет заменено на реальную 3D-модель
	if core_mesh:
		core_mesh.queue_free()
	
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "CoreMesh"
	
	match type:
		"ferrite":
			var box := BoxMesh.new()
			box.size = dimensions
			mesh_instance.mesh = box
		"toroidal":
			var torus := _create_torus_mesh(dimensions.x, dimensions.y)
			mesh_instance.mesh = torus
		"e_core":
			var box := BoxMesh.new()
			box.size = dimensions
			mesh_instance.mesh = box
	
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.2, 0.2, 0.25)  # Тёмно-серый феррит
	mesh_instance.set_surface_override_material(0, material)
	
	add_child(mesh_instance)
	core_mesh = mesh_instance

func _create_torus_mesh(outer_radius: float, inner_radius: float) -> Mesh:
	"""Создание тороидальной геометрии"""
	var torus := TorusMesh.new()
	torus.inner_radius = inner_radius
	torus.outer_radius = outer_radius
	return torus

func _update_winding_visual(progress: float) -> void:
	"""Обновление визуализации намотки"""
	var target_mesh: MeshInstance3D
	if is_primary_winding:
		target_mesh = winding_mesh_primary
	else:
		target_mesh = winding_mesh_secondary
	
	if target_mesh:
		var material := target_mesh.get_surface_override_material(0)
		if material:
			if wire_material == "copper":
				material.albedo_color = Color(0.72, 0.45, 0.2).lerp(Color(0.8, 0.5, 0.2), progress)
			else:
				material.albedo_color = Color(0.75, 0.75, 0.78).lerp(Color(0.85, 0.85, 0.88), progress)

func _create_housing_visual() -> void:
	"""Создание визуальной модели корпуса"""
	if housing_mesh:
		housing_mesh.queue_free()
	
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "HousingMesh"
	var box := BoxMesh.new()
	box.size = dimensions * 1.3  # Корпус немного больше
	mesh_instance.mesh = box
	
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.15, 0.15, 0.18, 0.9)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh_instance.set_surface_override_material(0, material)
	
	add_child(mesh_instance)
	housing_mesh = mesh_instance

func _create_epoxy_visual() -> void:
	"""Создание визуализации эпоксидной заливки"""
	if epoxy_mesh:
		epoxy_mesh.queue_free()
	
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "EpoxyMesh"
	var box := BoxMesh.new()
	box.size = dimensions * 1.25
	mesh_instance.mesh = box
	
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.6, 0.5, 0.2, 0.5)  # Полупрозрачная жёлтая эпоксидка
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh_instance.set_surface_override_material(0, material)
	
	add_child(mesh_instance)
	epoxy_mesh = mesh_instance

# ==================== Данные трансформатора ====================

func get_transformer_data() -> Dictionary:
	return {
		"core_type": core_type,
		"wire_material": wire_material,
		"wire_gauge": wire_gauge,
		"primary_turns": primary_turns,
		"secondary_turns": secondary_turns,
		"primary_wire_length": primary_wire_length,
		"secondary_wire_length": secondary_wire_length,
		"input_voltage": input_voltage,
		"output_voltage": output_voltage,
		"max_power": max_power,
		"efficiency": efficiency,
		"weight": weight,
		"dimensions": {"x": dimensions.x, "y": dimensions.y, "z": dimensions.z},
		"epoxy_amount": epoxy_amount,
		"stage": stage
	}

func reset() -> void:
	"""Сброс мастерской для нового трансформатора"""
	stage = TransformerStage.NOT_STARTED
	core_type = ""
	wire_material = ""
	wire_gauge = 0.0
	primary_turns = 0
	secondary_turns = 0
	primary_wire_length = 0.0
	secondary_wire_length = 0.0
	epoxy_amount = 0.0
	curing_progress = 0.0
	is_curing = false
	is_winding = false
	output_voltage = 0.0
	max_power = 0.0
	efficiency = 0.0
	weight = 0.0
	
	# Удаление визуальных элементов
	if core_mesh:
		core_mesh.queue_free()
		core_mesh = null
	if winding_mesh_primary:
		winding_mesh_primary.queue_free()
		winding_mesh_primary = null
	if winding_mesh_secondary:
		winding_mesh_secondary.queue_free()
		winding_mesh_secondary = null
	if housing_mesh:
		housing_mesh.queue_free()
		housing_mesh = null
	if epoxy_mesh:
		epoxy_mesh.queue_free()
		epoxy_mesh = null
	
	print("[Workshop] Мастерская сброшена")

func interact() -> void:
	"""Взаимодействие с мастерской"""
	# Показать текущий статус
	print("[Workshop] Этап: ", TransformerStage.keys()[stage])
	print("[Workshop] Сердечник: ", core_type if core_type else "не выбран")
	print("[Workshop] Провод: ", wire_material if wire_material else "не выбран")
	print("[Workshop] Первичная обмотка: ", primary_turns, " витков")
	print("[Workshop] Вторичная обмотка: ", secondary_turns, " витков")

func get_save_data() -> Dictionary:
	return get_transformer_data()

func load_save_data(data: Dictionary) -> void:
	if data.is_empty():
		return
	# Восстановление состояния
	core_type = data.get("core_type", "")
	wire_material = data.get("wire_material", "")
	primary_turns = data.get("primary_turns", 0)
	secondary_turns = data.get("secondary_turns", 0)
	stage = data.get("stage", TransformerStage.NOT_STARTED)
