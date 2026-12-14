class_name Zombie
extends CharacterBody2D
## Обычный зомби: преследует бабку, получает урон через hit().
## Может быть «бродягой»: шатается рядом с местом появления, пока не заметит бабку,
## и тогда поднимает всю свою группу.
##
## Поведения преследования (каждое включается отдельно, чтобы толпа не шла клином):
##  бегуны · шатание и спотыкания · перехват · расталкивание · окружение · рывок с замахом.

signal died(zombie: Zombie)
## Получил урон и выжил (для анимаций/спрайтов).
signal damaged(amount: int)
## Бродяга заметил бабку.
signal alerted

@export_group("Здоровье")
@export var max_hp: int = 50
## Радиус «тела» для попадания дугой (не путать с коллизией).
@export var hit_radius: float = 10.0

@export_group("Движение")
@export var base_speed: float = 75.0
## Разброс скорости: 0.35 = каждый зомби получает от 65% до 135% base_speed.
@export_range(0.0, 0.9) var speed_variance: float = 0.35

@export_group("Бегуны")
@export var runners_enabled: bool = true
@export_range(0.0, 1.0) var runner_chance: float = 0.2
@export var runner_speed_mult: float = 1.6
@export var runner_color: Color = Color(0.55, 0.42, 0.3) ## чтобы бегуна было видно

@export_group("Шатание")
@export var sway_enabled: bool = true
@export var sway_angle_deg: float = 28.0 ## насколько сильно раскачивает влево-вправо
@export var sway_frequency: float = 1.6 ## раскачиваний в секунду
@export var stumble_chance_per_sec: float = 0.12
@export var stumble_time_min: float = 0.2
@export var stumble_time_max: float = 0.5

@export_group("Перехват")
@export var intercept_enabled: bool = true
## Доля зомби, которые бегут наперерез, а не в бабку.
@export_range(0.0, 1.0) var intercept_chance: float = 0.35
## Максимум, на сколько секунд вперёд они предугадывают, где будет бабка.
@export var intercept_max_lead: float = 1.0

@export_group("Расталкивание")
@export var separation_enabled: bool = true
@export var separation_radius: float = 28.0
@export var separation_strength: float = 0.9
## Пересчитывать соседей раз в N кадров (разные зомби — в разные кадры). Экономит CPU на больших толпах.
@export_range(1, 6) var separation_every_frames: int = 3

@export_group("Окружение")
@export var surround_enabled: bool = false
## Пока зомби дальше этого — заходит со «своей» стороны, ближе — идёт прямо.
@export var surround_close_radius: float = 140.0
@export var surround_ring_radius: float = 170.0

@export_group("Рывок с замахом")
@export var lunge_enabled: bool = false
@export var lunge_trigger_distance: float = 80.0
@export var lunge_windup: float = 0.35 ## замах: стоит и трясётся — время среагировать
@export var lunge_speed: float = 420.0
@export var lunge_time: float = 0.18
@export var lunge_recover: float = 0.45
@export var lunge_cooldown: float = 1.4

@export_group("Бродяга")
## С какого расстояния бродяга замечает бабку.
@export var aggro_radius: float = 250.0
@export var wander_speed_mult: float = 0.35
@export var wander_turn_min: float = 1.2
@export var wander_turn_max: float = 3.0
## Дальше этого от точки появления бродяга не уходит.
@export var wander_leash: float = 160.0

@export_group("Приманка (пирожок с мясом)")
## Как плотно толпятся вокруг пирожка: каждый встаёт в свою точку на таком расстоянии.
@export var lure_crowd_min: float = 14.0
@export var lure_crowd_max: float = 46.0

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

var is_runner: bool = false
var _interceptor: bool = false
var _sway_phase: float = 0.0
var _time: float = 0.0
var _stumble_left: float = 0.0
var _surround_angle: float = 0.0

enum Lunge { NONE, WINDUP, LUNGE, RECOVER }
var _lunge_state: Lunge = Lunge.NONE
var _lunge_left: float = 0.0
var _lunge_cooldown_left: float = 0.0
var _lunge_dir: Vector2 = Vector2.ZERO

