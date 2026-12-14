extends Node
## JuiceFX (автозагрузка): хитстоп, тряска камеры, вибрация геймпада, вспышка урона.
## Живёт в реальном времени (PROCESS_MODE_ALWAYS + свой таймер),
## поэтому сама не замирает во время хитстопа.

## Красная вспышка по краям экрана. Слушает ui/damage_flash.
signal damage_flashed(strength: float)

@export_group("Тряска камеры")
@export var max_shake_offset: Vector2 = Vector2(18.0, 14.0)
@export var trauma_decay: float = 1.8 ## единиц травмы в секунду
@export var shake_frequency: float = 25.0

@export_group("Хитстоп")
@export var hitstop_time_scale: float = 0.02 ## 0 = полная заморозка

@export_group("Вибрация")
@export var rumble_enabled: bool = true

var _camera: Camera2D
var _trauma: float = 0.0
var _hitstop_end_msec: int = 0
var _last_msec: int = 0
var _noise := FastNoiseLite.new()
var _noise_time: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_noise.seed = randi()
	_noise.frequency = 1.0
	_last_msec = Time.get_ticks_msec()


## Камера, которую трясём. Вызывается тем, кто владеет камерой.
func register_camera(camera: Camera2D) -> void:
	_camera = camera


## Добавить «травму» 0..1. Сила тряски = травма², так мелкие удары почти не трясут.
func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


## Заморозить игру на duration секунд реального времени. Перекрывающиеся вызовы не суммируются.
func hitstop(duration: float) -> void:
	if duration <= 0.0:
		return
	var end_msec := Time.get_ticks_msec() + int(duration * 1000.0)
	_hitstop_end_msec = maxi(_hitstop_end_msec, end_msec)
	Engine.time_scale = hitstop_time_scale


## Вспышка урона (укус). strength 0..1.
func damage_flash(strength: float = 1.0) -> void:
	damage_flashed.emit(strength)


## Вибрация всех подключённых геймпадов. Без геймпада ничего не делает.
func rumble(weak: float, strong: float, duration: float) -> void:
	if not rumble_enabled:
		return
	for device_id in Input.get_connected_joypads():
		Input.start_joy_vibration(device_id, weak, strong, duration)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	var real_delta := (now - _last_msec) / 1000.0
	_last_msec = now

	if _hitstop_end_msec != 0 and now >= _hitstop_end_msec:
		_hitstop_end_msec = 0
		Engine.time_scale = 1.0

	if not get_tree().paused:
		_update_shake(real_delta)


func _update_shake(dt: float) -> void:
	if not is_instance_valid(_camera):
		return
	_trauma = maxf(_trauma - trauma_decay * dt, 0.0)
	var power := _trauma * _trauma
	_noise_time += dt
	var t := _noise_time * shake_frequency
	_camera.offset = Vector2(
		max_shake_offset.x * power * _noise.get_noise_2d(t, 0.0),
		max_shake_offset.y * power * _noise.get_noise_2d(0.0, t)
	)
