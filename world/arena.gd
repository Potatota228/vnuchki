@tool
class_name Arena
extends Node2D
## Арена уровня: изометрический ромб, обнесённый забором, с калиткой посередине каждой стороны.
## Бабку забор и закрытые калитки держат; зомби (у них нет слоя world в маске) перелезают.
## Пол рисует отдельный узел (iso_grid) с тем же half_extent и tile_size.
## Калитки открываются только кодом: open_gate(i). За открытой калиткой — зона выхода.

signal exit_reached(gate_index: int)

@export var half_extent: int = 26: ## размер поля в клетках от центра до угла
	set(value):
		half_extent = value
		queue_redraw()
@export var tile_size: Vector2 = Vector2(64, 32):
	set(value):
		tile_size = value
		queue_redraw()
@export var gate_width: float = 200.0:
	set(value):
		gate_width = value
		queue_redraw()
@export var fence_color: Color = Color(0.33, 0.21, 0.12)
@export var plank_color: Color = Color(0.55, 0.38, 0.2)
@export var open_glow_color: Color = Color(1.0, 0.85, 0.3, 0.6)
@export var fence_thickness: float = 6.0
@export var post_spacing: float = 48.0

const WORLD_LAYER := 4
const GATE_COUNT := 4

var _gate_bodies: Array[StaticBody2D] = []
var _exits: Array[Area2D] = []
var _open: Array[bool] = [false, false, false, false]
var _open_anim: Array[float] = [0.0, 0.0, 0.0, 0.0]


func _ready() -> void:
	add_to_group("arena")
	if Engine.is_editor_hint():
		return
	_build_colliders()


# --- Геометрия ---------------------------------------------------------

func corners() -> PackedVector2Array:
	var h := float(half_extent)
	return PackedVector2Array([_iso(Vector2(-h, -h)), _iso(Vector2(h, -h)), _iso(Vector2(h, h)), _iso(Vector2(-h, h))])


## Центр калитки i (0 — верх-право, 1 — низ-право, 2 — низ-лево, 3 — верх-лево).
func gate_position(i: int) -> Vector2:
	var c := corners()
	return to_global((c[i] + c[(i + 1) % 4]) * 0.5)


## Направление внутрь поля от калитки i.
func gate_inward(i: int) -> Vector2:
	return (global_position - gate_position(i)).normalized()


func is_gate_open(i: int) -> bool:
	return _open[i]


## Случайная точка внутри поля. margin 0..1 — отступ от забора (доля размера).
func random_point_inside(margin: float = 0.15) -> Vector2:
	var c := corners()
	var w := c[1].x
	var h := c[2].y
	while true:
		var p := Vector2(randf_range(-w, w), randf_range(-h, h))
		if absf(p.x) / w + absf(p.y) / h <= 1.0 - margin:
			return to_global(p)
	return global_position


## Внутри ли поля точка (с отступом margin в пикселях от забора, примерно).
func contains(point: Vector2, margin_px: float = 0.0) -> bool:
	var c := corners()
	var p := to_local(point)
	var w := c[1].x - margin_px * 2.0
	var h := c[2].y - margin_px
	return absf(p.x) / w + absf(p.y) / h <= 1.0


# --- Калитки -------------------------------------------------------------

func open_gate(i: int) -> void:
	if _open[i]:
		return
	_open[i] = true
	_gate_bodies[i].get_child(0).set_deferred("disabled", true)
	_exits[i].set_deferred("monitoring", true)
	JuiceFX.add_trauma(0.35)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var changed := false
	for i in GATE_COUNT:
		if _open[i] and _open_anim[i] < 1.0:
			_open_anim[i] = minf(_open_anim[i] + delta / 0.5, 1.0)
			changed = true
	if changed or _open.has(true):
		queue_redraw() # открытая калитка мерцает


# --- Построение ---------------------------------------------------------

