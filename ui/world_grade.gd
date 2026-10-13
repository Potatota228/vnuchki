extends CanvasLayer
## Постобработка мира под уровень стрика + дизеринг.
## Уровень 0 — приглушённый мир; с ростом стрика — холодное «трупное» тонирование
## и контраст; на последнем уровне — кислотная аберрация.
## При взятии уровня — импульс пересвета; при укусе — мгновенное посерение.

@export_group("Дизеринг")
@export var dither_enabled: bool = true
@export var pixel_size: float = 2.0 ## крупный вариант: 3
@export var color_levels: float = 5.0 ## крупный вариант: 4
@export_enum("2x2:2", "4x4:4", "8x8:8") var bayer_size: int = 4 ## крупный вариант: 8x8
@export_range(0.0, 1.0) var dither_strength: float = 1.0

@export_group("Уровень 0")
@export var saturation_min: float = 0.7
@export var contrast_min: float = 1.0

@export_group("Максимальный уровень")
@export var saturation_max: float = 1.0
@export var contrast_max: float = 1.4
@export var shadow_tint: Color = Color(0.34, 0.44, 0.68) ## синюшные тени
@export var highlight_tint: Color = Color(0.5, 0.64, 0.56) ## бледно-зелёные света
@export var split_tone_max: float = 1.0
@export var crunch_max: float = 0.45
## Зерно грязи. С дизерингом лучше 0: шум мерцает поверх сетки точек.
@export var grain_max: float = 0.0

@export_group("Кислота (последний уровень)")
@export var aberration_max_level: float = 6.0 ## пикселей на краях экрана
@export_range(0.0, 1.0) var aberration_wobble: float = 0.4 ## «дыхание» аберрации
@export var aberration_wobble_speed: float = 7.0

@export_group("Переходы")
@export var lerp_speed: float = 3.0
## При укусе мир мгновенно сереет, а не плавно — потеря стрика должна ощущаться.
@export var snap_on_burn: bool = true
@export var pulse_exposure: float = 0.6 ## насколько пересвечивает в момент взятия уровня
@export var pulse_aberration: float = 4.0
@export var pulse_time: float = 0.25

var _intensity: float = 0.0
var _pulse: float = 0.0
var _acid: float = 0.0 ## 0..1, плавно включается на последнем уровне
var _time: float = 0.0

@onready var _rect: ColorRect = $Grade


func _ready() -> void:
	Streak.level_changed.connect(_on_level_changed)
	Streak.burned.connect(_on_burned)
	_intensity = Streak.get_intensity()
	_apply()


func _process(delta: float) -> void:
	_time += delta
	var k := minf(lerp_speed * delta, 1.0)
	_intensity = lerpf(_intensity, Streak.get_intensity(), k)
	var acid_target := 1.0 if Streak.level >= Streak.max_level() else 0.0
	_acid = lerpf(_acid, acid_target, k)
	_pulse = maxf(_pulse - delta / pulse_time, 0.0)
	_apply()


func _on_level_changed(new_level: int, old_level: int) -> void:
	if new_level > old_level:
		_pulse = 1.0


func _on_burned() -> void:
	if snap_on_burn:
		_intensity = Streak.get_intensity()
		_acid = 1.0 if Streak.level >= Streak.max_level() else 0.0
		_pulse = 0.0
		_apply()


func _apply() -> void:
	var t := _intensity
	var mat := _rect.material as ShaderMaterial
	mat.set_shader_parameter("saturation", lerpf(saturation_min, saturation_max, t))
	mat.set_shader_parameter("contrast", lerpf(contrast_min, contrast_max, t))
	mat.set_shader_parameter("shadow_tint", shadow_tint)
	mat.set_shader_parameter("highlight_tint", highlight_tint)
	mat.set_shader_parameter("split_tone", split_tone_max * t)
	mat.set_shader_parameter("crunch", crunch_max * t)
	mat.set_shader_parameter("grain", grain_max * t)
	mat.set_shader_parameter("exposure", 1.0 + pulse_exposure * _pulse)

	var wobble := 1.0 + aberration_wobble * sin(_time * aberration_wobble_speed)
	mat.set_shader_parameter("aberration", aberration_max_level * _acid * wobble + pulse_aberration * _pulse)

	mat.set_shader_parameter("dither_enabled", dither_enabled)
	mat.set_shader_parameter("pixel_size", pixel_size)
	mat.set_shader_parameter("color_levels", color_levels)
	mat.set_shader_parameter("bayer_size", bayer_size)
	mat.set_shader_parameter("dither_strength", dither_strength)
	var camera := get_viewport().get_camera_2d()
	if camera:
		var top_left := camera.get_screen_center_position() - get_viewport().get_visible_rect().size * 0.5
		mat.set_shader_parameter("world_offset", top_left)
