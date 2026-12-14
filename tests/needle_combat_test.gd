extends Node
## Запуск: godot --headless --path . res://tests/needle_combat_test.tscn

@onready var root: Window = get_tree().root


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var first = load("res://levels/level_01/level_01.tscn").instantiate()
	root.add_child(first)
	var grandma := first.get_node("Entities/Grandma") as Grandma
	assert(not grandma.has_meat_pie and not grandma.has_cabbage_pie)
	first.get_node("Entities/CanePickup")._on_body_entered(grandma)
	assert(grandma.has_cane and grandma.has_cabbage_pie and not grandma.has_meat_pie)
	assert(not grandma.has_needles)
	first.queue_free()
	await get_tree().process_frame

	var second = load("res://levels/level_02/level_02.tscn").instantiate()
	root.add_child(second)
	second.set_process(false)
	grandma = second.get_node("Entities/Grandma") as Grandma
	grandma.set_physics_process(false)
	assert(grandma.has_cane and grandma.has_cabbage_pie and not grandma.has_meat_pie and not grandma.has_needles)
	var entities: Node = second.get_node("Entities")
	grandma._shoot_needle()
	assert(_needles(entities).is_empty())
	second.get_node("Entities/NeedlesPickup")._on_body_entered(grandma)
	assert(grandma.has_needles and grandma.has_cabbage_pie and grandma.has_meat_pie)
	assert(second.state == second.State.PAUSE)
	grandma._using_gamepad = true
	grandma._last_aim = Vector2.RIGHT
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	assert(click.is_action_pressed("shoot_needle"))
	grandma._unhandled_input(click)
	assert(_needles(entities).size() == 1)
	grandma._unhandled_input(click)
	assert(_needles(entities).size() == 1, "Cooldown must prevent a second shot")
	var needle: Node2D = _needles(entities)[0]
	needle.set_physics_process(false)
	var enemy := load("res://actors/zombie/zombie.tscn").instantiate() as Zombie
	entities.add_child(enemy)
	enemy.global_position = grandma.global_position + Vector2(120, 0)
	enemy.set_physics_process(false)
	var farther := load("res://actors/zombie/zombie.tscn").instantiate() as Zombie
	entities.add_child(farther)
	farther.global_position = grandma.global_position + Vector2(200, 0)
	farther.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().process_frame
	needle._physics_process(0.5)
	assert(enemy.hp == enemy.max_hp - grandma.needle_damage, "Swept shot must damage the first enemy")
	assert(farther.hp == farther.max_hp, "Shot must not pierce")
	assert(needle.is_queued_for_deletion())
	grandma._needle_left = 0.0
	grandma.set_busy(true)
	grandma._shoot_needle()
	assert(_needles(entities).size() == 1, "Busy player cannot shoot")
	await get_tree().process_frame
	grandma.set_busy(false)
	grandma._shoot_needle()
	needle = _needles(entities)[0]
	needle.set_physics_process(false)
	needle.launch(Vector2.ZERO, Vector2.UP, 25)
	needle._physics_process(2.0)
	assert(needle.is_queued_for_deletion(), "Missed shot must expire")
	await get_tree().process_frame
	Input.action_press("shoot_needle")
	grandma._physics_process(grandma.needle_cooldown)
	assert(_needles(entities).size() == 1, "Holding RMB must fire when ready")
	grandma._physics_process(grandma.needle_cooldown * 0.5)
	assert(_needles(entities).size() == 1, "Holding RMB must respect cooldown")
	grandma._physics_process(grandma.needle_cooldown * 0.5)
	assert(_needles(entities).size() == 2, "Holding RMB must repeat shots")
	Input.action_release("shoot_needle")
	grandma._physics_process(grandma.needle_cooldown)
	assert(_needles(entities).size() == 2, "Releasing RMB must stop firing")
	print("PASS: held RMB repeats shots with cooldown; release stops firing")
	second.queue_free()
	await get_tree().process_frame
	for height in [0.0, -22.0, -40.0]:
		await _check_hit(Vector2(0, height), Vector2.RIGHT, "res://actors/zombie/zombie.tscn", true)
	await _check_hit(Vector2(0, -65), Vector2.RIGHT, "res://actors/zombie/zombie.tscn", false)
	await _check_hit(Vector2(0, -140), Vector2(1, 1).normalized(), "res://actors/zombie/zombie.tscn", true)
	await _check_hit(Vector2(120, -22), Vector2.RIGHT, "res://actors/zombie/zombie.tscn", true)
	await _check_hit(Vector2(0, -86), Vector2.RIGHT, "res://actors/boss/boss.tscn", true)
	await _check_hit(Vector2(0, -22), Vector2.RIGHT, "res://actors/zombie/zombie.tscn", false, true)
	print("PASS: level pickups, RMB, cooldown, swept damage, first target, busy guard, range cleanup")
	print("PASS: feet, torso, head, near miss, diagonal, point blank, boss head, wall blocking")
	get_tree().quit()


func _check_hit(origin: Vector2, direction: Vector2, enemy_path: String, expected_hit: bool, wall: bool = false) -> void:
	var world := Node2D.new()
	root.add_child(world)
	var enemy := load(enemy_path).instantiate() as Zombie
	enemy.damage_number_scene = null
	enemy.splatter_scene = null
	world.add_child(enemy)
	enemy.position = Vector2(120, 0)
	enemy.set_physics_process(false)
	if wall:
		var barrier := StaticBody2D.new()
		barrier.collision_layer = 4
		barrier.collision_mask = 0
		var shape := CollisionShape2D.new()
		var rectangle := RectangleShape2D.new()
		rectangle.size = Vector2(10, 200)
		shape.shape = rectangle
		barrier.add_child(shape)
		world.add_child(barrier)
		barrier.position = Vector2(60, -30)
	var shot = load("res://actors/needle/needle.tscn").instantiate()
	world.add_child(shot)
	shot.launch(origin, direction, 25)
	shot.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().process_frame
	shot._physics_process(0.5)
	assert(enemy.hp == enemy.max_hp - (25 if expected_hit else 0), "Wrong damage at %s toward %s, wall=%s" % [origin, direction, wall])
	if expected_hit or wall:
		assert(shot.is_queued_for_deletion())
	world.queue_free()
	await get_tree().process_frame


func _needles(parent: Node) -> Array[Node]:
	return parent.get_children().filter(func(node: Node) -> bool: return node.scene_file_path == "res://actors/needle/needle.tscn")
