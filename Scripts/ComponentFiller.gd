extends Node3D

## Заполнение контейнеров компонентами
## Создаёт визуальные модели компонентов и размещает их в контейнерах

func _ready() -> void:
	# Ждём пока все контейнеры будут созданы
	await get_tree().process_frame
	_fill_all_containers()
	print("[ComponentFiller] Контейнеры заполнены")

func _fill_all_containers() -> void:
	"""Заполнение всех контейнеров компонентами"""
	var containers := get_tree().get_nodes_in_group("container")
	
	for container in containers:
		var category: String = container.get("container_category")
		if category.is_empty():
			continue
		
		var components_data: Array = _get_components_for_category(category)
		for comp_data in components_data:
			var component := _create_component_visual(comp_data)
			if component:
				container.add_child(component)
		
		print("[ComponentFiller] ", _category_name(category), ": ", components_data.size(), " компонентов")

func _get_components_for_category(category: String) -> Array:
	"""Получить список компонентов для категории"""
	match category:
		"resistor":
			return _create_resistors()
		"capacitor":
			return _create_capacitors()
		"diode":
			return _create_diodes()
		"transistor":
			return _create_transistors()
		"ic":
			return _create_ics()
		"led":
			return _create_leds()
		_:
			return []

func _create_resistors() -> Array:
	"""Создание резисторов"""
	var values := [
		{"value": "100Ω", "color": Color(0.6, 0.4, 0.2), "resistance": 100.0},
		{"value": "220Ω", "color": Color(0.6, 0.4, 0.2), "resistance": 220.0},
		{"value": "330Ω", "color": Color(0.6, 0.4, 0.2), "resistance": 330.0},
		{"value": "470Ω", "color": Color(0.6, 0.4, 0.2), "resistance": 470.0},
		{"value": "1kΩ", "color": Color(0.6, 0.4, 0.2), "resistance": 1000.0},
		{"value": "2.2kΩ", "color": Color(0.6, 0.4, 0.2), "resistance": 2200.0},
		{"value": "4.7kΩ", "color": Color(0.6, 0.4, 0.2), "resistance": 4700.0},
		{"value": "10kΩ", "color": Color(0.6, 0.4, 0.2), "resistance": 10000.0},
		{"value": "47kΩ", "color": Color(0.6, 0.4, 0.2), "resistance": 47000.0},
		{"value": "100kΩ", "color": Color(0.6, 0.4, 0.2), "resistance": 100000.0},
	]
	
	var result: Array = []
	for v in values:
		# По 3 штуки каждого номинала
		for j in range(3):
			v["type"] = "resistor"
			result.append(v.duplicate())
	return result

func _create_capacitors() -> Array:
	"""Создание конденсаторов"""
	var values := [
		{"value": "100pF", "color": Color(0.8, 0.6, 0.2), "capacitance": 0.0000000001},
		{"value": "1nF", "color": Color(0.8, 0.6, 0.2), "capacitance": 0.000000001},
		{"value": "10nF", "color": Color(0.8, 0.6, 0.2), "capacitance": 0.00000001},
		{"value": "100nF", "color": Color(0.8, 0.6, 0.2), "capacitance": 0.0000001},
		{"value": "1µF", "color": Color(0.2, 0.3, 0.7), "capacitance": 0.000001},
		{"value": "10µF", "color": Color(0.2, 0.3, 0.7), "capacitance": 0.00001},
	]
	var result: Array = []
	for v in values:
		for j in range(3):
			v["type"] = "capacitor"
			result.append(v.duplicate())
	return result

func _create_diodes() -> Array:
	"""Создание диодов"""
	var values := [
		{"value": "1N4148", "color": Color(0.1, 0.1, 0.1), "max_voltage": 100.0, "max_current": 0.3},
		{"value": "1N4007", "color": Color(0.1, 0.1, 0.1), "max_voltage": 1000.0, "max_current": 1.0},
		{"value": "1N5819", "color": Color(0.1, 0.1, 0.1), "max_voltage": 40.0, "max_current": 1.0},
	]
	var result: Array = []
	for v in values:
		for j in range(5):
			v["type"] = "diode"
			result.append(v.duplicate())
	return result

func _create_transistors() -> Array:
	"""Создание транзисторов"""
	var values := [
		{"value": "BC547", "color": Color(0.15, 0.15, 0.15), "max_voltage": 45.0},
		{"value": "BC557", "color": Color(0.15, 0.15, 0.15), "max_voltage": 45.0},
		{"value": "2N2222", "color": Color(0.15, 0.15, 0.15), "max_voltage": 30.0},
		{"value": "IRF540", "color": Color(0.2, 0.2, 0.2), "max_voltage": 100.0},
	]
	var result: Array = []
	for v in values:
		for j in range(3):
			v["type"] = "transistor"
			result.append(v.duplicate())
	return result

