extends Node3D

## Комната мастерской радиолюбителя
## Размеры: 6м x 5м x 2.7м
## Зоны: рабочая, испытательная, хранения, отдыха, декоративная

# Размеры комнаты
const ROOM_WIDTH: float = 6.0
const ROOM_LENGTH: float = 5.0
const ROOM_HEIGHT: float = 2.7
const WALL_THICKNESS: float = 0.15

# Ссылки на зоны
@onready var work_area: Node3D = $WorkArea
@onready var test_area: Node3D = $TestArea
@onready var storage_area: Node3D = $StorageArea
@onready var rest_area: Node3D = $RestArea
@onready var decoration_area: Node3D = $DecorationArea

func _ready() -> void:
	_build_room()
	_setup_lighting()
	print("[Room] Комната построена: ", ROOM_WIDTH, "м x ", ROOM_LENGTH, "м x ", ROOM_HEIGHT, "м")

func _build_room() -> void:
	"""Построение геометрии комнаты"""
	_build_floor()
	_build_ceiling()
	_build_walls()
	_build_door()
	_build_window()

func _build_floor() -> void:
	"""Пол комнаты — ламинат"""
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "Floor"
	
	var plane := PlaneMesh.new()
	plane.size = Vector2(ROOM_WIDTH, ROOM_LENGTH)
	floor_mesh.mesh = plane
	
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.65, 0.55, 0.42)  # Ламинат тёплый
	material.roughness = 0.6
	material.metallic = 0.0
	floor_mesh.set_surface_override_material(0, material)
	
	floor_mesh.position = Vector3(0, 0, 0)
	
	# Коллизия пола
	var collider := StaticBody3D.new()
	collider.name = "FloorCollider"
	var collision_shape := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(ROOM_WIDTH, 0.1, ROOM_LENGTH)
	collision_shape.shape = shape
	collision_shape.position = Vector3(0, -0.05, 0)
	collider.add_child(collision_shape)
	collider.add_child(floor_mesh)
	
	$Environment.add_child(collider)

func _build_ceiling() -> void:
	"""Потолок комнаты"""
	var ceiling_mesh := MeshInstance3D.new()
	ceiling_mesh.name = "Ceiling"
	
	var plane := PlaneMesh.new()
	plane.size = Vector2(ROOM_WIDTH, ROOM_LENGTH)
	ceiling_mesh.mesh = plane
	
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.95, 0.95, 0.97)  # Белый
	material.roughness = 0.9
	ceiling_mesh.set_surface_override_material(0, material)
	
	ceiling_mesh.position = Vector3(0, ROOM_HEIGHT, 0)
	ceiling_mesh.rotation_degrees = Vector3(180, 0, 0)  # Перевернуть
	
	var collider := StaticBody3D.new()
	collider.name = "CeilingCollider"
	var collision_shape := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(ROOM_WIDTH, 0.1, ROOM_LENGTH)
	collision_shape.shape = shape
	collision_shape.position = Vector3(0, ROOM_HEIGHT + 0.05, 0)
	collider.add_child(collision_shape)
	collider.add_child(ceiling_mesh)
	
	$Environment.add_child(collider)

func _build_walls() -> void:
	"""Стены комнаты"""
	# Задняя стена (по оси Z)
	_create_wall("BackWall", Vector3(0, ROOM_HEIGHT / 2, -ROOM_LENGTH / 2),
		Vector3(ROOM_WIDTH, ROOM_HEIGHT, WALL_THICKNESS), Vector3(0, 0, 0))
	
	# Передняя стена (с дверью)
	_create_wall("FrontWallLeft", Vector3(-ROOM_WIDTH / 4 - 0.45, ROOM_HEIGHT / 2, ROOM_LENGTH / 2),
		Vector3(ROOM_WIDTH / 2 - 0.9, ROOM_HEIGHT, WALL_THICKNESS), Vector3(0, 0, 0))
	_create_wall("FrontWallRight", Vector3(ROOM_WIDTH / 4 + 0.45, ROOM_HEIGHT / 2, ROOM_LENGTH / 2),
		Vector3(ROOM_WIDTH / 2 - 0.9, ROOM_HEIGHT, WALL_THICKNESS), Vector3(0, 0, 0))
	_create_wall("FrontWallTop", Vector3(0, ROOM_HEIGHT - 0.3, ROOM_LENGTH / 2),
		Vector3(0.9, 0.6, WALL_THICKNESS), Vector3(0, 0, 0))
	
	# Левая стена
	_create_wall("LeftWall", Vector3(-ROOM_WIDTH / 2, ROOM_HEIGHT / 2, 0),
		Vector3(WALL_THICKNESS, ROOM_HEIGHT, ROOM_LENGTH), Vector3(0, 0, 0))
	
	# Правая стена (с окном)
	_create_wall("RightWallBottom", Vector3(ROOM_WIDTH / 2, 0.45, 0),
		Vector3(WALL_THICKNESS, 0.9, ROOM_LENGTH), Vector3(0, 0, 0))
	_create_wall("RightWallTop", Vector3(ROOM_WIDTH / 2, ROOM_HEIGHT - 0.3, 0),
		Vector3(WALL_THICKNESS, 0.6, ROOM_LENGTH), Vector3(0, 0, 0))
	_create_wall("RightWallLeft", Vector3(ROOM_WIDTH / 2, 1.2, -ROOM_LENGTH / 4 - 0.3),
		Vector3(WALL_THICKNESS, 1.5, ROOM_LENGTH / 2 - 0.6), Vector3(0, 0, 0))
	_create_wall("RightWallRight", Vector3(ROOM_WIDTH / 2, 1.2, ROOM_LENGTH / 4 + 0.3),
		Vector3(WALL_THICKNESS, 1.5, ROOM_LENGTH / 2 - 0.6), Vector3(0, 0, 0))

