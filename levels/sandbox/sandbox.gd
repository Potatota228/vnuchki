extends Node2D
## Тестовая арена: толпа зомби вокруг бабки, счётчик FPS.
## [1] +50 зомби, [2] +150 зомби, [R] убрать всех и сбросить стрик,
## [B] укусить бабку (по-настоящему, с неуязвимостью), [H] вылечить.

@export var zombie_scene: PackedScene
@export var start_count: int = 50
@export var spawn_radius_min: float = 380.0
@export var spawn_radius_max: float = 650.0
## В песочнице включены и «экспериментальные» поведения зомби (в уровне они выключены).
@export var zombie_surround: bool = true
@export var zombie_lunge: bool = true

var _kills: int = 0

@onready var _entities: Node2D = $Entities
@onready var _grandma: Grandma = $Entities/Grandma
@onready var _label: Label = $DebugUI/Label


func _ready() -> void:
	Streak.reset()
	spawn_zombies(start_count)


func _process(_delta: float) -> void:
	_label.text = "FPS: %d\nЗомби: %d\nУбито: %d\n\n[1] +50   [2] +150   [R] очистить   [B] укус   [H] лечить" % [
		Engine.get_frames_per_second(),
		get_tree().get_node_count_in_group("zombies"),
		_kills,
	]


func spawn_zombies(count: int) -> void:
	for i in count:
		var zombie := zombie_scene.instantiate() as Zombie
		var offset := Vector2.from_angle(randf() * TAU) * randf_range(spawn_radius_min, spawn_radius_max)
		zombie.position = _grandma.position + offset
		zombie.died.connect(_on_zombie_died)
		zombie.surround_enabled = zombie_surround
		zombie.lunge_enabled = zombie_lunge
		_entities.add_child(zombie)


func _on_zombie_died(_zombie: Zombie) -> void:
	_kills += 1


func _clear_zombies() -> void:
	for zombie in get_tree().get_nodes_in_group("zombies"):
		zombie.queue_free()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_1:
			spawn_zombies(50)
		KEY_2:
			spawn_zombies(150)
		KEY_R:
			_clear_zombies()
			Streak.reset()
		KEY_B:
			_grandma.take_bite(_grandma.global_position + Vector2.RIGHT)
		KEY_H:
			_grandma.heal(_grandma.max_hp)