func _create_ics() -> Array:
	"""Создание микросхем"""
	var values := [
		{"value": "NE555", "color": Color(0.1, 0.1, 0.12)},
		{"value": "LM7805", "color": Color(0.1, 0.1, 0.12)},
		{"value": "LM317", "color": Color(0.1, 0.1, 0.12)},
	]
	var result: Array = []
	for v in values:
		for j in range(3):
			v["type"] = "ic"
			result.append(v.duplicate())
	return result

func _create_leds() -> Array:
	"""Создание светодиодов"""
	var colors := [
		{"value": "RED", "color": Color(0.9, 0.1, 0.1), "forward_voltage": 1.8},
		{"value": "GREEN", "color": Color(0.1, 0.8, 0.1), "forward_voltage": 2.1},
		{"value": "BLUE", "color": Color(0.1, 0.3, 0.9), "forward_voltage": 3.0},
		{"value": "YELLOW", "color": Color(0.9, 0.8, 0.1), "forward_voltage": 2.0},
		{"value": "WHITE", "color": Color(0.9, 0.9, 0.9), "forward_voltage": 3.3},
	]
	var result: Array = []
	for c in colors:
		for j in range(4):
			c["type"] = "led"
			result.append(c.duplicate())
	return result

func _create_component_visual(data: Dictionary) -> Node3D:
	"""Создание визуальной модели компонента"""
	var comp := Node3D.new()
	comp.name = data.get("type", "comp") + "_" + data.get("value", "")
	comp.set_meta("component_data", data)
	
	match data.get("type", ""):
		"resistor":
			_build_resistor_visual(comp, data)
		"capacitor":
			_build_capacitor_visual(comp, data)
		"diode":
			_build_diode_visual(comp, data)
		"transistor":
			_build_transistor_visual(comp, data)
		"ic":
			_build_ic_visual(comp, data)
		"led":
			_build_led_visual(comp, data)
	
	comp.add_to_group("interactable")
	comp.add_to_group("component")
	return comp

func _build_resistor_visual(comp: Node3D, data: Dictionary) -> void:
	"""Визуальная модель резистора"""
	# Тело резистора
	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.003
	body_mesh.height = 0.012
	body.mesh = body_mesh
	
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.85, 0.75, 0.55)
	body_mat.roughness = 0.8
	body.set_surface_override_material(0, body_mat)
	body.rotation_degrees = Vector3(0, 0, 90)
	comp.add_child(body)
	
	# Ножки
	for side in [-1, 1]:
		var leg := MeshInstance3D.new()
		var leg_cyl := CylinderMesh.new()
		leg_cyl.top_radius = 0.0008
		leg_cyl.bottom_radius = 0.0008
		leg_cyl.height = 0.01
		leg.mesh = leg_cyl
		
		var leg_mat := StandardMaterial3D.new()
		leg_mat.albedo_color = Color(0.7, 0.7, 0.3)
		leg_mat.metallic = 0.8
		leg.set_surface_override_material(0, leg_mat)
		leg.position = Vector3(side * 0.01, 0, 0)
		leg.rotation_degrees = Vector3(0, 0, 90)
		comp.add_child(leg)

func _build_capacitor_visual(comp: Node3D, data: Dictionary) -> void:
	"""Визуальная модель конденсатора"""
	var body := MeshInstance3D.new()
	var body_mesh := CylinderMesh.new()
	body_mesh.top_radius = 0.004
	body_mesh.bottom_radius = 0.004
	body_mesh.height = 0.008
	body.mesh = body_mesh
	
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = data.get("color", Color(0.8, 0.6, 0.2))
	body_mat.roughness = 0.7
	body.set_surface_override_material(0, body_mat)
	comp.add_child(body)

func _build_diode_visual(comp: Node3D, data: Dictionary) -> void:
	"""Визуальная модель диода"""
	var body := MeshInstance3D.new()
	var body_mesh := CylinderMesh.new()
	body_mesh.top_radius = 0.002
	body_mesh.bottom_radius = 0.002
	body_mesh.height = 0.008
	body.mesh = body_mesh
	
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.1, 0.1, 0.1)
	body.set_surface_override_material(0, body_mat)
	body.rotation_degrees = Vector3(0, 0, 90)
	comp.add_child(body)
	
	# Полоска (катод)
	var band := MeshInstance3D.new()
	var band_mesh := CylinderMesh.new()
	band_mesh.top_radius = 0.0025
	band_mesh.bottom_radius = 0.0025
	band_mesh.height = 0.002
	band.mesh = band_mesh
	
	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = Color(0.8, 0.8, 0.8)
	band.set_surface_override_material(0, band_mat)
	band.position = Vector3(0.003, 0, 0)
	band.rotation_degrees = Vector3(0, 0, 90)
	comp.add_child(band)

