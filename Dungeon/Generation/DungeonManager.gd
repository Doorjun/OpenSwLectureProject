extends Node2D

signal dungeon_generated(seed_value: int)
signal room_created(room: Node2D, index: int)

const RoomScript = preload("res://Dungeon/Modules/Room.gd")
const LayoutGenerator = preload("res://Dungeon/Generation/DungeonGenerator.gd")
const Catalog = preload("res://Dungeon/Modules/ModuleCatalog.gd")
const Alignment = preload("res://Dungeon/Generation/PortAlignment.gd")
const Assembler = preload("res://Dungeon/Generation/DungeonAssembler.gd")
const Validator = preload("res://Dungeon/Generation/DungeonValidator.gd")
const DungeonNavigation = preload("res://Dungeon/Generation/DungeonNavigation.gd")
const DungeonLighting = preload("res://Dungeon/Presentation/DungeonLighting.gd")
const TilePalette = preload("res://Dungeon/Tiles/DungeonTiles.gd")
const ExperiencePool = preload("res://Entity/Items/ExperiencePool.gd")
const DimensionPortal = preload("res://Dungeon/Presentation/DimensionPortal.gd")
const GoldWeaponChest = preload("res://Entity/Items/GoldWeaponChest.tscn")
const ENEMY_STATS_PER_STAGE := 1.2
const BOSS_CHEST_OFFSET := Vector2(0, 96)

@export_category("Dungeon")
@export_range(2, 32, 1) var room_count: int = 3
@export var start_room_scene: PackedScene
@export var boss_room_scene: PackedScene = preload("res://Dungeon/Authored/Rooms/DemonBossRoom.tscn")
@export var even_stage_boss_room_scene: PackedScene = preload("res://Dungeon/Authored/Rooms/BossRoom.tscn")
@export var room_scenes: Array[PackedScene] = []
@export var corridor_scenes: Array[PackedScene] = []
@export var player_scene: PackedScene = preload("res://Entity/Player/Player.tscn")
@export var tile_palette: TilePalette
@export var generate_on_ready: bool = true
@export var spawn_enemies: bool = true

@export_category("Layout")
@export var dungeon_seed: int = 42
@export var randomize_seed: bool = true
@export_range(2, 7, 1) var corridor_width: int = 3

var current_seed: int = 0
var stage := 1
var layout: Dictionary = {}
var rooms: Array = []
var corridors: Array = []
var dungeon_result: Dictionary = {}
var generated: Node2D
var player: Node2D
var last_error: String = ""
var player_class: PlayerClassData

func _ready() -> void:
	player_class = PlayerClassData.pending_selection
	PlayerClassData.pending_selection = null
	if generate_on_ready:
		regenerate()

# A successful regeneration starts a fresh run, including HP/stamina/enemies.
# Build and validate first; invalid settings leave the current run intact.
func regenerate(seed_override: int = -1) -> bool:
	return _generate(seed_override, 1)

func _generate(seed_override: int, next_stage: int, continuing_player: Player = null) -> bool:
	last_error = ""
	if room_count < 2 or start_room_scene == null or boss_room_scene == null or player_scene == null:
		return fail("Assign a start room, boss room and player; room_count must be >= 2.")
	var catalog := Catalog.new()
	var definitions: Array = []
	var scenes: Array[PackedScene] = [start_room_scene]
	scenes.append_array(room_scenes)
	var stage_boss_room := boss_room_scene
	if next_stage % 2 == 0 and even_stage_boss_room_scene != null:
		stage_boss_room = even_stage_boss_room_scene
	scenes.append(stage_boss_room)
	for scene in scenes:
		var definition := catalog.read_scene(scene, true)
		if definition.has("error"): return fail(definition.error)
		definitions.append(definition)
	if definitions[0].room_type == &"boss" or definitions.back().room_type != &"boss":
		return fail("The start room cannot be a boss room; Boss Room Scene must use room_type boss.")
	var corridor_definitions: Array = []
	for scene in corridor_scenes:
		var definition := catalog.read_scene(scene, false)
		if definition.has("error"): return fail(definition.error)
		corridor_definitions.append(definition)
	var next_seed := seed_override
	if next_seed == -1:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		next_seed = int(rng.randi()) if randomize_seed else dungeon_seed
	var next_layout := LayoutGenerator.new().generate(room_count, definitions, next_seed, corridor_definitions, corridor_width)
	if next_layout.has("error"):
		return fail(next_layout.error)
	var result := Assembler.new().assemble(next_layout, definitions, corridor_definitions)
	var candidate: Node2D = result.world
	var boss_count := 0
	for room in result.rooms:
		if room.room_type == &"boss":
			boss_count += 1
	if boss_count != 1:
		candidate.free()
		return fail("Dungeon must contain exactly one boss room.")
	var error := Validator.new().validate(result)
	if not error.is_empty():
		candidate.free()
		return fail(error)
	var navigation_region := DungeonNavigation.build_region(result.rooms + result.corridors)
	if navigation_region == null:
		candidate.free()
		return fail("Could not bake the dungeon navigation mesh.")
	candidate.add_child(navigation_region)
	var next_player: Node2D = continuing_player
	if next_player == null:
		next_player = player_scene.instantiate() as Node2D
	if next_player == null:
		candidate.free()
		return fail("Player scene must have a Node2D root.")
	if continuing_player == null and next_player is Player and player_class != null:
		next_player.class_data = player_class
	if continuing_player != null:
		continuing_player.prepare_for_stage_transition()
		generated.remove_child(continuing_player)
	if is_instance_valid(generated):
		remove_child(generated)
		generated.queue_free()
	generated = candidate
	rooms = result.rooms
	corridors = result.corridors
	dungeon_result = result
	layout = next_layout
	current_seed = next_seed
	stage = next_stage
	var enemy_stat_multiplier := pow(ENEMY_STATS_PER_STAGE, stage - 1)
	for room in rooms:
		room.encounters_enabled = spawn_enemies
		room.enemy_stat_multiplier = enemy_stat_multiplier
		if room.has_signal(&"boss_room_cleared"):
			room.boss_room_cleared.connect(_on_boss_room_cleared.bind(room), CONNECT_ONE_SHOT)
	add_child(generated)
	ExperiencePool.attach_to(generated)
	DungeonLighting.configure(rooms + corridors)
	for module in rooms + corridors:
		for layer in module.tile_layers():
			layer.update_internals()
	player = next_player
	player.position = rooms[0].position + rooms[0].get_node("PlayerSpawn").position
	generated.add_child(player)
	if continuing_player != null:
		player.reset_physics_interpolation()
		var camera := player.get_node_or_null("Camera2D") as Camera2D
		if camera != null:
			camera.make_current()
			camera.reset_smoothing()
	for index in range(rooms.size()):
		room_created.emit(rooms[index], index)
	if has_node("DungeonUI/Controls/Status"):
		$DungeonUI/Controls/Status.text = "스테이지 %d  |  시드 %d  |  방 %d개" % [stage, current_seed, rooms.size()]
	dungeon_generated.emit(current_seed)
	return true

