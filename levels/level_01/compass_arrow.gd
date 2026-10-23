class_name CompassArrow
extends Node2D
## Стрелка вокруг бабки, показывающая на цель (открытую калитку).
## target задаётся снаружи; без цели стрелка не видна. Рядом с целью прячется.

@export var radius: float = 70.0
@export var color: Color = Color(1.0, 0.85, 0.3)
@export var hide_distance: float = 160.0

var target: Variant = null ## Vector2 или null
var _grandma: Node2D
var _t: float = 0.0


func _ready() -> void:
	top_level = true
	z_index = 90
	_grandma = get_tree().get_first_node_in_group("player") as Node2D


func _process(delta: float) -> void:
	_t += delta
	if is_instance_valid(_grandma):
		global_position = _grandma.global_position + Vector2(0, -20)
	visible = target != null and is_instance_valid(_grandma) \
		and global_position.distance_to(target) > hide_distance
	queue_redraw()


func _draw() -> void:
	if target == null:
		return
	var dir := ((target as Vector2) - global_position).normalized()
	var pulse := 1.0 + 0.12 * sin(_t * 6.0)
	var tip := dir * (radius + 18.0) * pulse
	var base := dir * radius * pulse
	var side := Vector2(-dir.y, dir.x) * 12.0
	var tri := PackedVector2Array([tip, base + side, base - side])
	draw_colored_polygon(tri, color)
	tri.append(tri[0])
	draw_polyline(tri, Color(0, 0, 0, 0.8), 2.0, true)
