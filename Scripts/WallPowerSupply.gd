extends Node3D

## Полноценный настенный блок питания с 3D-геометрией
## Создаёт все визуальные элементы в _ready() и подключает к PowerSupply логике

# Логика блока питания
var power_supply_logic: PowerSupply = null

# Визуальные элементы
var display_label: Label3D = null
var voltage_knob: Node3D = null
var current_knob: Node3D = null
var led_indicator: MeshInstance3D = null
var led_material: StandardMaterial3D = null
var housing_body: MeshInstance3D = null

# Электрические терминалы
var terminal_plus: Node3D = null
var terminal_minus: Node3D = null
var electrical_source_id: int = -1

func _ready() -> void:
	add_to_group("power_supply")
	add_to_group("interactable")
	add_to_group("device")
	
	_build_visual_model()
	_create_logic()
	_setup_electrical_terminals()
	print("[WallPowerSupply] Блок питания создан")

func _build_visual_model() -> void:
	"""Создание полной 3D-модели настенного блока питания"""
	
	# Корпус БП — металлическая коробка
	housing_body = MeshInstance3D.new()
	housing_body.name = "Housing"
	var housing_mesh := BoxMesh.new()
	housing_mesh.size = Vector3(0.30, 0.18, 0.08)
	housing_body.mesh = housing_mesh
	
	var housing_mat := StandardMaterial3D.new()
	housing_mat.albedo_color = Color(0.25, 0.25, 0.28)
	housing_mat.metallic = 0.6
	housing_mat.roughness = 0.3
	housing_body.set_surface_override_material(0, housing_mat)
	add_child(housing_body)
	
	# Коллизия корпуса
	var collider := CollisionShape3D.new()
	var col_shape := BoxShape3D.new()
	col_shape.size = Vector3(0.30, 0.18, 0.08)
	collider.shape = col_shape
	add_child(collider)
	
	# Дисплей (LCD экран)
	var display_bg := MeshInstance3D.new()
	display_bg.name = "DisplayBG"
	var display_mesh := BoxMesh.new()
	display_mesh.size = Vector3(0.12, 0.04, 0.005)
	display_bg.mesh = display_mesh
	
	var display_mat := StandardMaterial3D.new()
	display_mat.albedo_color = Color(0.0, 0.05, 0.0)
	display_mat.emission_enabled = true
	display_mat.emission = Color(0.0, 0.2, 0.0)
	display_mat.emission_energy_multiplier = 0.5
	display_bg.set_surface_override_material(0, display_mat)
	display_bg.position = Vector3(-0.03, 0.04, 0.043)
	add_child(display_bg)
	
	# Текст дисплея
	display_label = Label3D.new()
	display_label.name = "DisplayLabel"
	display_label.text = "OFF"
	display_label.font_size = 14
	display_label.modulate = Color(0.0, 0.8, 0.0)
	display_label.pixel_size = 0.001
	display_label.position = Vector3(-0.03, 0.04, 0.047)
	display_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	add_child(display_label)
	
	# Ручка напряжения (слева)
	voltage_knob = Node3D.new()
	voltage_knob.name = "VoltageKnob"
	var vknob_mesh := MeshInstance3D.new()
	var vknob_cyl := CylinderMesh.new()
	vknob_cyl.top_radius = 0.015
	vknob_cyl.bottom_radius = 0.015
	vknob_cyl.height = 0.02
	vknob_mesh.mesh = vknob_cyl
	
	var vknob_mat := StandardMaterial3D.new()
	vknob_mat.albedo_color = Color(0.6, 0.6, 0.65)
	vknob_mat.metallic = 0.7
	vknob_mat.roughness = 0.2
	vknob_mesh.set_surface_override_material(0, vknob_mat)
	vknob_mesh.rotation_degrees = Vector3(90, 0, 0)
	voltage_knob.add_child(vknob_mesh)
	
	# Маркер на ручке напряжения
	var vmark := MeshInstance3D.new()
	var vmark_mesh := BoxMesh.new()
	vmark_mesh.size = Vector3(0.002, 0.002, 0.025)
	vmark.mesh = vmark_mesh
	vmark.set_surface_override_material(0, vknob_mat)
	vmark.position = Vector3(0, 0.012, 0)
	voltage_knob.add_child(vmark)
	
	voltage_knob.position = Vector3(-0.10, -0.03, 0.04)
	voltage_knob.add_to_group("knob")
	add_child(voltage_knob)
	
	# Ручка тока (справа)
	current_knob = Node3D.new()
	current_knob.name = "CurrentKnob"
	var cknob_mesh := MeshInstance3D.new()
	var cknob_cyl := CylinderMesh.new()
	cknob_cyl.top_radius = 0.015
	cknob_cyl.bottom_radius = 0.015
	cknob_cyl.height = 0.02
	cknob_mesh.mesh = cknob_cyl
	cknob_mesh.set_surface_override_material(0, vknob_mat)
	cknob_mesh.rotation_degrees = Vector3(90, 0, 0)
	current_knob.add_child(cknob_mesh)
	
	var cmark := MeshInstance3D.new()
	var cmark_mesh := BoxMesh.new()
	cmark_mesh.size = Vector3(0.002, 0.002, 0.025)
	cmark.mesh = cmark_mesh
	cmark.set_surface_override_material(0, vknob_mat)
	cmark.position = Vector3(0, 0.012, 0)
	current_knob.add_child(cmark)
	
	current_knob.position = Vector3(0.04, -0.03, 0.04)
	current_knob.add_to_group("knob")
	add_child(current_knob)
	
	# LED индикатор
	led_indicator = MeshInstance3D.new()
	led_indicator.name = "LEDIndicator"
	var led_mesh := SphereMesh.new()
	led_mesh.radius = 0.005
	led_mesh.height = 0.01
	led_indicator.mesh = led_mesh
	
	led_material = StandardMaterial3D.new()
	led_material.albedo_color = Color(0.8, 0.0, 0.0)
	led_material.emission_enabled = true
	led_material.emission = Color(0.5, 0.0, 0.0)
	led_material.emission_energy_multiplier = 2.0
	led_indicator.set_surface_override_material(0, led_material)
	led_indicator.position = Vector3(0.12, 0.06, 0.04)
	add_child(led_indicator)
	
	# Выходные разъёмы (красный + чёрный)
	var pos_terminal := _create_terminal(Color(0.8, 0.1, 0.1), "PositiveTerminal")
	pos_terminal.position = Vector3(0.08, -0.07, 0.04)
	add_child(pos_terminal)
	
	var neg_terminal := _create_terminal(Color(0.1, 0.1, 0.1), "NegativeTerminal")
	neg_terminal.position = Vector3(0.12, -0.07, 0.04)
	add_child(neg_terminal)
	
	# Подписи
	var v_label := Label3D.new()
	v_label.text = "V"
	v_label.font_size = 10
	v_label.modulate = Color(0.8, 0.8, 0.8)
	v_label.pixel_size = 0.001
	v_label.position = Vector3(-0.10, -0.06, 0.045)
	add_child(v_label)
	
	var a_label := Label3D.new()
	a_label.text = "A"
	a_label.font_size = 10
	a_label.modulate = Color(0.8, 0.8, 0.8)
	a_label.pixel_size = 0.001
	a_label.position = Vector3(0.04, -0.06, 0.045)
	add_child(a_label)

