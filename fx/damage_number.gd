class_name DamageNumber
extends Node2D
## Всплывающая цифра урона. Чем выше уровень стрика, тем крупнее и краснее.

@export var rise_min: float = 30.0
@export var rise_max: float = 65.0
@export var drift: float = 40.0 ## случайный снос вбок
## Случайный сдвиг точки появления, чтобы цифры в толпе не слипались.
@export var spawn_scatter: Vector2 = Vector2(22.0, 14.0)
@export var lifetime: float = 0.6
@export var base_font_size: int = 16
@export var font_size_per_level: int = 4
@export var kill_font_bonus: int = 6 ## добивающий удар крупнее
@export var pop_scale: float = 1.7
## Цвет по уровню стрика (0..5). Без красного: красный = урон по бабке.
@export var level_colors: Array[Color] = [
	Color(1, 1, 1),
	Color(1, 0.97, 0.7),
	Color(1, 0.92, 0.45),
	Color(1, 0.82, 0.25),
	Color(1, 0.68, 0.15),
	Color(1, 0.55, 0.05),
]

@onready var _label: Label = $Label


func show_damage(amount: int, streak_level: int, killed: bool) -> void:
	_label.text = str(amount)
	var font_size := base_font_size + font_size_per_level * streak_level
	if killed:
		font_size += kill_font_bonus
	_label.add_theme_font_size_override("font_size", font_size)
	_label.add_theme_color_override("font_color", level_colors[clampi(streak_level, 0, level_colors.size() - 1)])

	position += Vector2(randf_range(-spawn_scatter.x, spawn_scatter.x), randf_range(-spawn_scatter.y, spawn_scatter.y))
	scale = Vector2.ONE * pop_scale
	var target := position + Vector2(randf_range(-drift, drift), -randf_range(rise_min, rise_max))
	var tween := create_tween()
	tween.set_parallel()
	tween.tween_property(self, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "position", target, lifetime).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 0.0, lifetime * 0.4).set_delay(lifetime * 0.6)
	tween.chain().tween_callback(queue_free)
