## Opening cutscene. Shows the story one sentence at a time and the player presses
## interact to advance. After the cutscene line, enemies break in and the family is gone.
extends Node2D

## Seconds per character for the typewriter effect.
@export var seconds_per_char: float = 0.03
## Lines longer than this many characters use the slower speed below.
@export var long_line_threshold: int = 50
## Seconds per character for lines longer than [member long_line_threshold].
@export var long_line_seconds_per_char: float = 0.07
## Seconds the screen takes to fade to black and back.
@export var fade_time: float = 0.6
## Seconds the enemies take to walk to their targets.
@export var enemy_walk_time: float = 1.5
## Seconds the enemies spend attacking before the screen goes black.
@export var attack_time: float = 0.8
## Seconds the screen stays black during the cutscene.
@export var black_time: float = 1.0
## Scene loaded when the opening finishes.
@export_file("*.tscn") var next_scene: String = "res://levels/level_one/level_one.tscn"
## Story LINES, shown one at a time.
const LINES: Array[String] = [
	"Once upon a time...",
	"A farmer lived peacefully with his wife and daughter.",
	"He loved his life, yet longed to leave his mark on the world.",
	"He prayed for a CHANGE.",
	"He never wanted this.",
	"Now, with nothing left to lose, he will do whatever it takes for revenge.",
]
## Index of the line after which the cutscene plays (0 is the first line).
@export var cutscene_after_line: int = 4

## Seconds the blood takes to cover the screen.
@export var blood_time: float = 1.2
## Sound played when the family dies.
@export var family_death_sfx: SoundEffect
@export var blood_rect: ColorRect

## Narration audio for each line, in the same order as LINES. Leave it empty
## while there is no audio yet; a missing entry means that line has no voice.
@export var narration: Array[AudioStream] = []
@export var narrator: AudioStreamPlayer

@export var story_label: Label
@export var continue_hint: Label
@export var fade_rect: ColorRect
@export var family: Array[Node2D]
@export var farmer: AnimatedSprite2D
## Animation used to lay the bodies down, and played backwards to stand the farmer up.
@export var death_animation: StringName = &"death"
## Animation the farmer plays once he is standing again.
@export var farmer_idle_animation: StringName = &"idle"
## Seconds after the last line appears until the farmer starts to stand up.
@export var stand_up_delay: float = 1.0

@export var enemies: Array[AnimatedSprite2D]
@export var enemy_targets: Array[Marker2D]
## Attack sound of each enemy, in the same order as enemies. Leave empty for no sound.
@export var enemy_attack_sfx: Array[SoundEffect] = []
## Animation the enemies play while walking in.
@export var enemy_walk_animation: StringName = &"run"
## Animation the enemies play when they reach the family.
@export var enemy_attack_animation: StringName = &"attack1"
## Seconds between one enemy coming in and the next.
@export var enemy_entry_delay: float = 0.5
## Point where the enemies come in, in front of the door.
@export var enemy_door: Marker2D
## Animation the enemies play while waiting at the door.
@export var enemy_idle_animation: StringName = &"idle"
## Index of the line where the enemies show up at the door (0 is the first line).
@export var enemies_appear_line: int = 3
## Horizontal gap in px between enemies waiting at the door.
@export var enemy_door_spacing: float = 20.0

##MUSIC
## Music played while the family is at peace.
@export var calm_music: AudioStream
## Music played from the moment the enemies show up.
@export var threat_music: AudioStream
## Seconds the music takes to crossfade from one track to the other.
@export var music_fade_time: float = 1.0

var _line_index: int = -1
var _typing_tween: Tween
var _busy: bool = true
var _enemies_at_door: bool = false

func _ready() -> void:
	if not _has_references():
		return
	farmer.play(farmer_idle_animation)
	AudioManager.play_music(calm_music, music_fade_time)
	for enemy: AnimatedSprite2D in enemies:
		enemy.visible = false
	story_label.text = ""
	_set_blood(0.0)
	fade_rect.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_start_hint_blink()
	await _fade_to(0.0)
	_busy = false
	_show_next_line()

func _process(_delta: float) -> void:
	if continue_hint:
		continue_hint.visible = not _busy and not _is_typing() and _line_index >= 0

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact", false):
		_advance()

func _has_references() -> bool:
	var problems: PackedStringArray = []
	
	if not story_label:
		problems.append("Story Label")
	if not continue_hint:
		problems.append("Continue Hint")
	if not fade_rect:
		problems.append("Fade Rect")
	if not farmer:
		problems.append("Farmer")
	if not narrator:
		problems.append("Narrator")
	if not enemy_door:
		problems.append("Enemy Door")
	if family.is_empty():
		problems.append("Family is empty")
	if enemies.is_empty():
		problems.append("Enemies is empty")
	if enemies.size() != enemy_targets.size():
		problems.append("Enemies and Enemy Targets have different sizes")
	if not enemy_attack_sfx.is_empty() and enemy_attack_sfx.size() != enemies.size():
		problems.append("Enemy Attack Sfx must be empty or have one sound per enemy")
	if not narration.is_empty() and narration.size() != LINES.size():
		problems.append("Narration must be empty or have one audio per line")
	if not blood_rect or not (blood_rect.material is ShaderMaterial):
		problems.append("Blood Rect (needs a ShaderMaterial with the blood shader)")
	if next_scene.is_empty():
		problems.append("Next Scene")
	if problems.is_empty():
		return true
	var msg := "OpeningScene: fix in the Inspector: %s." % ", ".join(problems)
	push_error(msg)
	assert(false, msg)
	return false