func _create_wall(wall_name: String, pos: Vector3, size: Vector3, rot: Vector3) -> void:
	"""Создание одной стены"""
	var wall_mesh := MeshInstance3D.new()
	wall_mesh.name = wall_name
	
	var box := BoxMesh.new()
	box.size = size
	wall_mesh.mesh = box
	
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.92, 0.92, 0.94)  # Светло-серые стены
	material.roughness = 0.85
	wall_mesh.set_surface_override_material(0, material)
	
	wall_mesh.position = pos
	wall_mesh.rotation_degrees = rot
	
	var collider := StaticBody3D.new()
	collider.name = wall_name + "_Collider"
	var collision_shape := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision_shape.shape = shape
	collider.add_child(collision_shape)
	collider.add_child(wall_mesh)
	collider.position = pos
	
	$Environment.add_child(collider)

func _build_door() -> void:
	"""Дверной проём"""
	var door_frame := MeshInstance3D.new()
	door_frame.name = "DoorFrame"
	
	# Упрощённая рамка двери
	var box := BoxMesh.new()
	box.size = Vector3(0.9, 2.1, 0.08)
	door_frame.mesh = box
	
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.35, 0.25, 0.15)  # Тёмное дерево
	material.roughness = 0.7
	door_frame.set_surface_override_material(0, material)
	
	door_frame.position = Vector3(0, 1.05, ROOM_LENGTH / 2 - 0.04)
	$Environment.add_child(door_frame)

func _build_window() -> void:
	"""Окно на правой стене"""
	var window_frame := MeshInstance3D.new()
	window_frame.name = "WindowFrame"
	
	var box := BoxMesh.new()
	box.size = Vector3(0.05, 1.4, 1.0)
	window_frame.mesh = box
	
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.7, 0.8, 0.95, 0.3)  # Голубоватое стекло
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.1
	window_frame.set_surface_override_material(0, material)
	
	window_frame.position = Vector3(ROOM_WIDTH / 2 - 0.05, 1.2, 0)
	$Environment.add_child(window_frame)

func _setup_lighting() -> void:
	"""Настройка освещения комнаты"""
	# Основной потолочный свет
	var main_light := OmniLight3D.new()
	main_light.name = "MainLight"
	main_light.light_color = Color(0.95, 0.93, 0.88)  # Тёплый белый
	main_light.light_energy = 1.5
	main_light.omni_range = 6.0
	main_light.omni_attenuation = 1.2
	main_light.position = Vector3(0, ROOM_HEIGHT - 0.2, 0)
	main_light.shadow_enabled = true
	$Environment/Lighting.add_child(main_light)
	
	# Свет над рабочим столом
	var desk_light := SpotLight3D.new()
	desk_light.name = "DeskLight"
	desk_light.light_color = Color(1.0, 0.95, 0.85)
	desk_light.light_energy = 2.0
	desk_light.spot_range = 3.0
	desk_light.spot_angle = 45
	desk_light.position = Vector3(-1.5, ROOM_HEIGHT - 0.3, -1.5)
	desk_light.rotation_degrees = Vector3(-90, 0, 0)
	desk_light.shadow_enabled = true
	$Environment/Lighting.add_child(desk_light)
	
	# Свет над испытательной зоной
	var test_light := OmniLight3D.new()
	test_light.name = "TestLight"
	test_light.light_color = Color(0.9, 0.92, 0.98)  # Холодный
	test_light.light_energy = 1.2
	test_light.omni_range = 3.0
	test_light.position = Vector3(1.5, ROOM_HEIGHT - 0.3, -1.5)
	$Environment/Lighting.add_child(test_light)
	
	# Свет от окна (естественный)
	var window_light := DirectionalLight3D.new()
	window_light.name = "WindowLight"
	window_light.light_color = Color(0.85, 0.9, 1.0)
	window_light.light_energy = 0.4
	window_light.rotation_degrees = Vector3(-45, -90, 0)
	$Environment/Lighting.add_child(window_light)
	
	# Окружающий свет
	var env := WorldEnvironment.new()
	env.name = "RoomEnvironment"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.05, 0.05, 0.07)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.3, 0.3, 0.35)
	environment.ambient_light_energy = 0.3
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = false
	environment.glow_enabled = false
	env.environment = environment
	$Environment.add_child(env)

func get_room_dimensions() -> Dictionary:
	return {
		"width": ROOM_WIDTH,
		"length": ROOM_LENGTH,
		"height": ROOM_HEIGHT,
		"wall_thickness": WALL_THICKNESS
	}
