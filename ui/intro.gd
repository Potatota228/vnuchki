extends Control

const LINES := [
	"Что-то случилось...",
	"Нашу деревню заполонили мертвецы!",
	"Мне нужно добраться до дома и защитить моих внучков!",
]
const FIRST_LEVEL := "res://levels/level_01/level_01.tscn"

var _line_index := 0

@onready var _caption: Label = %Caption
@onready var _picture: TextureRect = %Picture
@onready var _next: Button = %Next


func _ready() -> void:
	_next.pressed.connect(_advance)
	_show_line()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept", false):
		get_viewport().set_input_as_handled()
		_advance()


func _advance() -> void:
	if _line_index == LINES.size() - 1:
		_next.disabled = true
		var error := get_tree().change_scene_to_file(FIRST_LEVEL)
		if error != OK:
			_next.disabled = false
			push_error("Не удалось открыть первый уровень: %s" % error_string(error))
		return
	_line_index += 1
	_show_line()


func _show_line() -> void:
	var last := _line_index == LINES.size() - 1
	_caption.text = LINES[_line_index]
	_picture.visible = last
	_next.text = "Начать игру" if last else "Далее"