func _advance() -> void:
	if _busy:
		return
	if _is_typing():
		_typing_tween.kill()
		story_label.visible_ratio = 1.0
		return
	if _line_index == cutscene_after_line:
		_play_cutscene()
		return
	if _line_index >= LINES.size() - 1:
		_finish()
		return
	_show_next_line()

func _show_next_line() -> void:
	_line_index += 1
	var line: String = LINES[_line_index]
	story_label.text = line
	story_label.visible_ratio = 0.0
	_typing_tween = create_tween()
	_typing_tween.tween_property(story_label, "visible_ratio", 1.0, _typing_duration(line))
	_play_narration(_line_index)
	if _line_index == enemies_appear_line:
		_show_enemies_at_door()

## Long lines are typed slower; short lines keep the normal speed.
func _typing_duration(line: String) -> float:
	var speed: float = seconds_per_char
	if line.length() > long_line_threshold:
		speed = long_line_seconds_per_char
	return line.length() * speed


func _is_typing() -> bool:
	return _typing_tween != null and _typing_tween.is_running()

## Stops the current voice and plays the narration of the given line, if it has one.
func _play_narration(index: int) -> void:
	narrator.stop()
	if index >= narration.size() or narration[index] == null:
		return
	narrator.stream = narration[index]
	narrator.play()

func _play_cutscene() -> void:
	_busy = true
	narrator.stop()
	story_label.text = ""
	if not _enemies_at_door:
		_show_enemies_at_door()

	var walk_tween := create_tween().set_parallel()
	for i: int in range(enemies.size()):
		var enemy: AnimatedSprite2D = enemies[i]
		enemy.play(enemy_walk_animation)
		walk_tween.tween_property(
			enemy, "global_position", enemy_targets[i].global_position, enemy_walk_time
		).set_delay(i * enemy_entry_delay)
	await walk_tween.finished

	for i: int in range(enemies.size()):
		_play_attack_animation(enemies[i])
		if i < enemy_attack_sfx.size():
			AudioManager.play_sfx(enemy_attack_sfx[i])
	await get_tree().create_timer(attack_time).timeout

	AudioManager.play_sfx(family_death_sfx)
	var blood_tween := create_tween()
	blood_tween.tween_method(_set_blood, 0.0, 1.0, blood_time)
	await blood_tween.finished

	await _fade_to(1.0)
	for member: Node2D in family:
		var body := member as AnimatedSprite2D
		if body:
			_lie_down(body)
	_lie_down(farmer)
	for enemy: AnimatedSprite2D in enemies:
		enemy.visible = false
	_set_blood(0.0)
	await get_tree().create_timer(black_time).timeout
	await _fade_to(0.0)

	_show_next_line()
	await get_tree().create_timer(stand_up_delay).timeout
	await _farmer_stand_up()
	_busy = false

## Places the enemies next to the door, waiting, and fades them in.
func _show_enemies_at_door() -> void:
	_enemies_at_door = true
	AudioManager.play_music(threat_music, music_fade_time)
	var tween := create_tween().set_parallel()
	for i: int in range(enemies.size()):
		var enemy: AnimatedSprite2D = enemies[i]
		enemy.global_position = enemy_door.global_position - Vector2(i * enemy_door_spacing, 0.0)
		enemy.modulate = Color(1.0, 1.0, 1.0, 0.0)
		enemy.visible = true
		enemy.play(enemy_idle_animation)
		tween.tween_property(enemy, "modulate:a", 1.0, 0.5)

## Plays enemy_attack_animation, or the first animation whose name starts with "attack".
func _play_attack_animation(enemy: AnimatedSprite2D) -> void:
	var frames: SpriteFrames = enemy.sprite_frames
	if frames.has_animation(enemy_attack_animation):
		enemy.play(enemy_attack_animation)
		return
	for anim_name: String in frames.get_animation_names():
		if anim_name.begins_with("attack"):
			enemy.play(anim_name)
			return
	push_warning("OpeningScene: %s has no attack animation." % enemy.name)

## Slowly pulses the continue hint so the player notices it.
func _start_hint_blink() -> void:
	var tween := create_tween().set_loops()
	tween.tween_property(continue_hint, "modulate:a", 0.35, 0.6)
	tween.tween_property(continue_hint, "modulate:a", 1.0, 0.6)

func _fade_to(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(fade_rect, "modulate:a", alpha, fade_time)
	await tween.finished

func _finish() -> void:
	_busy = true
	narrator.stop()
	var error: Error
	if GameManager.run_state == GameManager.RunState.MENU:
		error = await GameManager.start_run(next_scene)
	else:
		error = await GameManager.change_level(next_scene)
	if error != OK:
		var msg := "OpeningScene: could not load the next scene (%d)." % error
		push_error(msg)
		assert(false, msg)
		_busy = false


## Sets how much of the screen the blood covers, from 0 to 1.
func _set_blood(amount: float) -> void:
	(blood_rect.material as ShaderMaterial).set_shader_parameter(&"progress", amount)


## Shows a character lying on the floor, on the last frame of its death animation.
func _lie_down(body: AnimatedSprite2D) -> void:
	var frames: SpriteFrames = body.sprite_frames
	if not frames.has_animation(death_animation):
		push_warning("OpeningScene: %s has no '%s' animation." % [body.name, death_animation])
		return
	body.animation = death_animation
	body.frame = frames.get_frame_count(death_animation) - 1
	body.pause()

## Plays the farmer's death animation backwards so he gets up, then goes back to idle.
func _farmer_stand_up() -> void:
	if farmer.sprite_frames.has_animation(death_animation):
		farmer.play_backwards(death_animation)
		await farmer.animation_finished
	farmer.play(farmer_idle_animation)
