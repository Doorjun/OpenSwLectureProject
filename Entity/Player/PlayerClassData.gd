class_name PlayerClassData
extends Resource

static var pending_selection: PlayerClassData

@export var display_name: String
@export_multiline var description: String
## The player animation tree expects four frames in Idle and Idle_Back,
## and six frames in Run, Run_Back and Death.
@export var body_frames: SpriteFrames
const ClassSkill = preload("res://Entity/Player/Skills/ClassSkill.gd")
@export var class_skill: ClassSkill
@export var starting_weapon: PackedScene
@export_range(1, 1000, 1) var max_health: int = 100
@export_range(1.0, 10.0, 0.5) var max_stamina: float = 3.0
@export var dash_hit_window: float = 0.0
@export var dash_hit_refund: float = 0.0
@export var focus_penetration: int = 0
@export var focus_cooldown: float = 0.0
