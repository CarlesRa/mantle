class_name BossArena
extends Node2D

const ARENA_LEFT: float = 0.0
const ARENA_RIGHT: float = 1152.0
const ARENA_TOP: float = 0.0
const ARENA_BOTTOM: float = 648.0
const CAMERA_SMOOTH_SPEED: float = 6.0
const PORTAL_Y: float = 560.0
const PORTAL_PLAYER_CLEARANCE: float = 60.0

@export var player_scene: PackedScene
@export var boss_scene: PackedScene
@export var player_form: PlayerForm
@export var portal: FormPortal
@export var portal_delay: float = 1.5
@export var music: AudioStream
@export var background: Texture2D
@export var return_prompt: Label
@export var prompt_offset: Vector2 = Vector2(0.0, -100.0)
@export var camera_zoom: Vector2 = Vector2(2, 2)
@export var portal_wall_margin: float = 80.0
## World area the background must cover. Matches the original boss_01 backdrop.
@export var background_cover_size: Vector2 = Vector2(1208.0, 659.0)

## Encounter used to configure this arena, kept so a retry can restore it.
var current_encounter: BossEncounter

var _portal_crossed: bool = false
var _returning: bool = false
var _player: Player
var _boss: Boss
var _camera: Camera2D
var _boss_alive: bool = true
var _portal_active: bool = false


## Applies encounter-specific resources before the arena enters the scene tree.
func configure(configuration: Resource) -> void:
	if not configuration is BossEncounter:
		push_error("BossArena: expected a BossEncounter configuration.")
		return

	var encounter: BossEncounter = configuration as BossEncounter
	current_encounter = encounter
	boss_scene = encounter.boss_scene
	player_form = encounter.player_form
	portal.form = encounter.reward_form
	background = encounter.background
	music = encounter.music

func _ready() -> void:
	if background != null:
		var background_sprite := $Backgound as Sprite2D
		background_sprite.texture = background
		_fit_background(background_sprite)

	_player = player_scene.instantiate() as Player
	if player_form:
		_player.initial_form = player_form
	_player.global_position = $PlayerSpawn.global_position
	add_child(_player)

	_boss = boss_scene.instantiate() as Boss
	_boss.global_position = $BossSpawn.global_position
	add_child(_boss)
	_boss_alive = is_instance_valid(_boss)

	_camera = Camera2D.new()
	_camera.zoom = camera_zoom
	_camera.limit_left = int(ARENA_LEFT)
	_camera.limit_right = int(ARENA_RIGHT)
	_camera.limit_top = int(ARENA_TOP)
	_camera.limit_bottom = int(ARENA_BOTTOM)
	_camera.limit_smoothed = true
	add_child(_camera)
	_camera.global_position = _get_camera_target()
	_camera.make_current()
	_camera.reset_smoothing()

	portal.set_active(false)
	if return_prompt:
		return_prompt.visible = false
	_boss.died.connect(_on_boss_died)
	portal.reward_taken.connect(_on_reward_taken)

	AudioManager.play_music(music)


## Scales the backdrop up or down so every encounter covers the same arena area.
func _fit_background(sprite: Sprite2D) -> void:
	var texture := sprite.texture
	if texture == null:
		return
	var texture_size := Vector2(texture.get_width(), texture.get_height())
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return
	sprite.scale = Vector2.ONE * maxf(
		background_cover_size.x / texture_size.x,
		background_cover_size.y / texture_size.y
	)


func _unhandled_input(event: InputEvent) -> void:
	if not _portal_crossed or _returning or not event.is_action_pressed("interact", false):
		return
	if return_prompt and not return_prompt.visible:
		return
	_return_to_level()


func _on_reward_taken(_form: PlayerForm) -> void:
	if _portal_crossed:
		return
	_portal_crossed = true
	if return_prompt:
		var scaled_width: float = return_prompt.size.x * return_prompt.scale.x
		return_prompt.global_position = portal.global_position + prompt_offset - Vector2(scaled_width * 0.5, 0.0)
		return_prompt.modulate.a = 0.0
		return_prompt.visible = true
		var prompt_tween: Tween = create_tween()
		prompt_tween.tween_property(return_prompt, "modulate:a", 1.0, 0.3)


func _physics_process(delta: float) -> void:
	if not _camera or not is_instance_valid(_player):
		return
	var target: Vector2 = _get_camera_target()
	_camera.global_position = _camera.global_position.lerp(
		target,
		1.0 - exp(-CAMERA_SMOOTH_SPEED * delta)
	)


func _get_camera_target() -> Vector2:
	var target: Vector2 = _player.global_position
	if _portal_active:
		target = (_player.global_position + portal.global_position) * 0.5
	elif _boss_alive and is_instance_valid(_boss):
		target = (_player.global_position + _boss.global_position) * 0.5
	var half_view: Vector2 = (get_viewport_rect().size * 0.5) / _camera.zoom
	target.x = clampf(target.x, ARENA_LEFT + half_view.x, ARENA_RIGHT - half_view.x)
	target.y = clampf(target.y, ARENA_TOP + half_view.y, ARENA_BOTTOM - half_view.y)
	return target


func _on_boss_died() -> void:
	var boss_x: float = _boss.global_position.x if is_instance_valid(_boss) else portal.global_position.x
	var fade_duration: float = _boss.death_fade_duration if is_instance_valid(_boss) else 0.0
	_boss_alive = false
	var left_limit: float = ARENA_LEFT + portal_wall_margin
	var right_limit: float = ARENA_RIGHT - portal_wall_margin
	var death_x: float = clampf(boss_x, left_limit, right_limit)
	if is_instance_valid(_player) and absf(death_x - _player.global_position.x) < PORTAL_PLAYER_CLEARANCE:
		var away_direction: float = signf(death_x - _player.global_position.x)
		if is_zero_approx(away_direction):
			away_direction = 1.0
		var alternate_x: float = clampf(death_x + away_direction * PORTAL_PLAYER_CLEARANCE, left_limit, right_limit)
		if absf(alternate_x - _player.global_position.x) < PORTAL_PLAYER_CLEARANCE:
			alternate_x = clampf(death_x - away_direction * PORTAL_PLAYER_CLEARANCE, left_limit, right_limit)
		if absf(alternate_x - _player.global_position.x) >= PORTAL_PLAYER_CLEARANCE:
			death_x = alternate_x
	portal.global_position = Vector2(death_x, PORTAL_Y)
	_portal_active = true
	portal.set_active(true, fade_duration)


func _return_to_level() -> void:
	if _returning:
		return
	_returning = true
	AudioManager.stop_sfx(portal.sfx)
	AudioManager.stop_music()

	if current_encounter and current_encounter.is_final_boss and not GameManager.final_completed:
		var final_error: Error = await _go_to_final_scene()
		if final_error != OK:
			_returning = false
		return

	var config: ArenaReturnConfig = GameManager.arena_return
	if not config:
		push_warning("BossArena: no ArenaReturnConfig assigned; staying in the arena.")
		_returning = false
		return
	GameManager.set_level_checkpoint(config)
	var error: Error = await GameManager.change_level(config.scene_path, config)
	GameManager.arena_return = null
	if error != OK:
		push_error("BossArena: could not return to the previous level (%d)." % error)
		_returning = false


func _go_to_final_scene() -> Error:
	GameManager.final_completed = true
	var error: Error = await SceneManager.change_scene(SceneManager.FINAL_SCENE_PATH)
	if error != OK:
		GameManager.final_completed = false
		push_error("BossArena: could not open the ending scene (%d)." % error)
		return error
	GameManager.arena_return = null
	GameManager.clear_level_checkpoint()
	return OK