func _build_transistor_visual(comp: Node3D, data: Dictionary) -> void:
	"""Визуальная модель транзистора"""
	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.005, 0.006, 0.002)
	body.mesh = body_mesh
	
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = data.get("color", Color(0.15, 0.15, 0.15))
	body_mat.roughness = 0.4
	body.set_surface_override_material(0, body_mat)
	comp.add_child(body)
	
	# Ножки
	for i in range(3):
		var leg := MeshInstance3D.new()
		var leg_cyl := CylinderMesh.new()
		leg_cyl.top_radius = 0.0005
		leg_cyl.bottom_radius = 0.0005
		leg_cyl.height = 0.008
		leg.mesh = leg_cyl
		
		var leg_mat := StandardMaterial3D.new()
		leg_mat.albedo_color = Color(0.7, 0.7, 0.3)
		leg_mat.metallic = 0.8
		leg.set_surface_override_material(0, leg_mat)
		leg.position = Vector3(-0.002 + i * 0.002, -0.007, 0)
		comp.add_child(leg)

func _build_ic_visual(comp: Node3D, data: Dictionary) -> void:
	"""Визуальная модель микросхемы (DIP-8)"""
	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.01, 0.004, 0.006)
	body.mesh = body_mesh
	
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.1, 0.1, 0.12)
	body_mat.roughness = 0.3
	body.set_surface_override_material(0, body_mat)
	comp.add_child(body)
	
	# Ножки (8 штук, по 4 с каждой стороны)
	for side in [-1, 1]:
		for i in range(4):
			var leg := MeshInstance3D.new()
			var leg_box := BoxMesh.new()
			leg_box.size = Vector3(0.0005, 0.004, 0.0005)
			leg.mesh = leg_box
			
			var leg_mat := StandardMaterial3D.new()
			leg_mat.albedo_color = Color(0.7, 0.7, 0.3)
			leg_mat.metallic = 0.8
			leg.set_surface_override_material(0, leg_mat)
			leg.position = Vector3(-0.003 + i * 0.002, -0.004, side * 0.004)
			comp.add_child(leg)
	
	# Маркер (точка)
	var mark := MeshInstance3D.new()
	var mark_mesh := SphereMesh.new()
	mark_mesh.radius = 0.001
	mark_mesh.height = 0.002
	mark.mesh = mark_mesh
	var mark_mat := StandardMaterial3D.new()
	mark_mat.albedo_color = Color(0.5, 0.5, 0.5)
	mark.set_surface_override_material(0, mark_mat)
	mark.position = Vector3(-0.004, 0.003, 0)
	comp.add_child(mark)

func _build_led_visual(comp: Node3D, data: Dictionary) -> void:
	"""Визуальная модель светодиода"""
	var body := MeshInstance3D.new()
	var body_mesh := SphereMesh.new()
	body_mesh.radius = 0.003
	body_mesh.height = 0.006
	body.mesh = body_mesh
	
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = data.get("color", Color(0.9, 0.1, 0.1))
	body_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	body_mat.albedo_color.a = 0.7
	body_mat.emission_enabled = true
	body_mat.emission = data.get("color", Color(0.9, 0.1, 0.1))
	body_mat.emission_energy_multiplier = 0.3
	body.set_surface_override_material(0, body_mat)
	comp.add_child(body)
	
	# Ножки
	for i in range(2):
		var leg := MeshInstance3D.new()
		var leg_cyl := CylinderMesh.new()
		leg_cyl.top_radius = 0.0004
		leg_cyl.bottom_radius = 0.0004
		leg_cyl.height = 0.012
		leg.mesh = leg_cyl
		
		var leg_mat := StandardMaterial3D.new()
		leg_mat.albedo_color = Color(0.7, 0.7, 0.3)
		leg_mat.metallic = 0.8
		leg.set_surface_override_material(0, leg_mat)
		leg.position = Vector3(-0.001 + i * 0.002, -0.009, 0)
		comp.add_child(leg)

func _category_name(category: String) -> String:
	match category:
		"resistor": return "Резисторы"
		"capacitor": return "Конденсаторы"
		"diode": return "Диоды"
		"transistor": return "Транзисторы"
		"ic": return "Микросхемы"
		"led": return "Светодиоды"
		_: return category
