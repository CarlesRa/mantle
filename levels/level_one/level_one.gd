## Level 1 flow. Owns the rock trap cutscene: touching the log pile fades the screen
## to black, drops the rock on the guard and shakes the camera when the view returns.
## Also handles the kill zone, the sword pickup and the NPC that leads to the boss arena.
extends Node2D

## Physics layer 3: enemy. Only this level's player collides with EnemyOne;
## the arena player keeps its default mask so bosses are unaffected.
const ENEMY_LAYER: int = 1 << 3
const WORLD_LAYER: int = 1 << 0

## Seconds the screen takes to fade to black and back.
@export var fade_time: float = 0.4
## Seconds the screen stays black while the rock falls.
@export var black_time: float = 1.0
## Maximum camera offset in px during the shake.
@export var shake_strength: float = 10.0
## Seconds the camera shake lasts.
@export var shake_time: float = 0.5
## Number of jumps the camera makes while shaking.
@export var shake_steps: int = 8
## Sound played when the rock lands on the guard.
@export var rock_impact_sfx: SoundEffect

@export var kill_zone: Area2D
@export var player: Player
@export var camera: Camera2D
@export var trap_trigger: Area2D
@export var trapped_guard: EnemyOne
@export var fallen_rock: Node2D
@export var trap_setup: Node2D
@export var fade_rect: ColorRect

#SwordPickUp
## Height in px of the sword floating motion.
@export var sword_float_height: float = 4.0
## Seconds of a full up-and-down sword float cycle.
@export var sword_float_time: float = 1.2
## Sound played when the player picks up the sword.
@export var sword_pickup_sfx: SoundEffect
@export var sword_pickup: Area2D
@export var sword_sprite: Sprite2D
## Hint shown after the sword is collected, so the player knows how to attack.
@export var attack_hint_text: String = "Press J to attack"
## Hint shown at the start of level_one on a fresh run.
@export var controls_hint_text: String = "A / D move  |  W / Space jump"
## Hint shown after the male wizard arena, whose reward form can glide.
@export var male_form_hint_text: String = "Hold Space or W to glide"
## Hint shown after the female wizard arena, whose reward form has a double jump and a projectile.
@export var female_form_hint_text: String = "Jump again in mid-air to double jump  |  Press J to fire a projectile"
## Seconds the hint stays fully visible before fading out.
@export var attack_hint_duration: float = 3.0
## Longer display time for the reward-form hints.
@export var reward_hint_duration: float = 4.5
@export var attack_hint_fade_duration: float = 0.3
var _sword_float_tween: Tween
var _hint_label: Label
var _hint_tween: Tween

#Cave
## Seconds the background takes to blend between forest and cave.
@export var background_fade_time: float = 0.6
@export var cave_zone: Area2D
@export var forest_background: Node2D
@export var cave_background: Node2D
## Camera bottom limit in px while the player is inside the cave.
@export var cave_camera_limit_bottom: int = 1720

var _background_tween: Tween

#NPC
## Scene the NPCs send the player to.
@export_file("*.tscn") var boss_arena_scene: String
## Encounter used by the first NPC (male wizard).
@export var boss_encounter: BossEncounter
@export var npc_talk_zone: Area2D
@export var npc_prompt: Label
## Encounter used by the second NPC (female wizard).
@export var boss_encounter_2: BossEncounter
@export var npc2_talk_zone: Area2D
@export var npc2_prompt: Label
## Encounter used by the third NPC (female wizard vs base-form final battle; portal rewards base form).
@export var boss_encounter_3: BossEncounter
@export var npc3_talk_zone: Area2D
@export var npc3_prompt: Label




#Conditionals
var _trap_done: bool = false
var _sword_collected: bool = false
var _is_restarting: bool = false
var _active_npc_zone: Area2D
var _active_npc_prompt: Label
var _active_encounter: BossEncounter
var _active_npc_index: int = -1
var _is_entering_arena: bool = false
var _in_cave: bool = false
var _return_config: ArenaReturnConfig
var _forest_camera_limit_bottom: int = 0


func configure(configuration: Resource) -> void:
	if not configuration is ArenaReturnConfig:
		push_error("LevelOne: expected an ArenaReturnConfig configuration.")
		return
	_return_config = configuration as ArenaReturnConfig
	if _return_config.reward_form and player:
		player.initial_form = _return_config.reward_form


