class_name Zombie
extends CharacterBody2D
## Обычный зомби: идёт прямо на бабку, получает урон через hit().
## Может быть «бродягой»: шатается рядом с местом появления, пока не заметит бабку,
## и тогда поднимает всю свою группу.

signal died(zombie: Zombie)

@export_group("Здоровье")
@export var max_hp: int = 50
## Радиус «тела» для попадания дугой (не путать с коллизией).
@export var hit_radius: float = 10.0

@export_group("Движение")
@export var base_speed: float = 75.0
## Разброс скорости: 0.35 = каждый зомби получает от 65% до 135% base_speed.
@export_range(0.0, 0.9) var speed_variance: float = 0.35

@export_group("Бродяга")
## С какого расстояния бродяга замечает бабку.
@export var aggro_radius: float = 250.0
@export var wander_speed_mult: float = 0.35
@export var wander_turn_min: float = 1.2
@export var wander_turn_max: float = 3.0
## Дальше этого от точки появления бродяга не уходит.
@export var wander_leash: float = 160.0

@export_group("Реакция на удар")
@export var knockback_force: float = 260.0
@export var knockback_friction: float = 1400.0
@export var hit_tint: Color = Color(1.0, 0.45, 0.45)
@export var splatter_scene: PackedScene
@export var damage_number_scene: PackedScene

var hp: int
var speed: float
var target: Node2D

enum Mode { CHASE, WANDER }

var mode: Mode = Mode.CHASE
var _pack: Array = []
var _home: Vector2
var _wander_dir: Vector2 = Vector2.ZERO
var _wander_timer: float = 0.0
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


## Сделать зомби бродягой. pack — общий массив всей группы (поднимаются вместе).
func start_wandering(pack: Array) -> void:
	mode = Mode.WANDER
	_pack = pack
	_home = global_position
	_wander_timer = 0.0


## Заметил бабку (или его ударили): бежит сам и поднимает всю группу.
func alert() -> void:
	if mode != Mode.WANDER:
		return
	mode = Mode.CHASE
	for other in _pack:
		if is_instance_valid(other) and other != self:
			(other as Zombie).alert()


func _wander_velocity(delta: float) -> Vector2:
	if is_instance_valid(target) and global_position.distance_squared_to(target.global_position) <= aggro_radius * aggro_radius:
		alert()
		return Vector2.ZERO
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_wander_timer = randf_range(wander_turn_min, wander_turn_max)
		if global_position.distance_to(_home) > wander_leash:
			_wander_dir = (_home - global_position).normalized()
		elif randf() < 0.3:
			_wander_dir = Vector2.ZERO # постоять
		else:
			_wander_dir = Vector2.from_angle(randf() * TAU)
	return _wander_dir * speed * wander_speed_mult


func _physics_process(delta: float) -> void:
	var desired := Vector2.ZERO
	if mode == Mode.WANDER:
		desired = _wander_velocity(delta)
	elif is_instance_valid(target):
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
	alert()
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
