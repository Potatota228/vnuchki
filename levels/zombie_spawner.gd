class_name ZombieSpawner
extends Node
## Спавнер уровня.
## - Толпы (spawn_crowd): вываливаются потоком из-за края экрана — спереди и с боков
##   относительно направления дороги, сразу бегут на бабку.
## - Бродячие группки: периодически появляются на дороге впереди, бродят,
##   пока не заметят бабку, потом бросаются всей группой.

@export var zombie_scene: PackedScene
@export var ranged_zombie_scene: PackedScene
@export var entities_path: NodePath

@export_group("Толпы")
@export var spawn_rate: float = 45.0 ## зомби в секунду, пока толпа вываливается
## ±угол от направления «вперёд по дороге»: 110° = спереди и с боков, но не сзади.
@export var front_spread_deg: float = 110.0
@export var offscreen_margin_min: float = 40.0
@export var offscreen_margin_max: float = 260.0

@export_group("Бродячие группки")
@export var wanderers_enabled: bool = true
@export var wander_interval_min: float = 9.0
@export var wander_interval_max: float = 14.0
@export var wander_group_min: int = 3
@export var wander_group_max: int = 7
## Как далеко впереди по дороге появляются (должно быть за экраном).
@export var wander_ahead_min: float = 800.0
@export var wander_ahead_max: float = 1150.0
## Не спавнить бродяг, если зомби на уровне уже больше.
@export var max_zombies_for_wanderers: int = 200

var _pending_melee: int = 0
var _pending_ranged: int = 0
var _next_ranged: bool = true
var _spawn_acc: float = 0.0
var _wander_timer: float = 0.0
var _road: Road
var _grandma: Grandma
var _entities: Node2D


func _ready() -> void:
	add_to_group("spawner")
	_entities = get_node(entities_path) as Node2D
	_wander_timer = randf_range(wander_interval_min, wander_interval_max) * 0.5
	# Дорога и бабка могут быть готовы позже спавнера — ищем отложенно.
	_find_refs.call_deferred()


func _find_refs() -> void:
	if not is_inside_tree():
		return
	_road = get_tree().get_first_node_in_group("road") as Road
	_grandma = get_tree().get_first_node_in_group("player") as Grandma


## Ещё выпускает толпу (не все зомби вышли).
func is_spawning() -> bool:
	return _pending_melee > 0 or _pending_ranged > 0


## Выпустить толпу из count зомби (потоком, за экраном).
func spawn_crowd(melee: int, ranged: int = 0) -> void:
	_pending_melee += melee
	if ranged_zombie_scene != null:
		_pending_ranged += ranged
	elif ranged > 0:
		push_error("Для волны со стрелками спавнеру нужна сцена стрелка.")
	Sfx.play_crowd_roar(melee + ranged)


func clear_pending() -> void:
	_pending_melee = 0
	_pending_ranged = 0
	_next_ranged = true
	_spawn_acc = 0.0


func _process(delta: float) -> void:
	if _grandma == null or _grandma.is_dead():
		return
	if is_spawning():
		_spawn_acc += delta * spawn_rate
		while _spawn_acc >= 1.0 and is_spawning():
			_spawn_acc -= 1.0
			var pos := _offscreen_point(_forward())
			if _pending_ranged > 0 and (_next_ranged or _pending_melee == 0):
				_pending_ranged -= 1
				_next_ranged = false
				_spawn_zombie(pos, ranged_zombie_scene)
			else:
				_pending_melee -= 1
				_next_ranged = true
				_spawn_zombie(pos, zombie_scene)
	else:
		_spawn_acc = 0.0
	if wanderers_enabled:
		_wander_timer -= delta
		if _wander_timer <= 0.0:
			_wander_timer = randf_range(wander_interval_min, wander_interval_max)
			_try_spawn_wanderers()


func _forward() -> Vector2:
	if _road:
		return _road.get_direction(_road.get_offset(_grandma.global_position) + 150.0)
	return Vector2.RIGHT


## Точка сразу за краем экрана в направлении, отклонённом от forward не больше чем на front_spread_deg.
func _offscreen_point(forward: Vector2) -> Vector2:
	var camera := get_viewport().get_camera_2d()
	var center := _grandma.global_position
	var half := get_viewport().get_visible_rect().size * 0.5
	if camera:
		center = camera.get_screen_center_position()
		half /= camera.zoom
	var dir := forward.rotated(deg_to_rad(randf_range(-front_spread_deg, front_spread_deg)))
	var tx := half.x / absf(dir.x) if absf(dir.x) > 0.001 else INF
	var ty := half.y / absf(dir.y) if absf(dir.y) > 0.001 else INF
	return center + dir * (minf(tx, ty) + randf_range(offscreen_margin_min, offscreen_margin_max))


func _spawn_zombie(pos: Vector2, scene: PackedScene) -> Zombie:
	var zombie := scene.instantiate() as Zombie
	zombie.position = _entities.to_local(pos)
	_entities.add_child(zombie)
	return zombie


func _try_spawn_wanderers() -> void:
	if _road == null:
		return
	if get_tree().get_node_count_in_group("zombies") >= max_zombies_for_wanderers:
		return
	var offset := _road.get_offset(_grandma.global_position) + randf_range(wander_ahead_min, wander_ahead_max)
	if offset >= _road.get_length() - 100.0:
		return
	var lateral := _road.width * 0.5 - 50.0
	var center := _road.sample(offset) + _road.get_normal(offset) * randf_range(-lateral, lateral)
	if _is_on_screen(center):
		return
	var pack: Array = []
	for i in randi_range(wander_group_min, wander_group_max):
		var offset_in_pack := Vector2(randf_range(-45, 45), randf_range(-30, 30))
		var zombie := _spawn_zombie(center + offset_in_pack, zombie_scene)
		pack.append(zombie)
	for zombie in pack:
		(zombie as Zombie).start_wandering(pack)


func _is_on_screen(pos: Vector2) -> bool:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return false
	var size := get_viewport().get_visible_rect().size / camera.zoom
	return Rect2(camera.get_screen_center_position() - size * 0.5, size).grow(40).has_point(pos)
