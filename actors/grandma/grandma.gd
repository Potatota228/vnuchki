class_name Grandma
extends CharacterBody2D
## Бабка: движение по экрану (WASD), ручной удар клюкой по дуге в сторону прицела,
## HP в сердечках, укусы с неуязвимостью и отбрасыванием толпы.

signal attacked(direction: Vector2, hits: int, kills: int)
signal hp_changed(hp: int, max_hp: int)
signal hurt
signal bitten
signal died
signal pie_thrown(kind: StringName)
signal cane_equipped

const NEEDLE_SCENE := preload("res://actors/needle/needle.tscn")

@export_group("Спицы")
@export var has_needles: bool = false
@export var needle_damage: int = 25
@export var needle_cooldown: float = 0.35

var _needle_left: float = 0.0

@export_group("Движение")
@export var move_speed: float = 160.0

@export_group("Здоровье")
@export var max_hp: int = 5
## Сколько секунд после укуса бабку нельзя укусить снова (она мигает).
@export var invulnerability_time: float = 1.0
## Насколько близко зомби должен подойти сверх касания, чтобы укусить.
@export var bite_reach: float = 2.0
## Доля стрика, которая сгорает при укусе: 1 = целиком, 0.5 = пополам (запасной вариант из документа).
@export_range(0.0, 1.0) var streak_loss_on_bite: float = 1.0
@export var bite_push_radius: float = 90.0 ## зомби в этом радиусе отбрасывает при укусе
@export var bite_push_force: float = 420.0
@export var bite_shake: float = 0.6
@export var bite_hitstop: float = 0.1
@export var blink_speed: float = 16.0 ## миганий в секунду во время неуязвимости

@export_group("Удар клюкой")
@export var has_cane: bool = true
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

@export_group("Пирожки")
@export var has_meat_pie: bool = true
@export var has_cabbage_pie: bool = true
@export var meat_pie_scene: PackedScene
@export var cabbage_pie_scene: PackedScene
@export var meat_pie_cooldown: float = 12.0
@export var cabbage_pie_cooldown: float = 8.0
## Мясной летит к курсору, но не дальше/ближе этого. С геймпада — на throw_range_gamepad по прицелу.
@export var throw_range_max: float = 340.0
@export var throw_range_min: float = 80.0
@export var throw_range_gamepad: float = 260.0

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
var _using_gamepad: bool = false ## последним трогали геймпад (а не мышь)
var _cooldown_left: float = 0.0
var _buffer_left: float = 0.0
var _arc_tween: Tween
var immortal: bool = false
var hp: int
var _invuln_left: float = 0.0
var _dead: bool = false
var _meat_left: float = 0.0
var _cabbage_left: float = 0.0
var _busy: bool = false ## занята делом (открывает калитку): не ходит и не бьёт

@onready var _aim_pivot: Node2D = $AimPivot
@onready var _arc: Line2D = $AimPivot/ArcPreview
@onready var _camera: Camera2D = $Camera2D
@onready var _visual: Node2D = $Visual
@onready var _body_radius: float = ($Collision.shape as CircleShape2D).radius


func _ready() -> void:
	hp = max_hp
	JuiceFX.register_camera(_camera)
	Streak.level_changed.connect(_on_streak_level_changed)
	_rebuild_arc()
	_arc.default_color = _idle_color()
	_arc.visible = has_cane


func _input(event: InputEvent) -> void:
	# Кто управляет прицелом — тот, кого трогали последним.
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		_set_gamepad_mode(false)
	elif event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4):
		_set_gamepad_mode(true)


func _set_gamepad_mode(value: bool) -> void:
	if value == _using_gamepad:
		return
	_using_gamepad = value
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if value else Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack") and has_cane:
		_buffer_left = attack_buffer_time
	elif event.is_action_pressed("throw_meat"):
		_throw_meat()
	elif event.is_action_pressed("throw_cabbage"):
		_drop_cabbage()
	elif event.is_action_pressed("shoot_needle"):
		_shoot_needle()


