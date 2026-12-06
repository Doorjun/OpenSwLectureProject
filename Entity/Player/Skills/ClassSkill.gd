extends Resource

@export var icon: Texture2D
@export var display_name := ""
@export_multiline var description := ""
@export_range(0.1,60.0,0.1) var cooldown := 8.0
@export var effect_scene: PackedScene
@export_range(0.1,20.0,0.1) var damage_multiplier := 5.0
@export_range(16.0,300.0,1.0) var reach := 140.0
@export_range(10.0,175.0,1.0) var arc_degrees := 130.0

@export var invulnerable_during_cast := false
@export var reset_cooldown_on_kill := false
@export_range(0.0,300.0,1.0) var dash_distance := 0.0
@export_range(0.05,1.0,0.01) var dash_duration := 0.3
