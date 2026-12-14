extends Node2D
## Общая логика уровней: арена, волны, стартовый предмет и выход через калитку.
## Волна зачищена → пауза → следующая. На каждую волну появляются 1–2 аптечки.
## После последней волны у случайной калитки появляется босс.
## На промежуточном уровне победа открывает переход; на последнем можно сбежать раньше.
## Стрелка показывает выход. На последнем уровне концовка зависит от победы над боссом.
## Отладка (только из редактора): [N] — добить волну, [H] — лечить, [K] — убить всех зомби.

@export_group("Волны")
@export var wave_sizes: PackedInt32Array = PackedInt32Array([20, 30, 40, 55, 70, 90])
@export var first_wave_delay: float = 2.0
@export var wave_pause: float = 4.0

@export_group("Аптечки")
@export var heal_scene: PackedScene
@export var heals_per_wave_min: int = 1
@export var heals_per_wave_max: int = 2
@export var max_heals_on_field: int = 3
## Не класть аптечку ближе этого к бабке (чтобы за ней надо было сходить).
@export var heal_min_distance: float = 300.0

@export_group("Босс")
@export var boss_scene: PackedScene
@export var boss_spawn_inset: float = 160.0 ## насколько вглубь поля от калитки
@export var debug_keys: bool = true

@export_group("Прохождение")
@export var level_number: int = 1
@export_file("*.tscn") var next_level_path: String = ""
@export var starting_pickup_path: NodePath
@export var pickup_hint: String = "Подойдите к клюке в центре, чтобы подобрать её"
@export var ready_hint: String = "Клюка подобрана! Атакуйте клюкой: ЛКМ / RT / X"

enum State { PICKUP, PAUSE, WAVE, BOSS, ENDED }

var state: State = State.PAUSE
var wave: int = 0 ## номер текущей/последней начатой волны (1..N)
var _timer: float = 0.0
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
@onready var _debug_label: Label = $LevelHUD/DebugLabel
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
	_grandma.bitten.connect(_on_player_bitten)
	_boss_bar.visible = false
	_debug_label.visible = debug_keys and OS.is_debug_build()
	_update_hud()


func _on_starting_pickup_collected() -> void:
	if state == State.PICKUP:
		state = State.PAUSE
		_timer = first_wave_delay
		_controls_hint_left = 30.0
		_update_hud()


func _on_player_bitten() -> void:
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
			if not _spawner.is_spawning() and _alive_zombies() == 0:
				if wave >= wave_sizes.size():
					_start_boss()
				else:
					state = State.PAUSE
					_timer = wave_pause
	_update_hud()
	if _debug_label.visible:
		_debug_label.text = "FPS %d · зомби %d    [N] добить волну  [H] лечить  [K] убить всех" % [
			Engine.get_frames_per_second(), _alive_zombies()]


func _alive_zombies() -> int:
	var n := 0
	for z in get_tree().get_nodes_in_group("zombies"):
		if not z is Boss:
			n += 1
	return n


func _start_wave() -> void:
	wave += 1
	state = State.WAVE
	_spawner.spawn_crowd(wave_sizes[wave - 1])
	_spawn_heals()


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


func _start_boss() -> void:
	state = State.BOSS
	_exit_gate = randi() % Arena.GATE_COUNT
	if next_level_path.is_empty():
		_arena.open_gate(_exit_gate)
		_compass.target = _arena.gate_position(_exit_gate)
	_boss = boss_scene.instantiate() as Boss
	_entities.add_child(_boss)
	_boss.global_position = _arena.gate_position(_exit_gate) + _arena.gate_inward(_exit_gate) * boss_spawn_inset
	_boss.hp_changed.connect(_on_boss_hp_changed)
	_boss.died.connect(_on_boss_died)
	_boss_bar.max_value = _boss.max_hp
	_boss_bar.value = _boss.hp
	_boss_bar.visible = true
	Sfx.play_crowd_roar(999)
	JuiceFX.add_trauma(0.5)


func _on_boss_hp_changed(hp: int, max_hp: int) -> void:
	_boss_bar.max_value = max_hp
	_boss_bar.value = hp


func _on_boss_died(_z: Zombie) -> void:
	_boss_dead = true
	_boss_bar.visible = false
	_arena.open_gate(_exit_gate)
	_compass.target = _arena.gate_position(_exit_gate)


func _on_exit_reached(gate: int) -> void:
	if state == State.ENDED or _grandma.is_dead() or gate != _exit_gate:
		return
	if not next_level_path.is_empty() and not _boss_dead:
		return
	state = State.ENDED
	_grandma.set_busy(true)
	_compass.target = null
	if not next_level_path.is_empty():
		_go_to_next_level.call_deferred()
		return
	if _boss_dead:
		_end_screen.show_screen("Оба внука спасены!", "Хорошая концовка")
	else:
		_end_screen.show_screen("Бабка сбежала…", "Босс утащил одного внука. Сомнительная концовка")


func _go_to_next_level() -> void:
	var error := get_tree().change_scene_to_file(next_level_path)
	if error != OK:
		push_error("Не удалось открыть уровень: " + next_level_path)
		state = State.BOSS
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
				_wave_label.text = "Волна %d / %d через %d" % [wave + 1, wave_sizes.size(), ceili(_timer)]
		State.WAVE:
			_wave_label.text = "Волна %d / %d" % [wave, wave_sizes.size()]
		State.BOSS:
			if _boss_dead:
				_wave_label.text = "Босс повержен. Пройдите к калитке."
			else:
				_wave_label.text = "БОСС  ·  калитка открыта" if next_level_path.is_empty() else "Победите босса, чтобы открыть калитку"
		State.ENDED:
			_wave_label.text = ""
	if state != State.ENDED:
		_wave_label.text = "Уровень %d · %s" % [level_number, _wave_label.text]
	_controls_label.text = ready_hint
	_controls_label.visible = state != State.ENDED and _controls_hint_left > 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not _debug_label.visible:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_H:
			_grandma.heal(_grandma.max_hp)
		KEY_K, KEY_N:
			if key.physical_keycode == KEY_N:
				_spawner._pending = 0
			for node in get_tree().get_nodes_in_group("zombies"):
				var zombie := node as Zombie
				if zombie and not zombie is Boss:
					zombie.hit(99999, _grandma.global_position)