func _build_colliders() -> void:
	var c := corners()
	var fence := StaticBody2D.new()
	fence.name = "Fence"
	fence.collision_layer = WORLD_LAYER
	fence.collision_mask = 0
	add_child(fence)
	for i in GATE_COUNT:
		var a := c[i]
		var b := c[(i + 1) % 4]
		var mid := (a + b) * 0.5
		var dir := (b - a).normalized()
		var half := gate_width * 0.5
		_add_segment(fence, a, mid - dir * half)
		_add_segment(fence, mid + dir * half, b)
		# Сама калитка — отдельное тело, чтобы её можно было «открыть».
		var gate := StaticBody2D.new()
		gate.name = "Gate%d" % i
		gate.collision_layer = WORLD_LAYER
		gate.collision_mask = 0
		add_child(gate)
		_add_segment(gate, mid - dir * half, mid + dir * half)
		_gate_bodies.append(gate)
		# Зона выхода — чуть снаружи калитки.
		var exit := Area2D.new()
		exit.name = "Exit%d" % i
		exit.collision_layer = 0
		exit.collision_mask = 1 # бабка
		exit.monitoring = false
		exit.position = mid + (mid - Vector2.ZERO).normalized() * 70.0
		var shape := CircleShape2D.new()
		shape.radius = 60.0
		var cs := CollisionShape2D.new()
		cs.shape = shape
		exit.add_child(cs)
		add_child(exit)
		exit.body_entered.connect(_on_exit_body_entered.bind(i))
		_exits.append(exit)


func _add_segment(body: StaticBody2D, a: Vector2, b: Vector2) -> void:
	var shape := SegmentShape2D.new()
	shape.a = a
	shape.b = b
	var cs := CollisionShape2D.new()
	cs.shape = shape
	body.add_child(cs)


func _on_exit_body_entered(body: Node2D, i: int) -> void:
	if body.is_in_group("player"):
		exit_reached.emit(i)


func _iso(cell: Vector2) -> Vector2:
	return Vector2((cell.x - cell.y) * tile_size.x * 0.5, (cell.x + cell.y) * tile_size.y * 0.5)


# --- Отрисовка ----------------------------------------------------------

func _draw() -> void:
	var c := corners()
	var t := Time.get_ticks_msec() / 1000.0
	for i in GATE_COUNT:
		var a := c[i]
		var b := c[(i + 1) % 4]
		var mid := (a + b) * 0.5
		var dir := (b - a).normalized()
		var half := gate_width * 0.5
		var g1 := mid - dir * half
		var g2 := mid + dir * half
		draw_line(a, g1, fence_color, fence_thickness, true)
		draw_line(g2, b, fence_color, fence_thickness, true)
		_draw_posts(a, g1)
		_draw_posts(g2, b)
		# столбы калитки
		for p in [g1, g2]:
			draw_rect(Rect2(p - Vector2(7, 22), Vector2(14, 26)), fence_color.darkened(0.4))
		var anim := _open_anim[i] if i < _open_anim.size() else 0.0
		if anim < 1.0:
			var col := plank_color
			col.a = 1.0 - anim
			var boards := 6
			for k in boards:
				var p1 := g1.lerp(g2, (k + 0.1) / boards)
				var p2 := g1.lerp(g2, (k + 0.9) / boards)
				draw_line(p1 + Vector2(0, -6), p2 + Vector2(0, -6), col, 10.0 * (1.0 - anim) + 1.0, true)
			draw_line(g1 + Vector2(0, -14), g2 + Vector2(0, -14), col.darkened(0.3), 4.0, true)
		if i < _open.size() and _open[i]:
			var glow := open_glow_color
			glow.a *= 0.6 + 0.4 * sin(t * 5.0)
			draw_line(g1, g2, glow, 14.0, true)


func _draw_posts(a: Vector2, b: Vector2) -> void:
	var post_color := fence_color.darkened(0.35)
	var count := int(a.distance_to(b) / post_spacing)
	for k in count + 1:
		var p := a.lerp(b, float(k) / maxf(count, 1))
		draw_rect(Rect2(p - Vector2(4, 12), Vector2(8, 14)), post_color)