func _physics_process(delta: float) -> void:
	if _dead:
		return
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = Vector2.ZERO if _busy else input * move_speed
	move_and_slide()

	var aim := get_aim_direction()
	_aim_pivot.rotation = aim.angle()

	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	_needle_left = maxf(_needle_left - delta, 0.0)
	if Input.is_action_pressed("shoot_needle"):
		_shoot_needle()
	_meat_left = maxf(_meat_left - delta, 0.0)
	_cabbage_left = maxf(_cabbage_left - delta, 0.0)
	_buffer_left = maxf(_buffer_left - delta, 0.0)
	if _busy or not has_cane:
		_buffer_left = 0.0
	if _buffer_left > 0.0 and _cooldown_left <= 0.0:
		_buffer_left = 0.0
		_cooldown_left = attack_cooldown
		_attack(aim)

	_update_invulnerability(delta)
	if not immortal and _invuln_left <= 0.0:
		_check_bites()


# --- Пирожки ------------------------------------------------------------

## Сколько осталось перезарядки: 0 = готов, 1 = только что бросила.
func get_pie_cooldown_ratio(kind: StringName) -> float:
	if kind == &"meat":
		return _meat_left / meat_pie_cooldown if meat_pie_cooldown > 0.0 else 0.0
	return _cabbage_left / cabbage_pie_cooldown if cabbage_pie_cooldown > 0.0 else 0.0


func get_pie_cooldown_left(kind: StringName) -> float:
	return _meat_left if kind == &"meat" else _cabbage_left


func is_using_gamepad() -> bool:
	return _using_gamepad


func _can_throw() -> bool:
	return not _dead and not _busy


func has_pie(kind: StringName) -> bool:
	return has_meat_pie if kind == &"meat" else has_cabbage_pie


func equip_cane() -> void:
	if has_cane or _dead:
		return
	has_cane = true
	_buffer_left = 0.0
	_arc.visible = true
	cane_equipped.emit()


func _shoot_needle() -> void:
	if not has_needles or not _can_throw() or _needle_left > 0.0:
		return
	var needle := NEEDLE_SCENE.instantiate()
	get_parent().add_child(needle)
	needle.launch(global_position, get_aim_direction(), needle_damage)
	_needle_left = needle_cooldown
	Sfx.play_swing()


func _throw_meat() -> void:
	if not has_meat_pie or not _can_throw() or _meat_left > 0.0 or meat_pie_scene == null:
		return
	var target := global_position + get_aim_direction() * throw_range_gamepad
	if not _using_gamepad:
		var to_mouse := get_global_mouse_position() - global_position
		target = global_position + to_mouse.limit_length(throw_range_max)
		if to_mouse.length() < throw_range_min:
			target = global_position + get_aim_direction() * throw_range_min
	var pie := meat_pie_scene.instantiate() as MeatPie
	get_parent().add_child(pie)
	pie.launch(global_position, target)
	_meat_left = meat_pie_cooldown
	Sfx.play_swing()
	pie_thrown.emit(&"meat")


func _drop_cabbage() -> void:
	if not has_cabbage_pie or not _can_throw() or _cabbage_left > 0.0 or cabbage_pie_scene == null:
		return
	var pie := cabbage_pie_scene.instantiate() as Node2D
	get_parent().add_child(pie)
	pie.global_position = global_position
	_cabbage_left = cabbage_pie_cooldown
	pie_thrown.emit(&"cabbage")


# --- Здоровье ------------------------------------------------------------

func is_dead() -> bool:
	return _dead


## Бабка занята (открывает калитку и т.п.): стоит и не бьёт.
func set_busy(value: bool) -> void:
	_busy = value


func is_busy() -> bool:
	return _busy


## Укус: −1 HP, стрик сгорает, вспышка, звук, толпу рядом отбрасывает.
func take_bite(from_pos: Vector2) -> void:
	_take_damage(1, true, from_pos)


