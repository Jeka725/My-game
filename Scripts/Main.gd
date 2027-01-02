extends Node3D

## Main scene — загрузка и инициализация DIY Electronics Lab

@onready var player: CharacterBody3D = $Player
@onready var room: Node3D = $Room
@onready var environment: Node3D = $Room/Environment
@onready var ui_layer: CanvasLayer = $UILayer

var save_manager: SaveManager = null
var scene_setup: Node3D = null
var workshop_ui: Control = null

func _ready() -> void:
	# Менеджер сохранения
	save_manager = SaveManager.new()
	add_child(save_manager)
	
	# Настройка сцены — добавление всех интерактивных объектов
	scene_setup = Node3D.new()
	scene_setup.name = "SceneSetup"
	scene_setup.set_script(load("res://Scripts/SceneSetup.gd"))
	add_child(scene_setup)
	
	# Ждём пока SceneSetup завершит настройку
	await get_tree().create_timer(0.5).timeout
	
	# Поиск WorkshopUI
	workshop_ui = ui_layer.get_node_or_null("WorkshopUI")
	
	# Подключение сенсорного управления к игроку
	var touch_controls := ui_layer.get_node_or_null("TouchControls")
	if touch_controls and player:
		touch_controls.set_player(player)
		# Подключаем сигнал движения джойстика к контроллеру игрока
		if touch_controls.has_signal("move_input"):
			touch_controls.connect("move_input", player.set_touch_move)
	
	# Загрузка сохранения (после готовности всех систем)
	save_manager.load_game()
	
	print("[Main] ═══════════════════════════════════")
	print("[Main] DIY Electronics Lab загружена")
	print("[Main] Комната: ", room.name)
	print("[Main] Игрок: ", player.name)
	print("[Main] ═══════════════════════════════════")

func _input(event: InputEvent) -> void:
	# Быстрое сохранение (F5)
	if event.is_action_pressed("ui_save"):
		if save_manager:
			save_manager.save_game()
	
	# Открытие мастерской трансформаторов (T)
	if event.is_action_pressed("open_workshop"):
		_toggle_workshop_ui()

func _toggle_workshop_ui() -> void:
	"""Показать/скрыть UI мастерской"""
	if workshop_ui:
		if workshop_ui.get("is_visible"):
			workshop_ui.hide_panel()
		else:
			workshop_ui.show_panel()
