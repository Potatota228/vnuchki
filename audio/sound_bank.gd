class_name SoundBank
extends Resource
## Набор вариаций одного звука + разброс питча, чтобы звук не был репетативным.
## pitch_scale в Godot меняет и тон, и скорость сразу (как плёнка).

@export var streams: Array[AudioStream] = []
## Поправка громкости каждого файла в дБ (по порядку streams) — выравнивает записи разной громкости.
@export var gains_db: PackedFloat32Array = PackedFloat32Array()
@export var volume_db: float = 0.0
@export var pitch_min: float = 0.9
@export var pitch_max: float = 1.1
@export var bus: StringName = &"SFX"
## Не играть один и тот же файл два раза подряд.
@export var avoid_repeat: bool = true
## Нарезка: если > 0, играется кусок такой длины (сек) из случайного места файла,
## с затуханием в конце. Для длинных файлов (хлюпанье, рёв). 0 = файл целиком.
@export var slice_min: float = 0.0
@export var slice_max: float = 0.0
@export var slice_fade: float = 0.15

var _last: int = -1


func pick_index() -> int:
	if streams.is_empty():
		return -1
	if streams.size() == 1:
		return 0
	var i := randi() % streams.size()
	if avoid_repeat and i == _last:
		i = (i + 1 + randi() % (streams.size() - 1)) % streams.size()
	_last = i
	return i


func get_gain(i: int) -> float:
	return gains_db[i] if i >= 0 and i < gains_db.size() else 0.0


func is_sliced() -> bool:
	return slice_max > 0.0


func random_slice() -> float:
	return randf_range(slice_min, maxf(slice_min, slice_max))


func random_pitch() -> float:
	return randf_range(pitch_min, pitch_max)
