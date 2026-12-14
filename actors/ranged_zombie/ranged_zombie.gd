extends Zombie

const SHOT_SCENE := preload("res://actors/ranged_zombie/zombie_shot.tscn")
const CHARGE_OFFSET := Vector2(0, -51)

@export var retreat_distance: float = 190.0
@export var hold_distance: float = 245.0
@export var shoot_distance: float = 320.0
@export var windup_time: float = 0.55
@export var shot_cooldown: float = 2.2

var _windup_left: float = 0.0
var _shot_left: float = 0.0
var _retreating: bool = false
var _sidestep_sign: float = 1.0
var _arena: Arena


func _ready() -> void:
	super._ready()
	_arena = get_tree().get_first_node_in_group("arena") as Arena
	_shot_left = randf_range(0.1, shot_cooldown)
	_sidestep_sign = -1.0 if randf() < 0.5 else 1.0


func can_bite() -> bool:
	return false


func _chase_velocity(delta: float) -> Vector2:
	var grandma := target as Grandma
	var to_target := target.global_position - global_position
	var toward := to_target.normalized()
	_shot_left = maxf(_shot_left - delta, 0.0)
	if _arena != null and not _arena.contains(global_position, 16.0):
		_cancel_lunge()
		var entry := target.global_position
		if not _arena.contains(entry, 32.0):
			entry = _arena.global_position
		return global_position.direction_to(entry) * speed
	if is_lured():
		_cancel_lunge()
		return _lure_velocity()
	_lure = null
	if grandma == null or grandma.is_dead() or grandma.is_busy():
		_cancel_lunge()
		return Vector2.ZERO

	var distance := to_target.length()
	if _windup_left > 0.0:
		_windup_left -= delta
		if _windup_left <= 0.0:
			_shoot(toward)
		queue_redraw()
		return Vector2.ZERO

	_retreating = distance < (hold_distance if _retreating else retreat_distance)
	if _retreating:
		var away := _retreat_direction(-toward)
		if away != Vector2.ZERO:
			return away * speed
	if distance > shoot_distance:
		return toward * speed
	if _shot_left <= 0.0 and get_viewport_rect().has_point(
			get_global_transform_with_canvas() * CHARGE_OFFSET):
		_windup_left = windup_time
		Sfx.play_zombie_alert(global_position)
		queue_redraw()
	return Vector2.ZERO


func _retreat_direction(away: Vector2) -> Vector2:
	for angle: float in [0.0, 40.0, -40.0, 78.0, -78.0]:
		var direction := away.rotated(deg_to_rad(angle * _sidestep_sign))
		if _arena == null or _arena.contains(global_position + direction * 38.0, 16.0):
			return direction
	return Vector2.ZERO


func _shoot(direction: Vector2) -> void:
	_shot_left = shot_cooldown * randf_range(0.85, 1.15)
	if direction == Vector2.ZERO:
		return
	var shot := SHOT_SCENE.instantiate()
	get_parent().add_child(shot)
	shot.launch(global_position, direction)
	Sfx.play_zombie_attack(global_position)


## Удар, толчок и приманка прерывают подготовку выстрела.
func _cancel_lunge() -> void:
	super._cancel_lunge()
	if _windup_left > 0.0:
		_windup_left = 0.0
		_shot_left = shot_cooldown
		queue_redraw()


func _draw() -> void:
	if _windup_left > 0.0:
		var charge := 1.0 - _windup_left / windup_time
		draw_circle(CHARGE_OFFSET, 8.0 + charge * 6.0, Color(0.16, 0.55, 0.03, 0.35), true, -1.0, true)
		draw_circle(CHARGE_OFFSET, 4.0 + charge * 4.0, Color(0.72, 1.0, 0.22), true, -1.0, true)
