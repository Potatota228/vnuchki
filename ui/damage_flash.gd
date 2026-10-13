extends CanvasLayer
## Красная вспышка по краям экрана при получении урона.
## Слушает JuiceFX.damage_flashed, так что вызывать её можно откуда угодно.

@export var peak_intensity: float = 0.9
@export var fade_time: float = 0.35 ## за сколько секунд вспышка гаснет полностью
@export var pulse_on_flash: float = 0.0 ## пульсация во время вспышки (0 = без неё)

var _value: float = 0.0

@onready var _vignette: ColorRect = $Vignette


func _ready() -> void:
	JuiceFX.damage_flashed.connect(_on_damage_flashed)
	_apply()


func _process(delta: float) -> void:
	if _value <= 0.0:
		return
	_value = maxf(_value - delta / fade_time * peak_intensity, 0.0)
	_apply()


func _on_damage_flashed(strength: float) -> void:
	_value = maxf(_value, peak_intensity * strength)
	_apply()


func _apply() -> void:
	var mat := _vignette.material as ShaderMaterial
	mat.set_shader_parameter("intensity", _value)
	mat.set_shader_parameter("pulse_amount", pulse_on_flash)
