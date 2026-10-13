class_name Zombie
extends CharacterBody2D
## Обычный зомби: идёт прямо на бабку, получает урон через hit().

signal died(zombie: Zombie)

@export_group("Здоровье")
@export var max_hp: int = 50
## Радиус «тела» для попадания дугой (не путать с коллизией).
@export var hit_radius: float = 10.0

@export_group("Движение")
@export var base_speed: float = 75.0
## Разброс скорости: 0.35 = каждый зомби получает от 65% до 135% base_speed.
@export_range(0.0, 0.9) var speed_variance: float = 0.35

@export_group("Реакция на удар")
@export var knockback_force: float = 260.0
@export var knockback_friction: float = 1400.0
@export var hit_tint: Color = Color(1.0, 0.45, 0.45)
@export var splatter_scene: PackedScene
@export var damage_number_scene: PackedScene

var hp: int
var speed: float
var target: Node2D

var _alive: bool = true
var _knockback: Vector2 = Vector2.ZERO
var _react_tween: Tween

@onready var _visual: Node2D = $Visual


func _ready() -> void:
	hp = max_hp
	speed = base_speed * randf_range(1.0 - speed_variance, 1.0 + speed_variance)
	target = get_tree().get_first_node_in_group("player") as Node2D


func is_alive() -> bool:
	return _alive


func _physics_process(delta: float) -> void:
	var desired := Vector2.ZERO
	if is_instance_valid(target):
		var to_target := target.global_position - global_position
		if to_target.length_squared() > 16.0:
			desired = to_target.normalized() * speed
	_knockback = _knockback.move_toward(Vector2.ZERO, knockback_friction * delta)
	velocity = desired + _knockback
	move_and_slide()


## Оттолкнуть без урона (например, когда бабку укусили).
func push(impulse: Vector2) -> void:
	if _alive:
		_knockback = impulse


## Нанести урон. Возвращает true, если зомби от этого удара умер.
func hit(damage: int, from_pos: Vector2) -> bool:
	if not _alive:
		return false
	hp -= damage
	var dir := (global_position - from_pos).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.from_angle(randf() * TAU)
	_spawn_damage_number(damage, hp <= 0)
	if hp <= 0:
		_die(dir)
		return true
	_knockback = dir * knockback_force
	_play_hit_react()
	return false


func _spawn_damage_number(amount: int, killed: bool) -> void:
	if damage_number_scene == null:
		return
	var number := damage_number_scene.instantiate() as DamageNumber
	get_parent().add_child(number)
	number.global_position = global_position + Vector2(0.0, -48.0)
	number.show_damage(amount, Streak.level, killed)


func _play_hit_react() -> void:
	if _react_tween:
		_react_tween.kill()
	_visual.scale = Vector2(1.35, 0.7)
	_visual.modulate = hit_tint
	_react_tween = create_tween().set_parallel()
	_react_tween.tween_property(_visual, "scale", Vector2.ONE, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_react_tween.tween_property(_visual, "modulate", Color.WHITE, 0.18)


func _die(dir: Vector2) -> void:
	_alive = false
	remove_from_group("zombies")
	Streak.add_kill()
	collision_layer = 0
	collision_mask = 0
	if splatter_scene:
		var splatter := splatter_scene.instantiate() as Splatter
		get_parent().add_child(splatter)
		splatter.global_position = global_position + Vector2(0, -16)
		splatter.burst(dir)
	died.emit(self)
	queue_free()
