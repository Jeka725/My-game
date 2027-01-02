extends Control

## UI системы создания трансформаторов
## Показывается при взаимодействии с рабочим местом для трансформаторов
## Этапы: выбор сердечника → провод → намотка → корпус → эпоксидка

var main_panel: PanelContainer = null
var step_label: RichTextLabel = null
var info_label: RichTextLabel = null
var btn_panel: HBoxContainer = null

var workshop: TransformerWorkshop = null
var transformer_spawner: Node3D = null

var current_step: int = 0
var is_visible: bool = false

# Кнопки
var btn_next: Button = null
var btn_prev: Button = null
var btn_close: Button = null

# Параметры текущего шага
var selected_core: String = ""
var selected_wire: String = ""
var selected_gauge: float = 0.5
var primary_turns: int = 100
var secondary_turns: int = 50

signal transformer_created(transformer_data: Dictionary)

func _ready() -> void:
	_create_ui()
	hide_panel()
	
	# Поиск систем
	workshop = get_tree().get_first_node_in_group("transformer_workshop")
	
	# Поиск спавнера
	for node in get_tree().current_scene.get_children():
		if node.name == "Systems":
			for child in node.get_children():
				if child.name == "TransformerSpawner":
					transformer_spawner = child

func _create_ui() -> void:
	"""Создание интерфейса мастерской"""
	# Главная панель
	main_panel = PanelContainer.new()
	main_panel.name = "WorkshopPanel"
	main_panel.custom_minimum_size = Vector2(400, 500)
	main_panel.anchor_left = 0.5
	main_panel.anchor_top = 0.5
	main_panel.anchor_right = 0.5
	main_panel.anchor_bottom = 0.5
	main_panel.offset_left = -200
	main_panel.offset_top = -250
	main_panel.offset_right = 200
	main_panel.offset_bottom = 250
	
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.08, 0.08, 0.12, 0.95)
	panel_style.border_color = Color(0.3, 0.6, 1.0, 0.6)
	panel_style.border_width_left = 2
	panel_style.border_width_top = 2
	panel_style.border_width_right = 2
	panel_style.border_width_bottom = 2
	panel_style.corner_radius_top_left = 12
	panel_style.corner_radius_top_right = 12
	panel_style.corner_radius_bottom_left = 12
	panel_style.corner_radius_bottom_right = 12
	panel_style.content_margin_left = 16
	panel_style.content_margin_top = 16
	panel_style.content_margin_right = 16
	panel_style.content_margin_bottom = 16
	main_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(main_panel)
	
	# VBox для содержимого
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	main_panel.add_child(vbox)
	
	# Заголовок
	var title := Label.new()
	title.text = "⚡ МАСТЕРСКАЯ ТРАНСФОРМАТОРОВ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.5, 0.8, 1.0))
	vbox.add_child(title)
	
	# Разделитель
	var sep := HSeparator.new()
	vbox.add_child(sep)
	
	# Текущий шаг
	step_label = RichTextLabel.new()
	step_label.bbcode_enabled = true
	step_label.custom_minimum_size = Vector2(0, 40)
	step_label.fit_content = true
	step_label.scroll_active = false
	step_label.add_theme_font_size_override("normal_font_size", 14)
	vbox.add_child(step_label)
	
	# Информация
	info_label = RichTextLabel.new()
	info_label.bbcode_enabled = true
	info_label.custom_minimum_size = Vector2(0, 280)
	info_label.scroll_active = true
	info_label.add_theme_font_size_override("normal_font_size", 13)
	vbox.add_child(info_label)
	
	# Панель кнопок
	btn_panel = HBoxContainer.new()
	btn_panel.add_theme_constant_override("separation", 8)
	btn_panel.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(btn_panel)
	
	btn_prev = _create_button("◀ Назад")
	btn_prev.pressed.connect(_on_prev)
	btn_panel.add_child(btn_prev)
	
	btn_next = _create_button("Далее ▶")
	btn_next.pressed.connect(_on_next)
	btn_panel.add_child(btn_next)
	
	btn_close = _create_button("✕ Закрыть")
	btn_close.pressed.connect(hide_panel)
	btn_panel.add_child(btn_close)