# Общая сетка соседей для расталкивания: пересобирается раз в физический кадр
# первым зомби, которому она понадобилась. Так каждый смотрит только 9 ячеек вокруг себя.
const GRID_CELL := 32.0
static var _grid: Dictionary = {}
static var _grid_frame: int = -1
var _lure: Node2D = null ## пирожок, к которому идём вместо бабки
var _lure_offset: Vector2 = Vector2.ZERO
var _separation_cache: Vector2 = Vector2.ZERO
var _separation_slot: int = 0

@onready var _visual: Node2D = $Visual


func _ready() -> void:
	hp = max_hp
	speed = base_speed * randf_range(1.0 - speed_variance, 1.0 + speed_variance)
	target = get_tree().get_first_node_in_group("player") as Node2D
	if runners_enabled and randf() < runner_chance:
		is_runner = true
		speed *= runner_speed_mult
		var body := get_node_or_null("Visual/Body") as Polygon2D
		if body:
			body.color = runner_color
	_interceptor = intercept_enabled and randf() < intercept_chance
	_sway_phase = randf() * TAU
	_surround_angle = randf() * TAU
	_lunge_cooldown_left = randf() * lunge_cooldown
	_separation_slot = randi()


func is_alive() -> bool:
	return _alive


func can_bite() -> bool:
	return true


## Пирожок с мясом: идти к нему, пока он не пропадёт.
func lure(pie: Node2D) -> void:
	if not _alive or _lure == pie:
		return
	_lure = pie
	_lure_offset = Vector2.from_angle(randf() * TAU) * randf_range(lure_crowd_min, lure_crowd_max) * Vector2(1.0, 0.5)
	mode = Mode.CHASE
	_cancel_lunge()


func is_lured() -> bool:
	return is_instance_valid(_lure) and _lure.is_in_group("lures")


## Сильный толчок (пирожок с капустой): отбрасывает и сбивает замах.
func shove(impulse: Vector2) -> void:
	push(impulse)
	_cancel_lunge()


## Сделать зомби бродягой. pack — общий массив всей группы (поднимаются вместе).
func start_wandering(pack: Array) -> void:
	mode = Mode.WANDER
	_pack = pack
	_home = global_position
	_wander_timer = 0.0


## Заметил бабку (или его ударили): бежит сам и поднимает всю группу.
## Кричит только тот, кто заметил первым (propagate = true), остальные — молча.
func alert(propagate: bool = true) -> void:
	if mode != Mode.WANDER:
		return
	mode = Mode.CHASE
	alerted.emit()
	if propagate:
		Sfx.play_zombie_alert(global_position)
		for other in _pack:
			if is_instance_valid(other) and other != self:
				(other as Zombie).alert(false)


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
	_time += delta
	var desired := Vector2.ZERO
	if mode == Mode.WANDER:
		desired = _wander_velocity(delta)
	elif is_instance_valid(target):
		desired = _chase_velocity(delta)
	_knockback = _knockback.move_toward(Vector2.ZERO, knockback_friction * delta)
	velocity = desired + _knockback
	move_and_slide()


func _lure_velocity() -> Vector2:
	var to_spot := _lure.global_position + _lure_offset - global_position
	if to_spot.length() < 6.0:
		return Vector2.ZERO # стоит и жуёт
	var result := to_spot.normalized() * speed
	if separation_enabled:
		if (Engine.get_physics_frames() + _separation_slot) % separation_every_frames == 0:
			_separation_cache = _separation()
		result += _separation_cache * speed * separation_strength * 0.5
	return result