func _create_terminal(color: Color, terminal_name: String) -> MeshInstance3D:
	"""Создание выходного разъёма"""
	var terminal := MeshInstance3D.new()
	terminal.name = terminal_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.008
	cyl.bottom_radius = 0.008
	cyl.height = 0.015
	terminal.mesh = cyl
	
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.8
	mat.roughness = 0.2
	terminal.set_surface_override_material(0, mat)
	terminal.rotation_degrees = Vector3(90, 0, 0)
	
	return terminal

func _create_logic() -> void:
	"""Создание логики блока питания"""
	power_supply_logic = PowerSupply.new()
	power_supply_logic.name = "PowerSupplyLogic"
	add_child(power_supply_logic)

func _setup_electrical_terminals() -> void:
	"""Создание электрических терминалов на разъёмах"""
	# Положительный терминал (красный разъём)
	terminal_plus = Node3D.new()
	terminal_plus.name = "TerminalPlus"
	terminal_plus.set_script(load("res://Scripts/ElectricalTerminal.gd"))
	terminal_plus.set("terminal_name", "V+")
	terminal_plus.set("terminal_type", "power_plus")
	terminal_plus.set("max_voltage", 30.0)
	terminal_plus.set("max_current", 5.0)
	terminal_plus.position = Vector3(0.08, -0.07, 0.05)
	add_child(terminal_plus)
	
	# Отрицательный терминал (чёрный разъём)
	terminal_minus = Node3D.new()
	terminal_minus.name = "TerminalMinus"
	terminal_minus.set_script(load("res://Scripts/ElectricalTerminal.gd"))
	terminal_minus.set("terminal_name", "GND")
	terminal_minus.set("terminal_type", "power_minus")
	terminal_minus.set("max_voltage", 0.0)
	terminal_minus.set("max_current", 5.0)
	terminal_minus.position = Vector3(0.12, -0.07, 0.05)
	add_child(terminal_minus)

