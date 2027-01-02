extends CanvasLayer

## Интерфейс сборки — отображение информации о компонентах, пайке, проекте
## Оптимизирован для сенсорного управления Android

var panel: PanelContainer = null
var info_label: Label = null
var status_label: Label = null
var component_info_label: Label = null
var solder_status_label: Label = null
var project_label: Label = null
var inventory_panel: VBoxContainer = null

# Текущее состояние
var selected_component: Node = null
var is_visible: bool = true

# Ссылки на системы
var mount_system: Node = null
var soldering_system: Node = null
var project_manager: Node = null

signal component_selected(component: Node)
signal solder_requested(component: Node)
signal project_action(action: String)

func _ready() -> void:
	add_to_group("assembly_ui")
	
	# Ждём готовности систем
	await get_tree().process_frame
	mount_system = get_tree().get_first_node_in_group("mount_system")
	soldering_system = get_tree().get_first_node_in_group("soldering_system")
	project_manager = get_tree().get_first_node_in_group("project_manager")
	
	_build_ui()
	_connect_signals()
	
	print("[AssemblyUI] Интерфейс сборки готов")

func _build_ui() -> void:
	"""Построение UI"""
	# Главный контейнер (справа внизу для Android)
	panel = PanelContainer.new()
	panel.name = "AssemblyPanel"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.1, 0.15, 0.9)
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8
	sb.corner_radius_bottom_right = 8
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 2
	sb.border_width_bottom = 2
	sb.border_color = Color(0.3, 0.6, 0.3)
	panel.add_theme_stylebox_override("panel", sb)
	
	# Позиция — правый нижний угол
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	
	# Заголовок
	var title := Label.new()
	title.text = "⚡ Мастерская электроники"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.3, 0.9, 0.3))
	vbox.add_child(title)
	
	# Информация о проекте
	project_label = Label.new()
	project_label.text = "Проект: —"
	project_label.add_theme_font_size_override("font_size", 14)
	project_label.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	vbox.add_child(project_label)
	
	# Разделитель
	var sep1 := HSeparator.new()
	vbox.add_child(sep1)
	
	# Информация о выбранном компоненте
	component_info_label = Label.new()
	component_info_label.text = "Выберите компонент для информации"
	component_info_label.add_theme_font_size_override("font_size", 13)
	component_info_label.add_theme_color_override("font_color", Color(0.7, 0.9, 0.7))
	component_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(component_info_label)
	
	# Статус пайки
	solder_status_label = Label.new()
	solder_status_label.text = ""
	solder_status_label.add_theme_font_size_override("font_size", 13)
	solder_status_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.2))
	vbox.add_child(solder_status_label)
	
	# Разделитель
	var sep2 := HSeparator.new()
	vbox.add_child(sep2)
	
	# Общий статус
	status_label = Label.new()
	status_label.text = "✓ Готов к работе"
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.add_theme_color_override("font_color", Color(0.6, 0.8, 0.6))
	vbox.add_child(status_label)
	
	# Информация
	info_label = Label.new()
	info_label.text = "RMB: захват | Q/R: вращение\nКолёсико: расстояние | F: режим"
	info_label.add_theme_font_size_override("font_size", 11)
	info_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
	vbox.add_child(info_label)
	
	panel.add_child(vbox)
	add_child(panel)
	
	# Позиционирование
	panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	panel.position = Vector2(20, -250)
	panel.size = Vector2(280, 240)

func _connect_signals() -> void:
	"""Подключение к системам"""
	if mount_system:
		mount_system.connect("component_mounted", _on_component_mounted)
		mount_system.connect("mount_error", _on_mount_error)
	
	if soldering_system:
		soldering_system.connect("solder_started", _on_solder_started)
		soldering_system.connect("solder_completed", _on_solder_completed)
		soldering_system.connect("solder_progress", _on_solder_progress)
		soldering_system.connect("solder_error", _on_solder_error)
	
	if project_manager:
		project_manager.connect("project_loaded", _on_project_loaded)
		project_manager.connect("project_saved", _on_project_saved)