func _chase_velocity(delta: float) -> Vector2:
	if is_lured():
		return _lure_velocity()
	_lure = null
	var to_target := target.global_position - global_position
	var dist := to_target.length()

	if lunge_enabled:
		var lunge_velocity: Variant = _update_lunge(delta, to_target, dist)
		if lunge_velocity != null:
			return lunge_velocity

	if sway_enabled:
		if _stumble_left > 0.0:
			_stumble_left -= delta
			return Vector2.ZERO
		if randf() < stumble_chance_per_sec * delta:
			_stumble_left = randf_range(stumble_time_min, stumble_time_max)

	if dist < 4.0:
		return Vector2.ZERO

	# Куда бежим: в бабку / наперерез / со «своей» стороны.
	var aim := target.global_position
	if _interceptor and target is CharacterBody2D:
		var lead := minf(dist / maxf(speed, 1.0), intercept_max_lead)
		aim += (target as CharacterBody2D).velocity * lead
	if surround_enabled and dist > surround_close_radius:
		aim = target.global_position + Vector2.from_angle(_surround_angle) * minf(surround_ring_radius, dist * 0.7)

	var dir := (aim - global_position).normalized()
	if sway_enabled:
		dir = dir.rotated(deg_to_rad(sway_angle_deg) * sin(_time * TAU * sway_frequency + _sway_phase))

	var result := dir * speed
	if separation_enabled:
		if (Engine.get_physics_frames() + _separation_slot) % separation_every_frames == 0:
			_separation_cache = _separation()
		result += _separation_cache * speed * separation_strength
	return result


## Вектор «отойти от соседей» (длина 0..~1+).
func _separation() -> Vector2:
	if Engine.get_physics_frames() != _grid_frame:
		_rebuild_grid(get_tree())
	var push_vec := Vector2.ZERO
	var cell := Vector2i((global_position / GRID_CELL).floor())
	var r2 := separation_radius * separation_radius
	for x in range(-1, 2):
		for y in range(-1, 2):
			var bucket: Variant = _grid.get(cell + Vector2i(x, y))
			if bucket == null:
				continue
			for other in bucket:
				if other == self:
					continue
				var away: Vector2 = global_position - (other as Zombie).global_position
				var d2 := away.length_squared()
				if d2 < r2 and d2 > 0.0001:
					var d := sqrt(d2)
					push_vec += away / d * (1.0 - d / separation_radius)
	return push_vec


static func _rebuild_grid(tree: SceneTree) -> void:
	_grid_frame = Engine.get_physics_frames()
	_grid.clear()
	for node in tree.get_nodes_in_group("zombies"):
		var zombie := node as Zombie
		if zombie == null:
			continue
		var key := Vector2i((zombie.global_position / GRID_CELL).floor())
		if _grid.has(key):
			(_grid[key] as Array).append(zombie)
		else:
			_grid[key] = [zombie]


## Рывок: возвращает скорость, пока рывок идёт, или null — тогда обычное движение.
func _update_lunge(delta: float, to_target: Vector2, dist: float) -> Variant:
	_lunge_cooldown_left -= delta
	match _lunge_state:
		Lunge.NONE:
			if dist <= lunge_trigger_distance and _lunge_cooldown_left <= 0.0:
				_lunge_state = Lunge.WINDUP
				_lunge_left = lunge_windup
				Sfx.play_zombie_attack(global_position)
				return Vector2.ZERO
			return null
		Lunge.WINDUP:
			_lunge_left -= delta
			# Замах читается: зомби трясёт и чуть поджимает.
			_visual.position = Vector2(randf_range(-2.5, 2.5), 0)
			_visual.scale = Vector2(1.12, 0.88)
			if _lunge_left <= 0.0:
				_lunge_state = Lunge.LUNGE
				_lunge_left = lunge_time
				_lunge_dir = to_target.normalized()
				_visual.position = Vector2.ZERO
				_visual.scale = Vector2(0.85, 1.2)
			return Vector2.ZERO
		Lunge.LUNGE:
			_lunge_left -= delta
			if _lunge_left <= 0.0:
				_lunge_state = Lunge.RECOVER
				_lunge_left = lunge_recover
				_visual.scale = Vector2.ONE
			return _lunge_dir * lunge_speed
		Lunge.RECOVER:
			_lunge_left -= delta
			if _lunge_left <= 0.0:
				_lunge_state = Lunge.NONE
				_lunge_cooldown_left = lunge_cooldown
			return to_target.normalized() * speed * 0.25
	return null


## Сейчас замахивается или бросается (для анимаций).
func is_attacking() -> bool:
	return _lunge_state == Lunge.WINDUP or _lunge_state == Lunge.LUNGE


func _cancel_lunge() -> void:
	if _lunge_state != Lunge.NONE:
		_lunge_state = Lunge.RECOVER
		_lunge_left = lunge_recover
		_visual.position = Vector2.ZERO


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
	damaged.emit(damage)
	_cancel_lunge()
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
