class_name Grandma
extends CharacterBody2D
## Бабка: движение по экрану (WASD), ручной удар клюкой по дуге в сторону прицела.

signal attacked(direction: Vector2, hits: int, kills: int)

@export_group("Движение")
@export var move_speed: float = 160.0

@export_group("Удар клюкой")
## Урон каждому зомби в дуге: свой случайный ролл, потом × множитель стрика.
@export var damage_min: int = 15
@export var damage_max: int = 30
@export var attack_cooldown: float = 0.3
## Нажатие чуть раньше конца кулдауна запоминается, а не теряется.
@export var attack_buffer_time: float = 0.12
@export var arc_radius: float = 95.0:
	set(value):
		arc_radius = value
		if is_node_ready():
			_rebuild_arc()
@export_range(10.0, 360.0) var arc_angle_deg: float = 120.0:
	set(value):
		arc_angle_deg = value
		if is_node_ready():
			_rebuild_arc()

@export_group("Отклик удара")
@export var hit_hitstop: float = 0.03 ## попали, но никого не убили
@export var hit_shake: float = 0.12
@export var kill_hitstop: float = 0.06 ## убили хотя бы одного
@export var kill_hitstop_per_extra: float = 0.01 ## + за каждого следующего в том же ударе
@export var kill_shake: float = 0.3
@export var kill_shake_per_extra: float = 0.05
## Дальше этого числа убийств за один удар отклик не растёт.
@export var max_juice_kills: int = 6
## На максимальном уровне стрика тряска сильнее в (1 + это) раз.
@export var streak_shake_boost: float = 1.5
## На максимальном уровне стрика хитстоп длиннее в (1 + это) раз.
## Осторожно: при частых ударах длинный хитстоп ощущается как фриз.
@export var streak_hitstop_boost: float = 0.0
## Потолок хитстопа за один удар, что бы ни насчитали формулы выше.
@export var max_hitstop: float = 0.08

@export_group("Отладка")
@export var show_arc_preview: bool = true
@export var arc_idle_color: Color = Color(1, 1, 1, 0.18)
@export var arc_swing_color: Color = Color(1, 0.95, 0.7, 0.9)

var _last_aim: Vector2 = Vector2.RIGHT
var _cooldown_left: float = 0.0
var _buffer_left: float = 0.0
var _arc_tween: Tween

@onready var _aim_pivot: Node2D = $AimPivot
@onready var _arc: Line2D = $AimPivot/ArcPreview
@onready var _camera: Camera2D = $Camera2D


func _ready() -> void:
	JuiceFX.register_camera(_camera)
	Streak.level_changed.connect(_on_streak_level_changed)
	_rebuild_arc()
	_arc.default_color = _idle_color()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack"):
		_buffer_left = attack_buffer_time


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = input * move_speed
	move_and_slide()

	var aim := get_aim_direction()
	_aim_pivot.rotation = aim.angle()

	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	_buffer_left = maxf(_buffer_left - delta, 0.0)
	if _buffer_left > 0.0 and _cooldown_left <= 0.0:
		_buffer_left = 0.0
		_cooldown_left = attack_cooldown
		_attack(aim)


## Куда смотрит удар. Сейчас по мыши; сюда же потом добавится правый стик геймпада.
func get_aim_direction() -> Vector2:
	var to_mouse := get_global_mouse_position() - global_position
	if to_mouse.length_squared() > 4.0:
		_last_aim = to_mouse.normalized()
	return _last_aim


## Радиус и угол дуги с учётом стрика.
func get_arc_radius() -> float:
	return arc_radius * Streak.get_arc_radius_mult()


func get_arc_angle_deg() -> float:
	return minf(arc_angle_deg + Streak.get_arc_angle_bonus(), 360.0)


func _attack(dir: Vector2) -> void:
	var radius := get_arc_radius()
	var half_angle := deg_to_rad(get_arc_angle_deg()) * 0.5
	var damage_mult := Streak.get_damage_mult()
	var hits := 0
	var kills := 0
	for node in get_tree().get_nodes_in_group("zombies"):
		var zombie := node as Zombie
		if zombie == null or not zombie.is_alive():
			continue
		var to_zombie := zombie.global_position - global_position
		var dist := to_zombie.length()
		if dist > radius + zombie.hit_radius:
			continue
		# Вплотную стоящих бьём всегда, иначе проверяем угол дуги.
		if dist > zombie.hit_radius and absf(dir.angle_to(to_zombie)) > half_angle:
			continue
		hits += 1
		var damage := roundi(randi_range(damage_min, damage_max) * damage_mult)
		if zombie.hit(damage, global_position):
			kills += 1

	_flash_arc()
	_play_juice(hits, kills)
	Sfx.play_hit(hits, kills)
	attacked.emit(dir, hits, kills)


func _play_juice(hits: int, kills: int) -> void:
	var intensity := Streak.get_intensity()
	var shake_mult := 1.0 + streak_shake_boost * intensity
	var stop_mult := 1.0 + streak_hitstop_boost * intensity
	if kills > 0:
		var extra := mini(kills, max_juice_kills) - 1
		JuiceFX.hitstop(minf((kill_hitstop + kill_hitstop_per_extra * extra) * stop_mult, max_hitstop))
		JuiceFX.add_trauma((kill_shake + kill_shake_per_extra * extra) * shake_mult)
		JuiceFX.rumble(0.4, minf(0.8 * shake_mult, 1.0), 0.12)
	elif hits > 0:
		JuiceFX.hitstop(minf(hit_hitstop * stop_mult, max_hitstop))
		JuiceFX.add_trauma(hit_shake * shake_mult)
		JuiceFX.rumble(0.3, 0.2, 0.06)


func _on_streak_level_changed(_new_level: int, _old_level: int) -> void:
	_rebuild_arc()


func _rebuild_arc() -> void:
	var radius := get_arc_radius()
	var half_angle := deg_to_rad(get_arc_angle_deg()) * 0.5
	var steps := 16
	var points := PackedVector2Array()
	points.append(Vector2.ZERO)
	for i in steps + 1:
		var a := -half_angle + 2.0 * half_angle * float(i) / steps
		points.append(Vector2.from_angle(a) * radius)
	points.append(Vector2.ZERO)
	_arc.points = points


func _flash_arc() -> void:
	if _arc_tween:
		_arc_tween.kill()
	_arc.default_color = arc_swing_color
	_arc.width = 6.0
	_arc_tween = create_tween()
	_arc_tween.tween_property(_arc, "default_color", _idle_color(), 0.15)
	_arc_tween.parallel().tween_property(_arc, "width", 2.0, 0.15)


func _idle_color() -> Color:
	return arc_idle_color if show_arc_preview else Color(1, 1, 1, 0)
