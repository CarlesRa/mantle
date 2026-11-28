## Configuration passed to the credits scene by SceneManager.
class_name CreditsConfig
extends Resource

## Scene loaded when the credits finish or are skipped.
@export_file("*.tscn") var return_scene_path: String = ""
## Optional music override while the credits roll.
@export var music: AudioStream
## Optional title override.
@export var title: String = ""
## Optional lines override.
@export var lines: PackedStringArray = PackedStringArray()
