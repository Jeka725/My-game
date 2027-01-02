extends Node3D

## Настройка сцены — подключение всех интерактивных объектов и систем
## Вызывается из Main._ready() после построения комнаты и мебели

func _ready() -> void:
	# Ждём полной готовности сцены
	await get_tree().process_frame
	
	# Электрическая симуляция — должна быть первой
	_setup_electrical_simulation()
	
	_setup_wall_power_supply()
	_setup_oscilloscope()
	_setup_test_lab()
	_setup_transformer_workshop()
	_setup_workshop_ui()
	_setup_component_filler()
	_setup_save_indicator()
	_setup_virtual_wires()
	
	# Автоматические тесты электрической симуляции
	_setup_electrical_tests()
	
	# Автоматические тесты динамических компонентов
	_setup_dynamic_tests()
	
	# Интеграционные тесты Stage 6 (3D-интеграция)
	_setup_integration_tests()
	
	# Stage 7: Система сборки, пайки, проектов
	_setup_stage7_systems()
	_setup_stage7_tests()
	_setup_assembly_ui()
	
	print("[SceneSetup] Все системы подключены и интегрированы (Stage 7)")

func _setup_electrical_tests() -> void:
	"""Тесты DC-решателя (MNA)"""
	var tests := Node.new()
	tests.name = "ElectricalTests"
	tests.set_script(load("res://Scripts/ElectricalTests.gd"))
	get_tree().current_scene.add_child(tests)

func _setup_dynamic_tests() -> void:
	"""Тесты динамических компонентов (C, L, диоды, трансформаторы, AC)"""
	var tests := Node.new()
	tests.name = "DynamicComponentTests"
	tests.set_script(load("res://Scripts/DynamicComponentTests.gd"))
	get_tree().current_scene.add_child(tests)

func _setup_integration_tests() -> void:
	"""Интеграционные тесты Stage 6 (3D-компоненты, осциллограф, пайка, макетка)"""
	var tests := Node.new()
	tests.name = "IntegrationTests"
	tests.set_script(load("res://Scripts/IntegrationTests.gd"))
	get_tree().current_scene.add_child(tests)

func _setup_stage7_systems() -> void:
	"""Stage 7: Система сборки, пайки, проектов"""
	# Система пайки
	var solder := Node.new()
	solder.name = "SolderingSystem"
	solder.set_script(load("res://Scripts/SolderingSystem.gd"))
	get_tree().current_scene.add_child(solder)
	
	# Система монтажа
	var mount := Node.new()
	mount.name = "ComponentMountSystem"
	mount.set_script(load("res://Scripts/ComponentMountSystem.gd"))
	get_tree().current_scene.add_child(mount)
	
	# Менеджер проектов
	var proj := Node.new()
	proj.name = "ProjectManager"
	proj.set_script(load("res://Scripts/ProjectManager.gd"))
	get_tree().current_scene.add_child(proj)
	
	print("[SceneSetup] ✓ Stage 7: Пайка, монтаж, проекты")

func _setup_stage7_tests() -> void:
	"""Тесты Stage 7"""
	var tests := Node.new()
	tests.name = "Stage7Tests"
	tests.set_script(load("res://Scripts/Stage7Tests.gd"))
	get_tree().current_scene.add_child(tests)

func _setup_assembly_ui() -> void:
	"""UI сборки"""
	var ui := CanvasLayer.new()
	ui.name = "AssemblyUI"
	ui.set_script(load("res://Scripts/AssemblyUI.gd"))
	get_tree().current_scene.add_child(ui)

func _setup_electrical_simulation() -> void:
	"""Центральная электрическая симуляция"""
	var sim := Node.new()
	sim.name = "ElectricalSimulation"
	sim.set_script(load("res://Scripts/ElectricalSimulation.gd"))
	get_tree().current_scene.add_child(sim)
	print("[SceneSetup] ✓ Электрическая симуляция инициализирована")

func _setup_wall_power_supply() -> void:
	"""Настенный блок питания над рабочим столом"""
	var room := get_tree().current_scene.get_node_or_null("Room")
	if not room:
		return
	
	var ps := Node3D.new()
	ps.name = "WallPowerSupply"
	ps.set_script(load("res://Scripts/WallPowerSupply.gd"))
	ps.position = Vector3(-1.5, 2.0, -2.35)
	room.add_child(ps)
	print("[SceneSetup] ✓ Блок питания установлен")

