## Short closing scene. Plays a brief narration, shows the final line, then
## opens the existing credits. Any input or Skip jumps straight to the credits.
extends Control

@export var lines: PackedStringArray = [
	"He changed form after form to cross the world gone dark.",
	"Each one brought him closer to the vengeance he sought.",
	"He won. He moved on. The forms fell away, and he was himself again.",
	"But the life he lost did not come back.",
]
@export var final_text: String = (
	"He became everything he thought he needed to be. In the end, only himself remained.\nVengeance is never the answer."
)
@export var line_reveal_duration: float = 1.0
@export var line_hold_duration: float = 3.2
@export var line_fade_duration: float = 1.0
@export var final_reveal_duration: float = 2.0
@export var final_hold_duration: float = 7.0

@onready var _narrative_label: Label = %NarrativeLabel
@onready var _final_label: Label = %FinalLabel
@onready var _skip_button: Button = %SkipButton

var _tween: Tween
var _finishing: bool = false
var _skip_enabled: bool = false


func _ready() -> void:
	Engine.time_scale = 1.0
	GameManager.final_completed = true
	AudioManager.stop_music(0.8)
	_narrative_label.modulate = Color.WHITE
	_narrative_label.modulate.a = 0.0
	_final_label.modulate = Color.WHITE
	_final_label.text = final_text
	_final_label.modulate.a = 0.0
	_skip_button.pressed.connect(_on_skip_pressed)
	_skip_button.grab_focus()
	_play_sequence()
	_enable_skip_after_delay()


func _exit_tree() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()


func _play_sequence() -> void:
	_tween = create_tween()
	_tween.set_ignore_time_scale(true)
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)

	for line: String in lines:
		_tween.tween_callback(_show_line.bind(line))
		_tween.tween_property(_narrative_label, "modulate:a", 1.0, line_reveal_duration)
		_tween.tween_interval(line_hold_duration)
		_tween.tween_property(_narrative_label, "modulate:a", 0.0, line_fade_duration)

	_tween.tween_callback(_clear_line)
	_tween.tween_property(_final_label, "modulate:a", 1.0, final_reveal_duration)
	_tween.tween_interval(final_hold_duration)
	_tween.tween_callback(_go_to_credits)


func _show_line(line: String) -> void:
	_narrative_label.text = line
	_narrative_label.modulate.a = 0.0


func _clear_line() -> void:
	_narrative_label.text = ""


func _enable_skip_after_delay() -> void:
	await get_tree().create_timer(0.4).timeout
	_skip_enabled = true


func _unhandled_input(event: InputEvent) -> void:
	if _finishing or not _skip_enabled:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_go_to_credits()
	elif event is InputEventMouseButton and event.pressed:
		_go_to_credits()


func _on_skip_pressed() -> void:
	if _skip_enabled:
		_go_to_credits()


func _go_to_credits() -> void:
	if _finishing:
		return
	_finishing = true
	_skip_button.disabled = true
	if _tween and _tween.is_valid():
		_tween.kill()
	AudioManager.stop_music(0.4)
	await UITransition.leave(self)

	var error: Error = await SceneManager.show_credits(SceneManager.MAIN_MENU_PATH)
	if error != OK:
		push_error("Final: could not open the credits scene (%d)." % error)
		_finishing = false
		_skip_button.disabled = false
		await UITransition.restore(self)
