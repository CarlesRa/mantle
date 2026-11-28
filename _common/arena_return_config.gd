class_name ArenaReturnConfig
extends Resource

@export var scene_path: String
@export var player_position: Vector2
@export var reward_form: PlayerForm
## NPC used to enter the arena: 0 = first wizard, 1 = second wizard, 2 = final wizard, -1 = unknown.
@export var npc_index: int = -1
@export var trap_done: bool = false
@export var sword_collected: bool = false
@export var in_cave: bool = false