func _setup_oscilloscope() -> void:
	"""Осциллограф на столе"""
	var desk := get_tree().current_scene.get_node_or_null("Room/Furniture/Desk")
	if not desk:
		return
	
	var osc := Node3D.new()
	osc.name = "PhysicalOscilloscope"
	osc.set_script(load("res://Scripts/PhysicalOscilloscope.gd"))
	osc.position = Vector3(0.3, 0.1, 0.1)  # Относительно стола
	desk.add_child(osc)
	print("[SceneSetup] ✓ Осциллограф установлен")

func _setup_test_lab() -> void:
	"""Полноценная испытательная зона"""
	var room := get_tree().current_scene.get_node_or_null("Room")
	if not room:
		return
	
	var test_area := room.get_node_or_null("TestArea")
	if not test_area:
		return
	
	# Стол для испытаний
	var test_table := RigidBody3D.new()
	test_table.name = "TestTable"
	test_table.freeze = true
	
	var table_mesh := MeshInstance3D.new()
	var table_box := BoxMesh.new()
	table_box.size = Vector3(0.8, 0.04, 0.6)
	table_mesh.mesh = table_box
	
	var table_mat := StandardMaterial3D.new()
	table_mat.albedo_color = Color(0.45, 0.35, 0.22)
	table_mat.roughness = 0.7
	table_mesh.set_surface_override_material(0, table_mat)
	
	var table_col := CollisionShape3D.new()
	var table_shape := BoxShape3D.new()
	table_shape.size = Vector3(0.8, 0.04, 0.6)
	table_col.shape = table_shape
	
	test_table.add_child(table_mesh)
	test_table.add_child(table_col)
	test_table.position = Vector3(1.5, 0.76, -1.8)
	
	# Ножки стола
	for i in range(4):
		var leg := MeshInstance3D.new()
		var leg_box := BoxMesh.new()
		leg_box.size = Vector3(0.03, 0.74, 0.03)
		leg.mesh = leg_box
		leg.set_surface_override_material(0, table_mat)
		var x_off: float = -0.35 if i % 2 == 0 else 0.35
		var z_off: float = -0.25 if i < 2 else 0.25
		leg.position = Vector3(x_off, -0.39, z_off)
		test_table.add_child(leg)
	
	test_table.add_to_group("furniture")
	test_table.add_to_group("interactable")
	test_area.add_child(test_table)
	
	# Испытательная плата на столе
	var test_board := RigidBody3D.new()
	test_board.name = "TestBoard"
	test_board.freeze = true
	
	var board_mesh := MeshInstance3D.new()
	var board_box := BoxMesh.new()
	board_box.size = Vector3(0.35, 0.015, 0.25)
	board_mesh.mesh = board_box
	
	var board_mat := StandardMaterial3D.new()
	board_mat.albedo_color = Color(0.05, 0.3, 0.05)
	board_mat.roughness = 0.8
	board_mesh.set_surface_override_material(0, board_mat)
	
	var board_col := CollisionShape3D.new()
	var board_shape := BoxShape3D.new()
	board_shape.size = Vector3(0.35, 0.015, 0.25)
	board_col.shape = board_shape
	
	test_board.add_child(board_mesh)
	test_board.add_child(board_col)
	test_board.position = Vector3(1.5, 0.795, -1.8)
	test_board.add_to_group("interactable")
	test_board.add_to_group("test_board")
	test_area.add_child(test_board)
	
	# Разъёмы на тестовой плате (для подключения)
	for i in range(6):
		var pin := MeshInstance3D.new()
		pin.name = "TestPin_" + str(i)
		var pin_mesh := CylinderMesh.new()
		pin_mesh.top_radius = 0.003
		pin_mesh.bottom_radius = 0.003
		pin_mesh.height = 0.02
		pin.mesh = pin_mesh
		
		var pin_mat := StandardMaterial3D.new()
		pin_mat.albedo_color = Color(0.7, 0.7, 0.3)
		pin_mat.metallic = 0.8
		pin.set_surface_override_material(0, pin_mat)
		
		var col := i % 3
		var row := i / 3
		pin.position = Vector3(
			-0.1 + col * 0.1,
			0.015,
			-0.05 + row * 0.1
		)
		pin.add_to_group("connector")
		test_board.add_child(pin)
	
	# Система TestLab
	var test_lab := Node3D.new()
	test_lab.name = "TestLabSystem"
	test_lab.set_script(load("res://Scripts/TestLab.gd"))
	test_area.add_child(test_lab)
	
	# Физический мультиметр на испытательном столе
	var multimeter := Node3D.new()
	multimeter.name = "PhysicalMultimeter"
	multimeter.set_script(load("res://Scripts/PhysicalMultimeter.gd"))
	multimeter.position = Vector3(1.3, 0.85, -1.7)
	test_area.add_child(multimeter)
	
	print("[SceneSetup] ✓ Испытательная зона настроена")

