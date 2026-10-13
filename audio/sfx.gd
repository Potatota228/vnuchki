extends Node
## Sfx (автозагрузка-сцена audio/sfx.tscn): все звуки игры.
## - удары: пул обычных плееров, ограничение слоёв на взмах, питч растёт со стриком;
## - голоса зомби: случайные зомби в кадре рычат позиционно, кусками из файлов;
## - фоновый гул: петли, только когда в кадре есть зомби.

@export_group("Банки звуков")
@export var hit_bank: SoundBank
@export var bite_bank: SoundBank
@export var zombie_bank: SoundBank

@export_group("Удары")
## Сколько звуков удара максимум за один взмах, сколько бы зомби ни задело.
@export var max_hit_layers: int = 3
## Каждые N задетых зомби добавляют ещё один слой.
@export var hits_per_layer: int = 4
@export var layer_delay_max: float = 0.035 ## сек, разнос слоёв, чтобы не сливались
@export var layer_volume_step_db: float = -3.0 ## каждый следующий слой тише
@export var streak_pitch_per_level: float = 0.04 ## +4% питча за уровень стрика
@export var kill_pitch_mult: float = 0.8 ## убийство звучит ниже…
@export var kill_volume_db: float = 3.0 ## …и громче
@export var pool_size: int = 10

@export_group("Голоса зомби")
@export var max_zombie_voices: int = 5
@export var voice_interval_max: float = 2.5 ## пауза между голосами, когда в кадре мало зомби
@export var voice_interval_min: float = 0.35 ## …и когда толпа
@export var crowd_for_max: int = 30 ## сколько зомби в кадре считается «толпой»
@export var voice_length_min: float = 1.5
@export var voice_length_max: float = 3.0
@export var voice_fade: float = 0.4
@export var voice_max_distance: float = 900.0

@export_group("Фоновый гул")
@export var ambient_enabled: bool = true
@export var ambient_volume_db_min: float = -28.0 ## один зомби в кадре
@export var ambient_volume_db_max: float = -16.0 ## толпа
@export var ambient_fade_speed: float = 2.0

var _pool: Array[AudioStreamPlayer] = []
var _pool_next: int = 0
var _ambient: Array[AudioStreamPlayer] = []
var _ambient_lin: float = 0.0
var _onscreen: Array[Zombie] = []
var _scan_timer: float = 0.0
var _voice_timer: float = 1.0
var _voices: Array[AudioStreamPlayer2D] = []


func _ready() -> void:
	for i in pool_size:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_pool.append(player)
	_setup_ambient()


# --- Публичное API ---------------------------------------------------------

## Звук взмаха клюкой: hits — сколько задето, kills — сколько убито.
func play_hit(hits: int, kills: int) -> void:
	if hits <= 0 or hit_bank == null:
		return
	var layers := clampi(1 + int((hits - 1) / float(hits_per_layer)), 1, max_hit_layers)
	var streak_mult := 1.0 + streak_pitch_per_level * Streak.level
	for layer in layers:
		var heavy := kills > 0 and layer == 0
		var pitch_mult := streak_mult * (kill_pitch_mult if heavy else 1.0)
		var extra_db := (kill_volume_db if heavy else 0.0) + layer_volume_step_db * layer
		var delay := 0.0 if layer == 0 else randf_range(0.01, layer_delay_max)
		_play_from_bank(hit_bank, pitch_mult, extra_db, delay)


## Звук укуса бабки.
func play_bite() -> void:
	if bite_bank:
		_play_from_bank(bite_bank, 1.0, 0.0, 0.0)


# --- Внутреннее ----------------------------------------------------------

