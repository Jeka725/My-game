extends Node3D

## Построитель мебели — рабочий стол, кровать, тумбочка, шкафы, полки
## Все объекты интерактивны и имеют физику
## Скрипт прикреплён к узлу Room/Furniture/Desk
## Ссылки на другие узлы мебели через get_parent()

func _ready() -> void:
	_build_furniture()
	print("[FurnitureBuilder] Мебель размещена")

func _get_furniture() -> Node3D:
	"""Получить родительский узел Furniture"""
	return get_parent()

func _get_room() -> Node3D:
	"""Получить узел Room"""
	return get_parent().get_parent()

func _build_furniture() -> void:
	_build_work_desk()
	_build_bed()
	_build_nightstand()
	_build_shelves()
	_build_storage_containers()
	_build_tool_panel()

func _build_work_desk() -> void:
	"""Главный рабочий стол — 1.8м x 0.8м x 0.75м"""
	# self — это уже узел Desk в сцене
	# Добавляем геометрию стола прямо в self (Desk)
	
	# Столешница
	var top_mesh := MeshInstance3D.new()
	top_mesh.name = "DeskTop"
	var top_box := BoxMesh.new()
	top_box.size = Vector3(1.8, 0.04, 0.8)
	top_mesh.mesh = top_box
	
	var wood_material := StandardMaterial3D.new()
	wood_material.albedo_color = Color(0.55, 0.35, 0.2)
	wood_material.roughness = 0.7
	top_mesh.set_surface_override_material(0, wood_material)
	
	var top_collider := CollisionShape3D.new()
	var top_shape := BoxShape3D.new()
	top_shape.size = Vector3(1.8, 0.04, 0.8)
	top_collider.shape = top_shape
	
	add_child(top_mesh)
	add_child(top_collider)
	
	# Ножки стола
	for i in range(4):
		var leg := MeshInstance3D.new()
		leg.name = "DeskLeg_" + str(i)
		var leg_box := BoxMesh.new()
		leg_box.size = Vector3(0.04, 0.73, 0.04)
		leg.mesh = leg_box
		leg.set_surface_override_material(0, wood_material)
		
		var x_offset: float = -0.85 if i % 2 == 0 else 0.85
		var z_offset: float = -0.35 if i < 2 else 0.35
		leg.position = Vector3(x_offset, -0.385, z_offset)
		add_child(leg)
	
	add_to_group("furniture")
	add_to_group("interactable")
	
	# Предметы на столе
	_place_desk_items()

func _place_desk_items() -> void:
	"""Размещение инструментов на столе"""
	var desk_pos := Vector3(-1.5, 0.395, -1.8)
	
	# Силиконовый коврик для пайки
	var mat := _create_box("SolderingMat", Vector3(0.5, 0.003, 0.35), 
		Color(0.2, 0.45, 0.2), desk_pos + Vector3(0, 0.002, 0))
	mat.add_to_group("interactable")
	add_child(mat)
	
	# Паяльник в подставке (слева)
	var soldering := _create_soldering_station()
	soldering.position = desk_pos + Vector3(-0.55, 0.0, -0.1)
	add_child(soldering)
	
	# Мультиметр
	var multimeter := _create_box("Multimeter", Vector3(0.12, 0.04, 0.08),
		Color(0.8, 0.2, 0.1), desk_pos + Vector3(0.3, 0.02, 0.1))
	multimeter.add_to_group("instrument")
	multimeter.add_to_group("interactable")
	add_child(multimeter)
	
	# Макетная плата
	var breadboard := _create_box("Breadboard", Vector3(0.17, 0.01, 0.06),
		Color(0.9, 0.9, 0.85), desk_pos + Vector3(0.1, 0.005, -0.05))
	breadboard.add_to_group("interactable")
	add_child(breadboard)

func _create_soldering_station() -> Node3D:
	"""Интерактивная паяльная станция"""
	var station := Node3D.new()
	station.name = "SolderingStation"
	station.set_script(load("res://Scripts/SolderingStation.gd"))
	return station

