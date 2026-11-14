extends Node2D
## Проверяем весь отрезок полёта за кадр, чтобы быстрая спица не пролетала сквозь врагов.

@export var speed: float = 700.0
@export var max_distance: float = 650.0

var _direction := Vector2.RIGHT
var _damage: int = 25
var _distance: float = 0.0


func launch(origin: Vector2, direction: Vector2, damage: int) -> void:
	global_position = origin
	_direction = direction.normalized()
	rotation = _direction.angle()
	_damage = damage


func _physics_process(delta: float) -> void:
	var step := minf(speed * delta, max_distance - _distance)
	var destination := global_position + _direction * step
	# Стены и отдельные зоны попадания по телу: коллизия движения зомби — только ноги.
	var query := PhysicsRayQueryParameters2D.create(global_position, destination, 12)
	query.collide_with_areas = true
	query.hit_from_inside = true
	var result := get_world_2d().direct_space_state.intersect_ray(query)
	# Убитый в этом же кадре враг ещё может присутствовать в физическом мире.
	var excluded: Array[RID] = []
	while not result.is_empty() and result.collider is Area2D:
		var target := (result.collider as Area2D).get_parent() as Zombie
		if target != null and target.is_alive():
			break
		excluded.append(result.rid)
		query.exclude = excluded
		result = get_world_2d().direct_space_state.intersect_ray(query)
	if not result.is_empty():
		var zombie: Zombie = null
		if result.collider is Area2D:
			zombie = (result.collider as Area2D).get_parent() as Zombie
		if zombie != null and zombie.is_alive():
			var killed := zombie.hit(_damage, global_position - _direction * 10.0)
			Streak.register_hit()
			Sfx.play_hit(1, 1 if killed else 0)
			if not killed:
				Sfx.play_zombie_hurt(zombie.global_position)
		queue_free()
		return
	global_position = destination
	_distance += step
	if _distance >= max_distance:
		queue_free()


func _draw() -> void:
	draw_line(Vector2(-26, 0), Vector2(1, 0), Color(0.12, 0.18, 0.23), 5.0, true)
	draw_line(Vector2(-24, 0), Vector2.ZERO, Color(0.8, 0.92, 1), 2.5, true)
	draw_circle(Vector2(-24, 0), 3.0, Color(0.5, 0.75, 0.9))
	draw_colored_polygon(PackedVector2Array([Vector2(5, 0), Vector2(-2, -2), Vector2(-2, 2)]), Color.WHITE)
