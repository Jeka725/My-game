extends Node3D

## Паяльная станция — управление температурой жала
## Включает нагрев до заданной температуры, визуализацию нагрева,
## индикатор температуры на дисплее

@export var target_temperature: float = 320.0  # °C
@export var current_temperature: float = 25.0  # °C комнатная
@export var heating_rate: float = 5.0  # °C/сек
@export var cooling_rate: float = 2.0  # °C/сек (естественное охлаждение)
@export var min_temperature: float = 100.0
@export var max_temperature: float = 450.0

var is_on: bool = false
var tip_mesh: MeshInstance3D = null
var tip_material: StandardMaterial3D = null
var display_label: Label3D = null
var body_mesh: MeshInstance3D = null
var power_indicator: MeshInstance3D = null
var power_indicator_material: StandardMaterial3D = null

signal temperature_changed(temp: float)
signal soldering_station_toggled(on: bool)

func _ready() -> void:
	add_to_group("interactable")
	add_to_group("soldering_station")
	
	_build_visual()
	_update_display()
	
	# Плавный старт — комнатная температура
	current_temperature = 25.0

func _build_visual() -> void:
	# Корпус станции
	body_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.12, 0.06, 0.08)
	body_mesh.mesh = box
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.3, 0.3, 0.35)
	body_mat.roughness = 0.7
	body_mesh.set_surface_override_material(0, body_mat)
	body_mesh.position = Vector3(0, 0.03, 0)
	add_child(body_mesh)
	
	# Дисплей (LCD)
	display_label = Label3D.new()
	display_label.font_size = 12
	display_label.modulate = Color(0.2, 0.8, 0.2)  # Зелёный LCD
	display_label.pixel_size = 0.0003
	display_label.position = Vector3(0, 0.065, 0.041)
	add_child(display_label)
	
	# Индикатор питания
	power_indicator = MeshInstance3D.new()
	var indicator_sphere := SphereMesh.new()
	indicator_sphere.radius = 0.005
	indicator_sphere.height = 0.01
	power_indicator.mesh = indicator_sphere
	power_indicator_material = StandardMaterial3D.new()
	power_indicator_material.albedo_color = Color(0.2, 0.2, 0.2)
	power_indicator_material.emission_enabled = true
	power_indicator_material.emission = Color(1.0, 0.0, 0.0)
	power_indicator_material.emission_energy_multiplier = 0.0
	power_indicator.set_surface_override_material(0, power_indicator_material)
	power_indicator.position = Vector3(-0.04, 0.065, 0.041)
	add_child(power_indicator)
	
	# Жало паяльника
	tip_mesh = MeshInstance3D.new()
	var tip_cyl := CylinderMesh.new()
	tip_cyl.top_radius = 0.001
	tip_cyl.bottom_radius = 0.003
	tip_cyl.height = 0.04
	tip_mesh.mesh = tip_cyl
	tip_material = StandardMaterial3D.new()
	tip_material.albedo_color = Color(0.6, 0.6, 0.6)
	tip_material.metallic = 0.8
	tip_material.roughness = 0.3
	tip_material.emission_enabled = true
	tip_mesh.set_surface_override_material(0, tip_material)
	tip_mesh.position = Vector3(0.04, 0.06, 0)
	tip_mesh.rotation_degrees = Vector3(0, 0, -30)
	add_child(tip_mesh)
	
	# Подставка
	var holder := MeshInstance3D.new()
	var holder_box := BoxMesh.new()
	holder_box.size = Vector3(0.04, 0.02, 0.04)
	holder.mesh = holder_box
	var holder_mat := StandardMaterial3D.new()
	holder_mat.albedo_color = Color(0.5, 0.5, 0.4)
	holder_mat.metallic = 0.3
	holder.set_surface_override_material(0, holder_mat)
	holder.position = Vector3(0.04, 0.01, 0)
	add_child(holder)

func _process(delta: float) -> void:
	_update_temperature(delta)
	_update_visuals()

func _update_temperature(delta: float) -> void:
	if is_on:
		if current_temperature < target_temperature:
			current_temperature += heating_rate * delta * 60.0
			current_temperature = min(current_temperature, target_temperature)
	else:
		if current_temperature > 25.0:
			current_temperature -= cooling_rate * delta * 60.0
			current_temperature = max(current_temperature, 25.0)
	
	temperature_changed.emit(current_temperature)
	_update_display()

func _update_display() -> void:
	if display_label:
		display_label.text = "%3.0f°C" % current_temperature
		# Цвет зависит от температуры
		var ratio := (current_temperature - 25.0) / (max_temperature - 25.0)
		if ratio > 0.7:
			display_label.modulate = Color(0.9, 0.2, 0.1)  # Красный — горячо
		elif ratio > 0.4:
			display_label.modulate = Color(0.9, 0.7, 0.1)  # Жёлтый — средне
		else:
			display_label.modulate = Color(0.2, 0.8, 0.2)  # Зелёный — тепло

func _update_visuals() -> void:
	if not tip_material:
		return
	
	var ratio := (current_temperature - 25.0) / (max_temperature - 25.0)
	
	# Нагрев жала — красное свечение
	tip_material.emission = Color(1.0, 0.3, 0.0) * ratio
	tip_material.emission_energy_multiplier = ratio * 2.0
	
	# Индикатор питания
	if power_indicator_material:
		if is_on:
			power_indicator_material.emission_energy_multiplier = 1.0
			power_indicator_material.emission = Color(0.0, 1.0, 0.0)
		else:
			power_indicator_material.emission_energy_multiplier = 0.3
			power_indicator_material.emission = Color(1.0, 0.0, 0.0)

func toggle_power() -> void:
	is_on = !is_on
	soldering_station_toggled.emit(is_on)
	print("[SolderingStation] Power ", "ON" if is_on else "OFF", 
		  " | Target: %.0f°C" % target_temperature)

func set_temperature(temp: float) -> void:
	target_temperature = clamp(temp, min_temperature, max_temperature)
	print("[SolderingStation] Target temp: %.0f°C" % target_temperature)

func increase_temperature(amount: float = 10.0) -> void:
	set_temperature(target_temperature + amount)

func decrease_temperature(amount: float = 10.0) -> void:
	set_temperature(target_temperature - amount)

func interact() -> void:
	toggle_power()

func get_save_data() -> Dictionary:
	return {
		"target_temperature": target_temperature,
		"current_temperature": current_temperature,
		"is_on": is_on,
		"position": {"x": global_position.x, "y": global_position.y, "z": global_position.z},
		"rotation": {"x": global_rotation.x, "y": global_rotation.y, "z": global_rotation.z},
	}

func load_save_data(data: Dictionary) -> void:
	if data.has("target_temperature"):
		target_temperature = data["target_temperature"]
	if data.has("current_temperature"):
		current_temperature = data["current_temperature"]
	if data.has("is_on"):
		is_on = data["is_on"]
	if data.has("position"):
		var p = data["position"]
		global_position = Vector3(p["x"], p["y"], p["z"])
	if data.has("rotation"):
		var r = data["rotation"]
		global_rotation = Vector3(r["x"], r["y"], r["z"])
