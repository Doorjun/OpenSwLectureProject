extends SceneTree
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	create_timer(15).timeout.connect(func(): quit(2))
	var world := Node2D.new()
	root.add_child(world)
	var player = load("res://Entity/Player/Player.tscn").instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	player.equipped_weapon.free()
	var item = load("res://Entity/Items/Weapons/IronFist.tres")
	var weapon = item.weapon_scene.instantiate()
	player.equipped_weapon = weapon
	player.add_child(weapon)
	weapon.equip_weapon(player)
	player.strength = 20
	player.flat_attack = 0
	player.attack_direction = Vector2.RIGHT
	var catalog = load("res://Entity/Items/WeaponItemCatalog.gd")
	check(catalog.get_item_for_scene(item.weapon_scene.resource_path) == item, "Iron Fist missing from weapon catalog")
	check(weapon.hand1.sprite_frames.get_frame_texture(&"default",0).atlas.resource_path.ends_with("Iron_Fist.png"), "Wrong fist sprite")
	var strikes := [0]
	weapon.melee_attack_started.connect(func(): strikes[0] += 1)
	check(player.attack(), "First punch could not start")
	await create_timer(0.16).timeout
	check(strikes[0] == 0 and player.current_state == player.State.ATTACKING, "Heavy punch has no windup")
	await create_timer(0.22).timeout
	check(strikes[0] == 1 and weapon.attack_effect1.damage == 40, "First punch was not a single strength*200% hit")
	check(player.knockback_velocity.x >= 250.0, "Punch did not provide stronger forward impulse")
	check(not player.attack(), "Punch allowed recast before recovery")
	await create_timer(0.35).timeout
	check(player.current_state == player.State.IDLE and weapon.combo == 1, "First punch did not open second combo")
	player.knockback_velocity = Vector2.ZERO
	check(player.attack(), "Second punch could not start")
	await create_timer(0.4).timeout
	check(strikes[0] == 2 and weapon.attack_effect2.damage == 40, "Second combo did not use the other fist once")
	check(player.knockback_velocity.x >= 250.0, "Second punch did not lunge")
	await create_timer(0.7).timeout
	check(weapon.combo == 0 and strikes[0] == 2, "Combo did not reset or emitted extra punches")
	player.attack()
	await create_timer(1.15).timeout
	check(weapon.combo == 0 and strikes[0] == 3, "Single punch automatically performed both combo steps")
	weapon.interrupt_attack()
	check(weapon.combo == 0, "Interrupt did not reset combo")
	world.queue_free()
	await process_frame
	print("IRON FIST failures=", failures, " catalog/sprite/windup/2-combos/200-percent/lunge/recovery/reset")
	quit(1 if failures else 0)

