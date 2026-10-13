class_name HeartIcon
extends Control
## Сердечко HP, нарисованное кодом (заглушка до спрайтов).

@export var filled: bool = true:
	set(value):
		filled = value
		queue_redraw()
@export var fill_color: Color = Color(0.86, 0.16, 0.22)
@export var empty_color: Color = Color(0.16, 0.13, 0.14, 0.85)
@export var outline_color: Color = Color(0.03, 0.02, 0.02, 0.95)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(34, 30)
	pivot_offset = custom_minimum_size * 0.5


func _draw() -> void:
	var points := PackedVector2Array()
	var scale_k := minf(size.x, size.y) / 36.0
	var center := size * 0.5 + Vector2(0, 1)
	for i in 40:
		var t := TAU * i / 40.0
		var st := sin(t)
		var x := 16.0 * st * st * st
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		points.append(Vector2(x, y) * scale_k + center)
	draw_colored_polygon(points, fill_color if filled else empty_color)
	points.append(points[0])
	draw_polyline(points, outline_color, 2.0, true)
