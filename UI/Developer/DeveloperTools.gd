extends CanvasLayer

const Augments = preload("res://Entity/Player/Augments/AugmentCatalog.gd")
const Items = preload("res://Entity/Items/WeaponItemCatalog.gd")
const ItemData = preload("res://Entity/Items/WeaponItemData.gd")

@onready var dungeon = get_parent()
@onready var selection = dungeon.get_node("AugmentSelection")
@onready var toggle_button: Button = selection.get_node("Acquire")
@onready var window: PanelContainer = $Window
@onready var tabs: TabContainer = $Window/Margin/Content/Tabs
@onready var augment_choice: OptionButton = tabs.get_node("Augments/Choice")
@onready var augment_description: Label = tabs.get_node("Augments/Description")
@onready var item_choice: OptionButton = tabs.get_node("Items/Choice")
@onready var status: Label = $Window/Margin/Content/Status
@onready var seed_label: Label = tabs.get_node("Dungeon/Seed")
@onready var enemy_paths: CheckButton = tabs.get_node("Dungeon/EnemyPaths")

var _augments: Array[PlayerAugment] = []

func _ready() -> void:
	toggle_button.pressed.connect(toggle)
	$Window/Margin/Content/Header/Close.pressed.connect(close)
	tabs.set_tab_title(0, "증강")
	tabs.set_tab_title(1, "아이템")
	tabs.set_tab_title(2, "플레이어")
	tabs.set_tab_title(3, "던전")
	_augments = Augments.get_all()
	for augment in _augments:
		augment_choice.add_item("[%s] %s" % [ItemData.RARITY_LABELS[augment.rarity], augment.title])
	for item in Items.ITEMS:
		item_choice.add_item("[%s] %s" % [ItemData.RARITY_LABELS[item.rarity], item.display_name])
	augment_choice.item_selected.connect(_show_augment_description)
	_show_augment_description(0)
	tabs.get_node("Augments/Offer").pressed.connect(_offer_augment)
	tabs.get_node("Augments/Apply").pressed.connect(_apply_augment)
	tabs.get_node("Items/Chest").pressed.connect(_spawn_chest)
	tabs.get_node("Items/GoldChest").pressed.connect(_spawn_gold_chest)
	tabs.get_node("Items/Shopkeeper").pressed.connect(_spawn_shopkeeper)
	tabs.get_node("Items/Random").pressed.connect(_spawn_random_item)
	tabs.get_node("Items/Spawn").pressed.connect(_spawn_item)
	tabs.get_node("Player/Recover").pressed.connect(_recover)
	tabs.get_node("Player/LevelUp").pressed.connect(_level_up)
	tabs.get_node("Player/UnlimitedStamina").toggled.connect(_set_unlimited_stamina)
	tabs.get_node("Player/TenfoldAttack").toggled.connect(_set_tenfold_attack)
	tabs.get_node("Dungeon/NewSeed").pressed.connect(_regenerate.bind(true))
	tabs.get_node("Dungeon/SameSeed").pressed.connect(_regenerate.bind(false))
	tabs.get_node("Dungeon/BossCorridor").pressed.connect(_travel_to_boss_corridor)
	tabs.get_node("Dungeon/NextStage").pressed.connect(_advance_stage)
	enemy_paths.toggled.connect(_set_enemy_paths)
	dungeon.room_created.connect(_on_room_created)
	dungeon.dungeon_generated.connect(_on_dungeon_generated)

func _process(_delta: float) -> void:
	toggle_button.disabled = get_tree().paused and not window.visible

func toggle() -> void:
	if window.visible:
		close()
	elif not get_tree().paused:
		window.show()
		status.text = ""
		seed_label.text = "현재 시드  %d" % dungeon.current_seed
		get_tree().paused = true

func close() -> void:
	if not window.visible:
		return
	window.hide()
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and window.is_ancestor_of(focused):
		focused.release_focus()
	get_tree().paused = false
	selection._try_open_level_reward.call_deferred()

func _input(event: InputEvent) -> void:
	if window.visible and event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()

func _exit_tree() -> void:
	if window.visible:
		get_tree().paused = false

