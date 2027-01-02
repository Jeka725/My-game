extends Node3D

## Физический мультиметр с 3D-геометрией и подключением к электрической симуляции
## Показания рассчитываются на основе реального состояния цепи

enum MeasureMode {
	VOLTAGE_DC,
	VOLTAGE_AC,
	CURRENT,
	RESISTANCE,
	CONTINUITY,
	DIODE_TEST
}

# Состояние
var mode: int = MeasureMode.VOLTAGE_DC
var current_reading: float = 0.0
var unit: String = "V"

# Электрические терминалы мультиметра
var terminal_red: Node3D = null  # Красный щуп
var terminal_black: Node3D = null  # Чёрный щуп (общий/COM)

# Визуальные элементы
var display_label: Label3D = null
var body_mesh: MeshInstance3D = null

func _ready() -> void:
	add_to_group("instrument")
	add_to_group("interactable")
	add_to_group("multimeter")
	
	_build_visual_model()
	_setup_terminals()
	_update_display()
	print("[PhysicalMultimeter] Мультиметр создан")

func _build_visual_model() -> void:
	"""Создание 3D-модели мультиметра"""
	# Корпус
	body_mesh = MeshInstance3D.new()
	body_mesh.name = "Body"
	var body_box := BoxMesh.new()
	body_box.size = Vector3(0.10, 0.15, 0.03)
	body_mesh.mesh = body_box
	
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.8, 0.2, 0.1)
	body_mat.roughness = 0.5
	body_mesh.set_surface_override_material(0, body_mat)
	add_child(body_mesh)
	
	# Коллизия
	var collider := CollisionShape3D.new()
	var col_shape := BoxShape3D.new()
	col_shape.size = Vector3(0.10, 0.15, 0.03)
	collider.shape = col_shape
	add_child(collider)
	
	# Дисплей
	display_label = Label3D.new()
	display_label.name = "Display"
	display_label.text = "0.00 V"
	display_label.font_size = 14
	display_label.modulate = Color(0.1, 1.0, 0.3)
	display_label.pixel_size = 0.0008
	display_label.position = Vector3(0, 0.03, 0.017)
	display_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	add_child(display_label)
	
	# Фон дисплея
	var screen_bg := MeshInstance3D.new()
	var screen_box := BoxMesh.new()
	screen_box.size = Vector3(0.07, 0.04, 0.003)
	screen_bg.mesh = screen_box
	var screen_mat := StandardMaterial3D.new()
	screen_mat.albedo_color = Color(0.0, 0.05, 0.0)
	screen_mat.emission_enabled = true
	screen_mat.emission = Color(0.0, 0.05, 0.0)
	screen_bg.set_surface_override_material(0, screen_mat)
	screen_bg.position = Vector3(0, 0.03, 0.016)
	add_child(screen_bg)
	
	# Переключатель режимов (ручка)
	var dial := MeshInstance3D.new()
	var dial_cyl := CylinderMesh.new()
	dial_cyl.top_radius = 0.015
	dial_cyl.bottom_radius = 0.015
	dial_cyl.height = 0.01
	dial.mesh = dial_cyl
	var dial_mat := StandardMaterial3D.new()
	dial_mat.albedo_color = Color(0.3, 0.3, 0.35)
	dial_mat.metallic = 0.5
	dial.set_surface_override_material(0, dial_mat)
	dial.position = Vector3(0, -0.03, 0.016)
	dial.rotation_degrees = Vector3(90, 0, 0)
	add_child(dial)
	
	# Разъёмы щупов (внизу)
	# Красный (V/Ω/mA)
	var red_socket := MeshInstance3D.new()
	var socket_cyl := CylinderMesh.new()
	socket_cyl.top_radius = 0.005
	socket_cyl.bottom_radius = 0.005
	socket_cyl.height = 0.01
	red_socket.mesh = socket_cyl
	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color(0.8, 0.1, 0.1)
	red_socket.set_surface_override_material(0, red_mat)
	red_socket.position = Vector3(-0.02, -0.065, 0.016)
	red_socket.rotation_degrees = Vector3(90, 0, 0)
	add_child(red_socket)
	
	# Чёрный (COM)
	var black_socket := MeshInstance3D.new()
	black_socket.mesh = socket_cyl
	var black_mat := StandardMaterial3D.new()
	black_mat.albedo_color = Color(0.1, 0.1, 0.12)
	black_socket.set_surface_override_material(0, black_mat)
	black_socket.position = Vector3(0.02, -0.065, 0.016)
	black_socket.rotation_degrees = Vector3(90, 0, 0)
	add_child(black_socket)

func _setup_terminals() -> void:
	"""Создание электрических терминалов для щупов"""
	terminal_red = Node3D.new()
	terminal_red.name = "TerminalRed"
	terminal_red.set_script(load("res://Scripts/ElectricalTerminal.gd"))
	terminal_red.set("terminal_name", "V/Ω")
	terminal_red.set("terminal_type", "signal")
	terminal_red.position = Vector3(-0.02, -0.065, 0.02)
	add_child(terminal_red)
	
	terminal_black = Node3D.new()
	terminal_black.name = "TerminalBlack"
	terminal_black.set_script(load("res://Scripts/ElectricalTerminal.gd"))
	terminal_black.set("terminal_name", "COM")
	terminal_black.set("terminal_type", "ground")
	terminal_black.position = Vector3(0.02, -0.065, 0.02)
	add_child(terminal_black)

