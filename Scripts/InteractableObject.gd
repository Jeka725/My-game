extends Node3D

## Базовый класс для интерактивных объектов
## Все предметы, которые можно брать, перемещать, вращать

@export var interaction_text: String = "Взять"
@export var object_mass: float = 1.0
@export var is_pickable: bool = true
@export var can_rotate: bool = true
@export var snap_to_surface: bool = false
@export var snap_distance: float = 0.05

# Физические параметры
@export var mass: float = 0.5
@export var friction: float = 0.8
@export var bounce: float = 0.1

# Состояние объекта
var is_grabbed: bool = false
var original_position: Vector3 = Vector3.ZERO
var original_rotation: Vector3 = Vector3.ZERO
var placed_on_surface: bool = false

signal object_grabbed(object: Node3D)
signal object_released(object: Node3D)
signal object_placed(object: Node3D, position: Vector3)

func _ready() -> void:
	add_to_group("interactable")
	original_position = global_position
	original_rotation = global_rotation

func interact() -> void:
	"""Переопределяется дочерними классами"""
	pass

func on_grab() -> void:
	is_grabbed = true
	emit_signal("object_grabbed", self)

func on_release() -> void:
	is_grabbed = false
	emit_signal("object_released", self)
	_save_placement()

func _save_placement() -> void:
	"""Сохранение позиции объекта"""
	var data := {
		"name": name,
		"position": [global_position.x, global_position.y, global_position.z],
		"rotation": [global_rotation.x, global_rotation.y, global_rotation.z],
	}
	# Сохранение через SaveManager
	if has_node("/root/Main/SaveManager"):
		var save_mgr = get_node("/root/Main/SaveManager")
		save_mgr.update_object_position(name, data)

func get_save_data() -> Dictionary:
	return {
		"name": name,
		"path": get_path(),
		"position": {
			"x": global_position.x,
			"y": global_position.y,
			"z": global_position.z
		},
		"rotation": {
			"x": global_rotation.x,
			"y": global_rotation.y,
			"z": global_rotation.z
		},
		"is_grabbed": is_grabbed
	}

func load_save_data(data: Dictionary) -> void:
	if data.has("position"):
		var pos = data["position"]
		global_position = Vector3(pos["x"], pos["y"], pos["z"])
	if data.has("rotation"):
		var rot = data["rotation"]
		global_rotation = Vector3(rot["x"], rot["y"], rot["z"])
