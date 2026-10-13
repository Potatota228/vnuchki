class_name Gate
extends StaticBody2D
## Калитка поперёк дороги. Открывается удержанием «interact» (E) open_time секунд:
## бабка в это время стоит и не бьёт; отпустила — пауза; укус — прогресс в ноль.
## При подходе (approach_distance по дороге) вылезает толпа, при первом нажатии —
## добавка «на шум». Через закрытую калитку проходят только зомби.

signal opened(gate: Gate)

@export_group("Калитка")
@export var open_time: float = 5.0
## На каком расстоянии от линии калитки (вперёд-назад) можно её открывать.
@export var interact_depth: float = 80.0
## Встать точно поперёк дороги (по центру, перпендикулярно, по ширине дороги).
@export var snap_to_road: bool = true
@export var width: float = 320.0

@export_group("Толпа")
@export var crowd_size: int = 40
## Сколько прибегает «на шум», когда бабка начинает открывать.
@export var reinforcement_size: int = 10
## За сколько пикселей по дороге до калитки вылезает основная толпа.
@export var approach_distance: float = 550.0

@export_group("Вид")
@export var plank_color: Color = Color(0.55, 0.38, 0.2)
@export var post_color: Color = Color(0.25, 0.16, 0.09)
@export var bar_color: Color = Color(1.0, 0.85, 0.3)

enum State { LOCKED, OPEN }

var state: State = State.LOCKED
var progress: float = 0.0
var road_offset: float = 0.0

var _crowd_spawned: bool = false
var _reinforced: bool = false
var _holding: bool = false
var _near: bool = false
var _open_anim: float = 0.0
var _road: Road
var _spawner: ZombieSpawner
var _grandma: Grandma

@onready var _collision: CollisionShape2D = $Collision
@onready var _ui: Node2D = $Ui
@onready var _prompt: Label = $Ui/Prompt


func _ready() -> void:
	add_to_group("gates")
	_road = get_tree().get_first_node_in_group("road") as Road
	_spawner = get_tree().get_first_node_in_group("spawner") as ZombieSpawner
	_grandma = get_tree().get_first_node_in_group("player") as Grandma
	if _road:
		road_offset = _road.get_offset(global_position)
		if snap_to_road:
			global_position = _road.sample(road_offset)
			global_rotation = _road.get_direction(road_offset).angle() + PI / 2.0
			width = _road.width + 24.0
	# Форма у каждой калитки своя, иначе все экземпляры делят одну.
	var shape := RectangleShape2D.new()
	shape.size = Vector2(width, 18.0)
	_collision.shape = shape
	_ui.rotation = -rotation
	_prompt.visible = false
	if _grandma:
		_grandma.bitten.connect(_on_grandma_bitten)


func is_open() -> bool:
	return state == State.OPEN


func _physics_process(delta: float) -> void:
	if state == State.OPEN:
		if _open_anim < 1.0:
			_open_anim = minf(_open_anim + delta / 0.35, 1.0)
			queue_redraw()
		return
	if _grandma == null or _grandma.is_dead():
		_set_holding(false)
		return

	if not _crowd_spawned and _road and _road.get_offset(_grandma.global_position) >= road_offset - approach_distance:
		_crowd_spawned = true
		if _spawner:
			_spawner.spawn_crowd(crowd_size)

	var local := to_local(_grandma.global_position)
	_near = absf(local.y) <= interact_depth and absf(local.x) <= width * 0.5
	_prompt.visible = _near and not _holding
	_set_holding(_near and Input.is_action_pressed("interact"))

	if _holding:
		if not _reinforced:
			_reinforced = true
			if _spawner:
				_spawner.spawn_crowd(reinforcement_size)
		progress += delta
		if progress >= open_time:
			_open()
	queue_redraw()


func _set_holding(value: bool) -> void:
	if value == _holding:
		return
	_holding = value
	if _grandma:
		_grandma.set_busy(value)


func _on_grandma_bitten() -> void:
	if state == State.LOCKED:
		progress = 0.0
		queue_redraw()


func _open() -> void:
	state = State.OPEN
	progress = open_time
	_set_holding(false)
	_prompt.visible = false
	_collision.set_deferred("disabled", true)
	JuiceFX.add_trauma(0.25)
	opened.emit(self)


func _draw() -> void:
	var half := width * 0.5
	draw_rect(Rect2(-half - 10, -12, 20, 24), post_color)
	draw_rect(Rect2(half - 10, -12, 20, 24), post_color)
	if _open_anim < 1.0:
		var alpha := 1.0 - _open_anim
		var squash := 1.0 - _open_anim
		var boards := 8
		var board_w := (width - 20.0) / boards
		for i in boards:
			var x := -half + 10.0 + i * board_w
			var c := plank_color.darkened(0.12 * (i % 2))
			c.a = alpha
			draw_rect(Rect2(x + 2, -7 * squash, board_w - 4, 14 * squash), c)
	if state == State.LOCKED and (progress > 0.0 or _near):
		# Полоска прогресса — всегда горизонтально над калиткой.
		draw_set_transform(Vector2.ZERO, -rotation)
		var bar := Rect2(-60, -80, 120, 12)
		draw_rect(bar.grow(2), Color(0, 0, 0, 0.8))
		var fill := bar
		fill.size.x *= clampf(progress / open_time, 0.0, 1.0)
		draw_rect(fill, bar_color)
		draw_set_transform(Vector2.ZERO, 0.0)
