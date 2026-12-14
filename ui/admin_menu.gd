extends CanvasLayer

const CampaignLevel = preload("res://levels/level_01/level.gd")
const LEVEL_PATHS := [
	"res://levels/level_01/level_01.tscn",
	"res://levels/level_02/level_02.tscn",
	"res://levels/level_03/level_03.tscn",
]

var _immortal: bool = false
var _was_paused: bool = false
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _changing_scene: bool = false

@onready var _overlay: Control = $Overlay
@onready var _heal: Button = %Heal
@onready var _god_mode: CheckButton = %GodMode
@onready var _wave: OptionButton = %Wave
@onready var _wave_jump: Button = %WaveJump
@onready var _streak: SpinBox = %StreakValue
@onready var _level: OptionButton = %Level
@onready var _resume: Button = %Resume


func _ready() -> void:
	for i in LEVEL_PATHS.size():
		_level.add_item("Уровень %d" % (i + 1))
	_heal.pressed.connect(_heal_grandma)
	_god_mode.toggled.connect(_set_immortal)
	_wave_jump.pressed.connect(_jump_to_wave)
	%SetStreak.pressed.connect(_set_streak)
	%LevelJump.pressed.connect(_jump_to_level)
	_resume.pressed.connect(_close_menu)
	get_tree().scene_changed.connect(_apply_immortality)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var toggle := key.physical_keycode == KEY_QUOTELEFT or key.keycode == KEY_QUOTELEFT or key.unicode == 0x7E
	if not toggle and not (_overlay.visible and key.keycode == KEY_ESCAPE):
		return
	if _current_level() == null and not _overlay.visible:
		return
	get_viewport().set_input_as_handled()
	if _changing_scene:
		return
	if _overlay.visible:
		_close_menu()
	else:
		_open_menu()


func _current_level() -> CampaignLevel:
	return get_tree().current_scene as CampaignLevel


func _open_menu() -> void:
	var level := _current_level()
	var tree := get_tree()
	_was_paused = tree.paused
	_previous_mouse_mode = Input.mouse_mode
	tree.paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_wave.clear()
	for i in level.waves.size():
		_wave.add_item("Волна %d" % (i + 1))
	_wave_jump.disabled = _wave.item_count == 0
	if _wave.item_count > 0:
		_wave.select(clampi(level.wave - 1, 0, _wave.item_count - 1))
	_level.select(LEVEL_PATHS.find(level.scene_file_path))
	_streak.max_value = Streak.get_cap()
	_streak.set_value_no_signal(Streak.value)
	var grandma := level.get_grandma()
	_heal.disabled = grandma.is_dead() or grandma.hp >= grandma.max_hp
	_god_mode.set_pressed_no_signal(_immortal)
	_overlay.show()
	_resume.grab_focus()


func _close_menu() -> void:
	if _changing_scene or not _overlay.visible:
		return
	_wave.get_popup().hide()
	_level.get_popup().hide()
	_overlay.hide()
	get_tree().paused = _was_paused
	Input.mouse_mode = _previous_mouse_mode


func _heal_grandma() -> void:
	var level := _current_level()
	if level == null:
		return
	var grandma := level.get_grandma()
	grandma.heal(grandma.max_hp)
	_heal.disabled = true


func _set_immortal(enabled: bool) -> void:
	_immortal = enabled
	_apply_immortality()


func _apply_immortality() -> void:
	var level := _current_level()
	if level != null:
		level.get_grandma().immortal = _immortal


func _set_streak() -> void:
	if _changing_scene:
		return
	_streak.apply()
	Streak.set_value(_streak.value)


func _jump_to_wave() -> void:
	var level := _current_level()
	if level != null and _wave.selected >= 0:
		_change_scene(level.scene_file_path, _wave.selected + 1)


func _jump_to_level() -> void:
	if _level.selected >= 0:
		_change_scene(LEVEL_PATHS[_level.selected])


func _change_scene(path: String, wave_number: int = 0) -> void:
	if _changing_scene:
		return
	var health := _current_level().get_grandma().hp
	var streak_value := Streak.value
	var tree := get_tree()
	_changing_scene = true
	var error := tree.change_scene_to_file(path)
	if error != OK:
		_changing_scene = false
		push_error("Не удалось открыть уровень: " + path)
		return
	await tree.scene_changed
	if wave_number > 0:
		var level := _current_level()
		level.start_at_wave(wave_number)
		var grandma := level.get_grandma()
		if health > 0:
			grandma.hp = mini(health, grandma.max_hp)
			grandma.hp_changed.emit(grandma.hp, grandma.max_hp)
		Streak.set_value(streak_value)
	_previous_mouse_mode = Input.MOUSE_MODE_VISIBLE
	_changing_scene = false
	_close_menu()
