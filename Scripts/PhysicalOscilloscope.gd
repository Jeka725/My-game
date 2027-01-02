extends Node3D

## Физический осциллограф с 3D-геометрией и историей формы волны
## Буфер семплов, расширенные измерения (Vpp, Vrms, частота, период)
## Визуализация формы волны на экране через эмиссию материала

# Логика осциллографа
var oscilloscope_logic: Oscilloscope = null

# Визуальные элементы
var display_label: Label3D = null
var screen_mesh: MeshInstance3D = null
var screen_material: StandardMaterial3D = null
var trace_points: Array[MeshInstance3D] = []  # Точки трассировки на экране

# Электрические терминалы (входы каналов)
var terminal_ch1: Node3D = null  # Канал 1
var terminal_ch2: Node3D = null  # Канал 2
var terminal_gnd: Node3D = null  # Земля

# Настройки развёртки
var time_division: float = 5.0    # мс/дел
var voltage_division: float = 2.0  # В/дел
var is_running: bool = true
var trigger_level: float = 0.0

# Буфер семплов для формы волны
const SAMPLE_BUFFER_SIZE := 128
var ch1_buffer: Array = []  # История семплов канала 1
var ch2_buffer: Array = []  # История семплов канала 2
var sample_index: int = 0

# Измерения
var measured_vpp: float = 0.0
var measured_vrms: float = 0.0
var measured_frequency: float = 0.0
var measured_period: float = 0.0
var measured_amplitude: float = 0.0
var last_measurement_time: float = 0.0
const MEASUREMENT_INTERVAL := 0.05  # 50мс между измерениями

func _ready() -> void:
	add_to_group("instrument")
	add_to_group("interactable")
	add_to_group("oscilloscope")
	
	# Инициализация буферов
	ch1_buffer.resize(SAMPLE_BUFFER_SIZE)
	ch2_buffer.resize(SAMPLE_BUFFER_SIZE)
	for i in range(SAMPLE_BUFFER_SIZE):
		ch1_buffer[i] = 0.0
		ch2_buffer[i] = 0.0
	
	_build_visual_model()
	_create_logic()
	_setup_terminals()
	_create_trace_visualization()
	print("[PhysicalOscilloscope] Осциллограф создан с буфером %d семплов" % SAMPLE_BUFFER_SIZE)

func _build_visual_model() -> void:
	"""Создание 3D-модели осциллографа"""
	
	# Корпус
	var body := MeshInstance3D.new()
	body.name = "Body"
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.25, 0.18, 0.15)
	body.mesh = body_mesh
	
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.18, 0.20, 0.22)
	body_mat.roughness = 0.6
	body.set_surface_override_material(0, body_mat)
	add_child(body)
	
	# Коллизия
	var collider := CollisionShape3D.new()
	var col_shape := BoxShape3D.new()
	col_shape.size = Vector3(0.25, 0.18, 0.15)
	collider.shape = col_shape
	add_child(collider)
	
	# Экран
	screen_mesh = MeshInstance3D.new()
	screen_mesh.name = "Screen"
	var screen_box := BoxMesh.new()
	screen_box.size = Vector3(0.18, 0.12, 0.003)
	screen_mesh.mesh = screen_box
	
	screen_material = StandardMaterial3D.new()
	screen_material.albedo_color = Color(0.0, 0.02, 0.0)
	screen_material.emission_enabled = true
	screen_material.emission = Color(0.0, 0.08, 0.0)
	screen_material.emission_energy_multiplier = 1.0
	screen_mesh.set_surface_override_material(0, screen_material)
	screen_mesh.position = Vector3(0, 0.02, 0.077)
	add_child(screen_mesh)
	
	# Текст на экране
	display_label = Label3D.new()
	display_label.name = "DisplayLabel"
	display_label.text = "NO SIGNAL"
	display_label.font_size = 12
	display_label.modulate = Color(0.0, 0.8, 0.0)
	display_label.pixel_size = 0.0008
	display_label.position = Vector3(0, 0.02, 0.08)
	display_label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	add_child(display_label)
	
	# Ручки управления (снизу экрана)
	for i in range(4):
		var knob := MeshInstance3D.new()
		knob.name = "Knob_" + str(i)
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.01
		cyl.bottom_radius = 0.01
		cyl.height = 0.015
		knob.mesh = cyl
		
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.5, 0.5, 0.55)
		mat.metallic = 0.6
		knob.set_surface_override_material(0, mat)
		knob.rotation_degrees = Vector3(90, 0, 0)
		knob.position = Vector3(-0.08 + i * 0.055, -0.06, 0.077)
		add_child(knob)
	
	# Разъёмы BNC (входы)
	for i in range(2):
		var bnc := MeshInstance3D.new()
		bnc.name = "BNC_" + str(i)
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.008
		cyl.bottom_radius = 0.008
		cyl.height = 0.01
		bnc.mesh = cyl
		
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.6, 0.6, 0.3)
		mat.metallic = 0.8
		bnc.set_surface_override_material(0, mat)
		bnc.rotation_degrees = Vector3(90, 0, 0)
		bnc.position = Vector3(-0.06 + i * 0.12, -0.08, 0.077)
		add_child(bnc)