func _player() -> Player:
	var player := dungeon.player as Player
	if not is_instance_valid(player) or player.current_state == Entity.State.DEAD:
		status.text = "살아 있는 플레이어가 필요합니다."
		return null
	return player

func _show_augment_description(index: int) -> void:
	augment_description.text = _augments[index].description

func _offer_augment() -> void:
	if _player() == null:
		return
	close()
	selection._open()

func _apply_augment() -> void:
	var augment := _augments[augment_choice.selected]
	if selection.apply_augment(augment):
		status.text = "%s 적용 완료" % augment.title
	else:
		status.text = "이미 획득한 단일 증강이거나 적용할 플레이어가 없습니다."

func _spawn_chest() -> void:
	var player := _player()
	if player != null:
		Items.spawn_chest_near(player)
		status.text = "플레이어 근처에 무기 상자를 생성했습니다."

func _spawn_gold_chest() -> void:
	var player := _player()
	if player != null:
		Items.spawn_gold_chest_near(player)
		status.text = "플레이어 근처에 황금 무기 상자를 생성했습니다."

func _spawn_random_item() -> void:
	var player := _player()
	if player != null:
		Items.spawn_random_near(player)
		status.text = "플레이어 근처에 무기를 생성했습니다."

func _spawn_item() -> void:
	var player := _player()
	if player != null:
		var item = Items.ITEMS[item_choice.selected]
		Items.spawn_near(item, player)
		status.text = "%s 생성 완료" % item.display_name

func _recover() -> void:
	var player := _player()
	if player != null:
		player.health = player.max_health
		player.cur_stamina = player.max_stamina
		status.text = "체력과 스태미나를 회복했습니다."

func _level_up() -> void:
	var player := _player()
	if player != null:
		player.add_experience(player.experience_for_next_level() - player.experience)
		close()

func _set_unlimited_stamina(enabled: bool) -> void:
	var player := dungeon.player as Player
	if is_instance_valid(player):
		player.unlimited_stamina = enabled
		if enabled:
			player.cur_stamina = player.max_stamina
	status.text = "스태미나 무제한 %s" % ("켜짐" if enabled else "꺼짐")

func _regenerate(new_seed: bool) -> void:
	close()
	if new_seed:
		dungeon._on_new_seed_pressed()
	else:
		dungeon._on_same_seed_pressed()

func _travel_to_boss_corridor() -> void:
	var player := _player()
	if player == null:
		return
	if dungeon.travel_to_boss_corridor(player):
		close()
	else:
		status.text = "보스 방 앞에 이동할 수 있는 복도 칸이 없습니다."

func _advance_stage() -> void:
	if _player() != null and not dungeon.advance_stage():
		status.text = "다음 스테이지를 생성하지 못했습니다."

func _set_tenfold_attack(enabled: bool) -> void:
	var player := dungeon.player as Player
	if is_instance_valid(player):
		player.outgoing_damage_multiplier = 10 if enabled else 1
	status.text = "공격력 10배 %s" % ("켜짐" if enabled else "꺼짐")

func _set_enemy_paths(enabled: bool) -> void:
	for node in get_tree().get_nodes_in_group(&"enemies"):
		if dungeon.is_ancestor_of(node):
			_update_enemy_path_debug(node)
	status.text = "적 이동 경로 표시 %s" % ("켜짐" if enabled else "꺼짐")

func _on_room_created(room: Node2D, _index: int) -> void:
	room.enemy_spawned.connect(_update_enemy_path_debug)

func _update_enemy_path_debug(node: Node2D) -> void:
	var enemy := node as Enemy
	if enemy != null:
		enemy.nav_agent.debug_enabled = enemy_paths.button_pressed

func _on_dungeon_generated(_seed: int) -> void:
	close()
	seed_label.text = "현재 시드  %d" % dungeon.current_seed
	_set_unlimited_stamina(tabs.get_node("Player/UnlimitedStamina").button_pressed)
	_set_tenfold_attack(tabs.get_node("Player/TenfoldAttack").button_pressed)

func _spawn_shopkeeper() -> void:
	var player := _player()
	if player != null:
		load("res://Entity/NPC/Shopkeeper.gd").spawn_near(player)
		status.text = "플레이어 근처에 상인을 생성했습니다."
