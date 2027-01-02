extends Node3D

## Декорации комнаты — постеры, модели, провода, коробки
## Реалистичная обстановка мастерской радиолюбителя

func _ready() -> void:
	_build_decorations()
	print("[DecorationBuilder] Декорации размещены")

func _build_decorations() -> void:
	_build_posters()
	_build_decorative_models()
	_build_cable_channels()
	_build_clock()
	_build_extra_props()

func _build_posters() -> void:
	"""Постеры на стенах"""
	var poster_data := [
		{"text": "CIRCUIT\nSCHEMATIC", "color": Color(0.1, 0.3, 0.6), "pos": Vector3(-2.93, 1.9, 0.5), "rot": Vector3(0, 90, 0), "size": Vector2(0.5, 0.35)},
		{"text": "OSCILLOSCOPE\nWAVEFORMS", "color": Color(0.0, 0.6, 0.2), "pos": Vector3(-2.93, 1.9, -0.3), "rot": Vector3(0, 90, 0), "size": Vector2(0.5, 0.35)},
		{"text": "OHM'S LAW\nV = IR", "color": Color(0.5, 0.1, 0.1), "pos": Vector3(-2.93, 1.4, 0.1), "rot": Vector3(0, 90, 0), "size": Vector2(0.35, 0.25)},
		{"text": "ELECTRONIC\nCOMPONENTS", "color": Color(0.3, 0.2, 0.5), "pos": Vector3(0, 2.0, -2.43), "rot": Vector3(0, 0, 0), "size": Vector2(0.6, 0.4)},
	]
	
	for data in poster_data:
		var poster := _create_poster(data["text"], data["color"], data["pos"], data["rot"], data["size"])
		$Posters.add_child(poster)

func _create_poster(text: String, color: Color, position: Vector3, rotation: Vector3, size: Vector2) -> Node3D:
	"""Создание постера"""
	var poster := Node3D.new()
	poster.name = "Poster_" + text.replace("\n", "_")
	
	# Фон постера
	var bg_mesh := MeshInstance3D.new()
	var bg_box := BoxMesh.new()
	bg_box.size = Vector3(size.x, size.y, 0.005)
	bg_mesh.mesh = bg_box
	
	var bg_material := StandardMaterial3D.new()
	bg_material.albedo_color = color
	bg_material.roughness = 0.95
	bg_mesh.set_surface_override_material(0, bg_material)
	poster.add_child(bg_mesh)
	
	# Текст на постере
	var label := Label3D.new()
	label.text = text
	label.font_size = 24
	label.modulate = Color(0.95, 0.95, 0.95)
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.position = Vector3(0, 0, 0.003)
	poster.add_child(label)
	
	poster.position = position
	poster.rotation_degrees = rotation
	
	poster.add_to_group("decoration")
	return poster

func _build_decorative_models() -> void:
	"""Декоративные модели — радиоприёмники, трансформаторы, платы"""
	# Старый радиоприёмник на полке
	var radio := _create_radio_model()
	radio.position = Vector3(-2.85, 1.25, -0.3)
	$Models.add_child(radio)
	
	# Миниатюрные трансформаторы на полке
	for i in range(3):
		var mini_transformer := _create_mini_transformer()
		mini_transformer.position = Vector3(-2.85, 1.65, -0.5 + i * 0.15)
		$Models.add_child(mini_transformer)
	
	# Старые печатные платы на полке
	for i in range(2):
		var old_pcb := _create_old_pcb()
		old_pcb.position = Vector3(-2.85, 2.05, -0.2 + i * 0.2)
		$Models.add_child(old_pcb)
	
	# 3D-принтер (декоративный)
	var printer := _create_3d_printer()
	printer.position = Vector3(2.5, 0.38, -1.5)
	$Models.add_child(printer)

