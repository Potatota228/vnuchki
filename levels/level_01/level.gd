extends Node2D
## Общая логика уровней: арена, волны, стартовый предмет и выход через калитку.
## Волна приходит несколькими пачками. После зачистки — пауза перед следующей волной.
## После последней волны открывается калитка. На финальном уровне рядом с бабкой появляется босс.
## Стрелка показывает выход. На последнем уровне концовка зависит от победы над боссом.

@export_group("Волны")
## X — ближние зомби, Y — стрелки.
@export var waves: Array[Vector2i] = [
	Vector2i(40, 0), Vector2i(60, 0), Vector2i(80, 0),
	Vector2i(110, 0), Vector2i(140, 0), Vector2i(180, 0),
]
@export var first_wave_delay: float = 2.0
@export var wave_pause: float = 1.0
## Сколько ждать после выхода пачки перед следующей пачкой той же волны.
@export var pack_pause: float = 2.0

@export_group("Аптечки")
@export var heal_scene: PackedScene
@export var heals_per_wave_min: int = 1
@export var heals_per_wave_max: int = 2
@export var max_heals_on_field: int = 3
## Не класть аптечку ближе этого к бабке (чтобы за ней надо было сходить).
@export var heal_min_distance: float = 300.0

@export_group("Босс")
@export var boss_scene: PackedScene
@export var boss_spawn_distance: float = 145.0

@export_group("Прохождение")
@export var level_number: int = 1
@export_file("*.tscn") var next_level_path: String = ""
@export var starting_pickup_path: NodePath
@export var pickup_hint: String = "Подойдите к клюке в центре, чтобы подобрать её"
@export var ready_hint: String = "Клюка подобрана! Атакуйте клюкой: ЛКМ / RT / X"

enum State { PICKUP, PAUSE, WAVE, BOSS, EXIT_OPEN, ENDED }

var state: State = State.PAUSE
var wave: int = 0 ## номер текущей/последней начатой волны (1..N)
var _timer: float = 0.0
var _wave_packs: Array[Vector2i] = []
var _pack_timer: float = 0.0
var _boss: Boss
var _boss_dead: bool = false
var _exit_gate: int = -1
var _controls_hint_left: float = 0.0

@onready var _arena: Arena = $Arena
@onready var _spawner: ZombieSpawner = $Spawner
@onready var _entities: Node2D = $Entities
@onready var _grandma: Grandma = $Entities/Grandma
@onready var _compass: CompassArrow = $Entities/Compass
@onready var _wave_label: Label = $LevelHUD/WaveLabel
@onready var _controls_label: Label = $LevelHUD/ControlsLabel
@onready var _boss_bar: ProgressBar = $LevelHUD/BossBar
@onready var _end_screen: EndScreen = $EndScreen


func _ready() -> void:
	Streak.reset()
	_timer = first_wave_delay
	var starting_pickup := get_node_or_null(starting_pickup_path)
	if starting_pickup != null:
		state = State.PICKUP
		starting_pickup.collected.connect(_on_starting_pickup_collected)
	_arena.exit_reached.connect(_on_exit_reached)
	_grandma.died.connect(func(): state = State.ENDED)
	_grandma.hurt.connect(_on_player_hurt)
	_boss_bar.visible = false
	if state != State.PICKUP and first_wave_delay <= 0.0:
		_controls_hint_left = 30.0
		_start_wave()
	_update_hud()


func _on_starting_pickup_collected() -> void:
	if state == State.PICKUP:
		state = State.PAUSE
		_timer = first_wave_delay
		_controls_hint_left = 30.0
		_update_hud()


func _on_player_hurt() -> void:
	_controls_hint_left = maxf(_controls_hint_left, 5.0)
	_update_hud()


func _process(delta: float) -> void:
	_controls_hint_left = maxf(_controls_hint_left - delta, 0.0)
	match state:
		State.PAUSE:
			_timer -= delta
			if _timer <= 0.0:
				_start_wave()
		State.WAVE:
			_advance_wave(delta)
	_update_hud()


func _alive_zombies() -> int:
	var n := 0
	for z in get_tree().get_nodes_in_group("zombies"):
		if not z is Boss:
			n += 1
	return n


func _start_wave() -> void:
	if wave >= waves.size():
		_finish_waves()
		return
	_wave_packs = _make_wave_packs(waves[wave])
	wave += 1
	state = State.WAVE
	if not _wave_packs.is_empty():
		_spawn_next_pack()
	_spawn_heals()


func _advance_wave(delta: float) -> void:
	if _spawner.is_spawning():
		return
	if not _wave_packs.is_empty():
		_pack_timer -= delta
		if _pack_timer <= 0.0:
			_spawn_next_pack()
		return
	if _alive_zombies() > 0:
		return
	if wave >= waves.size():
		_finish_waves()
	else:
		state = State.PAUSE
		_timer = wave_pause


func _spawn_next_pack() -> void:
	var pack: Vector2i = _wave_packs.pop_front()
	_spawner.spawn_crowd(pack.x, pack.y)
	_pack_timer = pack_pause


