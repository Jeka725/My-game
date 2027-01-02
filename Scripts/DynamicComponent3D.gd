extends Node3D

## 3D-модель динамического компонента с визуализацией
## Создаёт визуальное представление конденсатора, катушки, диода или LED
## Подключается к ElectricalSimulation через модель

enum ComponentKind { CAPACITOR, INDUCTOR, DIODE, LED_RED, LED_GREEN, LED_BLUE, LED_YELLOW, LED_WHITE }

@export var kind: int = ComponentKind.CAPACITOR

var model: Node = null  # CapacitorModel/InductorModel/DiodeModel
var node_a: int = -1
var node_b: int = -1
var connection_id: int = -1

# Визуальные элементы
var body_mesh: MeshInstance3D = null
var body_material: StandardMaterial3D = null
var glow_mesh: MeshInstance3D = null
var glow_material: StandardMaterial3D = null
var label: Label3D = null

signal state_changed()

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("dynamic_component_3d")
	
	_build_visual()
	_setup_electrical()
	_create_label()

func _build_visual() -> void:
	"""Создание 3D-модели по типу компонента"""
	match kind:
		ComponentKind.CAPACITOR:
			_build_capacitor()
		ComponentKind.INDUCTOR:
			_build_inductor()
		ComponentKind.DIODE:
			_build_diode()
		ComponentKind.LED_RED, ComponentKind.LED_GREEN, ComponentKind.LED_BLUE, ComponentKind.LED_YELLOW, ComponentKind.LED_WHITE:
			_build_led()

func _build_capacitor() -> void:
	"""Цилиндрический конденсатор"""
	body_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.006
	cyl.bottom_radius = 0.006
	cyl.height = 0.015
	body_mesh.mesh = cyl
	
	body_material = StandardMaterial3D.new()
	body_material.albedo_color = Color(0.1, 0.2, 0.5)
	body_material.roughness = 0.4
	body_mesh.set_surface_override_material(0, body_material)
	add_child(body_mesh)
	
	# Полоса маркировки
	var stripe := MeshInstance3D.new()
	var stripe_box := BoxMesh.new()
	stripe_box.size = Vector3(0.013, 0.003, 0.001)
	stripe.mesh = stripe_box
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(0.8, 0.8, 0.8)
	stripe.set_surface_override_material(0, stripe_mat)
	stripe.position = Vector3(0, 0.005, 0.007)
	add_child(stripe)
	
	# Ножки
	_create_legs(0.004, -0.003, 0.003)
	
	# Модель
	model = Node.new()
	model.set_script(load("res://Scripts/CapacitorModel.gd"))
	model.set("capacitance", 0.000001)  # 1µF
	model.set("esr", 0.1)
	add_child(model)

func _build_inductor() -> void:
	"""Катушка индуктивности — тороид"""
	body_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.006
	torus.outer_radius = 0.012
	body_mesh.mesh = torus
	
	body_material = StandardMaterial3D.new()
	body_material.albedo_color = Color(0.15, 0.35, 0.15)
	body_material.roughness = 0.6
	body_mesh.set_surface_override_material(0, body_material)
	add_child(body_mesh)
	
	# Обмотка (цветные витки)
	var winding := MeshInstance3D.new()
	var winding_torus := TorusMesh.new()
	winding_torus.inner_radius = 0.007
	winding_torus.outer_radius = 0.013
	winding.mesh = winding_torus
	
	var winding_mat := StandardMaterial3D.new()
	winding_mat.albedo_color = Color(0.72, 0.45, 0.2)  # Медь
	winding_mat.metallic = 0.6
	winding.set_surface_override_material(0, winding_mat)
	add_child(winding)
	
	_create_legs(0.008, -0.005, 0.005)
	
	model = Node.new()
	model.set_script(load("res://Scripts/InductorModel.gd"))
	model.set("inductance", 0.001)  # 1mH
	model.set("dc_resistance", 1.0)
	add_child(model)