func interact() -> void:
	"""Переключение режима измерения"""
	mode = (mode + 1) % MeasureMode.size()
	_take_measurement()
	print("[Multimeter] Режим: ", MeasureMode.keys()[mode])

func _take_measurement() -> void:
	"""Выполнение измерения на основе электрической симуляции"""
	var sim := get_tree().get_first_node_in_group("electrical_simulation")
	if not sim:
		current_reading = 0.0
		_update_display()
		return
	
	# Проверяем подключение щупов
	var red_node: int = terminal_red.electrical_node_id if terminal_red else -1
	var black_node: int = terminal_black.electrical_node_id if terminal_black else -1
	
	if red_node < 0 or black_node < 0:
		# Щупы не подключены к цепи
		current_reading = 0.0
		_update_display()
		return
	
	match mode:
		MeasureMode.VOLTAGE_DC:
			current_reading = sim.measure_voltage(red_node, black_node)
			unit = "V"
		MeasureMode.VOLTAGE_AC:
			# В нашей симуляции нет AC — показываем абсолютное значение
			current_reading = abs(sim.measure_voltage(red_node, black_node))
			unit = "V~"
		MeasureMode.CURRENT:
			# Ток через цепь между щупами
			current_reading = _measure_current_through_circuit(sim, red_node, black_node)
			unit = "A"
		MeasureMode.RESISTANCE:
			current_reading = sim.measure_resistance(red_node, black_node)
			_format_resistance()
		MeasureMode.CONTINUITY:
			var has_continuity: bool = sim.check_continuity(red_node, black_node)
			current_reading = 0.0 if has_continuity else INF
			unit = "Ω"
		MeasureMode.DIODE_TEST:
			current_reading = sim.measure_voltage(red_node, black_node)
			unit = "V"
	
	_update_display()

func _measure_current_through_circuit(sim: Node, node_a: int, node_b: int) -> float:
	"""Измерение тока — находим соединение между узлами"""
	var connections: Array = sim.get("connections")
	if connections:
		for conn in connections:
			if conn == null:
				continue
			var cd: Dictionary = conn
			if (cd["node_a"] == node_a and cd["node_b"] == node_b) or \
			   (cd["node_b"] == node_a and cd["node_a"] == node_b):
				return float(cd.get("current", 0.0))
	
	# Если прямого соединения нет — оцениваем по напряжению и сопротивлению
	var voltage: float = sim.measure_voltage(node_a, node_b)
	var resistance: float = sim.measure_resistance(node_a, node_b)
	if resistance < INF and resistance > 0.001:
		return voltage / resistance
	return 0.0

func _format_resistance() -> void:
	if current_reading >= 1000000.0:
		current_reading = current_reading / 1000000.0
		unit = "MΩ"
	elif current_reading >= 1000.0:
		current_reading = current_reading / 1000.0
		unit = "kΩ"
	else:
		unit = "Ω"

func _update_display() -> void:
	"""Обновление дисплея"""
	if not display_label:
		return
	
	if mode == MeasureMode.CONTINUITY:
		if current_reading == 0.0:
			display_label.text = "BEEP ✓"
			display_label.modulate = Color(0.0, 1.0, 0.3)
		else:
			display_label.text = "OPEN"
			display_label.modulate = Color(1.0, 0.3, 0.0)
		return
	
	if mode == MeasureMode.DIODE_TEST:
		display_label.text = "%.3f V" % current_reading
		display_label.modulate = Color(0.1, 1.0, 0.3)
		return
	
	var reading_str: String
	var abs_reading: float = abs(current_reading)
	
	if abs_reading >= 1000.0:
		reading_str = "%7.1f" % abs_reading
	elif abs_reading >= 100.0:
		reading_str = "%7.2f" % abs_reading
	elif abs_reading >= 10.0:
		reading_str = "%7.3f" % abs_reading
	else:
		reading_str = "%7.4f" % abs_reading
	
	var sign := "-" if current_reading < 0 else " "
	display_label.text = sign + reading_str + " " + unit
	
	# Цвет по режиму
	match mode:
		MeasureMode.VOLTAGE_DC, MeasureMode.VOLTAGE_AC:
			display_label.modulate = Color(0.1, 1.0, 0.3)
		MeasureMode.CURRENT:
			display_label.modulate = Color(0.3, 0.8, 1.0)
		MeasureMode.RESISTANCE:
			display_label.modulate = Color(1.0, 0.8, 0.1)
		_:
			display_label.modulate = Color(0.1, 1.0, 0.3)

func update_measurement() -> void:
	"""Публичный метод для обновления измерения"""
	_take_measurement()

func get_save_data() -> Dictionary:
	return {
		"mode": mode,
	}

func load_save_data(data: Dictionary) -> void:
	if data.has("mode"):
		mode = data["mode"]
	_update_display()
