@tool
extends Node2D
## Заглушка пола: изометрическая ромбовая сетка. Потом заменим на TileMapLayer.

@export var tile_size: Vector2 = Vector2(64, 32):
	set(value):
		tile_size = value
		queue_redraw()
@export var half_extent: int = 30:
	set(value):
		half_extent = value
		queue_redraw()
@export var line_color: Color = Color(1, 1, 1, 0.07):
	set(value):
		line_color = value
		queue_redraw()


func _draw() -> void:
	for i in range(-half_extent, half_extent + 1):
		draw_line(_iso(Vector2(i, -half_extent)), _iso(Vector2(i, half_extent)), line_color)
		draw_line(_iso(Vector2(-half_extent, i)), _iso(Vector2(half_extent, i)), line_color)


func _iso(cell: Vector2) -> Vector2:
	return Vector2((cell.x - cell.y) * tile_size.x * 0.5, (cell.x + cell.y) * tile_size.y * 0.5)