func _create_logic() -> void:
	"""Создание логики осциллографа"""
	oscilloscope_logic = Oscilloscope.new()
	oscilloscope_logic.name = "OscilloscopeLogic"
	add_child(oscilloscope_logic)

func _setup_terminals() -> void:
	"""Создание электрических терминалов для входов"""
	# Канал 1
	terminal_ch1 = Node3D.new()
	terminal_ch1.name = "TerminalCH1"
	terminal_ch1.set_script(load("res://Scripts/ElectricalTerminal.gd"))
	terminal_ch1.set("terminal_name", "CH1")
	terminal_ch1.set("terminal_type", "signal")
	terminal_ch1.position = Vector3(-0.06, -0.08, 0.077)
	add_child(terminal_ch1)
	
	# Канал 2
	terminal_ch2 = Node3D.new()
	terminal_ch2.name = "TerminalCH2"
	terminal_ch2.set_script(load("res://Scripts/ElectricalTerminal.gd"))
	terminal_ch2.set("terminal_name", "CH2")
	terminal_ch2.set("terminal_type", "signal")
	terminal_ch2.position = Vector3(0.06, -0.08, 0.077)
	add_child(terminal_ch2)
	
	# Земля
	terminal_gnd = Node3D.new()
	terminal_gnd.name = "TerminalGND"
	terminal_gnd.set_script(load("res://Scripts/ElectricalTerminal.gd"))
	terminal_gnd.set("terminal_name", "GND")
	terminal_gnd.set("terminal_type", "ground")
	terminal_gnd.position = Vector3(0, -0.08, 0.077)
	add_child(terminal_gnd)

func _create_trace_visualization() -> void:
	"""Создание визуальных точек трассировки на экране осциллографа"""
	var trace_count := 64  # Количество точек для отрисовки формы волны
	var screen_width := 0.16  # Ширина экрана
	var screen_height := 0.10  # Высота экрана
	
	for i in range(trace_count):
		var dot := MeshInstance3D.new()
		var dot_sphere := SphereMesh.new()
		dot_sphere.radius = 0.0015
		dot_sphere.height = 0.003
		dot.mesh = dot_sphere
		
		var dot_mat := StandardMaterial3D.new()
		dot_mat.albedo_color = Color(0.0, 1.0, 0.3)
		dot_mat.emission_enabled = true
		dot_mat.emission = Color(0.0, 0.8, 0.2)
		dot_mat.emission_energy_multiplier = 1.5
		dot.set_surface_override_material(0, dot_mat)
		
		# Позиция по горизонтали равномерно
		var x := -screen_width * 0.5 + float(i) / float(trace_count - 1) * screen_width
		dot.position = Vector3(x, 0.02, 0.079)
		add_child(dot)
		trace_points.append(dot)

