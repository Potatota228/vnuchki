class_name HealPickup
extends Area2D
## Аптечка на одно сердце. Подбирается, только если бабка ранена.

@export var heal_amount: int = 1
@export var color: Color = Color(0.86, 0.16, 0.22)
@export var bob_height: float = 6.0

var _t: float = 0.0
var _taken: bool = false


func _ready() -> void:
	add_to_group("heals")
	collision_layer = 0
	collision_mask = 1 # бабка
	var shape := CircleShape2D.new()
	shape.radius = 22.0
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)
	body_entered.connect(_on_body_entered)
	_t = randf() * TAU
	# Появление: подпрыгивает из земли.
	scale = Vector2.ZERO
	create_tween().tween_property(self, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	# Бабка подошла, но здорова — вдруг потом ранят, проверяем и дальше.
	if not _taken:
		for body in get_overlapping_bodies():
			_on_body_entered(body)


func _on_body_entered(body: Node2D) -> void:
	if _taken:
		return
	var grandma := body as Grandma
	if grandma == null or grandma.is_dead() or grandma.hp >= grandma.max_hp:
		return
	_taken = true
	grandma.heal(heal_amount)
	JuiceFX.add_trauma(0.1)
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "scale", Vector2(1.8, 1.8), 0.2)
	tween.tween_property(self, "modulate:a", 0.0, 0.2)
	tween.chain().tween_callback(queue_free)


func _draw() -> void:
	# тень
	draw_colored_polygon(_ellipse(Vector2.ZERO, 14, 5), Color(0, 0, 0, 0.35))
	var y := -18.0 - bob_height * (0.5 + 0.5 * sin(_t * 3.0))
	var points := PackedVector2Array()
	for i in 32:
		var t := TAU * i / 32.0
		var st := sin(t)
		points.append(Vector2(16.0 * st * st * st, -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))) * 0.8 + Vector2(0, y))
	draw_colored_polygon(points, color)
	points.append(points[0])
	draw_polyline(points, Color(1, 1, 1, 0.8 + 0.2 * sin(_t * 6.0)), 2.0, true)


func _ellipse(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		p.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return p