func _create_button(text: String) -> Button:
	"""Создание стилизованной кнопки"""
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(100, 36)
	
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.2, 0.4, 0.7, 0.8)
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	btn.add_theme_stylebox_override("normal", style)
	
	var pressed_style := StyleBoxFlat.new()
	pressed_style.bg_color = Color(0.3, 0.5, 0.8, 0.9)
	pressed_style.corner_radius_top_left = 6
	pressed_style.corner_radius_top_right = 6
	pressed_style.corner_radius_bottom_left = 6
	pressed_style.corner_radius_bottom_right = 6
	btn.add_theme_stylebox_override("pressed", pressed_style)
	
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_color_override("font_color", Color.WHITE)
	
	return btn

func show_panel() -> void:
	"""Показать UI мастерской"""
	is_visible = true
	main_panel.visible = true
	current_step = 0
	_update_step_display()

func hide_panel() -> void:
	"""Скрыть UI мастерской"""
	is_visible = false
	main_panel.visible = false

func _update_step_display() -> void:
	"""Обновление отображения текущего шага"""
	match current_step:
		0:
			_step_select_core()
		1:
			_step_select_wire()
		2:
			_step_primary_winding()
		3:
			_step_secondary_winding()
		4:
			_step_housing()
		5:
			_step_epoxy()
		6:
			_step_complete()

func _step_select_core() -> void:
	step_label.text = "[b]Шаг 1/7: Выбор сердечника[/b]"
	var text := "[color=#ffaa00]Тип сердечника:[/color]\n\n"
	text += "[color=#00ccff]1.[/color] [b]Ферритовый[/b] — компактный, η=85%\n"
	text += "   Размер: 40×30×20мм, до 500 витков\n\n"
	text += "[color=#00ccff]2.[/color] [b]Тороидальный[/b] — лучший КПД, η=92%\n"
	text += "   Размер: Ø40×20мм, до 800 витков\n\n"
	text += "[color=#00ccff]3.[/color] [b]Ш-образный[/b] — мощный, η=88%\n"
	text += "   Размер: 50×40×25мм, до 600 витков\n\n"
	text += "[color=#888]Нажмите 1, 2 или 3 для выбора[/color]"
	info_label.text = text
	btn_prev.visible = false
	btn_next.text = "Выбрать ▶"

func _step_select_wire() -> void:
	step_label.text = "[b]Шаг 2/7: Выбор провода[/b]"
	var text := "[color=#ffaa00]Материал и диаметр:[/color]\n\n"
	text += "[color=#00ccff]Материал:[/color]\n"
	text += "  [b]Медь[/b] — стандарт, низкое сопротивление\n"
	text += "  [b]Алюминий[/b] — лёгкий, выше сопротивление\n\n"
	text += "[color=#00ccff]Диаметр (мм):[/color]\n"
	text += "  [b]0.3[/b] — слаботочные, много витков\n"
	text += "  [b]0.5[/b] — универсальный\n"
	text += "  [b]0.8[/b] — силовой, мало витков\n"
	text += "  [b]1.0[/b] — мощный, ограниченные витки\n\n"
	text += "[color=#888]Нажмите 1-3 для материала, 4-7 для диаметра[/color]"
	info_label.text = text
	btn_prev.visible = true
	btn_next.text = "Выбрать ▶"

func _step_primary_winding() -> void:
	step_label.text = "[b]Шаг 3/7: Первичная обмотка[/b]"
	var max_turns: int = 500
	match selected_core:
		"toroidal": max_turns = 800
		"e_core": max_turns = 600
	
	var text := "[color=#ffaa00]Первичная обмотка (220В вход):[/color]\n\n"
	text += "[color=#00ccff]Макс. витков:[/color] " + str(max_turns) + "\n\n"
	text += "[color=#00ccff]Количество витков:[/color]\n"
	text += "  [b]100[/b] — базовый\n"
	text += "  [b]200[/b] — стандартный\n"
	text += "  [b]300[/b] — повышенная индуктивность\n\n"
	text += "[color=#888]Нажмите 1-3 для выбора количества[/color]"
	info_label.text = text
	btn_prev.visible = true
	btn_next.text = "Намотать ▶"

