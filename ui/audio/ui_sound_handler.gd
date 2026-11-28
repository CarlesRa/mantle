## Adds hover and press sounds to every Button under its parent.
## Drop this node inside a UI scene root and assign the sounds in the inspector.
class_name UISoundHandler
extends Node

const HOVER_COOLDOWN_MS: int = 80

@export var hover_sfx: SoundEffect
@export var press_sfx: SoundEffect

var _last_hover_button: Button = null
var _last_hover_ms: int = -HOVER_COOLDOWN_MS


func _ready() -> void:
	# Deferred so the parent's _ready() (e.g. grab_focus()) runs before wiring.
	call_deferred("_connect_buttons")


func _connect_buttons() -> void:
	var parent: Node = get_parent()
	if parent == null:
		return
	for button: Button in parent.find_children("*", "Button", true, false):
		if hover_sfx != null:
			button.focus_entered.connect(_on_focus_entered.bind(button))
			button.mouse_entered.connect(_on_mouse_entered.bind(button))
		if press_sfx != null:
			button.pressed.connect(_on_pressed)


func _on_focus_entered(button: Button) -> void:
	_play_hover(button)


func _on_mouse_entered(button: Button) -> void:
	_play_hover(button)


func _play_hover(button: Button) -> void:
	if button.disabled:
		return
	var now: int = Time.get_ticks_msec()
	if button == _last_hover_button and now - _last_hover_ms < HOVER_COOLDOWN_MS:
		return
	_last_hover_button = button
	_last_hover_ms = now
	AudioManager.play_sfx(hover_sfx)


func _on_pressed() -> void:
	AudioManager.play_sfx(press_sfx)
