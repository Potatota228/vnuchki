class_name Boss
extends Zombie
## Босс вырывается из земли рядом с бабкой, затем атакует по площади.
## Преследует бабку; подойдя, замахивается (зона на земле, замах читается заранее)
## и бьёт по площади. От ударов бабки на миг вздрагивает, отбрасывания нет.
## Смерть драматичная: долгий хитстоп, сильная тряска, много брызг.

signal hp_changed(hp: int, max_hp: int)

@export_group("Босс")
@export var slam_trigger_distance: float = 105.0 ## с какого расстояния начинает замах
@export var slam_windup: float = 0.8 ## замах — время увернуться
@export var slam_radius: float = 115.0
@export_range(1, 10) var slam_damage: int = 4
@export var slam_recover: float = 0.6 ## после удара стоит, можно бить безнаказанно
@export var slam_cooldown: float = 1.2
@export var flinch_time: float = 0.12 ## вздрагивание от удара бабки
@export var zone_color: Color = Color(1.0, 0.6, 0.1, 0.45) ## не красный: красный = урон по бабке
@export var death_splatters: int = 8
@export_range(0.1, 3.0) var emergence_duration: float = 1.15

enum Slam { NONE, WINDUP, RECOVER }
var _slam: Slam = Slam.NONE
var _slam_left: float = 0.0
var _slam_cooldown_left: float = 0.0
var _flinch_left: float = 0.0
var _emergence_left: float = 0.0
var _emergence_layer: int = 0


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


func can_bite() -> bool:
	return false


func is_alive() -> bool:
	return _alive and _emergence_left <= 0.0


func begin_emergence() -> void:
	_emergence_left = emergence_duration
	_emergence_layer = collision_layer
	collision_layer = 0
	_visual.hide()
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not _alive:
		return
	if _emergence_left > 0.0:
		_update_emergence(delta)
		return
	var grandma := target as Grandma
	if not is_instance_valid(grandma) or grandma.is_dead() or grandma.is_busy():
		return
	_slam_cooldown_left -= delta
	var desired := Vector2.ZERO
	var to_target := grandma.global_position - global_position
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


func _update_emergence(delta: float) -> void:
	_emergence_left = maxf(_emergence_left - delta, 0.0)
	var progress := 1.0 - _emergence_left / emergence_duration
	var rise := smoothstep(0.35, 0.87, progress)
	if rise > 0.0:
		if not _visual.visible:
			JuiceFX.add_trauma(0.42)
			Sfx.play_zombie_attack(global_position)
		_visual.show()
		_visual.scale = Vector2(1.0 + sin(rise * PI) * 0.25, rise)
	if _emergence_left <= 0.0:
		collision_layer = _emergence_layer
		_slam_cooldown_left = 0.45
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
		grandma.take_slam(slam_damage)


## Удар бабки по боссу: без отбрасывания, только вздрагивание.
func hit(damage: int, from_pos: Vector2) -> bool:
	if not is_alive():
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
	if _emergence_left > 0.0:
		_draw_emergence(1.0 - _emergence_left / emergence_duration)
	if _slam == Slam.WINDUP:
		var k := 1.0 - _slam_left / slam_windup
		var col := zone_color
		col.a *= 0.4 + 0.6 * k
		# Предупреждение совпадает с радиусом, по которому проверяется урон.
		draw_circle(Vector2.ZERO, slam_radius * k, col, true, -1.0, true)
		draw_arc(Vector2.ZERO, slam_radius, 0.0, TAU, 48, Color(zone_color, 0.9), 3.0, true)


func _draw_emergence(progress: float) -> void:
	var radius := lerpf(14.0, 60.0, progress)
	var opacity := 1.0 - smoothstep(0.78, 1.0, progress)
	draw_colored_polygon(_iso_circle(radius), Color(0.18, 0.10, 0.05, 0.7 * opacity))
	for i in 7:
		var angle := TAU * i / 7.0
		var outward := Vector2(cos(angle), sin(angle) * 0.5)
		var crack := PackedVector2Array([outward * 8.0,
			outward * radius * 0.56 + outward.orthogonal() * 5.0, outward * radius])
		draw_polyline(crack, Color(0.79, 0.54, 0.29, opacity), 2.5, true)
		var jump := clampf((progress - 0.35) / 0.65, 0.0, 1.0)
		if jump > 0.0:
			var dirt := outward * (25.0 + jump * 55.0) + Vector2.UP * sin(jump * PI) * (24.0 + (i % 3) * 9.0)
			draw_circle(dirt, 4.0 - jump * 2.0, Color(0.65, 0.43, 0.23, opacity), true, -1.0, true)


func _iso_circle(r: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		p.append(Vector2(cos(a) * r, sin(a) * r * 0.5))
	return p
