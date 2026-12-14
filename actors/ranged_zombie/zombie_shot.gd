extends Node2D
## Сферу рисуем над землёй. Попадания проверяем по её пути в плоскости движения.

@export var speed: float = 290.0
@export var max_distance: float = 560.0

var _direction := Vector2.ZERO
var _distance: float = 0.0

@onready var _sweep: ShapeCast2D = $Sweep


func launch(origin: Vector2, direction: Vector2) -> void:
	global_position = origin
	_direction = direction.normalized()


func _physics_process(delta: float) -> void:
	var step := minf(speed * delta, max_distance - _distance)
	_sweep.target_position = _direction * step
	_sweep.force_shapecast_update()
	if _sweep.is_colliding():
		for i in _sweep.get_collision_count():
			var grandma := _sweep.get_collider(i) as Grandma
			if grandma != null:
				grandma.take_projectile_hit()
				break
		queue_free()
		return
	global_position += _sweep.target_position
	_distance += step
	if _distance >= max_distance:
		queue_free()


func _draw() -> void:
	var center := Vector2(0, -19)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 8.0, Color(0.05, 0.12, 0.03, 0.45), true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
	draw_line(center - _direction * 20.0, center, Color(0.45, 0.96, 0.13, 0.65), 5.0, true)
	draw_circle(center, 9.0, Color(0.08, 0.22, 0.03), true, -1.0, true)
	draw_circle(center, 7.0, Color(0.48, 1.0, 0.13), true, -1.0, true)
	draw_circle(center + Vector2(-2, -2), 3.0, Color(0.9, 1.0, 0.5), true, -1.0, true)
