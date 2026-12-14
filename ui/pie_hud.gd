extends CanvasLayer
## Два слота пирожков внизу слева: мясной и капустный.
## Перезарядка — тёмный сектор, сползающий по часовой; готов — вспыхивает.

@export var slot_radius: float = 22.0
@export var meat_color: Color = Color(0.82, 0.5, 0.25)
@export var cabbage_color: Color = Color(0.55, 0.75, 0.3)

var _grandma: Grandma
var _was_ready := {&"meat": true, &"cabbage": true}
var _flash := {&"meat": 0.0, &"cabbage": 0.0}
var _ready_pulse_time := 0.0

@onready var _canvas: Control = $Slots


func _ready() -> void:
	_grandma = get_tree().get_first_node_in_group("player") as Grandma
	_canvas.draw.connect(_draw_slots)


func _process(delta: float) -> void:
	_ready_pulse_time += delta
	if _grandma == null:
		return
	for kind in [&"meat", &"cabbage"]:
		var is_ready := _grandma.get_pie_cooldown_ratio(kind) <= 0.0
		if is_ready and not _was_ready[kind]:
			_flash[kind] = 1.0
		_was_ready[kind] = is_ready
		_flash[kind] = maxf(_flash[kind] - delta * 3.0, 0.0)
	_canvas.queue_redraw()


func _draw_slots() -> void:
	if _grandma == null:
		return
	var pad := _grandma.is_using_gamepad()
	_draw_slot(Vector2(slot_radius + 4, slot_radius + 4), &"meat", meat_color, "LB" if pad else "Q")
	_draw_slot(Vector2(slot_radius * 3 + 16, slot_radius + 4), &"cabbage", cabbage_color, "RB" if pad else "E")
	if _grandma.has_needles:
		var pos := Vector2(slot_radius * 5 + 28, slot_radius + 4)
		_canvas.draw_line(pos + Vector2(-12, 12), pos + Vector2(12, -12), Color(0.8, 0.92, 1), 3.0, true)
		_canvas.draw_line(pos + Vector2(12, 12), pos + Vector2(-12, -12), Color(0.8, 0.92, 1), 3.0, true)
		_canvas.draw_string_outline(ThemeDB.fallback_font, pos + Vector2(-20, slot_radius + 18), "ПКМ", HORIZONTAL_ALIGNMENT_CENTER, 40, 14, 4, Color.BLACK)
		_canvas.draw_string(ThemeDB.fallback_font, pos + Vector2(-20, slot_radius + 18), "ПКМ", HORIZONTAL_ALIGNMENT_CENTER, 40, 14, Color.WHITE)


func _draw_slot(c: Vector2, kind: StringName, color: Color, key: String) -> void:
	if not _grandma.has_pie(kind):
		return
	var ratio := _grandma.get_pie_cooldown_ratio(kind)
	var is_ready := ratio <= 0.0
	var pulse := (sin(_ready_pulse_time * TAU / 1.35) + 1.0) * 0.5
	var flash: float = _flash[kind]
	if is_ready:
		var halo_alpha := 0.12 + pulse * 0.18
		_canvas.draw_circle(c, slot_radius + 9.0 + pulse * 2.0, Color(color.r, color.g, color.b, halo_alpha))
	_canvas.draw_circle(c, slot_radius + 3.0 + flash * 6.0, Color(0, 0, 0, 0.6))
	_canvas.draw_circle(c, slot_radius, color if ratio <= 0.0 else color.darkened(0.55))
	# Пирожок-иконка.
	_canvas.draw_circle(c + Vector2(0, 2), slot_radius * 0.5, color.lightened(0.25) if ratio <= 0.0 else color.darkened(0.3))
	if ratio > 0.995:
		_canvas.draw_circle(c, slot_radius, Color(0, 0, 0, 0.55))
	elif ratio > 0.0:
		var pts := PackedVector2Array([c])
		var steps := 32
		for i in steps + 1:
			var a := -PI / 2.0 + TAU * (1.0 - ratio) + TAU * ratio * i / steps
			pts.append(c + Vector2.from_angle(a) * slot_radius)
		_canvas.draw_colored_polygon(pts, Color(0, 0, 0, 0.55))
	if ratio > 0.0:
		var secs := ceili(_grandma.get_pie_cooldown_left(kind))
		_canvas.draw_string(ThemeDB.fallback_font, c + Vector2(-12, 7), str(secs), HORIZONTAL_ALIGNMENT_CENTER, 24, 18, Color.WHITE)
	if flash > 0.0:
		_canvas.draw_arc(c, slot_radius + 4.0, 0, TAU, 32, Color(1, 1, 0.8, flash), 3.0)
	if is_ready:
		_canvas.draw_arc(c, slot_radius + 5.0 + pulse, 0, TAU, 40, Color(1.0, 0.96, 0.72, 0.55 + pulse * 0.45), 2.0 + pulse, true)
		var key_rect := Rect2(c + Vector2(-16, slot_radius + 6), Vector2(32, 18))
		_canvas.draw_rect(key_rect, Color(1.0, 0.88, 0.38, 0.78 + pulse * 0.22))
		_canvas.draw_rect(key_rect, Color(0.08, 0.07, 0.04, 0.95), false, 1.5)
	_canvas.draw_string_outline(ThemeDB.fallback_font, c + Vector2(-16, slot_radius + 18), key, HORIZONTAL_ALIGNMENT_CENTER, 32, 14, 4, Color.BLACK)
	_canvas.draw_string(ThemeDB.fallback_font, c + Vector2(-16, slot_radius + 18), key, HORIZONTAL_ALIGNMENT_CENTER, 32, 14, Color.WHITE)
