extends Area2D
## Подбор клюки при касании ногами. Внешний вид — временные линии без ассетов.

signal collected

@export var grants_cabbage_pie: bool = false

var _taken: bool = false

@onready var _label: Label = $LabelLayer/Label


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if grants_cabbage_pie:
		_label.text = "Клюка + капустный пирог"
		_label.offset_left = -130.0
		_label.offset_right = 130.0
	_update_label_position()


func _process(_delta: float) -> void:
	_update_label_position()


func _update_label_position() -> void:
	var label_width := 260.0 if grants_cabbage_pie else 90.0
	_label.position = get_global_transform_with_canvas().origin + Vector2(-label_width * 0.5, -53.0)


func _on_body_entered(body: Node2D) -> void:
	collect(body as Grandma)


func collect(grandma: Grandma) -> void:
	if _taken or grandma == null or grandma.is_dead() or grandma.has_cane:
		return
	_taken = true
	hide()
	if grants_cabbage_pie:
		grandma.has_cabbage_pie = true
	grandma.equip_cane()
	collected.emit()
	queue_free()
