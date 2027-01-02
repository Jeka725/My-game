extends Control

## Рабочий UI — отображение информации при взаимодействии
## Показывает характеристики трансформатора, показания приборов, подсказки

@export var panel_size: Vector2 = Vector2(350, 200)
@export var margin: float = 20.0

var info_panel: PanelContainer = null
var info_label: RichTextLabel = null
var is_visible: bool = false

signal panel_closed

func _ready() -> void:
	_create_ui()
	hide_panel()

func _create_ui() -> void:
	"""Создание информационной панели"""
	# Фоновая панель
	info_panel = PanelContainer.new()
	info_panel.name = "InfoPanel"
	info_panel.custom_minimum_size = panel_size
	info_panel.anchor_left = 0.5
	info_panel.anchor_top = 0.0
	info_panel.anchor_right = 0.5
	info_panel.anchor_bottom = 0.0
	info_panel.offset_left = -panel_size.x / 2
	info_panel.offset_top = margin
	info_panel.offset_right = panel_size.x / 2
	info_panel.offset_bottom = margin + panel_size.y
	
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.05, 0.1, 0.9)
	style.border_color = Color(0.3, 0.6, 1.0, 0.5)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	info_panel.add_theme_stylebox_override("panel", style)
	add_child(info_panel)
	
	# Текст
	info_label = RichTextLabel.new()
	info_label.bbcode_enabled = true
	info_label.scroll_active = true
	info_label.add_theme_font_size_override("normal_font_size", 16)
	info_label.add_theme_color_override("default_color", Color(0.9, 0.9, 0.95))
	info_panel.add_child(info_label)

func show_transformer_info(data: Dictionary) -> void:
	"""Показать информацию о трансформаторе"""
	var text := "[b]⚡ ТРАНСФОРМАТОР[/b]\n\n"
	text += "[color=#ffaa00]Сердечник:[/color] " + _core_name(data.get("core_type", "")) + "\n"
	text += "[color=#ffaa00]Провод:[/color] " + data.get("wire_material", "copper") + "\n"
	text += "[color=#ffaa00]Ø провода:[/color] " + "%.2f" % data.get("wire_gauge", 0.0) + " мм\n\n"
	text += "[color=#00ff88]Первичная:[/color] " + str(data.get("primary_turns", 0)) + " витков\n"
	text += "[color=#00ff88]Вторичная:[/color] " + str(data.get("secondary_turns", 0)) + " витков\n\n"
	text += "[color=#00ccff]─────────────────[/color]\n"
	text += "[color=#00ccff]Вход:[/color] " + "%.0f" % data.get("input_voltage", 0) + " В\n"
	text += "[color=#00ccff]Выход:[/color] " + "%.1f" % data.get("output_voltage", 0) + " В\n"
	text += "[color=#00ccff]Мощность:[/color] " + "%.0f" % data.get("max_power", 0) + " Вт\n"
	text += "[color=#00ccff]Эффективность:[/color] " + "%.1f" % (data.get("efficiency", 0) * 100) + " %\n"
	text += "[color=#00ccff]Вес:[/color] " + "%.1f" % (data.get("weight", 0) * 1000) + " г\n"
	
	info_label.text = text
	show_panel()

func show_test_results(results: Dictionary) -> void:
	"""Показать результаты тестирования"""
	var text := "[b]📊 РЕЗУЛЬТАТЫ ИСПЫТАНИЙ[/b]\n\n"
	text += "[color=#ffaa00]Сопротивления:[/color]\n"
	text += "  Первичная: " + "%.2f" % results.get("primary_resistance", 0) + " Ом\n"
	text += "  Вторичная: " + "%.2f" % results.get("secondary_resistance", 0) + " Ом\n\n"
	text += "[color=#00ff88]Напряжение:[/color]\n"
	text += "  Х.х.: " + "%.1f" % results.get("output_voltage_no_load", 0) + " В\n"
	text += "  Нагр.: " + "%.1f" % results.get("output_voltage_loaded", 0) + " В\n\n"
	text += "[color=#00ccff]Ток х.х.:[/color] " + "%.3f" % results.get("idle_current", 0) + " А\n"
	text += "[color=#00ccff]Эффективность:[/color] " + "%.1f" % results.get("calculated_efficiency", 0) + " %\n"
	text += "[color=#00ccff]Входная мощность:[/color] " + "%.1f" % results.get("input_power", 0) + " Вт\n"
	text += "[color=#00ccff]Выходная мощность:[/color] " + "%.1f" % results.get("output_power", 0) + " Вт\n"
	
	info_label.text = text
	show_panel()

func show_power_supply_info(data: Dictionary) -> void:
	"""Показать информацию о блоке питания"""
	var text := "[b]⚡ ЛАБОРАТОРНЫЙ БП[/b]\n\n"
	text += "[color=#00ff88]Напряжение:[/color] " + "%.1f" % data.get("output_voltage", 0) + " В\n"
	text += "[color=#00ff88]Ток:[/color] " + "%.3f" % data.get("output_current", 0) + " А\n"
	text += "[color=#ffaa00]Огр. тока:[/color] " + "%.2f" % data.get("current_limit", 0) + " А\n"
	text += "\n"
	text += "Состояние: " + ("ВКЛ" if data.get("is_powered", false) else "ВЫКЛ") + "\n"
	text += "Выход: " + ("ВКЛ" if data.get("is_output_enabled", false) else "ВЫКЛ")
	
	info_label.text = text
	show_panel()

func show_panel() -> void:
	is_visible = true
	info_panel.visible = true

func hide_panel() -> void:
	is_visible = false
	info_panel.visible = false

func toggle_panel() -> void:
	if is_visible:
		hide_panel()
	else:
		show_panel()
	
	emit_signal("panel_closed")

func _core_name(core_type: String) -> String:
	match core_type:
		"ferrite": return "Ферритовый"
		"toroidal": return "Тороидальный"
		"e_core": return "Ш-образный"
		_: return core_type

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and is_visible:
		hide_panel()
