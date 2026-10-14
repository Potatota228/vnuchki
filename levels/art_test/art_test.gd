extends Node2D
## Тестовая сцена ассет-пака: пол из тайлов, забор, деревья, мусор, толпа зомби на спрайтах пака.
## Живёт отдельно от level_01 и песочницы — те от пака не зависят.
## [1] +20 зомби, [R] убрать зомби, [D] дизеринг вкл/выкл, [H] лечить.

const INDEX_PATH := "res://art_pack/atlases/index.json"

@export var zombie_scene: PackedScene
@export var start_zombies: int = 25
@export var half_size: int = 18 ## поле (2N+1)×(2N+1) клеток

var _index: Dictionary = {}
var _source_ids: Dictionary = {}

@onready var _ground: TileMapLayer = $Ground
@onready var _objects: TileMapLayer = $Entities/Objects
@onready var _entities: Node2D = $Entities
@onready var _grandma: Grandma = $Entities/Grandma
@onready var _label: Label = $DebugUI/Label


func _ready() -> void:
	Streak.reset()
	_load_index()
	_paint()
	_spawn(start_zombies)


func _load_index() -> void:
	var text := FileAccess.get_file_as_string(INDEX_PATH)
	_index = JSON.parse_string(text)
	var i := 0
	for name in _index.keys():
		_source_ids[name] = i
		i += 1


## Поставить тайл по имени из пака, например "Ground G3_N".
func put(layer: TileMapLayer, cell: Vector2i, tile: String) -> void:
	for atlas in _index.keys():
		var cells: Dictionary = _index[atlas]["cells"]
		if cells.has(tile):
			var c: Array = cells[tile]
			layer.set_cell(cell, _source_ids[atlas], Vector2i(int(c[0]), int(c[1])))
			return
	push_warning("Нет тайла в паке: " + tile)


func _paint() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var grass := ["Ground G1", "Ground G2", "Ground G3", "Ground G4", "Ground G5", "Ground G6", "Ground G7", "Ground G8"]
	var dirt := ["Ground E1", "Ground E2", "Ground E3", "Ground E4", "Ground E5", "Ground E6"]
	var rots := ["_N", "_E", "_S", "_W"]
	for x in range(-half_size, half_size + 1):
		for y in range(-half_size, half_size + 1):
			var on_road := absi(x - y) <= 2  # дорога по диагонали экрана
			var pool: Array = dirt if on_road else grass
			put(_ground, Vector2i(x, y), pool[rng.randi() % pool.size()] + rots[rng.randi() % 4])
	# Забор вдоль одной стороны дороги и вдоль другой — двумя поворотами, чтобы видеть, как они стыкуются.
	for t in range(-half_size, half_size + 1, 1):
		if absi(t) < 2:
			continue  # проход
		put(_objects, Vector2i(t + 4, t), "Fence A1_N")
		put(_objects, Vector2i(t, t + 4), "Fence A1_E")
	# Деревья и мусор подальше от дороги.
	var trees := ["Tree A1", "Tree A3", "Tree A5", "Tree A7", "Tree A9", "Tree B1", "Tree B2", "Tree C1"]
	var junk := ["Object1", "Object4", "Object11", "Object17", "Object22", "Object30", "Object41", "Object6"]
	for i in 40:
		var cell := Vector2i(rng.randi_range(-half_size, half_size), rng.randi_range(-half_size, half_size))
		if absi(cell.x - cell.y) <= 6:
			continue
		var list: Array = trees if i % 2 == 0 else junk
		put(_objects, cell, list[rng.randi() % list.size()] + rots[rng.randi() % 4])


func _spawn(count: int) -> void:
	for i in count:
		var zombie := zombie_scene.instantiate() as Zombie
		zombie.position = _grandma.position + Vector2.from_angle(randf() * TAU) * randf_range(250, 500)
		_entities.add_child(zombie)


func _process(_delta: float) -> void:
	_label.text = "FPS %d · зомби %d · дизеринг %s\n[1] +20  [R] убрать  [D] дизеринг  [H] лечить" % [
		Engine.get_frames_per_second(), get_tree().get_node_count_in_group("zombies"),
		"вкл" if $WorldGrade.dither_enabled else "выкл"]


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_1:
			_spawn(20)
		KEY_R:
			for z in get_tree().get_nodes_in_group("zombies"):
				z.queue_free()
		KEY_D:
			$WorldGrade.dither_enabled = not $WorldGrade.dither_enabled
		KEY_H:
			_grandma.heal(_grandma.max_hp)
