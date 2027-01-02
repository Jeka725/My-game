extends Node3D

## Система размещения объектов на поверхностях
## Два режима: свободное размещение и точное с привязкой к поверхности

enum PlacementMode {
	FREE,       # Свободное размещение
	SNAP_SURFACE  # Привязка к ближайшей поверхности
}

@export var mode: int = PlacementMode.SNAP_SURFACE
@export var snap_distance: float = 0.1
@export var surface_normal_correction: bool = true

var placed_objects: Array = []
var raycast: RayCast3D

func _ready() -> void:
	raycast = RayCast3D.new()
	raycast.target_position = Vector3(0, -2.0, 0)
	raycast.enabled = true
	add_child(raycast)

func place_object(object: Node3D, target_position: Vector3) -> bool:
	"""Размещение объекта на поверхности"""
	if mode == PlacementMode.SNAP_SURFACE:
		return _snap_to_surface(object, target_position)
	else:
		return _place_free(object, target_position)

func _snap_to_surface(object: Node3D, target_position: Vector3) -> bool:
	"""Привязка объекта к ближайшей поверхности"""
	raycast.global_position = target_position + Vector3(0, 1.0, 0)
	raycast.target_position = Vector3(0, -3.0, 0)
	raycast.force_raycast_update()
	
	if raycast.is_colliding():
		var surface_point := raycast.get_collision_point()
		var surface_normal := raycast.get_collision_normal()
		
		# Получение AABB объекта
		var aabb: AABB = _get_object_aabb(object)
		var bottom_offset: float = abs(aabb.position.y) if aabb.position.y < 0 else 0.0
		
		# Установка позиции на поверхности
		object.global_position = surface_point + surface_normal * bottom_offset
		
		# Коррекция ориентации по нормали
		if surface_normal_correction:
			var up := Vector3.UP
			var angle := up.angle_to(surface_normal)
			if angle > 0.01:
				var axis := up.cross(surface_normal).normalized()
				object.rotate(axis, angle)
		
		placed_objects.append(object)
		print("[Placement] Размещён на поверхности: ", object.name)
		return true
	
	return false

func _place_free(object: Node3D, target_position: Vector3) -> bool:
	"""Свободное размещение"""
	object.global_position = target_position
	placed_objects.append(object)
	print("[Placement] Свободно размещён: ", object.name)
	return true

func _get_object_aabb(object: Node3D) -> AABB:
	"""Получение AABB объекта"""
	if object is RigidBody3D or object is StaticBody3D:
		var result_aabb := AABB()
		for child in object.get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).mesh:
				var mc: MeshInstance3D = child as MeshInstance3D
				var mesh_aabb: AABB = mc.get_aabb()
				result_aabb = result_aabb.merge(mesh_aabb)
		return result_aabb
	return AABB()

func remove_object(object: Node3D) -> void:
	"""Удаление объекта из списка размещённых"""
	placed_objects.erase(object)

func get_placed_objects() -> Array:
	return placed_objects

func toggle_mode() -> void:
	if mode == PlacementMode.FREE:
		mode = PlacementMode.SNAP_SURFACE
		print("[Placement] Режим: привязка к поверхности")
	else:
		mode = PlacementMode.FREE
		print("[Placement] Режим: свободное размещение")
