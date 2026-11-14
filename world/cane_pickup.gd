extends Area2D
## Подбор клюки при касании ногами. Внешний вид — временные линии без ассетов.

signal collected

@export var grants_meat_pie: bool = false

var _taken: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if grants_meat_pie:
		$Label.text = "Клюка + мясной пирог"
		$Label.offset_left = -130.0
		$Label.offset_right = 130.0


func _on_body_entered(body: Node2D) -> void:
	var grandma := body as Grandma
	if _taken or grandma == null or grandma.is_dead() or grandma.has_cane:
		return
	_taken = true
	hide()
	if grants_meat_pie:
		grandma.has_meat_pie = true
	grandma.equip_cane()
	collected.emit()
	queue_free()
