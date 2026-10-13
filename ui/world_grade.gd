extends CanvasLayer
## Цветокоррекция мира под уровень стрика.
## Уровень 0 — приглушённый мир, максимальный — перекрученный и «жжёный».
## При взятии нового уровня — короткий импульс пересвета и аберрации.

@export_group("Уровень 0")
@export var saturation_min: float = 0.7
@export var contrast_min: float = 1.0

@export_group("Максимальный уровень")
@export var saturation_max: float = 1.7
@export var contrast_max: float = 1.3
@export var burn_max: float = 0.75
## Аберрация включается только на последнем уровне.
@export var aberration_max_level: float = 2.0

@export_group("Переходы")
@export var lerp_speed: float = 3.0
## При укусе мир мгновенно сереет, а не плавно — потеря стрика должна ощущаться.
@export var snap_on_burn: bool = true
@export var pulse_exposure: float = 0.6 ## насколько пересвечивает в момент взятия уровня
@export var pulse_aberration: float = 4.0
@export var pulse_time: float = 0.25

var _intensity: float = 0.0
var _pulse: float = 0.0

@onready var _rect: ColorRect = $Grade


func _ready() -> void:
	Streak.level_changed.connect(_on_level_changed)
	Streak.burned.connect(_on_burned)
	_intensity = Streak.get_intensity()
	_apply()


func _process(delta: float) -> void:
	_intensity = lerpf(_intensity, Streak.get_intensity(), minf(lerp_speed * delta, 1.0))
	_pulse = maxf(_pulse - delta / pulse_time, 0.0)
	_apply()


func _on_level_changed(new_level: int, old_level: int) -> void:
	if new_level > old_level:
		_pulse = 1.0


func _on_burned() -> void:
	if snap_on_burn:
		_intensity = 0.0
		_pulse = 0.0
		_apply()


func _apply() -> void:
	var t := _intensity
	var at_max := 1.0 if Streak.level >= Streak.max_level() else 0.0
	var mat := _rect.material as ShaderMaterial
	mat.set_shader_parameter("saturation", lerpf(saturation_min, saturation_max, t))
	mat.set_shader_parameter("contrast", lerpf(contrast_min, contrast_max, t))
	mat.set_shader_parameter("burn", burn_max * t)
	mat.set_shader_parameter("exposure", 1.0 + pulse_exposure * _pulse)
	mat.set_shader_parameter("aberration", aberration_max_level * at_max + pulse_aberration * _pulse)
