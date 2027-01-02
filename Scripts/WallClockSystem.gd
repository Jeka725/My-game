extends Node3D

## Настенные часы — показывают реальное время
## Стрелки вращаются в реальном времени

@export var clock_radius: float = 0.12

var hour_hand: MeshInstance3D = null
var minute_hand: MeshInstance3D = null
var second_hand: MeshInstance3D = null
var time_label: Label3D = null

func _ready() -> void:
	_build_clock_hands()
	print("[WallClock] Часы инициализированы")

func _build_clock_hands() -> void:
	"""Создание стрелок часов"""
	# Часовая стрелка
	hour_hand = MeshInstance3D.new()
	hour_hand.name = "HourHand"
	var h_mesh := BoxMesh.new()
	h_mesh.size = Vector3(0.004, 0.06, 0.002)
	hour_hand.mesh = h_mesh
	
	var h_mat := StandardMaterial3D.new()
	h_mat.albedo_color = Color(0.1, 0.1, 0.12)
	hour_hand.set_surface_override_material(0, h_mat)
	hour_hand.position = Vector3(0, 0.03, 0.02)
	add_child(hour_hand)
	
	# Минутная стрелка
	minute_hand = MeshInstance3D.new()
	minute_hand.name = "MinuteHand"
	var m_mesh := BoxMesh.new()
	m_mesh.size = Vector3(0.003, 0.08, 0.002)
	minute_hand.mesh = m_mesh
	
	var m_mat := StandardMaterial3D.new()
	m_mat.albedo_color = Color(0.1, 0.1, 0.12)
	minute_hand.set_surface_override_material(0, m_mat)
	minute_hand.position = Vector3(0, 0.04, 0.022)
	add_child(minute_hand)
	
	# Секундная стрелка
	second_hand = MeshInstance3D.new()
	second_hand.name = "SecondHand"
	var s_mesh := BoxMesh.new()
	s_mesh.size = Vector3(0.001, 0.09, 0.001)
	second_hand.mesh = s_mesh
	
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_color = Color(0.8, 0.1, 0.1)
	second_hand.set_surface_override_material(0, s_mat)
	second_hand.position = Vector3(0, 0.045, 0.024)
	add_child(second_hand)

func _process(delta: float) -> void:
	"""Обновление положения стрелок по реальному времени"""
	var time_dict := Time.get_time_dict_from_system()
	var hours: int = time_dict["hour"]
	var minutes: int = time_dict["minute"]
	var seconds: int = time_dict["second"]
	
	# Часовая стрелка (360° / 12 часов)
	if hour_hand:
		var hour_angle: float = -((hours % 12) + minutes / 60.0) * 30.0
		hour_hand.rotation_degrees = Vector3(0, 0, hour_angle)
	
	# Минутная стрелка (360° / 60 минут)
	if minute_hand:
		var min_angle: float = -(minutes + seconds / 60.0) * 6.0
		minute_hand.rotation_degrees = Vector3(0, 0, min_angle)
	
	# Секундная стрелка (360° / 60 секунд)
	if second_hand:
		var sec_angle: float = -seconds * 6.0
		second_hand.rotation_degrees = Vector3(0, 0, sec_angle)
