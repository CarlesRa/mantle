class_name EnemyOne
extends CharacterBody2D

const GRAVITY_SETTING: String = "physics/2d/default_gravity"
## Physics layer 2: player. Colliding with it keeps the enemy from walking through him.
const PLAYER_LAYER: int = 1 << 1
const ANIM_IDLE: StringName = &"idle"
const ANIM_WALK: StringName = &"walk"
const ANIM_ATTACK: StringName = &"attack"
const ANIM_HIT: StringName = &"hit"
const ANIM_DEATH: StringName = &"death"



## Horizontal speed in px/s.
@export var move_speed: float = 60.0
## Maximum downward speed in px/s.
@export var max_fall_speed: float = 800.0
## Side the enemy faces when the level starts.
@export_enum("Right:1", "Left:-1") var initial_direction: int = 1

## When true, the enemy guards its spot instead of patrolling or chasing.
@export var stationary: bool = false
## Hits needed to defeat the enemy.
@export var max_health: int = 2
## Seconds of immunity after taking a hit.
@export var invulnerability_time: float = 0.3
## Knockback applied when the enemy is hit.
@export var hit_knockback: Vector2 = Vector2(120.0, 120.0)

## Facing direction: 1.0 is right, -1.0 is left.
var direction: float = 1.0
var gravity: float = float(ProjectSettings.get_setting(GRAVITY_SETTING))
var health: int
var is_dead: bool = false

var _visuals: Node2D
var _sprite: AnimatedSprite2D
var _wall_ray: RayCast2D
var _player_ray: RayCast2D
var _floor_ray: RayCast2D
var _attack_hitbox: Area2D
var _hurtbox: Hurtbox
var _state_machine: StateMachine
var _invulnerable_left: float = 0.0
##Player enemy Spotted
var target: Node2D

func _enter_tree() -> void:
	_visuals = $Visuals
	_sprite = $Visuals/AnimatedSprite2D
	_wall_ray = $Visuals/WallRay
	_floor_ray = $Visuals/FloorRay
	_player_ray = $Visuals/PlayerRay
	_attack_hitbox = $Visuals/AttackHitBox
	_state_machine = $StateMachine
	collision_mask |= PLAYER_LAYER
	_ensure_hurtbox()


func _ready() -> void:
	health = maxi(max_health, 1)
	face(float(initial_direction))
	EventBus.player_died.connect(_on_player_died)


## Creates the damage target at runtime so saving the scene in the editor
## cannot remove it. The player's Hitbox only damages Hurtbox areas.
func _ensure_hurtbox() -> void:
	_hurtbox = _visuals.get_node_or_null("Hurtbox") as Hurtbox
	if _hurtbox == null:
		_hurtbox = Hurtbox.new()
		_hurtbox.name = "Hurtbox"
		_visuals.add_child(_hurtbox)
	_hurtbox.owner_entity = self
	_hurtbox.collision_layer = 8 # hurtbox
	_hurtbox.collision_mask = 0

	var collision := _hurtbox.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collision == null:
		collision = CollisionShape2D.new()
		collision.name = "CollisionShape2D"
		_hurtbox.add_child(collision)
	if collision.shape == null:
		var shape := RectangleShape2D.new()
		shape.size = Vector2(24, 36)
		collision.shape = shape
	collision.position = Vector2(0, -18)


func _exit_tree() -> void:
	if EventBus.player_died.is_connected(_on_player_died):
		EventBus.player_died.disconnect(_on_player_died)


func _on_player_died() -> void:
	target = null
	if is_instance_valid(_attack_hitbox):
		_attack_hitbox.set_deferred(&"monitoring", false)
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_invulnerable_left = maxf(_invulnerable_left - delta, 0.0)
	if not is_on_floor():
		velocity.y += gravity * delta
		velocity.y = minf(velocity.y, max_fall_speed)

	move_and_slide()

## Returns true when there is a wall ahead, or no floor ahead while on the ground.
func should_turn() -> bool:	
	_wall_ray.force_raycast_update()
	_floor_ray.force_raycast_update()
	if _wall_ray.is_colliding():
		return true
	return is_on_floor() and not _floor_ray.is_colliding()

## Returns true when the player is in front, within reach and not behind a wall.
func can_see_player() -> bool:
	_player_ray.force_raycast_update()
	var collider := _player_ray.get_collider()
	if collider is Player:
		target = collider
		return true
	return false

## Flips the facing direction.
func turn_around() -> void:
	face(-direction)

## Faces the sign of new_direction. Zero keeps the current side.
func face(new_direction: float) -> void:
	if is_zero_approx(new_direction):
		return
	direction = signf(new_direction)
	_visuals.scale.x = direction

## Plays an animation only if the current SpriteFrames has it.
func play_animation(anim_name: StringName) -> void:
	if _sprite.sprite_frames and _sprite.sprite_frames.has_animation(anim_name):
		_sprite.play(anim_name)

## Returns true when anim_name is not the current animation or has stopped playing.
func is_animation_finished(anim_name: StringName) -> bool:
	return _sprite.animation != anim_name or not _sprite.is_playing()


## Seconds the animation takes at its current frame speed.
func get_animation_duration(animation: StringName) -> float:
	var frames: SpriteFrames = _sprite.sprite_frames
	if not frames or not frames.has_animation(animation):
		return 0.0
	return frames.get_frame_count(animation) / maxf(frames.get_animation_speed(animation), 1.0)

## Stop all collision with other object
func disable_collision() -> void:
	set_physics_process(false)
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	$CollisionShape2D.set_deferred(&"disabled", true)
	_attack_hitbox.set_deferred(&"monitoring", false)

## Returns the frame index of the current animation.
func get_animation_frame() -> int:
	return _sprite.frame

## Calls take_hit on every body inside the attack hitbox that implements it.
func strike(damage: int) -> void:
	for body: Node2D in _attack_hitbox.get_overlapping_bodies():
		if body.has_method(&"take_hit"):
			body.call(&"take_hit", global_position, damage)


## Called by Hurtbox when a player hitbox reaches the enemy.
func receive_hit(hit_data: HitData) -> void:
	take_hit(hit_data.source_position, hit_data.damage)


## Damages the enemy, knocks it back and enters Hit or Death.
## Also used by world traps that call take_hit() on bodies.
func take_hit(source_position: Vector2, damage: int = 1) -> void:
	if is_dead or _invulnerable_left > 0.0:
		return

	health = maxi(health - damage, 0)
	_invulnerable_left = invulnerability_time

	var side: float = signf(global_position.x - source_position.x)
	if is_zero_approx(side):
		side = direction
	face(side)
	velocity.x = side * hit_knockback.x
	if is_on_floor():
		velocity.y = -hit_knockback.y

	if health <= 0:
		die()
		return
	_state_machine.change_to(EnemyOneStates.HIT)


## Kills the enemy right away, for scripted events such as traps.
func die() -> void:
	if is_dead:
		return
	is_dead = true
	health = 0
	velocity = Vector2.ZERO
	if is_instance_valid(_hurtbox):
		_hurtbox.set_deferred(&"monitorable", false)
		_hurtbox.set_deferred(&"monitoring", false)
	_state_machine.change_to(EnemyOneStates.DEATH)
