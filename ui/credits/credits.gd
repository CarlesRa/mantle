## Ending credits: movie-style scroll. Each line enters from the bottom of the
## screen, travels upward on its own and fades out before reaching the title.
extends Control

@export var title: String = "MANTLE"
@export var lines: PackedStringArray = [
	"Oscar Alvarez Gonzalez - Game Developer & World Creation",
	"Diana Alvarez Gonzalez - UI Designer",
	"Laia Ramos Guardiola - Narration",
	"Juan Carlos Ramos Moll - Game Developer & Audio Post-Production",
	"Special Thanks:",
	"Music: alkakrab - Free 25 Fantasy RPG Game Tracks Vol. 1",
	"Sprites: Shikashi's Fantasy Icons Pack",
	"Font: Gothic Pixel Font (0S) by Osadam",
	"GitHub & Lee Reilly, hosts of Game Off 2026",
]
@export var title_reveal_duration: float = 1.6
@export var scroll_duration: float = 22.0
@export var line_fade_in_duration: float = 1.0
@export var line_fade_out_duration: float = 1.2
@export var final_message: String = "Thanks for playing!"
@export var final_reveal_duration: float = 1.6
@export var final_hold_duration: float = 5.0
@export var final_fade_duration: float = 1.5
@export var line_label_settings: LabelSettings
@export var music: AudioStream
@export var return_scene_path: String = ""

const LINE_WIDTH: float = 1200.0
const LINE_HEIGHT: float = 32.0
const LINE_GAP: float = 24.0
const TITLE_CLEARANCE: float = 48.0

@onready var _title_label: Label = %TitleLabel
@onready var _final_label: Label = %FinalLabel
@onready var _lines_root: Control = %LinesRoot
@onready var _skip_button: Button = %SkipButton

var _line_labels: Array[Label] = []
var _line_tweens: Array[Tween] = []
var _tween: Tween
var _finishing: bool = false


## Called by SceneManager before the scene enters the tree.
func configure(config: CreditsConfig) -> void:
	if config == null:
		return
	if config.music != null:
		music = config.music
	if not config.return_scene_path.is_empty():
		return_scene_path = config.return_scene_path
	if not config.title.is_empty():
		title = config.title
	if config.lines.size() > 0:
		lines = config.lines


func _ready() -> void:
	Engine.time_scale = 1.0
	_title_label.text = title
	_title_label.modulate.a = 0.0
	_final_label.text = final_message
	_final_label.modulate.a = 0.0
	_skip_button.pressed.connect(_on_skip_pressed)
	if music != null:
		AudioManager.play_music(music)
	else:
		AudioManager.stop_music(0.5)
	_build_lines()
	_play_sequence()


func _build_lines() -> void:
	for index: int in lines.size():
		var label: Label = Label.new()
		label.text = lines[index]
		label.custom_minimum_size = Vector2(LINE_WIDTH, LINE_HEIGHT)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.modulate.a = 0.0
		if line_label_settings != null:
			label.label_settings = line_label_settings
		label.position = Vector2(-LINE_WIDTH * 0.5, index * (LINE_HEIGHT + LINE_GAP))
		_lines_root.add_child(label)
		_line_labels.append(label)


func _play_sequence() -> void:
	var view_size: Vector2 = get_viewport_rect().size
	var step: float = LINE_HEIGHT + LINE_GAP
	var last_local_y: float = (maxf(_line_labels.size() - 1, 0) * step)
	var start_y: float = view_size.y + LINE_HEIGHT
	var title_bottom: float = _title_label.get_global_rect().end.y
	var clear_y: float = title_bottom + TITLE_CLEARANCE
	var end_y: float = clear_y - last_local_y
	var speed: float = maxf(start_y - end_y, 0.01) / maxf(scroll_duration, 0.01)

	_lines_root.position = Vector2(view_size.x * 0.5, start_y)

	for index: int in _line_labels.size():
		var label: Label = _line_labels[index]
		var local_y: float = index * step
		var enter_time: float = maxf((LINE_HEIGHT + local_y) / speed, 0.0)
		var clear_time: float = maxf((start_y + local_y - clear_y) / speed, 0.0)
		var fade_out_start: float = maxf(clear_time - line_fade_out_duration, 0.0)
		var line_tween: Tween = create_tween()
		line_tween.set_ignore_time_scale(true)
		line_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		line_tween.tween_interval(enter_time)
		line_tween.tween_property(label, "modulate:a", 1.0, line_fade_in_duration)
		line_tween.tween_interval(maxf(fade_out_start - enter_time - line_fade_in_duration, 0.0))
		line_tween.tween_property(label, "modulate:a", 0.0, line_fade_out_duration)
		_line_tweens.append(line_tween)

	_tween = create_tween()
	_tween.set_ignore_time_scale(true)
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.tween_property(_title_label, "modulate:a", 1.0, title_reveal_duration)
	_tween.parallel().tween_property(_lines_root, "position:y", end_y, scroll_duration)
	_tween.tween_property(_final_label, "modulate:a", 1.0, final_reveal_duration)
	_tween.tween_interval(final_hold_duration)
	_tween.tween_property(_final_label, "modulate:a", 0.0, final_fade_duration)
	_tween.tween_callback(_finish)


func _unhandled_input(event: InputEvent) -> void:
	if _finishing:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_finish()
	elif event is InputEventMouseButton and event.pressed:
		_finish()


func _on_skip_pressed() -> void:
	_finish()


func _finish() -> void:
	if _finishing:
		return
	_finishing = true
	if _tween != null and _tween.is_valid():
		_tween.kill()
	for line_tween: Tween in _line_tweens:
		if line_tween.is_valid():
			line_tween.kill()
	await UITransition.leave(self)
	var target: String = (
		return_scene_path if not return_scene_path.is_empty()
		else SceneManager.MAIN_MENU_PATH
	)
	var error: Error = OK
	if target == SceneManager.MAIN_MENU_PATH:
		error = await GameManager.return_to_menu(target)
	else:
		error = await SceneManager.change_scene(target)
	if error != OK:
		_finishing = false
		await UITransition.restore(self)
