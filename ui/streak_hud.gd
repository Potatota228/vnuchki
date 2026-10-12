extends CanvasLayer
## HUD стрика: плашки уровней, полоса до следующего уровня, красная виньетка.

@export_group("Виньетка")
@export var max_vignette: float = 0.85 ## интенсивность на максимальном уровне
@export var vignette_lerp_speed: float = 4.0
@export var max_pulse: float = 0.35 ## пульсация на максимальном уровне

@export_group("Цвета")
@export var pip_off_color: Color = Color(1, 1, 1, 0.25)
@export var pip_area_color: Color = Color(0.55, 0.85, 1.0)
@export var pip_damage_color: Color = Color(1.0, 0.55, 0.3)
@export var bar_low_color: Color = Color(1.0, 0.9, 0.5)
@export var bar_high_color: Color = Color(0.9, 0.1, 0.1)

var _pips: Array[Label] = []
var _bar_fill := StyleBoxFlat.new()
var _vignette_value: float = 0.0

@onready var _vignette: ColorRect = $Vignette
@onready var _info: Label = $Panel/Info
@onready var _pips_box: HBoxContainer = $Panel/Pips
@onready var _bar: ProgressBar = $Panel/Bar


func _ready() -> void:
	_bar.add_theme_stylebox_override("fill", _bar_fill)
	for lvl in range(1, Streak.max_level() + 1):
		var pip := Label.new()
		pip.text = "ПОЛЕ" if Streak.is_area_level(lvl) else "УРОН"
		pip.add_theme_font_size_override("font_size", 12)
		pip.custom_minimum_size = Vector2(64, 0)
		pip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pips_box.add_child(pip)
		_pips.append(pip)
	Streak.streak_changed.connect(_on_streak_changed)
	_on_streak_changed(Streak.value, Streak.level)


func _process(delta: float) -> void:
	var target := Streak.get_intensity() * max_vignette
	_vignette_value = lerpf(_vignette_value, target, minf(vignette_lerp_speed * delta, 1.0))
	var mat := _vignette.material as ShaderMaterial
	mat.set_shader_parameter("intensity", _vignette_value)
	mat.set_shader_parameter("pulse_amount", max_pulse * Streak.get_intensity())


func _on_streak_changed(value: float, level: int) -> void:
	_info.text = "СТРИК  %d" % int(value)
	_bar.value = Streak.level_progress()
	_bar_fill.bg_color = bar_low_color.lerp(bar_high_color, Streak.get_intensity())
	for i in _pips.size():
		var lvl := i + 1
		if lvl <= level:
			_pips[i].modulate = pip_area_color if Streak.is_area_level(lvl) else pip_damage_color
		else:
			_pips[i].modulate = pip_off_color