func _step_secondary_winding() -> void:
	step_label.text = "[b]Шаг 4/7: Вторичная обмотка[/b]"
	var max_turns: int = 200
	match selected_core:
		"toroidal": max_turns = 300
		"e_core": max_turns = 250
	
	var text := "[color=#ffaa00]Вторичная обмотка (выход):[/color]\n\n"
	text += "[color=#00ccff]Макс. витков:[/color] " + str(max_turns) + "\n"
	text += "[color=#00ccff]Первичная:[/color] " + str(primary_turns) + " витков\n\n"
	text += "[color=#00ccff]Количество витков:[/color]\n"
	text += "  [b]25[/b] → ~55В выход\n"
	text += "  [b]50[/b] → ~110В выход\n"
	text += "  [b]100[/b] → ~220В выход\n"
	text += "  [b]150[/b] → ~330В выход\n\n"
	text += "[color=#888]Нажмите 1-4 для выбора[/color]"
	info_label.text = text
	btn_prev.visible = true
	btn_next.text = "Намотать ▶"

func _step_housing() -> void:
	step_label.text = "[b]Шаг 5/7: Подготовка корпуса[/b]"
	var text := "[color=#ffaa00]Корпус трансформатора:[/color]\n\n"
	text += "[color=#00ccff]Данные намотки:[/color]\n"
	text += "  Первичная: " + str(primary_turns) + " витков\n"
	text += "  Вторичная: " + str(secondary_turns) + " витков\n"
	text += "  Сердечник: " + selected_core + "\n"
	text += "  Провод: " + selected_wire + " Ø" + "%.1f" % selected_gauge + "мм\n\n"
	
	var ratio: float = float(secondary_turns) / float(primary_turns)
	var expected_voltage: float = 220.0 * ratio
	text += "[color=#00ff88]Ожидаемый выход:[/color] ~" + "%.1f" % expected_voltage + "В\n"
	text += "\n[color=#888]Будет установлен защитный корпус[/color]"
	info_label.text = text
	btn_prev.visible = true
	btn_next.text = "Установить ▶"

func _step_epoxy() -> void:
	step_label.text = "[b]Шаг 6/7: Заливка эпоксидной смолой[/b]"
	var text := "[color=#ffaa00]Заливка корпуса:[/color]\n\n"
	text += "Эпоксидная смола обеспечивает:\n"
	text += "  • Электрическую изоляцию\n"
	text += "  • Механическую защиту\n"
	text += "  • Теплоотвод\n"
	text += "  • Защиту от влаги\n\n"
	text += "[color=#00ccff]Объём:[/color] 50 мл\n"
	text += "[color=#00ccff]Время затвердевания:[/color] 30 сек\n\n"
	text += "[color=#888]Нажмите Далее для начала заливки[/color]"
	info_label.text = text
	btn_prev.visible = true
	btn_next.text = "Залить ▶"

func _step_complete() -> void:
	step_label.text = "[b]Шаг 7/7: Трансформатор готов![/b]"
	
	# Расчёт характеристик
	var core_dims := Vector3(0.04, 0.03, 0.02)
	match selected_core:
		"toroidal": core_dims = Vector3(0.04, 0.02, 0.04)
		"e_core": core_dims = Vector3(0.05, 0.04, 0.025)
	
	var ratio: float = float(secondary_turns) / float(primary_turns)
	var output_v: float = 220.0 * ratio
	
	var efficiency: float = 0.85
	match selected_core:
		"toroidal": efficiency = 0.92
		"e_core": efficiency = 0.88
	if selected_wire == "aluminum":
		efficiency -= 0.05
	
	var core_area: float = core_dims.x * core_dims.y * 10000.0
	var max_power: float = core_area * efficiency * 1.5
	
	var text := "[color=#00ff88][b]ТРАНСФОРМАТОР СОЗДАН[/b][/color]\n\n"
	text += "[color=#ffaa00]Характеристики:[/color]\n"
	text += "  Сердечник: " + selected_core + "\n"
	text += "  Провод: " + selected_wire + " Ø" + "%.1f" % selected_gauge + "мм\n"
	text += "  Первичная: " + str(primary_turns) + " витков\n"
	text += "  Вторичная: " + str(secondary_turns) + " витков\n\n"
	text += "[color=#00ccff]Результат:[/color]\n"
	text += "  Выход: [b]" + "%.1f" % output_v + "В[/b]\n"
	text += "  Мощность: [b]" + "%.0f" % max_power + " Вт[/b]\n"
	text += "  Эффективность: [b]" + "%.0f" % (efficiency * 100) + "%[/b]\n"
	info_label.text = text
	btn_prev.visible = true
	btn_next.text = "✓ Забрать"

