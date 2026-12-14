class_name EndScreen
extends CanvasLayer
## Экран концовки (заглушка): затемнение, заголовок, подзаголовок, «Ещё раз».
## Плохую концовку показывает сам (слушает смерть бабки), остальные — через show_screen().

@export var death_delay: float = 1.2 ## сколько секунд смотрим, как толпа доедает бабку
@export var fade_time: float = 0.6

var _shown: bool = false

@onready var _root: Control = $Root
@onready var _title: Label = $Root/Center/VBox/Title
@onready var _subtitle: Label = $Root/Center/VBox/Subtitle
@onready var _retry: Button = $Root/Center/VBox/Retry


func _ready() -> void:
	_root.visible = false
	_retry.pressed.connect(_on_retry)
	var grandma := get_tree().get_first_node_in_group("player") as Grandma
	if grandma:
		grandma.died.connect(_on_grandma_died)


func show_screen(title: String, subtitle: String, delay: float = 0.0) -> void:
	if _shown:
		return
	_shown = true
	if delay > 0.0:
		await get_tree().create_timer(delay, true, false, true).timeout
	_title.text = title
	_subtitle.text = subtitle
	_root.modulate.a = 0.0
	_root.visible = true
	var tween := create_tween()
	tween.set_ignore_time_scale(true)
	tween.tween_property(_root, "modulate:a", 1.0, fade_time)
	_retry.grab_focus()


func _on_grandma_died() -> void:
	_retry.text = "Начать уровень заново"
	show_screen("Бабка не дошла", "Плохая концовка", death_delay)


func _on_retry() -> void:
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()