func _build_diode() -> void:
	"""Диод — цилиндр с полосой"""
	body_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.003
	cyl.bottom_radius = 0.003
	cyl.height = 0.01
	body_mesh.mesh = cyl
	body_mesh.rotation_degrees = Vector3(0, 0, 90)
	
	body_material = StandardMaterial3D.new()
	body_material.albedo_color = Color(0.1, 0.1, 0.1)
	body_material.roughness = 0.5
	body_mesh.set_surface_override_material(0, body_material)
	add_child(body_mesh)
	
	# Катодная полоса
	var band := MeshInstance3D.new()
	var band_cyl := CylinderMesh.new()
	band_cyl.top_radius = 0.0035
	band_cyl.bottom_radius = 0.0035
	band_cyl.height = 0.002
	band.mesh = band_cyl
	band.rotation_degrees = Vector3(0, 0, 90)
	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = Color(0.7, 0.7, 0.7)
	band.set_surface_override_material(0, band_mat)
	band.position = Vector3(0.004, 0, 0)
	add_child(band)
	
	_create_legs(0.003, -0.008, 0.008)
	
	model = Node.new()
	model.set_script(load("res://Scripts/DiodeModel.gd"))
	model.set("diode_type", 0)  # Standard
	add_child(model)

func _build_led() -> void:
	"""LED — полусфера с ножками и свечением"""
	# Купол LED
	body_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.005
	sphere.height = 0.008
	body_mesh.mesh = sphere
	
	body_material = StandardMaterial3D.new()
	body_material.albedo_color = _get_led_color()
	body_material.albedo_color.a = 0.6
	body_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	body_material.roughness = 0.1
	body_mesh.set_surface_override_material(0, body_material)
	body_mesh.position = Vector3(0, 0.002, 0)
	add_child(body_mesh)
	
	# Свечение (внутренний слой)
	glow_mesh = MeshInstance3D.new()
	var glow_sphere := SphereMesh.new()
	glow_sphere.radius = 0.004
	glow_sphere.height = 0.006
	glow_mesh.mesh = glow_sphere
	
	glow_material = StandardMaterial3D.new()
	glow_material.albedo_color = _get_led_color()
	glow_material.emission_enabled = true
	glow_material.emission = _get_led_color()
	glow_material.emission_energy_multiplier = 0.0  # Выключено по умолчанию
	glow_mesh.set_surface_override_material(0, glow_material)
	glow_mesh.position = Vector3(0, 0.002, 0)
	add_child(glow_mesh)
	
	# Основание
	var base := MeshInstance3D.new()
	var base_cyl := CylinderMesh.new()
	base_cyl.top_radius = 0.005
	base_cyl.bottom_radius = 0.005
	base_cyl.height = 0.003
	base.mesh = base_cyl
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.3, 0.3, 0.3)
	base.set_surface_override_material(0, base_mat)
	base.position = Vector3(0, -0.003, 0)
	add_child(base)
	
	# Ножки (анод длиннее катода)
	for i in range(2):
		var leg := MeshInstance3D.new()
		var leg_cyl := CylinderMesh.new()
		leg_cyl.top_radius = 0.0004
		leg_cyl.bottom_radius = 0.0004
		leg_cyl.height = 0.015 if i == 0 else 0.012
		leg.mesh = leg_cyl
		var leg_mat := StandardMaterial3D.new()
		leg_mat.albedo_color = Color(0.7, 0.7, 0.3)
		leg_mat.metallic = 0.7
		leg.set_surface_override_material(0, leg_mat)
		leg.position = Vector3(-0.002 + i * 0.004, -0.012, 0)
		add_child(leg)
	
	# Модель
	model = Node.new()
	model.set_script(load("res://Scripts/DiodeModel.gd"))
	model.set("diode_type", _get_led_diode_type())
	add_child(model)

func _get_led_color() -> Color:
	match kind:
		ComponentKind.LED_RED: return Color(1.0, 0.1, 0.1)
		ComponentKind.LED_GREEN: return Color(0.1, 0.9, 0.1)
		ComponentKind.LED_BLUE: return Color(0.1, 0.3, 1.0)
		ComponentKind.LED_YELLOW: return Color(1.0, 0.9, 0.1)
		ComponentKind.LED_WHITE: return Color(0.95, 0.95, 0.9)
		_: return Color(0.5, 0.5, 0.5)

func _get_led_diode_type() -> int:
	match kind:
		ComponentKind.LED_RED: return 3
		ComponentKind.LED_GREEN: return 4
		ComponentKind.LED_BLUE: return 5
		ComponentKind.LED_YELLOW: return 6
		ComponentKind.LED_WHITE: return 7
		_: return 0

func _create_legs(base_y: float, start_x: float, end_x: float) -> void:
	for i in range(2):
		var leg := MeshInstance3D.new()
		var leg_cyl := CylinderMesh.new()
		leg_cyl.top_radius = 0.0004
		leg_cyl.bottom_radius = 0.0004
		leg_cyl.height = 0.012
		leg.mesh = leg_cyl
		var leg_mat := StandardMaterial3D.new()
		leg_mat.albedo_color = Color(0.7, 0.7, 0.3)
		leg_mat.metallic = 0.7
		leg.set_surface_override_material(0, leg_mat)
		leg.position = Vector3(start_x + i * (end_x - start_x), -0.008, 0)
		add_child(leg)

