extends Area2D
## Открывает бросок мясного пирога при касании ногами.

signal collected

var _taken: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	var grandma := body as Grandma
	if _taken or grandma == null or grandma.is_dead() or grandma.has_meat_pie:
		return
	_taken = true
	hide()
	grandma.has_meat_pie = true
	collected.emit()
	queue_free()
