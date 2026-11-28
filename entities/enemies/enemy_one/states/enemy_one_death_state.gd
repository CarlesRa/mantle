class_name EnemyOneDeathState
extends EnemyOneState

## Extra seconds the corpse stays fully visible before fading.
@export var fade_delay: float = 0.1
## Seconds spent fading the corpse out before removing it.
@export var fade_duration: float = 0.4


func enter() -> void:
	enemy.velocity.x = 0.0
	enemy.disable_collision()
	enemy.play_animation(EnemyOne.ANIM_DEATH)
	_fade_and_remove()


func _fade_and_remove() -> void:
	var delay: float = enemy.get_animation_duration(EnemyOne.ANIM_DEATH) + fade_delay
	var tween: Tween = enemy.create_tween()
	tween.tween_interval(delay)
	tween.tween_property(enemy, "modulate:a", 0.0, fade_duration)
	tween.tween_callback(enemy.queue_free)
