class_name CabbagePie
extends Node2D
## Пирожок с капустой: бабка роняет его себе под ноги — хлоп! — и всех зомби
## в радиусе burst_radius раскидывает в стороны. Урона нет. Босса только чуть толкает.

@export var drop_time: float = 0.15
@export var drop_height: float = 30.0
@export var burst_radius: float = 170.0
@export var push_force: float = 900.0
@export var boss_push_mult: float = 0.25
@export var shake: float = 0.45
@export var crust_color: Color = Color(0.85, 0.65, 0.35)
@export var leaf_color: Color = Color(0.55, 0.75, 0.3)

var _t: float = 0.0
var _burst: bool = false
var _ring_t: float = 0.0
var _leaves: Array = [] ## [pos, vel, rot]


func _process(delta: float) -> void:
	if not _burst:
		_t = minf(_t + delta / drop_time, 1.0)
		if _t >= 1.0:
			_do_burst()
	else:
		_ring_t += delta
		for leaf in _leaves:
			leaf[1].y += 500.0 * delta
			leaf[0] += leaf[1] * delta
			leaf[2] += delta * 8.0
		if _ring_t > 0.6:
			set_process(false)
			var tween := create_tween()
			tween.tween_property(self, "modulate:a", 0.0, 0.25)
			tween.tween_callback(queue_free)
	queue_redraw()


func _do_burst() -> void:
	_burst = true
	var r2 := burst_radius * burst_radius
	for node in get_tree().get_nodes_in_group("zombies"):
		var zombie := node as Zombie
		if zombie == null or not zombie.is_alive():
			continue
		var to_zombie := zombie.global_position - global_position
		var d2 := to_zombie.length_squared()
		if d2 > r2:
			continue
		var dist := sqrt(d2)
		var dir := to_zombie / dist if dist > 0.01 else Vector2.from_angle(randf() * TAU)
		var falloff := 1.0 - dist / burst_radius
		var force := push_force * (0.6 + 0.4 * falloff)
		if zombie is Boss:
			force *= boss_push_mult
		zombie.shove(dir * force)
	for i in 10:
		var a := randf() * TAU
		_leaves.append([Vector2(0, -8), Vector2(cos(a), sin(a) * 0.5 - 0.8) * randf_range(120, 260), randf() * TAU])
	JuiceFX.add_trauma(shake)
	JuiceFX.rumble(0.6, 0.4, 0.2)
	Sfx.play_hit(3, 0)


func _draw() -> void:
	if not _burst:
		var h := drop_height * (1.0 - _t)
		draw_circle(Vector2(0, -6 - h), 9.0, crust_color)
		return
	# Ударная волна по земле.
	var k := clampf(_ring_t / 0.3, 0.0, 1.0)
	var pts := PackedVector2Array()
	for i in 49:
		var a := TAU * i / 48.0
		pts.append(Vector2(cos(a), sin(a) * 0.5) * burst_radius * k)
	draw_polyline(pts, Color(leaf_color.lightened(0.3), 1.0 - k), 6.0)
	for leaf in _leaves:
		var p: Vector2 = leaf[0]
		var r: float = leaf[2]
		draw_set_transform(p, r, Vector2.ONE)
		draw_colored_polygon(PackedVector2Array([Vector2(-5, 0), Vector2(0, -3), Vector2(5, 0), Vector2(0, 3)]), leaf_color)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Раздавленный пирожок.
	draw_colored_polygon(PackedVector2Array([Vector2(-11, -2), Vector2(-4, -6), Vector2(6, -5), Vector2(12, -1), Vector2(3, 3), Vector2(-7, 3)]), crust_color.darkened(0.15))
