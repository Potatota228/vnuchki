class_name Boss
extends Zombie
## Босс у выхода. Наследник зомби: бабка бьёт его той же дугой, урон × множитель стрика.
## Медленно идёт на бабку; подойдя, замахивается (зона на земле, замах читается заранее)
## и бьёт по площади. От ударов бабки на миг вздрагивает, отбрасывания нет.
## Смерть драматичная: долгий хитстоп, сильная тряска, много брызг.

signal hp_changed(hp: int, max_hp: int)

@export_group("Босс")
@export var slam_trigger_distance: float = 120.0 ## с какого расстояния начинает замах
@export var slam_windup: float = 0.8 ## замах — время увернуться
@export var slam_radius: float = 115.0
@export var slam_recover: float = 0.6 ## после удара стоит, можно бить безнаказанно
@export var slam_cooldown: float = 1.2
@export var flinch_time: float = 0.12 ## вздрагивание от удара бабки
@export var zone_color: Color = Color(1.0, 0.6, 0.1, 0.45) ## не красный: красный = урон по бабке
@export var death_splatters: int = 8

enum Slam { NONE, WINDUP, RECOVER }
var _slam: Slam = Slam.NONE
var _slam_left: float = 0.0
var _slam_cooldown_left: float = 0.0
var _flinch_left: float = 0.0


func _ready() -> void:
	super._ready()
	speed = base_speed # без разброса скорости
	add_to_group("boss")
	hp_changed.emit(hp, max_hp)


## Босса пирожком не приманишь.
func lure(_pie: Node2D) -> void:
	pass


func is_attacking() -> bool:
	return _slam == Slam.WINDUP


func _physics_process(delta: float) -> void:
	if not _alive:
		return
	_slam_cooldown_left -= delta
	var desired := Vector2.ZERO
	var to_target := Vector2.ZERO
	if is_instance_valid(target):
		to_target = target.global_position - global_position
	match _slam:
		Slam.NONE:
			if _flinch_left > 0.0:
				_flinch_left -= delta
			elif to_target.length() <= slam_trigger_distance and _slam_cooldown_left <= 0.0:
				_slam = Slam.WINDUP
				_slam_left = slam_windup
				Sfx.play_zombie_alert(global_position)
			elif to_target.length() > 8.0:
				desired = to_target.normalized() * speed
		Slam.WINDUP:
			_slam_left -= delta
			_visual.position = Vector2(randf_range(-3, 3), 0)
			_visual.scale = Vector2(1.0 + 0.15 * (1.0 - _slam_left / slam_windup), 1.0 - 0.12 * (1.0 - _slam_left / slam_windup))
			if _slam_left <= 0.0:
				_do_slam()
		Slam.RECOVER:
			_slam_left -= delta
			if _slam_left <= 0.0:
				_slam = Slam.NONE
				_slam_cooldown_left = slam_cooldown
	_knockback = _knockback.move_toward(Vector2.ZERO, knockback_friction * delta)
	velocity = desired + _knockback
	move_and_slide()
	queue_redraw()


func _do_slam() -> void:
	_slam = Slam.RECOVER
	_slam_left = slam_recover
	_visual.position = Vector2.ZERO
	_visual.scale = Vector2(1.25, 0.75)
	create_tween().tween_property(_visual, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	JuiceFX.add_trauma(0.55)
	JuiceFX.rumble(0.8, 1.0, 0.3)
	Sfx.play_zombie_attack(global_position)
	var grandma := target as Grandma
	if grandma and global_position.distance_to(grandma.global_position) <= slam_radius:
		grandma.take_bite(global_position)


## Удар бабки по боссу: без отбрасывания, только вздрагивание.
func hit(damage: int, from_pos: Vector2) -> bool:
	if not _alive:
		return false
	hp -= damage
	hp_changed.emit(maxi(hp, 0), max_hp)
	var dir := (global_position - from_pos).normalized()
	_spawn_damage_number(damage, hp <= 0)
	if hp <= 0:
		_boss_die(dir)
		return true
	_flinch_left = flinch_time
	damaged.emit(damage)
	_play_hit_react()
	return false


func _boss_die(dir: Vector2) -> void:
	JuiceFX.hitstop(0.35)
	JuiceFX.add_trauma(1.0)
	JuiceFX.rumble(1.0, 1.0, 0.6)
	if splatter_scene:
		for i in death_splatters:
			var s := splatter_scene.instantiate() as Splatter
			get_parent().add_child(s)
			s.global_position = global_position + Vector2(randf_range(-30, 30), randf_range(-70, -10))
			s.scale = Vector2.ONE * randf_range(1.2, 2.0)
			s.burst(Vector2.from_angle(randf() * TAU))
	_die(dir)


func _draw() -> void:
	if _slam == Slam.WINDUP:
		var k := 1.0 - _slam_left / slam_windup
		var col := zone_color
		col.a *= 0.4 + 0.6 * k
		# Изометрический круг (сплюснут вдвое по вертикали), заполняется к моменту удара.
		draw_colored_polygon(_iso_circle(slam_radius * k), col)
		var outline := _iso_circle(slam_radius)
		outline.append(outline[0])
		draw_polyline(outline, Color(zone_color, 0.9), 3.0, true)


func _iso_circle(r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		p.append(Vector2(cos(a) * r, sin(a) * r * 0.5))
	return p
