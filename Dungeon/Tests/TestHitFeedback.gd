extends SceneTree

class TickProbe extends Node:
	var ticks := 0
	func _process(_delta: float) -> void:
		ticks += 1

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	call_deferred("run")

func wait_real(seconds: float) -> void:
	var end := Time.get_ticks_usec() + roundi(seconds * 1000000.0)
	while Time.get_ticks_usec() < end:
		await process_frame

func run() -> void:
	create_timer(10, true, false, true).timeout.connect(func(): quit(2))
	var stop = root.get_node("HitStop")
	var world := Node2D.new()
	root.add_child(world)
	var attacker = load("res://Entity/Player/Player.tscn").instantiate()
	var target = load("res://Entity/Enemy/TinyRPG/Soldier.tscn").instantiate()
	world.add_child(attacker)
	world.add_child(target)
	attacker.set_physics_process(false)
	attacker.equipped_weapon.process_mode = Node.PROCESS_MODE_DISABLED
	target.set_physics_process(false)
	target.get_node("BTPlayer").active = false
	target.experience_reward = 0
	target.position = Vector2(100, 0)
	var target_mode = target.process_mode
	var attacker_mode = attacker.process_mode
	var victim_probe := TickProbe.new()
	var attacker_probe := TickProbe.new()
	var world_probe := TickProbe.new()
	target.add_child(victim_probe)
	attacker.add_child(attacker_probe)
	world.add_child(world_probe)
	await process_frame
	var victim_ticks = victim_probe.ticks
	var attacker_ticks = attacker_probe.ticks
	var world_ticks = world_probe.ticks
	target.take_damage(10, null, Vector2.RIGHT, 0, 0, attacker)
	check(target.process_mode == Node.PROCESS_MODE_DISABLED, "Victim did not freeze")
	check(Engine.time_scale == 1.0 and attacker.process_mode == attacker_mode, "Hit changed global or attacker time")
	check(target.knockback_velocity.x == target.hit_knockback_power, "Direct hit did not knock target away")
	var frame = target.body_sprite.frame
	await wait_real(0.02)
	check(victim_probe.ticks == victim_ticks and target.body_sprite.frame == frame, "Victim processing or animation continued")
	check(attacker_probe.ticks > attacker_ticks and world_probe.ticks > world_ticks, "Other actors or world stopped")
	await wait_real(0.1)
	check(target.process_mode == target_mode and victim_probe.ticks > victim_ticks, "Victim did not resume")
	target.knockback_velocity = Vector2.ZERO
	target.take_damage(1)
	check(target.process_mode == target_mode and target.knockback_velocity.is_zero_approx(), "Tick damage triggered hit feedback")
	target.flat_defense = 100
	var health_before_defense = target.health
	target.take_damage(1)
	check(target.health == health_before_defense - 1, "Flat defense reduced damage below one")
	target.shield_health = 1
	target.take_damage(1, null, Vector2.RIGHT, 0, 0, attacker)
	check(target.shield_health == 0 and target.health == health_before_defense - 1, "Shield did not absorb minimum damage")
	check(target.process_mode == target_mode and target.knockback_velocity.is_zero_approx(), "Blocked damage triggered hit feedback")
	target.flat_defense = 0
	target.take_damage(1, load("res://Entity/Effects/SlashHit.tscn"), Vector2.ZERO, 0, 0, attacker)
	check(target.knockback_velocity.x > 0.0, "Melee hit did not infer knockback direction")
	await wait_real(0.1)
	stop.play(target, 0.12)
	stop.play(attacker, 0.045)
	await wait_real(0.07)
	check(target.process_mode == Node.PROCESS_MODE_DISABLED and attacker.process_mode == attacker_mode, "Targets did not resume independently")
	stop.play(target, 0.1)
	await wait_real(0.06)
	check(target.process_mode == Node.PROCESS_MODE_DISABLED, "Overlapping hits ended early")
	await wait_real(0.1)
	check(target.process_mode == target_mode and Engine.time_scale == 1.0, "Overlapping hits failed to restore victim")
	var pool_probe := TickProbe.new()
	attacker.equipped_weapon.object_pool.add_child(pool_probe)
	var pool_ticks = pool_probe.ticks
	stop.play(attacker, 0.08)
	await wait_real(0.03)
	check(attacker.process_mode == Node.PROCESS_MODE_DISABLED and pool_probe.ticks > pool_ticks, "Independent projectiles stopped with victim")
	await wait_real(0.1)
	target.process_mode = Node.PROCESS_MODE_DISABLED
	stop.play(target, 0.045)
	await wait_real(0.1)
	check(target.process_mode == Node.PROCESS_MODE_DISABLED, "Previously disabled entity was enabled")
	target.process_mode = target_mode
	Engine.time_scale = 0.5
	stop.play(target, 0.045)
	await wait_real(0.1)
	check(Engine.time_scale == 0.5 and target.process_mode == target_mode, "Global slow motion changed")
	Engine.time_scale = 1.0
	stop.play(target, 0.045)
	paused = true
	await wait_real(0.1)
	check(paused and target.process_mode == target_mode, "Victim stop interfered with pause")
	paused = false
	target.take_damage(10000, null, Vector2.RIGHT, 0, 0, attacker)
	check(target.health <= 0 and target.process_mode == Node.PROCESS_MODE_DISABLED, "Lethal victim did not stop")
	await wait_real(0.1)
	var disposable := Node.new()
	world.add_child(disposable)
	stop.play(disposable, 0.5)
	disposable.queue_free()
	await process_frame
	await process_frame
	check(stop._stops.is_empty(), "Freed victim retained hit stop")
	var scene := PackedScene.new()
	var scene_root := Node.new()
	scene.pack(scene_root)
	scene_root.free()
	stop.play(attacker, 0.5)
	change_scene_to_packed(scene)
	await process_frame
	await process_frame
	check(attacker.process_mode == attacker_mode and Engine.time_scale == 1.0, "Scene change retained victim stop")
	world.queue_free()
	await process_frame
	stop.cancel()
	print("HIT FEEDBACK failures=", failures, " victim-only/animation/projectiles/overlap/pause/lifetime")
	quit(1 if failures else 0)