func _build_bed() -> void:
	"""Односпальная кровать — 2.0м x 0.9м"""
	var furniture := _get_furniture()
	var bed_node := furniture.get_node("Bed")
	
	var bed := RigidBody3D.new()
	bed.name = "BedObject"
	bed.position = Vector3(2.0, 0.2, 1.5)
	bed.freeze = true
	
	# Матрас
	var mattress := MeshInstance3D.new()
	var mattress_box := BoxMesh.new()
	mattress_box.size = Vector3(2.0, 0.2, 0.9)
	mattress.mesh = mattress_box
	
	var mattress_material := StandardMaterial3D.new()
	mattress_material.albedo_color = Color(0.2, 0.25, 0.4)  # Тёмно-синий
	mattress_material.roughness = 0.9
	mattress.set_surface_override_material(0, mattress_material)
	
	var bed_collider := CollisionShape3D.new()
	var bed_shape := BoxShape3D.new()
	bed_shape.size = Vector3(2.0, 0.4, 0.9)
	bed_collider.shape = bed_shape
	bed_collider.position = Vector3(0, -0.1, 0)
	
	bed.add_child(mattress)
	bed.add_child(bed_collider)
	
	# Подушка
	var pillow := MeshInstance3D.new()
	var pillow_box := BoxMesh.new()
	pillow_box.size = Vector3(0.4, 0.08, 0.3)
	pillow.mesh = pillow_box
	
	var pillow_material := StandardMaterial3D.new()
	pillow_material.albedo_color = Color(0.9, 0.9, 0.92)
	pillow.position = Vector3(-0.7, 0.14, 0)
	pillow.set_surface_override_material(0, pillow_material)
	bed.add_child(pillow)
	
	# Каркас кровати
	var frame := MeshInstance3D.new()
	var frame_box := BoxMesh.new()
	frame_box.size = Vector3(2.05, 0.15, 0.95)
	frame.mesh = frame_box
	
	var frame_material := StandardMaterial3D.new()
	frame_material.albedo_color = Color(0.4, 0.3, 0.18)
	frame.position = Vector3(0, -0.18, 0)
	frame.set_surface_override_material(0, frame_material)
	bed.add_child(frame)
	
	bed.add_to_group("furniture")
	bed_node.add_child(bed)

func _build_nightstand() -> void:
	"""Тумбочка рядом с кроватью"""
	var furniture := _get_furniture()
	var cabinets_node := furniture.get_node("Cabinets")
	
	var nightstand := RigidBody3D.new()
	nightstand.name = "Nightstand"
	nightstand.position = Vector3(2.0, 0.25, 0.4)
	nightstand.freeze = true
	
	var ns_mesh := MeshInstance3D.new()
	var ns_box := BoxMesh.new()
	ns_box.size = Vector3(0.4, 0.5, 0.35)
	ns_mesh.mesh = ns_box
	
	var ns_material := StandardMaterial3D.new()
	ns_material.albedo_color = Color(0.45, 0.32, 0.2)
	ns_material.roughness = 0.7
	ns_mesh.set_surface_override_material(0, ns_material)
	
	var ns_collider := CollisionShape3D.new()
	var ns_shape := BoxShape3D.new()
	ns_shape.size = Vector3(0.4, 0.5, 0.35)
	ns_collider.shape = ns_shape
	
	nightstand.add_child(ns_mesh)
	nightstand.add_child(ns_collider)
	
	# Настольная лампа на тумбочке
	var lamp := _create_desk_lamp()
	lamp.position = Vector3(0, 0.25, 0)
	nightstand.add_child(lamp)
	
	nightstand.add_to_group("furniture")
	cabinets_node.add_child(nightstand)

