class_name MeatPie
extends Node2D
## Пирожок с мясом: бабка кидает его по дуге, он падает и lure_time секунд
## приманивает зомби в радиусе lure_radius. Приманенные бросают бабку и толпятся у пирожка.
## Босса не приманивает.

@export var flight_time: float = 0.45
@export var arc_height: float = 70.0
@export var lure_time: float = 5.0
@export var lure_radius: float = 380.0
## Как часто искать зомби вокруг (новые подходят — тоже клюют).
@export var rescan_interval: float = 0.25
@export var crust_color: Color = Color(0.82, 0.55, 0.25)
@export var smell_color: Color = Color(0.95, 0.45, 0.25, 0.8)

var _from: Vector2
var _to: Vector2
var _t: float = 0.0
var _landed: bool = false
var _left: float = 0.0
var _rescan_left: float = 0.0
var _height: float = 0.0


func launch(from: Vector2, to: Vector2) -> void:
	_from = from
	_to = to
	global_position = from


func _process(delta: float) -> void:
	if not _landed:
		_t = minf(_t + delta / flight_time, 1.0)
		global_position = _from.lerp(_to, _t)
		_height = arc_height * 4.0 * _t * (1.0 - _t)
		if _t >= 1.0:
			_land()
	else:
		_left -= delta
		_rescan_left -= delta
		if _rescan_left <= 0.0:
			_rescan_left = rescan_interval
			_lure_nearby()
		if _left <= 0.0:
			_finish()
	queue_redraw()


func _land() -> void:
	_landed = true
	_height = 0.0
	_left = lure_time
	add_to_group("lures")
	JuiceFX.add_trauma(0.1)
	_lure_nearby()


func _lure_nearby() -> void:
	var r2 := lure_radius * lure_radius
	for node in get_tree().get_nodes_in_group("zombies"):
		var zombie := node as Zombie
		if zombie and zombie.is_alive() and global_position.distance_squared_to(zombie.global_position) <= r2:
			zombie.lure(self)


func is_active() -> bool:
	return _landed and _left > 0.0


func _finish() -> void:
	set_process(false)
	remove_from_group("lures")
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.3)
	tween.tween_callback(queue_free)


func _draw() -> void:
	# Тень на земле (во время полёта меньше).
	var shadow_scale := 1.0 - 0.4 * (_height / maxf(arc_height, 1.0))
	_draw_iso_ellipse(Vector2.ZERO, 11.0 * shadow_scale, Color(0, 0, 0, 0.35))
	if _landed:
		# Запах: кольцо радиуса приманки, сжимается по мере того, как пирожок «остывает».
		var k := clampf(_left / lure_time, 0.0, 1.0)
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
		_draw_iso_ring(Vector2.ZERO, lure_radius * (0.25 + 0.75 * k), Color(smell_color, smell_color.a * (0.35 + 0.3 * pulse)))
		# Пар.
		for i in 3:
			var ph := fmod(Time.get_ticks_msec() * 0.001 + i * 0.33, 1.0)
			var x := (i - 1) * 6.0 + sin(ph * TAU) * 2.0
			draw_line(Vector2(x, -10 - ph * 22), Vector2(x + 1.5, -16 - ph * 22), Color(1, 1, 1, 0.5 * (1.0 - ph)), 2.0)
	var c := Vector2(0, -6 - _height)
	_draw_iso_ellipse(c, 10.0, crust_color)
	_draw_iso_ellipse(c + Vector2(0, -2), 7.0, crust_color.lightened(0.2))
	draw_line(c + Vector2(-4, -2), c + Vector2(4, -2), crust_color.darkened(0.3), 1.5)


func _draw_iso_ellipse(center: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(center + Vector2(cos(a) * r, sin(a) * r * 0.5))
	draw_colored_polygon(pts, color)


func _draw_iso_ring(center: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 49:
		var a := TAU * i / 48.0
		pts.append(center + Vector2(cos(a) * r, sin(a) * r * 0.5))
	draw_polyline(pts, color, 3.0)
