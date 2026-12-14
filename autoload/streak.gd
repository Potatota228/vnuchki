extends Node
## Streak (автозагрузка): стрик убийств, его уровни и затухание.
## Уровни чередуют бонусы: поле удара → урон → поле → урон → поле.
## Бабка не хранит бонусы у себя, а спрашивает множители здесь.

signal streak_changed(value: float, level: int)
signal level_changed(new_level: int, old_level: int)
signal burned

@export_group("Уровни")
## Сколько убийств подряд нужно для каждого уровня.
@export var thresholds: PackedInt32Array = PackedInt32Array([8, 16, 32, 64, 128])
## true: 1-й уровень даёт поле, 2-й урон и т.д. false: наоборот.
@export var first_bonus_is_area: bool = true
## Потолок счётчика: последний порог × это. 1.25 → 160 при пороге 128.
## Даёт на последнем уровне такой же запас, как на остальных.
@export var cap_mult: float = 1.25

@export_group("Бонусы за уровень")
@export var area_radius_mult_per_step: float = 1.2
@export var area_angle_bonus_per_step: float = 20.0 ## градусов
@export var damage_mult_per_step: float = 1.35

@export_group("Затухание")
## Сколько секунд без попаданий клюкой до начала утечки.
@export var decay_delay: float = 2.0
## Скорость утечки полосы, убийств в секунду.
@export var drain_per_second: float = 6.0

var value: float = 0.0
var level: int = 0
var time_since_hit: float = 0.0


func add_kill(count: int = 1) -> void:
	_set_value(value + count)


## Попадание клюкой поддерживает стрик, даже если зомби выжил.
func register_hit() -> void:
	time_since_hit = 0.0


## Укус: стрик сгорает. fraction = 1 — целиком, 0.5 — пополам.
func burn(fraction: float = 1.0) -> void:
	time_since_hit = 0.0
	_set_value(value * (1.0 - clampf(fraction, 0.0, 1.0)))
	burned.emit()


func set_value(new_value: float) -> void:
	register_hit()
	_set_value(new_value)


func reset() -> void:
	set_value(0.0)


func _physics_process(delta: float) -> void:
	# Физическое время масштабируется, поэтому во время хитстопа стрик не утекает.
	if value <= 0.0:
		return
	time_since_hit += delta
	if time_since_hit >= decay_delay:
		_set_value(maxf(value - drain_per_second * delta, 0.0))


func _set_value(new_value: float) -> void:
	value = clampf(new_value, 0.0, get_cap())
	var new_level := _level_for(value)
	if new_level != level:
		var old_level := level
		level = new_level
		level_changed.emit(level, old_level)
	streak_changed.emit(value, level)


func _level_for(v: float) -> int:
	var result := 0
	for t in thresholds:
		if v >= t:
			result += 1
		else:
			break
	return result


# --- Для HUD ---------------------------------------------------------------

func get_cap() -> float:
	return thresholds[-1] * cap_mult if thresholds.size() > 0 else 0.0


func max_level() -> int:
	return thresholds.size()


## Какой бонус даёт уровень lvl (1..max_level): true = поле, false = урон.
func is_area_level(lvl: int) -> bool:
	return ((lvl - 1) % 2 == 0) == first_bonus_is_area


## Прогресс 0..1 от порога текущего уровня до следующего.
func level_progress() -> float:
	if level >= max_level():
		return 1.0
	var floor_value := 0.0 if level == 0 else float(thresholds[level - 1])
	var ceil_value := float(thresholds[level])
	return clampf((value - floor_value) / (ceil_value - floor_value), 0.0, 1.0)


## 0..1: насколько разогнан стрик. Для тряски, виньетки, цифр.
func get_intensity() -> float:
	return float(level) / max_level() if max_level() > 0 else 0.0


# --- Множители для удара -----------------------------------------------

func get_arc_radius_mult() -> float:
	return pow(area_radius_mult_per_step, _steps(true))


func get_arc_angle_bonus() -> float:
	return area_angle_bonus_per_step * _steps(true)


func get_damage_mult() -> float:
	return pow(damage_mult_per_step, _steps(false))


func _steps(area: bool) -> int:
	var n := 0
	for lvl in range(1, level + 1):
		if is_area_level(lvl) == area:
			n += 1
	return n