func _on_next() -> void:
	"""Обработка кнопки Далее"""
	match current_step:
		0:
			# Выбор сердечника (по умолчанию феррит)
			if selected_core == "":
				selected_core = "ferrite"
			current_step = 1
		1:
			if selected_wire == "":
				selected_wire = "copper"
				selected_gauge = 0.5
			current_step = 2
		2:
			if primary_turns == 0:
				primary_turns = 200
			current_step = 3
		3:
			if secondary_turns == 0:
				secondary_turns = 50
			current_step = 4
		4:
			current_step = 5
		5:
			# Заливка — создание трансформатора
			current_step = 6
			_spawn_transformer()
		6:
			# Забрать трансформатор
			_reset_workshop()
			hide_panel()
			return
	
	_update_step_display()

func _on_prev() -> void:
	"""Кнопка Назад"""
	if current_step > 0:
		current_step -= 1
		_update_step_display()

func _spawn_transformer() -> void:
	"""Создание трансформатора"""
	var data := {
		"core_type": selected_core,
		"wire_material": selected_wire,
		"wire_gauge": selected_gauge,
		"primary_turns": primary_turns,
		"secondary_turns": secondary_turns,
		"input_voltage": 220.0,
	}
	
	# Расчёт выходных данных
	var core_dims := Vector3(0.04, 0.03, 0.02)
	match selected_core:
		"toroidal": core_dims = Vector3(0.04, 0.02, 0.04)
		"e_core": core_dims = Vector3(0.05, 0.04, 0.025)
	
	var ratio: float = float(secondary_turns) / float(primary_turns)
	data["output_voltage"] = 220.0 * ratio
	data["dimensions"] = {"x": core_dims.x, "y": core_dims.y, "z": core_dims.z}
	
	var efficiency: float = 0.85
	match selected_core:
		"toroidal": efficiency = 0.92
		"e_core": efficiency = 0.88
	if selected_wire == "aluminum":
		efficiency -= 0.05
	
	var core_area: float = core_dims.x * core_dims.y * 10000.0
	data["max_power"] = core_area * efficiency * 1.5
	data["efficiency"] = efficiency
	data["weight"] = core_dims.x * core_dims.y * core_dims.z * 7800.0 * 0.5
	
	emit_signal("transformer_created", data)
	print("[WorkshopUI] Трансформатор создан: ", selected_core, " ", primary_turns, ":", secondary_turns)

func _reset_workshop() -> void:
	"""Сброс для нового трансформатора"""
	current_step = 0
	selected_core = ""
	selected_wire = ""
	selected_gauge = 0.5
	primary_turns = 0
	secondary_turns = 0

func _input(event: InputEvent) -> void:
	"""Обработка нажатий цифр для выбора"""
	if not is_visible:
		return
	
	if event is InputEventKey and event.pressed:
		var key: Key = (event as InputEventKey).keycode
		match current_step:
			0:  # Выбор сердечника
				match key:
					KEY_1: selected_core = "ferrite"
					KEY_2: selected_core = "toroidal"
					KEY_3: selected_core = "e_core"
				if selected_core != "":
					_update_step_display()
			1:  # Выбор провода
				match key:
					KEY_1: selected_wire = "copper"
					KEY_2: selected_wire = "aluminum"
					KEY_4: selected_gauge = 0.3
					KEY_5: selected_gauge = 0.5
					KEY_6: selected_gauge = 0.8
					KEY_7: selected_gauge = 1.0
				if selected_wire != "" or selected_gauge != 0.5:
					_update_step_display()
			2:  # Первичная обмотка
				match key:
					KEY_1: primary_turns = 100
					KEY_2: primary_turns = 200
					KEY_3: primary_turns = 300
				if primary_turns > 0:
					_update_step_display()
			3:  # Вторичная обмотка
				match key:
					KEY_1: secondary_turns = 25
					KEY_2: secondary_turns = 50
					KEY_3: secondary_turns = 100
					KEY_4: secondary_turns = 150
				if secondary_turns > 0:
					_update_step_display()