func _create_desk_lamp() -> Node3D:
	"""Настольная лампа"""
	var lamp := Node3D.new()
	lamp.name = "DeskLamp"
	
	# Основание
	var base := MeshInstance3D.new()
	var base_cyl := CylinderMesh.new()
	base_cyl.top_radius = 0.06
	base_cyl.bottom_radius = 0.06
	base_cyl.height = 0.02
	base.mesh = base_cyl
	
	var metal_material := StandardMaterial3D.new()
	metal_material.albedo_color = Color(0.3, 0.3, 0.32)
	metal_material.metallic = 0.7
	base.set_surface_override_material(0, metal_material)
	lamp.add_child(base)
	
	# Ножка
	var stem := MeshInstance3D.new()
	var stem_cyl := CylinderMesh.new()
	stem_cyl.top_radius = 0.008
	stem_cyl.bottom_radius = 0.008
	stem_cyl.height = 0.3
	stem.mesh = stem_cyl
	stem.position = Vector3(0, 0.16, 0)
	stem.set_surface_override_material(0, metal_material)
	lamp.add_child(stem)
	
	# Абажур
	var shade := MeshInstance3D.new()
	var shade_cyl := CylinderMesh.new()
	shade_cyl.top_radius = 0.04
	shade_cyl.bottom_radius = 0.08
	shade_cyl.height = 0.1
	shade.mesh = shade_cyl
	shade.position = Vector3(0, 0.32, 0)
	
	var shade_material := StandardMaterial3D.new()
	shade_material.albedo_color = Color(0.85, 0.8, 0.7)
	shade_material.roughness = 0.9
	shade.set_surface_override_material(0, shade_material)
	lamp.add_child(shade)
	
	return lamp

func _build_shelves() -> void:
	"""Настенные полки"""
	var furniture := _get_furniture()
	var shelves_node := furniture.get_node("Shelves")
	
	for i in range(3):
		var shelf := MeshInstance3D.new()
		shelf.name = "Shelf_" + str(i)
		
		var box := BoxMesh.new()
		box.size = Vector3(1.0, 0.025, 0.25)
		shelf.mesh = box
		
		var wood_material := StandardMaterial3D.new()
		wood_material.albedo_color = Color(0.5, 0.35, 0.22)
		wood_material.roughness = 0.7
		shelf.set_surface_override_material(0, wood_material)
		
		# Размещение полок на левой стене
		shelf.position = Vector3(-2.85, 1.2 + i * 0.4, -0.5 + i * 0.5)
		
		shelf.add_to_group("furniture")
		shelf.add_to_group("interactable")
		shelves_node.add_child(shelf)

func _build_storage_containers() -> void:
	"""Контейнеры для хранения компонентов"""
	var room := _get_room()
	var storage_node := room.get_node("StorageArea")
	
	var categories := ["resistor", "capacitor", "diode", "transistor", "ic", "led"]
	var container_size := Vector3(0.12, 0.06, 0.08)
	
	for i in range(categories.size()):
		var container := RigidBody3D.new()
		container.name = "Container_" + categories[i]
		
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = container_size
		mesh.mesh = box
		
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.9, 0.9, 0.95, 0.3)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.roughness = 0.1
		mesh.set_surface_override_material(0, material)
		
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = container_size
		collider.shape = shape
		
		container.add_child(mesh)
		container.add_child(collider)
		container.mass = 0.1
		
		# Размещение в зоне хранения
		var row := i / 3
		var col := i % 3
		container.position = Vector3(
			2.0 + col * 0.15,
			1.0 + row * 0.08,
			-1.5
		)
		
		container.add_to_group("container")
		container.add_to_group("interactable")
		storage_node.add_child(container)

func _build_tool_panel() -> void:
	"""Настенная панель с инструментами"""
	var panel := MeshInstance3D.new()
	panel.name = "ToolPanel"
	
	var box := BoxMesh.new()
	box.size = Vector3(1.2, 0.8, 0.03)
	panel.mesh = box
	
	var panel_material := StandardMaterial3D.new()
	panel_material.albedo_color = Color(0.7, 0.7, 0.72)
	panel_material.metallic = 0.3
	panel_material.roughness = 0.5
	panel.set_surface_override_material(0, panel_material)
	
	# На задней стене над рабочим столом
	panel.position = Vector3(-1.5, 1.8, -2.42)
	panel.add_to_group("furniture")
	add_child(panel)

func _create_box(obj_name: String, size: Vector3, color: Color, position: Vector3) -> RigidBody3D:
	"""Вспомогательное создание коробчатого объекта"""
	var obj := RigidBody3D.new()
	obj.name = obj_name
	
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.6
	mesh.set_surface_override_material(0, material)
	
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	
	obj.add_child(mesh)
	obj.add_child(collider)
	obj.mass = size.x * size.y * size.z * 1000.0
	obj.position = position
	
	return obj