func _ready() -> void:
	if not _has_references():
		return
	# Blocks passage through regular enemies before the trap is resolved.
	player.collision_mask |= ENEMY_LAYER
	fallen_rock.visible = false
	fade_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_forest_camera_limit_bottom = camera.limit_bottom
	trap_trigger.body_entered.connect(_on_trap_trigger_body_entered)
	kill_zone.body_entered.connect(_on_kill_zone_body_entered)

	sword_pickup.visible = false
	sword_pickup.set_deferred(&"monitoring", false)
	sword_pickup.body_entered.connect(_on_sword_pickup_body_entered)
	_start_sword_floating()

	cave_background.modulate = Color(1.0, 1.0, 1.0, 0.0)
	npc_prompt.visible = false
	npc2_prompt.visible = false
	npc3_prompt.visible = false
	_connect_npc_zone(npc_talk_zone, npc_prompt, boss_encounter, 0)
	_connect_npc_zone(npc2_talk_zone, npc2_prompt, boss_encounter_2, 1)
	_connect_npc_zone(npc3_talk_zone, npc3_prompt, boss_encounter_3, 2)
	var in_cave := false
	if _return_config:
		_restore_from_arena()
		in_cave = _in_cave
		_show_reward_hint()
	else:
		_show_hint(controls_hint_text)
	_apply_cave_state(in_cave, true)
	# The player only fights after taking the sword from the trapped guard.
	player.set_attack_unlocked(_sword_collected)

	EventBus.player_form_changed.connect(_on_player_form_changed)

	cave_zone.body_entered.connect(_on_cave_zone_body_entered)
	cave_zone.body_exited.connect(_on_cave_zone_body_exited)


func _unhandled_input(event: InputEvent) -> void:
	if _active_npc_zone and event.is_action_pressed("interact", false):
		_enter_boss_arena(_active_encounter)

func _has_references() -> bool:
	if (
		player and camera and kill_zone and fade_rect
		and trap_trigger and trapped_guard and fallen_rock and trap_setup
		and sword_pickup and sword_sprite
		and npc_talk_zone and npc_prompt and boss_encounter
		and npc2_talk_zone and npc2_prompt and boss_encounter_2
		and npc3_talk_zone and npc3_prompt and boss_encounter_3
		and not boss_arena_scene.is_empty()
		and cave_zone and forest_background and cave_background
	):
		return true
	var msg := "LevelOne: some references are not assigned in the Inspector."
	push_error(msg)
	assert(false, msg)
	return false


func _restore_from_arena() -> void:
	_trap_done = _return_config.trap_done
	_sword_collected = _return_config.sword_collected
	_in_cave = _return_config.in_cave
	_hide_defeated_npc()
	player.global_position = _return_config.player_position
	player.velocity = Vector2.ZERO
	if not _trap_done:
		return
	fallen_rock.visible = true
	trap_setup.visible = false
	trapped_guard.die()
	if not _sword_collected:
		sword_pickup.visible = true
		sword_pickup.set_deferred(&"monitoring", true)


## Hides only the NPC whose boss was defeated, leaving the others available.
func _hide_defeated_npc() -> void:
	var zone: Area2D
	var prompt: Label
	match _return_config.npc_index:
		0:
			zone = npc_talk_zone
			prompt = npc_prompt
		1:
			zone = npc2_talk_zone
			prompt = npc2_prompt
		2:
			zone = npc3_talk_zone
			prompt = npc3_prompt
		_:
			return
	var npc := prompt.get_parent()
	if npc:
		npc.visible = false
	zone.set_deferred(&"monitoring", false)
	prompt.visible = false


func _on_trap_trigger_body_entered(body: Node2D) -> void:
	if _trap_done or body != player:
		return
	_trap_done = true
	_play_rock_trap()

func _play_rock_trap() -> void:
	# The state machine stays active during the cutscene; disabling it left the
	# player stuck in an old state. The fade hides any control during this time.
	var state_machine := player.get_node_or_null("StateMachine") as StateMachine
	var previous_glide: float = player.glide_fall_speed
	player.velocity.x = 0.0
	player.finish_attack()
	player.glide_fall_speed = 0.0

	AudioManager.play_sfx(rock_impact_sfx)
	await _fade_to(1.0)

	fallen_rock.visible = true
	trap_setup.visible = false
	trapped_guard.die()
	sword_pickup.visible = true
	sword_pickup.set_deferred(&"monitoring", true)
	await get_tree().create_timer(black_time).timeout

	# Land him before revealing the scene. Waiting for gravity alone could
	# leave the sprite stuck in the fall pose if the trap was sprung mid-jump.
	var landed := _snap_player_to_floor()
	await get_tree().physics_frame

	player.glide_fall_speed = previous_glide
	if state_machine:
		state_machine.change_to(PlayerStates.IDLE if landed else PlayerStates.FALL)
	await _fade_to(0.0)
	_shake_camera()


