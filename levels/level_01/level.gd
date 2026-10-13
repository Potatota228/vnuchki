extends Node2D
## Уровень 1: дорога к дому, 6 калиток, бродячие группки, дом в конце.
## Отладка (только в debug-сборке): [T] — к следующей закрытой калитке,
## [H] — вылечить, [K] — убить всех зомби в кадре.

@export var debug_keys: bool = true

var _gates: Array[Gate] = []
var _ended: bool = false

@onready var _grandma: Grandma = $Entities/Grandma
@onready var _road: Road = $Road
@onready var _house: Area2D = $House
@onready var _gate_label: Label = $LevelHUD/GateLabel
@onready var _debug_label: Label = $LevelHUD/DebugLabel
@onready var _end_screen: EndScreen = $EndScreen


func _ready() -> void:
	Streak.reset()
	for node in get_tree().get_nodes_in_group("gates"):
		_gates.append(node as Gate)
	_gates.sort_custom(func(a: Gate, b: Gate) -> bool: return a.road_offset < b.road_offset)
	for gate in _gates:
		gate.opened.connect(_on_gate_opened)
	_house.body_entered.connect(_on_house_body_entered)
	_debug_label.visible = debug_keys and OS.is_debug_build()
	_update_hud()


func _process(_delta: float) -> void:
	if _debug_label.visible:
		_debug_label.text = "FPS %d · зомби %d    [T] к калитке  [H] лечить  [K] убить в кадре" % [
			Engine.get_frames_per_second(), get_tree().get_node_count_in_group("zombies")]


func _opened_count() -> int:
	var n := 0
	for gate in _gates:
		if gate.is_open():
			n += 1
	return n


func _update_hud() -> void:
	_gate_label.text = "Калитки: %d / %d" % [_opened_count(), _gates.size()]


func _on_gate_opened(_gate: Gate) -> void:
	_update_hud()
	_gate_label.pivot_offset = _gate_label.size * 0.5
	_gate_label.scale = Vector2.ONE * 1.4
	var tween := _gate_label.create_tween()
	tween.tween_property(_gate_label, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_house_body_entered(body: Node2D) -> void:
	if body != _grandma or _ended or _grandma.is_dead():
		return
	_ended = true
	_grandma.set_busy(true)
	_end_screen.show_screen("Бабка дома!", "Хорошая концовка (заглушка: босс будет на этапе 6)")


func _next_locked_gate() -> Gate:
	for gate in _gates:
		if not gate.is_open():
			return gate
	return null


func _unhandled_input(event: InputEvent) -> void:
	if not _debug_label.visible:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_T:
			var gate := _next_locked_gate()
			var target_offset := gate.road_offset - 140.0 if gate else _road.get_length() - 200.0
			_grandma.global_position = _road.sample(target_offset)
		KEY_H:
			_grandma.heal(_grandma.max_hp)
		KEY_K:
			var camera := get_viewport().get_camera_2d()
			var size := get_viewport().get_visible_rect().size / camera.zoom
			var rect := Rect2(camera.get_screen_center_position() - size * 0.5, size)
			for node in get_tree().get_nodes_in_group("zombies"):
				var zombie := node as Zombie
				if zombie and rect.has_point(zombie.global_position):
					zombie.hit(99999, _grandma.global_position)
