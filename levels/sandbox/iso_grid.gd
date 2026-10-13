@tool
extends Node2D
## Заглушка пола: земля-ромб, изометрическая сетка и цветные пятна
## (слизь, трава, ржавчина, цветочки) — чтобы было видно цветокоррекцию стрика.
## Потом заменим на TileMapLayer.

@export var tile_size: Vector2 = Vector2(64, 32):
	set(value):
		tile_size = value
		queue_redraw()
@export var half_extent: int = 30:
	set(value):
		half_extent = value
		queue_redraw()
@export var ground_color: Color = Color(0.36, 0.34, 0.27):
	set(value):
		ground_color = value
		queue_redraw()
@export var line_color: Color = Color(0, 0, 0, 0.12):
	set(value):
		line_color = value
		queue_redraw()

@export_group("Пятна")
@export var decor_count: int = 260:
	set(value):
		decor_count = value
		queue_redraw()
@export var decor_seed: int = 7:
	set(value):
		decor_seed = value
		queue_redraw()
## Палитра пятен: [цвет, мин. радиус, макс. радиус]. Вес = сколько раз повторяется в списке.
var _decor_kinds: Array = [
	[Color(0.45, 0.7, 0.18), 18.0, 46.0],   # слизь
	[Color(0.45, 0.7, 0.18), 18.0, 46.0],
	[Color(0.33, 0.52, 0.22), 24.0, 60.0],  # трава
	[Color(0.33, 0.52, 0.22), 24.0, 60.0],
	[Color(0.33, 0.52, 0.22), 24.0, 60.0],
	[Color(0.5, 0.22, 0.16), 14.0, 34.0],   # ржавчина/кровь
	[Color(0.55, 0.45, 0.3), 30.0, 70.0],   # песок
	[Color(0.85, 0.4, 0.6), 3.0, 6.0],      # цветочки
	[Color(0.9, 0.8, 0.3), 3.0, 6.0],
	[Color(0.4, 0.55, 0.9), 3.0, 6.0],
]


func _draw() -> void:
	var c := float(half_extent)
	draw_colored_polygon(PackedVector2Array([
		_iso(Vector2(-c, -c)), _iso(Vector2(c, -c)), _iso(Vector2(c, c)), _iso(Vector2(-c, c)),
	]), ground_color)

	var rng := RandomNumberGenerator.new()
	rng.seed = decor_seed
	for i in decor_count:
		var kind: Array = _decor_kinds[rng.randi() % _decor_kinds.size()]
		var cell := Vector2(rng.randf_range(-c, c), rng.randf_range(-c, c))
		var radius := rng.randf_range(kind[1], kind[2])
		_draw_blob(_iso(cell), radius, kind[0], rng)

	for i in range(-half_extent, half_extent + 1):
		draw_line(_iso(Vector2(i, -half_extent)), _iso(Vector2(i, half_extent)), line_color)
		draw_line(_iso(Vector2(-half_extent, i)), _iso(Vector2(half_extent, i)), line_color)


## Неровное пятно, сплюснутое по вертикали под изометрию.
func _draw_blob(center: Vector2, radius: float, color: Color, rng: RandomNumberGenerator) -> void:
	var points := PackedVector2Array()
	var steps := 12
	for s in steps:
		var a := TAU * s / steps
		var r := radius * rng.randf_range(0.7, 1.15)
		points.append(center + Vector2(cos(a) * r, sin(a) * r * 0.5))
	draw_colored_polygon(points, color)


func _iso(cell: Vector2) -> Vector2:
	return Vector2((cell.x - cell.y) * tile_size.x * 0.5, (cell.x + cell.y) * tile_size.y * 0.5)