func _read_from_simulation() -> void:
	"""Чтение сигнала из электрической симуляции и заполнение буфера"""
	if not is_running:
		return
	
	var sim := get_tree().get_first_node_in_group("electrical_simulation")
	if not sim or not terminal_ch1:
		return
	
	var ch1_node: int = terminal_ch1.electrical_node_id if terminal_ch1 else -1
	var gnd_node: int = terminal_gnd.electrical_node_id if terminal_gnd else -1
	
	if ch1_node < 0 or gnd_node < 0:
		# Нет подключения — затухающий буфер
		for i in range(SAMPLE_BUFFER_SIZE):
			ch1_buffer[i] *= 0.95
		_update_trace_visualization()
		_update_display()
		return
	
	# Измеряем напряжение на канале 1
	var voltage: float = sim.measure_voltage(ch1_node, gnd_node)
	
	# Определяем частоту из AC-источников (если есть)
	var ac_freq := _detect_signal_frequency(sim)
	
	# Добавляем новый семпл в буфер (сдвиг)
	var sim_time: float = float(sim.call("get_simulation_time")) if sim.has_method("get_simulation_time") else 0.0
	var new_sample: float = voltage
	if ac_freq > 0.0:
		# Модулируем по синусоиде для визуализации AC
		new_sample = voltage * sin(2.0 * PI * ac_freq * sim_time)
	
	# Сдвиг буфера влево и добавление нового семпла справа
	for i in range(SAMPLE_BUFFER_SIZE - 1):
		ch1_buffer[i] = ch1_buffer[i + 1]
	ch1_buffer[SAMPLE_BUFFER_SIZE - 1] = new_sample
	
	# Обновление измерений (с интервалом)
	last_measurement_time += get_process_delta_time()
	if last_measurement_time >= MEASUREMENT_INTERVAL:
		_calculate_measurements()
		last_measurement_time = 0.0
	
	# Обновление визуализации
	_update_trace_visualization()
	_update_display()

func _detect_signal_frequency(sim: Node) -> float:
	"""Определение частоты сигнала из AC-источников"""
	if sim.has_method("_get_ac_frequency"):
		# Пробуем получить частоту первого AC источника
		if sim.has_method("get_ac_rms_voltage"):
			var rms: float = float(sim.call("get_ac_rms_voltage", 0))
			if rms > 0.01:
				return 50.0  # Стандартная частота сети
	
	# Если нет AC — проверяем напряжение (постоянное)
	return 0.0

func _calculate_measurements() -> void:
	"""Вычисление Vpp, Vrms, частоты, периода из буфера"""
	if ch1_buffer.is_empty():
		return
	
	# Vpp (peak-to-peak)
	var v_max: float = ch1_buffer[0]
	var v_min: float = ch1_buffer[0]
	for val in ch1_buffer:
		if val > v_max:
			v_max = val
		if val < v_min:
			v_min = val
	measured_vpp = v_max - v_min
	measured_amplitude = measured_vpp * 0.5
	
	# Vrms (среднеквадратичное)
	var sum_sq: float = 0.0
	for val in ch1_buffer:
		sum_sq += val * val
	measured_vrms = sqrt(sum_sq / float(ch1_buffer.size()))
	
	# Частота — подсчёт пересечений нуля (zero-crossings)
	var crossings: int = 0
	for i in range(1, ch1_buffer.size()):
		if (ch1_buffer[i - 1] >= 0 and ch1_buffer[i] < 0) or \
		   (ch1_buffer[i - 1] < 0 and ch1_buffer[i] >= 0):
			crossings += 1
	
	# Каждые 2 пересечения = 1 полный период
	var periods_found: float = float(crossings) / 2.0
	if periods_found > 0.5:
		# Время на весь буфер
		var buffer_time: float = float(SAMPLE_BUFFER_SIZE) * 0.001  # 1мс на семпл
		measured_frequency = periods_found / buffer_time
		measured_period = 1.0 / measured_frequency if measured_frequency > 0 else INF
	else:
		measured_frequency = 0.0
		measured_period = INF

func _update_trace_visualization() -> void:
	"""Обновление позиций точек трассировки по буферу"""
	if trace_points.is_empty():
		return
	
	var screen_height := 0.10
	var max_voltage := voltage_division * 5.0  # 5 делений
	if max_voltage < 0.001:
		max_voltage = 1.0
	
	var step: int = max(1, SAMPLE_BUFFER_SIZE / trace_points.size())
	
	for i in range(trace_points.size()):
		var buf_idx: int = i * step
		if buf_idx >= SAMPLE_BUFFER_SIZE:
			buf_idx = SAMPLE_BUFFER_SIZE - 1
		
		var voltage: float = ch1_buffer[buf_idx]
		var normalized: float = clamp(voltage / max_voltage, -1.0, 1.0)
		
		var y: float = 0.02 + normalized * screen_height * 0.45
		trace_points[i].position.y = y
		
		# Цвет зависит от полярности
		var mat: StandardMaterial3D = trace_points[i].get_surface_override_material(0)
		if mat:
			if voltage > 0.01:
				mat.emission = Color(0.0, 0.9, 0.3)
			elif voltage < -0.01:
				mat.emission = Color(0.0, 0.5, 0.9)
			else:
				mat.emission = Color(0.0, 0.4, 0.1)