## Puts the player on the ground below him if he is still airborne.
## Returns true when he is on (or was moved to) solid ground.
func _snap_player_to_floor() -> bool:
	if player.is_on_floor():
		return true

	var ray := RayCast2D.new()
	ray.name = "TrapFloorRay"
	ray.collision_mask = WORLD_LAYER
	ray.target_position = Vector2(0.0, 2000.0)
	add_child(ray)
	ray.global_position = player.global_position
	ray.force_raycast_update()

	if not ray.is_colliding():
		ray.queue_free()
		return false

	player.global_position.y = ray.get_collision_point().y - 1.0
	player.velocity = Vector2.ZERO
	ray.queue_free()
	return true

func _fade_to(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(fade_rect, "modulate:a", alpha, fade_time)
	await tween.finished

func _shake_camera() -> void:
	var tween := create_tween()
	var step_time := shake_time / shake_steps
	for i: int in range(shake_steps):
		var strength := shake_strength * (1.0 - float(i) / shake_steps)
		var shake_offset := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * strength
		tween.tween_property(camera, "offset", shake_offset, step_time)
	tween.tween_property(camera, "offset", Vector2.ZERO, step_time)

func _on_kill_zone_body_entered(body: Node2D) -> void:
	if _is_restarting or _is_entering_arena or body != player:
		return
	_is_restarting = true
	player.kill()

func _play_player_death_sfx() -> void:
	if player.form and player.form.audio:
		AudioManager.play_sfx(player.form.audio.death_sfx)

func _start_sword_floating() -> void:
	_sword_float_tween = create_tween().set_loops()
	_sword_float_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sword_float_tween.tween_property(sword_sprite, "position:y", -sword_float_height, sword_float_time / 2.0)
	_sword_float_tween.tween_property(sword_sprite, "position:y", 0.0, sword_float_time / 2.0)

func _on_sword_pickup_body_entered(body: Node2D) -> void:
	if body != player:
		return
	if _sword_float_tween and _sword_float_tween.is_valid():
		_sword_float_tween.kill()
	sword_pickup.set_deferred(&"monitoring", false)
	_sword_collected = true
	AudioManager.play_sfx(sword_pickup_sfx)
	sword_pickup.queue_free()
	_unlock_player_attack()

func _unlock_player_attack() -> void:
	player.set_attack_unlocked(true)
	_show_hint(attack_hint_text)


## Adds a short tutorial label to the HUD.
## A negative duration uses [member attack_hint_duration].
func _show_hint(text: String, duration: float = -1.0) -> void:
	var display_time: float = attack_hint_duration if duration < 0.0 else duration
	var hud := get_node_or_null("HUD") as CanvasLayer
	if hud == null:
		push_warning("LevelOne: no HUD found for the hint.")
		return

	if not is_instance_valid(_hint_label):
		_hint_label = Label.new()
		_hint_label.name = "HintLabel"
		_hint_label.theme = load("res://ui/theme/game_theme.tres") as Theme
		_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var settings := LabelSettings.new()
		settings.font_size = 22
		settings.font_color = Color.WHITE
		settings.outline_size = 2
		settings.outline_color = Color.BLACK
		_hint_label.label_settings = settings
		_hint_label.anchor_left = 0.0
		_hint_label.anchor_right = 1.0
		_hint_label.anchor_top = 1.0
		_hint_label.anchor_bottom = 1.0
		_hint_label.offset_left = 0.0
		_hint_label.offset_right = 0.0
		_hint_label.offset_top = -90.0
		_hint_label.offset_bottom = -50.0
		hud.add_child(_hint_label)

	if _hint_tween and _hint_tween.is_valid():
		_hint_tween.kill()
	_hint_label.text = text
	_hint_label.modulate.a = 0.0
	_hint_label.visible = true
	_hint_tween = create_tween()
	_hint_tween.tween_property(_hint_label, "modulate:a", 1.0, attack_hint_fade_duration)
	_hint_tween.tween_interval(display_time)
	_hint_tween.tween_property(_hint_label, "modulate:a", 0.0, attack_hint_fade_duration)
	_hint_tween.tween_callback(_hide_hint)


func _hide_hint() -> void:
	if is_instance_valid(_hint_label):
		_hint_label.visible = false


## Shows the ability hint for the form earned in the arena just cleared.
func _show_reward_hint() -> void:
	match _return_config.npc_index:
		0:
			_show_hint(male_form_hint_text, reward_hint_duration)
		1:
			_show_hint(female_form_hint_text, reward_hint_duration)
		_:
			pass


func _connect_npc_zone(zone: Area2D, prompt: Label, encounter: BossEncounter, index: int) -> void:
	zone.body_entered.connect(_on_npc_zone_body_entered.bind(zone, prompt, encounter, index))
	zone.body_exited.connect(_on_npc_zone_body_exited.bind(zone, prompt))

func _on_npc_zone_body_entered(
	body: Node2D, zone: Area2D, prompt: Label, encounter: BossEncounter, index: int
) -> void:
	if body != player or _is_entering_arena or _is_restarting:
		return
	_active_npc_zone = zone
	_active_npc_prompt = prompt
	_active_encounter = encounter
	_active_npc_index = index
	prompt.visible = true

func _on_npc_zone_body_exited(body: Node2D, zone: Area2D, prompt: Label) -> void:
	if body != player or _active_npc_zone != zone:
		return
	_active_npc_zone = null
	_active_npc_prompt = null
	_active_encounter = null
	_active_npc_index = -1
	prompt.visible = false

func _enter_boss_arena(encounter: BossEncounter) -> void:
	if _is_entering_arena or _is_restarting:
		return
	if not encounter:
		push_error("LevelOne: no BossEncounter assigned to this NPC.")
		return
	_is_entering_arena = true
	if _active_npc_prompt:
		_active_npc_prompt.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED

	var return_config := ArenaReturnConfig.new()
	return_config.scene_path = scene_file_path
	return_config.player_position = player.global_position
	return_config.reward_form = encounter.reward_form
	return_config.npc_index = _active_npc_index
	return_config.trap_done = _trap_done
	return_config.sword_collected = _sword_collected
	return_config.in_cave = _in_cave
	GameManager.arena_return = return_config

	var checkpoint_config := ArenaReturnConfig.new()
	checkpoint_config.scene_path = scene_file_path
	checkpoint_config.player_position = player.global_position
	checkpoint_config.reward_form = player.form
	checkpoint_config.npc_index = _active_npc_index
	checkpoint_config.trap_done = _trap_done
	checkpoint_config.sword_collected = _sword_collected
	checkpoint_config.in_cave = _in_cave
	GameManager.set_level_checkpoint(checkpoint_config)

	var error: Error
	if GameManager.run_state == GameManager.RunState.MENU:
		error = await GameManager.start_run(boss_arena_scene, encounter)
	else:
		error = await GameManager.change_level(boss_arena_scene, encounter)

	if error != OK:
		var msg := "LevelOne: could not enter the boss arena (%d)." % error
		push_error(msg)
		assert(false, msg)
		player.process_mode = Node.PROCESS_MODE_INHERIT
		if _active_npc_prompt:
			_active_npc_prompt.visible = true
		_is_entering_arena = false


func _on_cave_zone_body_entered(body: Node2D) -> void:
	if body == player and not player.is_dead and not _is_restarting:
		_in_cave = true
		_apply_cave_state(true)

func _on_cave_zone_body_exited(body: Node2D) -> void:
	if body == player and not player.is_dead and not _is_restarting:
		_in_cave = false
		_apply_cave_state(false)


func _apply_cave_state(in_cave: bool, immediate: bool = false) -> void:
	var bg_to_show: Node2D = cave_background if in_cave else forest_background
	var bg_to_hide: Node2D = forest_background if in_cave else cave_background
	camera.limit_bottom = cave_camera_limit_bottom if in_cave else _forest_camera_limit_bottom
	if immediate:
		if _background_tween:
			_background_tween.kill()
		bg_to_show.modulate.a = 1.0
		bg_to_hide.modulate.a = 0.0
		return
	_blend_background(bg_to_show, bg_to_hide)

## Fades in one background while fading out the other.
func _blend_background(bg_to_show: Node2D, bg_to_hide: Node2D) -> void:
	if not is_inside_tree():
		return
	if _background_tween:
		_background_tween.kill()
	_background_tween = create_tween().set_parallel()
	_background_tween.tween_property(bg_to_show, "modulate:a", 1.0, background_fade_time)
	_background_tween.tween_property(bg_to_hide, "modulate:a", 0.0, background_fade_time)


func _on_player_form_changed(form: PlayerForm) -> void:
	if form and form.music:
		AudioManager.play_music(form.music)