func _make_wave_packs(composition: Vector2i) -> Array[Vector2i]:
	var total := composition.x + composition.y
	var sizes: Array[int] = []
	if total >= 8:
		var small := maxi(1, roundi(total * 0.12))
		var medium := maxi(2, roundi(total * 0.24))
		sizes = [small, medium, medium, total - small - 2 * medium]
	elif total >= 4:
		var medium := roundi(total / 3.0)
		sizes = [1, medium, total - 1 - medium]
	elif total > 0:
		sizes = [total]

	var packs: Array[Vector2i] = []
	var assigned := 0
	var assigned_ranged := 0
	for size in sizes:
		assigned += size
		var ranged_total := roundi(float(assigned) * composition.y / total)
		var ranged := ranged_total - assigned_ranged
		packs.append(Vector2i(size - ranged, ranged))
		assigned_ranged = ranged_total
	return packs


func _spawn_heals() -> void:
	if heal_scene == null:
		return
	var count := randi_range(heals_per_wave_min, heals_per_wave_max)
	for i in count:
		if get_tree().get_node_count_in_group("heals") >= max_heals_on_field:
			return
		var pos := _arena.random_point_inside(0.15)
		for attempt in 10:
			if pos.distance_to(_grandma.global_position) >= heal_min_distance:
				break
			pos = _arena.random_point_inside(0.15)
		var heal := heal_scene.instantiate() as Node2D
		_entities.add_child(heal)
		heal.global_position = pos


func _finish_waves() -> void:
	_exit_gate = randi() % Arena.GATE_COUNT
	_arena.open_gate(_exit_gate)
	_compass.target = _arena.gate_position(_exit_gate)
	if boss_scene != null:
		_start_boss()
	else:
		state = State.EXIT_OPEN


func _start_boss() -> void:
	state = State.BOSS
	_boss = boss_scene.instantiate() as Boss
	_boss.position = _entities.to_local(_boss_spawn_position())
	_entities.add_child(_boss)
	_boss.begin_emergence()
	_boss.hp_changed.connect(_on_boss_hp_changed)
	_boss.died.connect(_on_boss_died)
	_boss_bar.max_value = _boss.max_hp
	_boss_bar.value = _boss.hp
	_boss_bar.visible = true
	Sfx.play_crowd_roar(999)
	JuiceFX.add_trauma(0.5)


func _boss_spawn_position() -> Vector2:
	var origin := _grandma.global_position
	var direction := Vector2.from_angle(randf() * TAU)
	for i in 12:
		var candidate := origin + direction.rotated(i * TAU / 12.0) * boss_spawn_distance
		if _arena.contains(candidate, 42.0):
			return candidate
	return _arena.global_position


func _on_boss_hp_changed(hp: int, max_hp: int) -> void:
	_boss_bar.max_value = max_hp
	_boss_bar.value = hp


func _on_boss_died(_z: Zombie) -> void:
	_boss_dead = true
	_boss_bar.visible = false
	if state == State.BOSS:
		state = State.EXIT_OPEN


func _on_exit_reached(gate: int) -> void:
	if (state != State.EXIT_OPEN and state != State.BOSS) or _grandma.is_dead() or gate != _exit_gate:
		return
	state = State.ENDED
	_grandma.set_busy(true)
	_compass.target = null
	if not next_level_path.is_empty():
		_go_to_next_level.call_deferred()
		return
	if boss_scene != null and not _boss_dead:
		_end_screen.show_screen("Бабка сбежала…", "Босс утащил одного внука. Сомнительная концовка")
	else:
		_end_screen.show_screen("Оба внука спасены!", "Хорошая концовка")


func _go_to_next_level() -> void:
	if _grandma.is_dead():
		return
	var error := get_tree().change_scene_to_file(next_level_path)
	if error != OK:
		push_error("Не удалось открыть уровень: " + next_level_path)
		state = State.EXIT_OPEN
		_grandma.set_busy(false)
		_compass.target = _arena.gate_position(_exit_gate)


func _update_hud() -> void:
	match state:
		State.PICKUP:
			_wave_label.text = pickup_hint
		State.PAUSE:
			if wave == 0:
				_wave_label.text = "Первая волна через %d" % ceili(_timer)
			else:
				_wave_label.text = "Волна %d / %d через %d" % [wave + 1, waves.size(), ceili(_timer)]
		State.WAVE:
			_wave_label.text = "Волна %d / %d" % [wave, waves.size()]
		State.BOSS:
			_wave_label.text = "БОСС · калитка открыта"
		State.EXIT_OPEN:
			if _boss_dead:
				_wave_label.text = "Босс повержен. Пройдите к калитке."
			else:
				_wave_label.text = "Волны отбиты. Пройдите к калитке."
		State.ENDED:
			_wave_label.text = ""
	if state != State.ENDED:
		_wave_label.text = "Уровень %d · %s" % [level_number, _wave_label.text]
	_controls_label.text = ready_hint
	_controls_label.visible = state != State.ENDED and _controls_hint_left > 0.0


func get_grandma() -> Grandma:
	return _grandma


## Вызывается админ-меню после загрузки арены, пока она ещё на паузе.
func start_at_wave(wave_number: int) -> void:
	if wave_number < 1 or wave_number > waves.size():
		return
	var pickup := get_node_or_null(starting_pickup_path)
	if pickup != null:
		pickup.collect(_grandma)
	_spawner.clear_pending()
	for heal in get_tree().get_nodes_in_group("heals"):
		heal.remove_from_group("heals")
		heal.queue_free()
	wave = wave_number - 1
	_start_wave()
	_update_hud()
