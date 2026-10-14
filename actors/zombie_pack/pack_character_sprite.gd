class_name PackCharacterSprite
extends Sprite2D
## Спрайт персонажа из ассет-пака «2D HD Zombie Rural Tileset».
## Лист анимации: 15 кадров в ряд × 8 рядов-направлений, кадр 128×128.
## Ряды по часовой от «вправо»: E, SE, S, SW, W, NW, N, NE — то есть ряд = round(угол / 45°).
## Работает и для зомби (сам смотрит на родителя-Zombie), и вручную через play()/face().

const PACK := "res://2D HD Zombie Rural Tileset/Animations/Spritesheets"
const FRAMES := 15
const DIRS := 8

## Вид персонажа: папка в паке («RuralZombie 1»…«RuralZombie 5», «Survivor 2»).
## Пусто = случайный зомби 1–5.
@export var character: String = ""
@export var with_shadow: bool = false
@export var fps: float = 14.0
## Скорость, при которой анимация ходьбы играет с нормальной скоростью (дальше — быстрее).
@export var reference_speed: float = 75.0

var _anim: String = ""
var _one_shot: bool = false
var _frame_f: float = 0.0
var _dir: int = 2 ## смотрит «на камеру» (S)
var _textures: Dictionary = {}
var _zombie: Zombie


func _ready() -> void:
	if character == "":
		character = "RuralZombie %d" % randi_range(1, 5)
	hframes = FRAMES
	vframes = DIRS
	centered = true
	offset = Vector2(-2, -19) # ноги персонажа — на тень в точке (0, 0) (подобрано по рендеру)
	_zombie = get_parent().get_parent() as Zombie if get_parent() else null
	if _zombie:
		_zombie.damaged.connect(func(_a): play("TakeDamage", true))
		_zombie.alerted.connect(func(): play("Taunt", true))
	play("Idle")
	_frame_f = randf() * FRAMES # чтобы толпа не шагала в ногу


## Запустить анимацию (имя как в паке: Walk, Run, Idle, Attack1, TakeDamage, Taunt, WakeUp, Die…).
## one_shot: проиграть один раз и вернуться к автоматическому выбору.
func play(anim: String, one_shot: bool = false) -> void:
	if anim == _anim and not one_shot:
		return
	var tex := _texture(anim)
	if tex == null:
		return
	_anim = anim
	_one_shot = one_shot
	texture = tex
	if one_shot:
		_frame_f = 0.0


## Повернуть лицом по направлению вектора.
func face(direction: Vector2) -> void:
	if direction.length_squared() > 0.01:
		_dir = posmod(roundi(direction.angle() / (PI / 4.0)), DIRS)


func _process(delta: float) -> void:
	var speed_mult := 1.0
	if _zombie:
		var v := _zombie.velocity
		if not _one_shot:
			if _zombie.is_attacking():
				play("Attack1")
			elif v.length() < 8.0:
				play("Idle")
			elif _zombie.is_runner:
				play("Run")
			else:
				play("Walk")
		if v.length() > 8.0:
			face(v)
			speed_mult = clampf(v.length() / reference_speed, 0.6, 2.0)
		elif is_instance_valid(_zombie.target):
			face(_zombie.target.global_position - _zombie.global_position)
	_frame_f += delta * fps * speed_mult
	if _one_shot and _frame_f >= FRAMES:
		_one_shot = false
		_anim = ""
		_frame_f = 0.0
	frame = _dir * FRAMES + (int(_frame_f) % FRAMES)


func _texture(anim: String) -> Texture2D:
	var key := anim
	if _textures.has(key):
		return _textures[key]
	var path := "%s/%s/%s/%s%s.png" % [PACK, "With shadow" if with_shadow else "Shadowless",
		character, anim, "" if with_shadow else "_Shadowless"]
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_textures[key] = tex
	return tex