func _on_boss_room_cleared(room: Node2D) -> void:
	if room.get_parent() != generated or not player is Player:
		return
	var bounds: Rect2i = room.bounds
	var center := Rect2(bounds).get_center() * Alignment.TILE_SIZE
	var spawn: Vector2 = room.get_node("PlayerSpawn").position
	var reachable := Catalog.flood(Catalog.floor_cells(room), Vector2i((spawn / Alignment.TILE_SIZE).floor()))
	var portal_center := _nearest_floor(center, reachable, spawn)
	var portal := DimensionPortal.new()
	portal.name = "DimensionPortal"
	portal.traveler = player
	portal.position = generated.to_local(room.to_global(portal_center))
	portal.travel_requested.connect(_on_portal_requested.bind(portal))
	generated.add_child(portal)

	var chest := GoldWeaponChest.instantiate() as Node2D
	var chest_position := _nearest_floor(portal_center + BOSS_CHEST_OFFSET, reachable, spawn)
	chest.position = generated.to_local(room.to_global(chest_position))
	generated.add_child(chest)

func _nearest_floor(preferred: Vector2, reachable: Dictionary, fallback: Vector2) -> Vector2:
	if reachable.has(Vector2i((preferred / Alignment.TILE_SIZE).floor())):
		return preferred
	var nearest := fallback
	for cell: Vector2i in reachable:
		var floor_center := (Vector2(cell) + Vector2(0.5, 0.5)) * Alignment.TILE_SIZE
		if floor_center.distance_squared_to(preferred) < nearest.distance_squared_to(preferred):
			nearest = floor_center
	return nearest

func _on_portal_requested(portal: DimensionPortal) -> void:
	if portal.get_parent() != generated or portal.traveler != player:
		return
	if not advance_stage():
		portal.show_travel_error()

func advance_stage() -> bool:
	var traveler := player as Player
	if not is_instance_valid(traveler) or traveler.current_state == Entity.State.DEAD:
		return false
	var seed := int(randi())
	if seed == current_seed:
		seed = (seed + 1) & 0xffffffff
	return _generate(seed, stage + 1, traveler)

func travel_to_boss_corridor(traveler: Player) -> bool:
	for link in dungeon_result.get("links", []):
		var corridor: Node2D
		var port_id: StringName
		if link.a in rooms and link.a.room_type == &"boss":
			corridor = link.b
			port_id = link.b_port
		elif link.b in rooms and link.b.room_type == &"boss":
			corridor = link.a
			port_id = link.a_port
		if corridor == null or corridor.opened_directions.size() != 2:
			continue
		var port: Dictionary = corridor.get_node("Connections/" + String(port_id)).port_data()
		var preferred: Vector2i = port.cell - Alignment.NORMALS[port.direction] * 2
		var cells := Catalog.floor_cells(corridor).keys()
		cells.sort_custom(func(a: Vector2i, b: Vector2i): return Vector2(a).distance_squared_to(Vector2(preferred)) < Vector2(b).distance_squared_to(Vector2(preferred)))
		for cell: Vector2i in cells:
			var destination := corridor.to_global((Vector2(cell) + Vector2(0.5, 0.5)) * Alignment.TILE_SIZE)
			var placement := traveler.global_transform
			placement.origin = destination
			if not traveler.test_move(placement, Vector2.ZERO, null, traveler.safe_margin, true):
				traveler.fast_travel_to(destination)
				return true
	return false

func fail(message: String) -> bool:
	last_error = message
	push_warning(message)
	if has_node("DungeonUI/Controls/Status"):
		$DungeonUI/Controls/Status.text = "던전을 생성하지 못했습니다. 다시 시도해 주세요."
	return false

func _on_new_seed_pressed() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	regenerate(int(rng.randi()))

func _on_same_seed_pressed() -> void:
	regenerate(current_seed)