func _process(delta: float) -> void:
	if is_running:
		_read_from_simulation()

func display_waveform(data: Array, freq: float = 50.0, amp: float = 12.0) -> void:
	"""Отображение осциллограммы"""
	if oscilloscope_logic:
		oscilloscope_logic.display_waveform(data, freq, amp)
	_update_display()

func clear_display() -> void:
	"""Очистка экрана"""
	if oscilloscope_logic:
		oscilloscope_logic.clear_display()
	_update_display()

func _update_display() -> void:
	"""Обновление текста дисплея с расширенными измерениями"""
	if not display_label:
		return
	
	var has_signal := measured_vpp > 0.001
	
	if not has_signal:
		display_label.text = "NO SIGNAL\nVpp: ---  Vrms: ---\nFREQ: ---  T: ---"
		display_label.modulate = Color(0.0, 0.5, 0.0, 0.8)
		return
	
	var freq_str: String
	if measured_frequency < 1.0:
		freq_str = "---"
	elif measured_frequency >= 1000.0:
		freq_str = "%.1f kHz" % (measured_frequency / 1000.0)
	else:
		freq_str = "%.1f Hz" % measured_frequency
	
	var period_str: String
	if measured_period >= INF:
		period_str = "---"
	elif measured_period >= 1.0:
		period_str = "%.1f s" % measured_period
	elif measured_period >= 0.001:
		period_str = "%.1f ms" % (measured_period * 1000.0)
	else:
		period_str = "%.1f µs" % (measured_period * 1000000.0)
	
	display_label.text = "Vpp: %.2f V   Vrms: %.2f V\nFREQ: %s   T: %s\nV/div: %.1f   t/div: %.1fms" % [
		measured_vpp, measured_vrms, freq_str, period_str,
		voltage_division, time_division
	]
	
	# Цвет зависит от активности
	if measured_vpp > 10.0:
		display_label.modulate = Color(1.0, 0.6, 0.1)  # Оранжевый — высокий сигнал
	elif measured_vpp > 2.0:
		display_label.modulate = Color(0.1, 1.0, 0.3)  # Зелёный — норма
	else:
		display_label.modulate = Color(0.1, 0.8, 0.6)  # Бирюзовый — слабый

func interact() -> void:
	"""Взаимодействие — циклическое переключение: Run/Stop → V/div → t/div → Trigger"""
	if oscilloscope_logic:
		oscilloscope_logic.toggle_run()
	is_running = !is_running
	print("[Oscilloscope] %s | Vpp=%.2f V | Freq=%.1f Hz" % [
		"RUN" if is_running else "STOP", measured_vpp, measured_frequency
	])

func adjust_voltage_division(factor: float) -> void:
	"""Регулировка масштаба напряжения (В/дел)"""
	voltage_division = clamp(voltage_division * factor, 0.01, 50.0)
	print("[Oscilloscope] V/div: %.2f V" % voltage_division)

func adjust_time_division(factor: float) -> void:
	"""Регулировка развёртки (мс/дел)"""
	time_division = clamp(time_division * factor, 0.1, 100.0)
	print("[Oscilloscope] t/div: %.1f ms" % time_division)

func get_save_data() -> Dictionary:
	var data := {
		"time_division": time_division,
		"voltage_division": voltage_division,
		"is_running": is_running,
		"trigger_level": trigger_level,
	}
	if oscilloscope_logic:
		data["logic"] = oscilloscope_logic.get_save_data()
	return data

func load_save_data(data: Dictionary) -> void:
	if data.has("time_division"):
		time_division = data["time_division"]
	if data.has("voltage_division"):
		voltage_division = data["voltage_division"]
	if data.has("is_running"):
		is_running = data["is_running"]
	if data.has("trigger_level"):
		trigger_level = data["trigger_level"]
	if data.has("logic") and oscilloscope_logic:
		oscilloscope_logic.load_save_data(data["logic"])
	_update_display()
