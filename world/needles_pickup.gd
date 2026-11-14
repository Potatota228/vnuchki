extends Area2D
## Стартовый комплект второго уровня: спицы и капустный пирог.

signal collected

var _taken: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	var grandma := body as Grandma
	if _taken or grandma == null or grandma.is_dead():
		return
	_taken = true
	grandma.has_needles = true
	grandma.has_cabbage_pie = true
	hide()
	collected.emit()
	queue_free()
