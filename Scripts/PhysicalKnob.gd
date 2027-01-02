extends Node3D

## Физическая ручка регулятора — вращение при взаимодействии
## Используется для блока питания, осциллографа, мультиметра

@export var min_angle: float = -135.0  # градусы
@export var max_angle: float = 135.0
@export var current_angle: float = 0.0
@export var rotation_speed: float = 2.0
@export var axis: Vector3 = Vector3(0, 1, 0)  # Ось вращения

var is_being_turned: bool = false
var turn_start_angle: float = 0.0
var knob_radius: float = 0.02

signal value_changed(normalized_value: float)
signal angle_changed(angle: float)

func _ready() -> void:
	add_to_group("knob")
	add_to_group("interactable")
	_set_angle(current_angle)

func interact() -> void:
	"""Начало взаимодействия с ручкой"""
	is_being_turned = true
	print("[Knob] ", name, " — вращение начато")

func stop_interaction() -> void:
	"""Конец взаимодействия"""
	is_being_turned = false

func rotate_by(delta_angle: float) -> void:
	"""Поворот ручки на заданный угол"""
	current_angle = clamp(current_angle + delta_angle, min_angle, max_angle)
	_set_angle(current_angle)
	
	var normalized: float = (current_angle - min_angle) / (max_angle - min_angle)
	emit_signal("value_changed", normalized)
	emit_signal("angle_changed", current_angle)

func set_value(normalized: float) -> void:
	"""Установка значения 0-1"""
	normalized = clamp(normalized, 0.0, 1.0)
	current_angle = min_angle + normalized * (max_angle - min_angle)
	_set_angle(current_angle)
	emit_signal("value_changed", normalized)
	emit_signal("angle_changed", current_angle)

func get_value() -> float:
	"""Получение нормализованного значения 0-1"""
	return (current_angle - min_angle) / (max_angle - min_angle)

func _set_angle(angle: float) -> void:
	"""Применение угла к визуальной модели"""
	match axis:
		Vector3(0, 1, 0):
			rotation_degrees.y = angle
		Vector3(1, 0, 0):
			rotation_degrees.x = angle
		Vector3(0, 0, 1):
			rotation_degrees.z = angle

func get_save_data() -> Dictionary:
	return {
		"current_angle": current_angle,
	}

func load_save_data(data: Dictionary) -> void:
	if data.has("current_angle"):
		_set_angle(data["current_angle"])
		current_angle = data["current_angle"]
