@tool
class_name Road
extends Node2D
## Дорога уровня. Её форма — дочерний Line2D «Centerline»: двигай его точки в редакторе,
## дорога и заборы по краям перестроятся сами. Бабка через заборы не пройдёт,
## зомби — перелезают (у них в маске нет слоя world).
## Отдаёт API для калиток и спавнера: get_offset / sample / get_direction / get_normal.

@export var width: float = 300.0:
	set(value):
		width = value
		_dirty = true
@export var road_color: Color = Color(0.42, 0.38, 0.3):
	set(value):
		road_color = value
		queue_redraw()
@export var fence_color: Color = Color(0.33, 0.21, 0.12):
	set(value):
		fence_color = value
		queue_redraw()
@export var fence_thickness: float = 6.0
@export var post_spacing: float = 48.0
## Закрыть дорогу забором поперёк в самом начале (за спиной у бабки на старте).
@export var close_start: bool = true
## Закрыть дорогу забором в конце (обычно не нужно — там дом).
@export var close_end: bool = false

const FENCE_LAYER := 4 ## слой physics «world»

var curve := Curve2D.new()
var _points := PackedVector2Array()
var _left := PackedVector2Array()
var _right := PackedVector2Array()
var _dirty: bool = true


func _ready() -> void:
	add_to_group("road")
	_rebuild()
	var line := _centerline()
	if line and not Engine.is_editor_hint():
		line.visible = false
		_build_colliders()


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		set_process(false)
		return
	# В редакторе следим, не подвинули ли точки линии.
	var line := _centerline()
	if line and (_dirty or _transformed_points(line) != _points):
		_rebuild()


# --- API ----------------------------------------------------------------

func get_length() -> float:
	return curve.get_baked_length()


## Насколько далеко по дороге (в пикселях от начала) находится точка.
func get_offset(global_pos: Vector2) -> float:
	return curve.get_closest_offset(to_local(global_pos))


## Точка на центре дороги на расстоянии offset от начала (в глобальных координатах).
func sample(offset: float) -> Vector2:
	return to_global(curve.sample_baked(clampf(offset, 0.0, get_length())))


## Направление дороги «вперёд» в точке offset.
func get_direction(offset: float) -> Vector2:
	var a := sample(offset - 8.0)
	var b := sample(offset + 8.0)
	var dir := b - a
	return dir.normalized() if dir.length_squared() > 0.0001 else Vector2.RIGHT


## Нормаль к дороге (поперёк, влево от направления движения).
func get_normal(offset: float) -> Vector2:
	var dir := get_direction(offset)
	return Vector2(-dir.y, dir.x)


# --- Построение ---------------------------------------------------------

func _centerline() -> Line2D:
	return get_node_or_null("Centerline") as Line2D


func _transformed_points(line: Line2D) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in line.points:
		result.append(line.transform * p)
	return result


func _rebuild() -> void:
	_dirty = false
	var line := _centerline()
	if line == null or line.points.size() < 2:
		return
	_points = _transformed_points(line)
	curve.clear_points()
	for p in _points:
		curve.add_point(p)
	_left.clear()
	_right.clear()
	var n := _points.size()
	for i in n:
		var dir_prev := (_points[i] - _points[i - 1]).normalized() if i > 0 else (_points[1] - _points[0]).normalized()
		var dir_next := (_points[i + 1] - _points[i]).normalized() if i < n - 1 else dir_prev
		var tangent := (dir_prev + dir_next).normalized()
		if tangent == Vector2.ZERO:
			tangent = dir_next
		var normal := Vector2(-tangent.y, tangent.x)
		var seg_normal := Vector2(-dir_next.y, dir_next.x)
		var miter := (width * 0.5) / maxf(normal.dot(seg_normal), 0.35)
		_left.append(_points[i] + normal * miter)
		_right.append(_points[i] - normal * miter)
	queue_redraw()


func _build_colliders() -> void:
	var body := StaticBody2D.new()
	body.name = "Fences"
	body.collision_layer = FENCE_LAYER
	body.collision_mask = 0
	add_child(body)
	for side in [_left, _right]:
		for i in side.size() - 1:
			_add_segment(body, side[i], side[i + 1])
	if close_start:
		_add_segment(body, _left[0], _right[0])
	if close_end:
		_add_segment(body, _left[-1], _right[-1])


func _add_segment(body: StaticBody2D, a: Vector2, b: Vector2) -> void:
	var shape := SegmentShape2D.new()
	shape.a = a
	shape.b = b
	var collision := CollisionShape2D.new()
	collision.shape = shape
	body.add_child(collision)


func _draw() -> void:
	if _left.size() < 2:
		return
	var polygon := PackedVector2Array(_left)
	var right_reversed := PackedVector2Array(_right)
	right_reversed.reverse()
	polygon.append_array(right_reversed)
	draw_colored_polygon(polygon, road_color)
	for side in [_left, _right]:
		draw_polyline(side, fence_color, fence_thickness, true)
		_draw_posts(side)
	if close_start:
		draw_line(_left[0], _right[0], fence_color, fence_thickness, true)
		_draw_posts(PackedVector2Array([_left[0], _right[0]]))
	if close_end:
		draw_line(_left[-1], _right[-1], fence_color, fence_thickness, true)


func _draw_posts(line: PackedVector2Array) -> void:
	var post_color := fence_color.darkened(0.35)
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var length := a.distance_to(b)
		var count := int(length / post_spacing)
		for k in count + 1:
			var p := a.lerp(b, float(k) / maxf(count, 1))
			draw_rect(Rect2(p - Vector2(4, 10), Vector2(8, 12)), post_color)
