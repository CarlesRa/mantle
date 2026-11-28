extends Control

@export var music: AudioStream

@onready var _play_button: Button = %PlayButton
@onready var _credits_button: Button = %CreditsButton


func _ready() -> void:
	Engine.time_scale = 1.0
	if music != null:
		AudioManager.play_music(music)
	else:
		AudioManager.stop_music(0.5)
	_play_button.pressed.connect(_on_play_pressed)
	_credits_button.pressed.connect(_on_credits_pressed)
	_play_button.grab_focus()


func _on_play_pressed() -> void:
	_play_button.disabled = true
	_credits_button.disabled = true
	Engine.time_scale = 1.0
	GameManager.arena_return = null
	GameManager.clear_level_checkpoint()
	await UITransition.leave(self)
	var error: Error = await SceneManager.change_scene(SceneManager.FIRST_SCENE_PATH)
	if error != OK:
		_play_button.disabled = false
		_credits_button.disabled = false
		await UITransition.restore(self)
		if music != null:
			AudioManager.play_music(music)


func _on_credits_pressed() -> void:
	_play_button.disabled = true
	_credits_button.disabled = true
	var error: Error = await SceneManager.show_credits(SceneManager.MAIN_MENU_PATH)
	if error != OK:
		_play_button.disabled = false
		_credits_button.disabled = false