func take_projectile_hit() -> void:
	_take_damage(1, false, Vector2.ZERO)


func take_slam(damage: int) -> void:
	_take_damage(damage, false, Vector2.ZERO)


func _take_damage(damage: int, contact_hit: bool, from_pos: Vector2) -> void:
	if _dead or immortal or _invuln_left > 0.0:
		return
	hp = maxi(hp - damage, 0)
	_invuln_left = invulnerability_time
	Streak.burn(streak_loss_on_bite)
	JuiceFX.damage_flash()
	JuiceFX.add_trauma(bite_shake)
	JuiceFX.hitstop(bite_hitstop)
	JuiceFX.rumble(1.0, 1.0, 0.25)
	if contact_hit:
		Sfx.play_bite()
		Sfx.play_zombie_attack(from_pos)
		_push_zombies_away()
	hp_changed.emit(hp, max_hp)
	hurt.emit()
	if contact_hit:
		bitten.emit()
	if hp <= 0:
		_die()


func heal(amount: int) -> void:
	if _dead:
		return
	hp = mini(hp + amount, max_hp)
	hp_changed.emit(hp, max_hp)


func _check_bites() -> void:
	for node in get_tree().get_nodes_in_group("zombies"):
		var zombie := node as Zombie
		if zombie == null or not zombie.is_alive() or not zombie.can_bite():
			continue
		var reach := _body_radius + zombie.hit_radius + bite_reach
		if global_position.distance_squared_to(zombie.global_position) <= reach * reach:
			take_bite(zombie.global_position)
			return


func _push_zombies_away() -> void:
	for node in get_tree().get_nodes_in_group("zombies"):
		var zombie := node as Zombie
		if zombie == null or not zombie.is_alive():
			continue
		var to_zombie := zombie.global_position - global_position
		var dist := to_zombie.length()
		if dist > bite_push_radius:
			continue
		var dir := to_zombie / dist if dist > 0.01 else Vector2.from_angle(randf() * TAU)
		var falloff := 1.0 - dist / bite_push_radius
		zombie.push(dir * bite_push_force * (0.5 + 0.5 * falloff))


func _update_invulnerability(delta: float) -> void:
	if _invuln_left <= 0.0:
		return
	_invuln_left -= delta
	if _invuln_left <= 0.0:
		_visual.modulate.a = 1.0
	else:
		_visual.modulate.a = 0.3 if fmod(_invuln_left * blink_speed, 2.0) < 1.0 else 1.0


func _die() -> void:
	_dead = true
	velocity = Vector2.ZERO
	_visual.modulate = Color(0.6, 0.6, 0.6, 1.0)
	_arc.visible = false
	var tween := create_tween()
	tween.tween_property(_visual, "rotation", -PI / 2.0, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	died.emit()


## Куда смотрит удар.
## Геймпад: правый стик; если он отпущен — по направлению ходьбы; иначе — куда смотрела.
## Мышь: на курсор.
func get_aim_direction() -> Vector2:
	if _using_gamepad:
		var stick := Input.get_vector("aim_left", "aim_right", "aim_up", "aim_down")
		if stick.length_squared() > 0.0:
			_last_aim = stick.normalized()
		elif velocity.length_squared() > 1.0:
			_last_aim = velocity.normalized()
		return _last_aim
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
	if not has_cane or _dead or _busy:
		return
	var radius := get_arc_radius()
	var half_angle := deg_to_rad(get_arc_angle_deg()) * 0.5
	var damage_mult := Streak.get_damage_mult()
	var hits := 0
	var kills := 0
	var hurt_pos: Variant = null ## где стоит первый раненый (не убитый) — он вскрикнет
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
		elif hurt_pos == null:
			hurt_pos = zombie.global_position

	if hits > 0:
		Streak.register_hit()
	_flash_arc()
	_play_juice(hits, kills)
	Sfx.play_swing()
	Sfx.play_hit(hits, kills)
	if hurt_pos != null:
		Sfx.play_zombie_hurt(hurt_pos)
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