func _play_from_bank(bank: SoundBank, pitch_mult: float, extra_db: float, delay: float) -> void:
	var i := bank.pick_index()
	if i < 0:
		return
	if delay > 0.0:
		# ignore_time_scale: хитстоп не должен задерживать звук.
		await get_tree().create_timer(delay, true, false, true).timeout
	var player := _pool[_pool_next]
	_pool_next = (_pool_next + 1) % _pool.size()
	player.stop()
	player.stream = bank.streams[i]
	player.bus = bank.bus
	player.volume_db = bank.volume_db + bank.get_gain(i) + extra_db
	player.pitch_scale = bank.random_pitch() * pitch_mult
	player.play()


func _process(delta: float) -> void:
	_scan_timer -= delta
	if _scan_timer <= 0.0:
		_scan_timer = 0.2
		_scan_onscreen()
	_update_ambient(delta)
	_update_voices(delta)


func _scan_onscreen() -> void:
	_onscreen.clear()
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var size := get_viewport().get_visible_rect().size / camera.zoom
	var rect := Rect2(camera.get_screen_center_position() - size * 0.5, size)
	for node in get_tree().get_nodes_in_group("zombies"):
		var zombie := node as Zombie
		if zombie and rect.has_point(zombie.global_position):
			_onscreen.append(zombie)


func _crowd_factor() -> float:
	return clampf(float(_onscreen.size()) / crowd_for_max, 0.0, 1.0)


func _setup_ambient() -> void:
	if zombie_bank == null:
		return
	for i in zombie_bank.streams.size():
		var stream := zombie_bank.streams[i].duplicate() as AudioStream
		if "loop" in stream:
			stream.set("loop", true)
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.bus = zombie_bank.bus
		player.volume_db = -80.0
		player.pitch_scale = randf_range(0.9, 1.05)
		add_child(player)
		player.play(randf() * stream.get_length())
		_ambient.append(player)


func _update_ambient(delta: float) -> void:
	if _ambient.is_empty():
		return
	var target := 0.0
	if ambient_enabled and not _onscreen.is_empty():
		target = db_to_linear(lerpf(ambient_volume_db_min, ambient_volume_db_max, _crowd_factor()))
	_ambient_lin = lerpf(_ambient_lin, target, minf(ambient_fade_speed * delta, 1.0))
	for i in _ambient.size():
		_ambient[i].volume_db = linear_to_db(maxf(_ambient_lin, 0.00001)) + zombie_bank.get_gain(i)


func _update_voices(delta: float) -> void:
	_voices = _voices.filter(func(v): return is_instance_valid(v))
	if _onscreen.is_empty() or zombie_bank == null:
		return
	_voice_timer -= delta
	if _voice_timer > 0.0:
		return
	_voice_timer = lerpf(voice_interval_max, voice_interval_min, _crowd_factor()) * randf_range(0.7, 1.3)
	if _voices.size() >= max_zombie_voices:
		return
	# Список обновляется раз в 0.2 с — за это время часть зомби могла умереть.
	# Отфильтровываем до присваивания в типизированную переменную, иначе ошибка.
	var alive := _onscreen.filter(func(z): return is_instance_valid(z) and z.is_alive())
	if alive.is_empty():
		return
	var zombie: Zombie = alive.pick_random()
	_spawn_voice(zombie)


func _spawn_voice(zombie: Zombie) -> void:
	var i := zombie_bank.pick_index()
	if i < 0:
		return
	var stream := zombie_bank.streams[i]
	var player := AudioStreamPlayer2D.new()
	player.stream = stream
	player.bus = zombie_bank.bus
	player.volume_db = zombie_bank.volume_db + zombie_bank.get_gain(i)
	player.pitch_scale = zombie_bank.random_pitch()
	player.max_distance = voice_max_distance
	# Голос привязан к зомби: зомби умер — голос оборвался.
	zombie.add_child(player)
	var length := randf_range(voice_length_min, voice_length_max)
	player.play(randf() * maxf(stream.get_length() - length, 0.0))
	var tween := player.create_tween()
	tween.tween_interval(maxf(length - voice_fade, 0.0))
	tween.tween_property(player, "volume_db", -60.0, voice_fade)
	tween.tween_callback(player.queue_free)
	_voices.append(player)
