extends CanvasLayer
## Сердечки HP бабки. Слушает Grandma.hp_changed.

@export var lost_pop_scale: float = 1.6

var _hearts: Array[HeartIcon] = []
var _last_hp: int = 0

@onready var _box: HBoxContainer = $Hearts


func _ready() -> void:
	var grandma := get_tree().get_first_node_in_group("player") as Grandma
	if grandma == null:
		return
	for i in grandma.max_hp:
		var heart := HeartIcon.new()
		_box.add_child(heart)
		_hearts.append(heart)
	_last_hp = grandma.hp
	_refresh(grandma.hp)
	grandma.hp_changed.connect(_on_hp_changed)


func _on_hp_changed(hp: int, _max_hp: int) -> void:
	# Потерянные сердечки «лопаются».
	for i in range(hp, mini(_last_hp, _hearts.size())):
		var heart := _hearts[i]
		heart.scale = Vector2.ONE * lost_pop_scale
		var tween := heart.create_tween()
		tween.tween_property(heart, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_last_hp = hp
	_refresh(hp)


func _refresh(hp: int) -> void:
	for i in _hearts.size():
		_hearts[i].filled = i < hp
