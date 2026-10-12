class_name Splatter
extends CPUParticles2D
## Брызги при смерти зомби. Одноразовые, удаляют себя сами.


## Выстрелить брызгами в сторону dir (от бабки).
func burst(dir: Vector2) -> void:
	direction = dir
	one_shot = true
	emitting = true
	finished.connect(queue_free)