func _setup_transformer_workshop() -> void:
	"""Мастерская трансформаторов"""
	var room := get_tree().current_scene.get_node_or_null("Room")
	if not room:
		return
	
	var work_area := room.get_node_or_null("WorkArea")
	if not work_area:
		return
	
	var workshop := Node3D.new()
	workshop.name = "TransformerWorkshop"
	workshop.set_script(load("res://Scripts/TransformerWorkshop.gd"))
	workshop.position = Vector3(-1.5, 0.42, -1.5)
	work_area.add_child(workshop)
	
	# Визуальный коврик
	var mat_mesh := MeshInstance3D.new()
	var mat_box := BoxMesh.new()
	mat_box.size = Vector3(0.4, 0.003, 0.3)
	mat_mesh.mesh = mat_box
	
	var mat_material := StandardMaterial3D.new()
	mat_material.albedo_color = Color(0.3, 0.2, 0.5, 0.5)
	mat_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_mesh.set_surface_override_material(0, mat_material)
	workshop.add_child(mat_mesh)
	
	# Подпись
	var label := Label3D.new()
	label.text = "ТРАНСФОРМАТОРЫ"
	label.font_size = 14
	label.modulate = Color(0.7, 0.5, 1.0)
	label.pixel_size = 0.001
	label.position = Vector3(0, 0.15, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	workshop.add_child(label)
	
	print("[SceneSetup] ✓ Мастерская трансформаторов настроена")

func _setup_workshop_ui() -> void:
	"""UI мастерской трансформаторов"""
	var ui_layer := get_tree().current_scene.get_node_or_null("UILayer")
	if not ui_layer:
		return
	
	var workshop_ui := Control.new()
	workshop_ui.name = "WorkshopUI"
	workshop_ui.set_script(load("res://Scripts/WorkshopUI.gd"))
	workshop_ui.anchors_preset = Control.PRESET_FULL_RECT
	workshop_ui.anchor_right = 1.0
	workshop_ui.anchor_bottom = 1.0
	ui_layer.add_child(workshop_ui)
	
	print("[SceneSetup] ✓ WorkshopUI подключен")

func _setup_component_filler() -> void:
	"""Заполнение контейнеров компонентами"""
	var filler := Node3D.new()
	filler.name = "ComponentFiller"
	filler.set_script(load("res://Scripts/ComponentFiller.gd"))
	get_tree().current_scene.add_child(filler)
	print("[SceneSetup] ✓ ComponentFiller подключен")

func _setup_save_indicator() -> void:
	"""Индикатор сохранения"""
	var ui_layer := get_tree().current_scene.get_node_or_null("UILayer")
	if not ui_layer:
		return
	
	var indicator := Label.new()
	indicator.name = "SaveIndicator"
	indicator.set_script(load("res://Scripts/AutoSaveIndicator.gd"))
	indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	indicator.anchors_preset = Control.PRESET_CENTER_TOP
	indicator.offset_top = 20
	indicator.offset_bottom = 60
	indicator.offset_left = -100
	indicator.offset_right = 100
	ui_layer.add_child(indicator)
	print("[SceneSetup] ✓ SaveIndicator подключен")

func _setup_virtual_wires() -> void:
	"""Создание набора виртуальных проводов на столе"""
	var desk := get_tree().current_scene.get_node_or_null("Room/Furniture/Desk")
	if not desk:
		return
	
	var wire_colors := [
		{"color": 0, "pos": Vector3(-0.4, 0.05, 0.2)},   # RED
		{"color": 1, "pos": Vector3(-0.35, 0.05, 0.22)},  # BLACK
		{"color": 2, "pos": Vector3(-0.3, 0.05, 0.2)},    # YELLOW
		{"color": 3, "pos": Vector3(-0.25, 0.05, 0.22)},  # GREEN
	]
	
	for w in wire_colors:
		var wire := Node3D.new()
		wire.name = "Wire_" + ["RED", "BLACK", "YELLOW", "GREEN", "BLUE", "WHITE"][w["color"]]
		wire.set_script(load("res://Scripts/VirtualWire.gd"))
		wire.set("wire_color", w["color"])
		wire.position = w["pos"]
		desk.add_child(wire)
	
	print("[SceneSetup] ✓ Виртуальные провода созданы")