func _register_as_voltage_source() -> void:
	"""Регистрация источника напряжения в электрической симуляции"""
	var sim := get_tree().get_first_node_in_group("electrical_simulation")
	if not sim:
		return
	
	if not terminal_plus or not terminal_minus:
		return
	
	if terminal_plus.electrical_node_id < 0 or terminal_minus.electrical_node_id < 0:
		return
	
	# Удаляем старый источник если есть
	if electrical_source_id >= 0:
		sim.remove_voltage_source(self)
	
	# Регистрируем новый источник
	if power_supply_logic and power_supply_logic.is_powered and power_supply_logic.is_output_enabled:
		electrical_source_id = sim.add_voltage_source(
			terminal_plus.electrical_node_id,
			terminal_minus.electrical_node_id,
			power_supply_logic.output_voltage,
			self
		)
	else:
		electrical_source_id = -1

func interact() -> void:
	"""Взаимодействие — включение/выключение"""
	if power_supply_logic:
		power_supply_logic.toggle_power()
		_update_visuals()

func set_voltage_knob_rotation(radians: float) -> void:
	"""Поворот ручки напряжения"""
	if power_supply_logic:
		power_supply_logic.set_voltage_knob_rotation(radians)
		if voltage_knob:
			voltage_knob.rotation.y = radians
		_update_visuals()

func set_current_knob_rotation(radians: float) -> void:
	"""Поворот ручки тока"""
	if power_supply_logic:
		power_supply_logic.set_current_knob_rotation(radians)
		if current_knob:
			current_knob.rotation.y = radians
		_update_visuals()

func _update_visuals() -> void:
	"""Обновление визуальных элементов на основе состояния"""
	if not power_supply_logic:
		return
	
	# Обновление дисплея
	if display_label:
		if power_supply_logic.is_powered:
			var v_str := "%5.1f" % power_supply_logic.output_voltage
			var a_str := "%5.3f" % power_supply_logic.output_current
			display_label.text = v_str + "V " + a_str + "A"
			if power_supply_logic.is_output_enabled:
				display_label.modulate = Color(0.0, 1.0, 0.3)
			else:
				display_label.modulate = Color(1.0, 0.8, 0.0)
		else:
			display_label.text = "  OFF  "
			display_label.modulate = Color(0.3, 0.3, 0.3)
	
	# Обновление LED
	if led_material:
		if power_supply_logic.is_powered:
			if power_supply_logic.is_output_enabled:
				led_material.albedo_color = Color(0.0, 1.0, 0.0)
				led_material.emission = Color(0.0, 0.5, 0.0)
			else:
				led_material.albedo_color = Color(1.0, 1.0, 0.0)
				led_material.emission = Color(0.5, 0.5, 0.0)
		else:
			led_material.albedo_color = Color(0.3, 0.0, 0.0)
			led_material.emission = Color(0.1, 0.0, 0.0)
	
	# Обновление электрической симуляции
	_register_as_voltage_source()

func on_overload(current: float) -> void:
	"""Реакция на перегрузку/короткое замыкание"""
	if power_supply_logic:
		print("[WallPowerSupply] ПЕРЕГРУЗКА: ", "%.2f" % current, "А")
		# Отключаем выход при перегрузке
		power_supply_logic.is_output_enabled = false
		power_supply_logic.output_voltage = 0.0
		power_supply_logic.output_current = 0.0
		_update_visuals()

func get_output_voltage() -> float:
	if power_supply_logic:
		return power_supply_logic.get_output_voltage()
	return 0.0

func get_output_current() -> float:
	if power_supply_logic:
		return power_supply_logic.get_output_current()
	return 0.0

func get_save_data() -> Dictionary:
	if power_supply_logic:
		return power_supply_logic.get_save_data()
	return {}

func load_save_data(data: Dictionary) -> void:
	if power_supply_logic:
		power_supply_logic.load_save_data(data)
		_update_visuals()