func _create_radio_model() -> Node3D:
	"""Модель радиоприёмника"""
	var radio := Node3D.new()
	radio.name = "RadioModel"
	
	# Корпус
	var body := MeshInstance3D.new()
	var body_box := BoxMesh.new()
	body_box.size = Vector3(0.2, 0.12, 0.08)
	body.mesh = body_box
	
	var body_material := StandardMaterial3D.new()
	body_material.albedo_color = Color(0.3, 0.25, 0.2)
	body_material.roughness = 0.8
	body.set_surface_override_material(0, body_material)
	radio.add_child(body)
	
	# Динамик (круг)
	var speaker := MeshInstance3D.new()
	var speaker_cyl := CylinderMesh.new()
	speaker_cyl.top_radius = 0.03
	speaker_cyl.bottom_radius = 0.03
	speaker_cyl.height = 0.005
	speaker.mesh = speaker_cyl
	speaker.rotation_degrees = Vector3(90, 0, 0)
	speaker.position = Vector3(-0.03, 0.01, 0.043)
	
	var speaker_material := StandardMaterial3D.new()
	speaker_material.albedo_color = Color(0.15, 0.15, 0.15)
	speaker.set_surface_override_material(0, speaker_material)
	radio.add_child(speaker)
	
	# Ручка настройки
	var knob := MeshInstance3D.new()
	var knob_cyl := CylinderMesh.new()
	knob_cyl.top_radius = 0.015
	knob_cyl.bottom_radius = 0.015
	knob_cyl.height = 0.015
	knob.mesh = knob_cyl
	knob.position = Vector3(0.06, 0.06, 0.04)
	knob.rotation_degrees = Vector3(90, 0, 0)
	
	var knob_material := StandardMaterial3D.new()
	knob_material.albedo_color = Color(0.5, 0.5, 0.55)
	knob_material.metallic = 0.5
	knob.set_surface_override_material(0, knob_material)
	radio.add_child(knob)
	
	radio.add_to_group("decoration")
	return radio

func _create_mini_transformer() -> Node3D:
	"""Миниатюрный трансформатор"""
	var t := Node3D.new()
	t.name = "MiniTransformer"
	
	var body := MeshInstance3D.new()
	var body_box := BoxMesh.new()
	body_box.size = Vector3(0.03, 0.025, 0.025)
	body.mesh = body_box
	
	var body_material := StandardMaterial3D.new()
	body_material.albedo_color = Color(0.15, 0.15, 0.18)
	body.set_surface_override_material(0, body_material)
	t.add_child(body)
	
	# Контакты снизу
	for i in range(4):
		var pin := MeshInstance3D.new()
		var pin_box := BoxMesh.new()
		pin_box.size = Vector3(0.002, 0.015, 0.002)
		pin.mesh = pin_box
		
		var pin_material := StandardMaterial3D.new()
		pin_material.albedo_color = Color(0.7, 0.7, 0.3)
		pin_material.metallic = 0.8
		pin.set_surface_override_material(0, pin_material)
		pin.position = Vector3(-0.01 + i * 0.007, -0.02, 0)
		t.add_child(pin)
	
	t.add_to_group("decoration")
	return t

func _create_old_pcb() -> Node3D:
	"""Старая печатная плата"""
	var pcb := Node3D.new()
	pcb.name = "OldPCB"
	
	var board := MeshInstance3D.new()
	var board_box := BoxMesh.new()
	board_box.size = Vector3(0.08, 0.002, 0.05)
	board.mesh = board_box
	
	var board_material := StandardMaterial3D.new()
	board_material.albedo_color = Color(0.1, 0.35, 0.1)
	board_material.roughness = 0.7
	board.set_surface_override_material(0, board_material)
	pcb.add_child(board)
	
	# Компоненты на плате
	for i in range(5):
		var comp := MeshInstance3D.new()
		var comp_box := BoxMesh.new()
		var s: float = randf_range(0.003, 0.008)
		comp_box.size = Vector3(s, s, s)
		comp.mesh = comp_box
		
		var comp_material := StandardMaterial3D.new()
		comp_material.albedo_color = Color(randf_range(0.1, 0.5), randf_range(0.1, 0.3), randf_range(0.0, 0.2))
		comp.set_surface_override_material(0, comp_material)
		comp.position = Vector3(randf_range(-0.03, 0.03), 0.005, randf_range(-0.02, 0.02))
		pcb.add_child(comp)
	
	pcb.add_to_group("decoration")
	return pcb