func _create_label() -> void:
	label = Label3D.new()
	label.font_size = 8
	label.modulate = Color(0.9, 0.9, 0.9)
	label.pixel_size = 0.0005
	label.position = Vector3(0, 0.02, 0)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)
	_update_label()

func _setup_electrical() -> void:
	"""Регистрация в электрической симуляции"""
	var sim := get_tree().get_first_node_in_group("electrical_simulation")
	if not sim or not model:
		return
	
	node_a = sim.create_node()
	node_b = sim.create_node()
	
	if model.has_method("setup"):
		model.setup([node_a, node_b], sim)

func _process(delta: float) -> void:
	_update_visual_state()
	_update_label()

func _update_visual_state() -> void:
	"""Обновление визуализации от состояния модели"""
	if not model:
		return
	
	# LED свечение
	if kind >= ComponentKind.LED_RED and glow_material:
		if model.has_method("get_brightness"):
			var brightness: float = model.get_brightness()
			glow_material.emission_energy_multiplier = brightness * 3.0
			# Полупрозрачность купола зависит от яркости
			if body_material:
				body_material.albedo_color.a = 0.4 + brightness * 0.4
	
	# Конденсатор — цвет зависит от заряда
	if kind == ComponentKind.CAPACITOR and body_material:
		if model.has_method("get_stored_voltage"):
			var v: float = abs(model.get_stored_voltage())
			var max_v: float = model.get("max_voltage")
			var charge_ratio: float = clamp(v / max(max_v, 1.0), 0.0, 1.0)
			body_material.emission_enabled = charge_ratio > 0.1
			body_material.emission = Color(0.1, 0.2, 0.5) * charge_ratio
			body_material.emission_energy_multiplier = charge_ratio * 0.5
	
	# Катушка — свечение при токе
	if kind == ComponentKind.INDUCTOR and body_material:
		if model.has_method("get_stored_current"):
			var i: float = abs(model.get_stored_current())
			var max_i: float = model.get("max_current")
			var current_ratio: float = clamp(i / max(max_i, 0.1), 0.0, 1.0)
			body_material.emission_enabled = current_ratio > 0.1
			body_material.emission = Color(0.2, 0.5, 0.2) * current_ratio
			body_material.emission_energy_multiplier = current_ratio * 0.3

func _update_label() -> void:
	if not label or not model:
		return
	
	var text := ""
	if model.has_method("get_stored_voltage"):
		text = "C: %.2fV" % model.get_stored_voltage()
	elif model.has_method("get_stored_current"):
		text = "L: %.3fA" % model.get_stored_current()
	elif model.has_method("is_conducting"):
		text = "D: " + (">>" if model.is_conducting() else "||")
	label.text = text

func interact() -> void:
	print("[Component3D] ", name, " — ", _kind_name())

func _kind_name() -> String:
	match kind:
		ComponentKind.CAPACITOR: return "Конденсатор"
		ComponentKind.INDUCTOR: return "Катушка"
		ComponentKind.DIODE: return "Диод"
		ComponentKind.LED_RED: return "LED Red"
		ComponentKind.LED_GREEN: return "LED Green"
		ComponentKind.LED_BLUE: return "LED Blue"
		ComponentKind.LED_YELLOW: return "LED Yellow"
		ComponentKind.LED_WHITE: return "LED White"
		_: return "Component"

func get_electrical_nodes() -> Array:
	return [node_a, node_b]

func get_save_data() -> Dictionary:
	var data := {
		"kind": kind,
		"position": {"x": global_position.x, "y": global_position.y, "z": global_position.z},
		"rotation": {"x": global_rotation.x, "y": global_rotation.y, "z": global_rotation.z},
	}
	if model and model.has_method("get_save_data"):
		data["model"] = model.get_save_data()
	return data

func load_save_data(data: Dictionary) -> void:
	if data.has("position"):
		var p = data["position"]
		global_position = Vector3(p["x"], p["y"], p["z"])
	if data.has("rotation"):
		var r = data["rotation"]
		global_rotation = Vector3(r["x"], r["y"], r["z"])
	if data.has("model") and model and model.has_method("load_save_data"):
		model.load_save_data(data["model"])
