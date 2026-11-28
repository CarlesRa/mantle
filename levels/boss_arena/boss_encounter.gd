class_name BossEncounter
extends Resource

## Boss scene and presentation resources for one encounter in the shared arena.
@export var boss_scene: PackedScene
@export var player_form: PlayerForm
@export var reward_form: PlayerForm
@export var background: Texture2D
@export var music: AudioStream
## Only this encounter continues to the ending scene after its portal is used.
@export var is_final_boss: bool = false