func _create_3d_printer() -> Node3D:
	"""Декоративный 3D-принтер"""
	var printer := Node3D.new()
	printer.name = "Printer3D"
	
	# Рама принтера
	var frame := MeshInstance3D.new()
	var frame_box := BoxMesh.new()
	frame_box.size = Vector3(0.3, 0.35, 0.3)
	frame.mesh = frame_box
	
	var frame_material := StandardMaterial3D.new()
	frame_material.albedo_color = Color(0.2, 0.2, 0.22)
	frame_material.metallic = 0.4
	frame.set_surface_override_material(0, frame_material)
	printer.add_child(frame)
	
	# Стол принтера
	var bed := MeshInstance3D.new()
	var bed_box := BoxMesh.new()
	bed_box.size = Vector3(0.2, 0.005, 0.2)
	bed.mesh = bed_box
	
	var bed_material := StandardMaterial3D.new()
	bed_material.albedo_color = Color(0.1, 0.1, 0.12)
	bed_material.metallic = 0.6
	bed.set_surface_override_material(0, bed_material)
	bed.position = Vector3(0, -0.05, 0)
	printer.add_child(bed)
	
	printer.add_to_group("decoration")
	return printer

func _build_cable_channels() -> void:
	"""Кабель-каналы на стенах"""
	var channel := MeshInstance3D.new()
	channel.name = "CableChannel"
	
	var box := BoxMesh.new()
	box.size = Vector3(0.03, 0.02, 1.5)
	channel.mesh = box
	
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.85, 0.85, 0.87)
	material.roughness = 0.6
	channel.set_surface_override_material(0, material)
	
	channel.position = Vector3(-2.93, 0.5, -1.0)
	$Props.add_child(channel)

func _build_clock() -> void:
	"""Настенные часы"""
	var clock := Node3D.new()
	clock.name = "WallClock"
	
	# Корпус часов
	var body := MeshInstance3D.new()
	var body_cyl := CylinderMesh.new()
	body_cyl.top_radius = 0.12
	body_cyl.bottom_radius = 0.12
	body_cyl.height = 0.03
	body.mesh = body_cyl
	
	var body_material := StandardMaterial3D.new()
	body_material.albedo_color = Color(0.2, 0.2, 0.22)
	body.set_surface_override_material(0, body_material)
	body.rotation_degrees = Vector3(90, 0, 0)
	clock.add_child(body)
	
	# Циферблат
	var face := MeshInstance3D.new()
	var face_cyl := CylinderMesh.new()
	face_cyl.top_radius = 0.11
	face_cyl.bottom_radius = 0.11
	face_cyl.height = 0.002
	face.mesh = face_cyl
	
	var face_material := StandardMaterial3D.new()
	face_material.albedo_color = Color(0.95, 0.95, 0.9)
	face.set_surface_override_material(0, face_material)
	face.rotation_degrees = Vector3(90, 0, 0)
	face.position = Vector3(0, 0, 0.016)
	clock.add_child(face)
	
	# На задней стене
	clock.position = Vector3(0.5, 2.2, -2.42)
	clock.add_to_group("decoration")
	$Props.add_child(clock)
	
	# Добавляем скрипт реального времени
	var clock_system := Node3D.new()
	clock_system.name = "ClockSystem"
	clock_system.set_script(load("res://Scripts/WallClockSystem.gd"))
	clock_system.position = Vector3(0.5, 2.2, -2.40)
	$Props.add_child(clock_system)

func _build_extra_props() -> void:
	"""Дополнительные предметы"""
	# Коробки от компонентов
	for i in range(3):
		var box_mesh := MeshInstance3D.new()
		box_mesh.name = "ComponentBox_" + str(i)
		
		var box := BoxMesh.new()
		box.size = Vector3(0.1, 0.06, 0.08)
		box_mesh.mesh = box
		
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.7, 0.6 + i * 0.1, 0.4)
		box_mesh.set_surface_override_material(0, material)
		
		box_mesh.position = Vector3(2.2 + i * 0.12, 1.05, -1.4)
		box_mesh.add_to_group("decoration")
		$Props.add_child(box_mesh)
	
	# Катушки с проводами
	for i in range(2):
		var spool := MeshInstance3D.new()
		spool.name = "WireSpool_" + str(i)
		
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.04
		cyl.bottom_radius = 0.04
		cyl.height = 0.03
		spool.mesh = cyl
		
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.72, 0.45, 0.2) if i == 0 else Color(0.2, 0.2, 0.8)
		spool.set_surface_override_material(0, material)
		
		spool.position = Vector3(-1.2 + i * 0.15, 0.42, -1.5)
		spool.rotation_degrees = Vector3(90, 0, 0)
		spool.add_to_group("interactable")
		$Props.add_child(spool)