func _process(delta: float) -> void:
	if not is_visible:
		return
	_update_project_info()
	_update_solder_status()

func _update_project_info() -> void:
	if project_manager:
		var proj: Dictionary = project_manager.get_current_project()
		if proj.is_empty():
			project_label.text = "Проект: — (не создан)"
		else:
			project_label.text = "Проект: %s" % proj.get("name", "без имени")

func _update_solder_status() -> void:
	if soldering_system and soldering_system.get("active_solder"):
		var temp: float = soldering_system.get("solder_temperature")
		var time: float = soldering_system.get("solder_time")
		solder_status_label.text = "🔥 Пайка: %.0f°C | %.1f сек" % [temp, time]
		solder_status_label.add_theme_color_override("font_color", Color(1.0, 0.4, 0.1))
	else:
		if solder_status_label.text.begins_with("🔥"):
			solder_status_label.text = ""

func select_component(component: Node) -> void:
	"""Выбор компонента для отображения информации"""
	selected_component = component
	
	if not component:
		component_info_label.text = "Выберите компонент для информации"
		return
	
	var info := "📦 %s\n" % component.name
	
	if component.has_method("get_component_info"):
		var comp_info: Dictionary = component.get_component_info()
		for key in comp_info:
			info += "%s: %s\n" % [key, str(comp_info[key])]
	
	if mount_system:
		var mount_info: Dictionary = mount_system.get_mount_info(component)
		if not mount_info.is_empty():
			info += "\n📌 Состояние: %s" % _mount_state_name(int(mount_info.get("state", 0)))
	
	component_info_label.text = info
	component_selected.emit(component)

func _mount_state_name(state: int) -> String:
	match state:
		0: return "Свободен"
		1: return "Размещён (не пропаян)"
		2: return "✓ Пропаян"
		3: return "⚠ Дефектный"
		_: return "Неизвестно"

# === Обработчики сигналов ===

func _on_component_mounted(component: Node, breadboard: Node, positions: Array) -> void:
	status_label.text = "✓ %s размещён на плате" % component.name
	status_label.add_theme_color_override("font_color", Color(0.3, 0.9, 0.3))

func _on_mount_error(message: String) -> void:
	status_label.text = "⚠ " + message
	status_label.add_theme_color_override("font_color", Color(1.0, 0.3, 0.1))

func _on_solder_started(target: Node) -> void:
	status_label.text = "🔥 Пайка..."
	status_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.1))

func _on_solder_completed(joint_key: String, quality: int, resistance: float) -> void:
	var quality_name: String
	match quality:
		0: quality_name = "Не пропаяно"
		1: quality_name = "Холодная пайка"
		2: quality_name = "✓ Качественная пайка"
		3: quality_name = "⚠ Перегрев!"
		4: quality_name = "Перепаяно"
		_: quality_name = "?"
	
	status_label.text = "Пайка: %s (R=%.3fΩ)" % [quality_name, resistance]
	if quality == 2:
		status_label.add_theme_color_override("font_color", Color(0.3, 0.9, 0.3))
	else:
		status_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.1))

func _on_solder_progress(time: float, hint: String) -> void:
	solder_status_label.text = "🔥 %.1f сек — %s" % [time, hint]

func _on_solder_error(message: String) -> void:
	status_label.text = "⚠ " + message
	status_label.add_theme_color_override("font_color", Color(1.0, 0.2, 0.1))

func _on_project_loaded(name: String) -> void:
	status_label.text = "📂 Проект загружен: " + name
	project_label.text = "Проект: " + name

func _on_project_saved(name: String) -> void:
	status_label.text = "💾 Проект сохранён: " + name

func toggle_visibility() -> void:
	is_visible = !is_visible
	panel.visible = is_visible
