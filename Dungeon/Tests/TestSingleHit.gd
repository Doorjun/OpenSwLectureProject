extends SceneTree
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func wait_real(seconds: float) -> void:
	var end := Time.get_ticks_usec() + roundi(seconds * 1000000.0)
	while Time.get_ticks_usec() < end:
		await process_frame

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	create_timer(10, true, false, true).timeout.connect(func(): quit(2))
	var world := Node2D.new()
	root.add_child(world)
	var attacker = load("res://Entity/Player/Player.tscn").instantiate()
	attacker.process_mode = Node.PROCESS_MODE_DISABLED
	world.add_child(attacker)
	var targets: Array = []
	for position in [Vector2(100, 0), Vector2(400, 0)]:
		var target = load("res://Entity/Enemy/TinyRPG/Soldier.tscn").instantiate()
		world.add_child(target)
		target.get_node("BTPlayer").active = false
		target.set_physics_process(false)
		target.max_health = 1000
		target.health = 1000
		target.hit_knockback_power = 0
		target.position = position
		targets.append(target)
	var target = targets[0]
	var other = targets[1]
	var area = target.get_node("Hitbox")
	var proxy := Area2D.new()
	target.add_child(proxy)
	proxy.owner = target
	var effect = load("res://Entity/Player/Weapon/AttackEffect/slash_effect.tscn").instantiate()
	world.add_child(effect)
	effect.position = Vector2(100, -13)
	effect.play_animation(10)
	effect.animation_tree.active = false
	effect.monitoring = true
	var hits = [0]
	effect.damage_dealt.connect(func(): hits[0] += 1)
	await wait_real(0.35)
	check(target.health == 990 and hits[0] == 1, "One melee swing hit repeatedly across victim hit stop")
	effect._on_area_entered(proxy)
	check(target.health == 990, "Second hitbox duplicated damage")
	effect._on_area_entered(other.get_node("Hitbox"))
	check(other.health == 990, "Swing could not hit a different enemy")
	effect.monitoring = false
	await physics_frame
	await process_frame
	effect.play_animation(10)
	effect.monitoring = true
	await wait_real(0.2)
	check(target.health == 980, "Next melee swing could not hit the same enemy")
	effect.monitoring = false
	effect.play_animation(10, 0, 0, 1.0, attacker)
	effect._on_area_entered(attacker.get_node("Hitbox"))
	check(attacker.health == attacker.max_health, "Melee hit its own source")
	effect.queue_free()
	await process_frame
	var bullet = load("res://Entity/Player/Weapon/Bullet/Bullet.tscn").instantiate()
	world.add_child(bullet)
	bullet.position = Vector2(100, -13)
	bullet.wall_collision_mask = 0
	bullet.set_bullet(10, Vector2.RIGHT, 0.0, 5.0, 3, 0, 0, attacker)
	bullet.set_physics_process(false)
	var before = target.health
	await wait_real(0.3)
	check(target.health == before - 10 and bullet.penetration == 2, "Piercing projectile rehit victim during hit stop")
	bullet._on_hit_box_area_entered(proxy)
	check(target.health == before - 10, "Projectile hit a second hurtbox twice")
	before = other.health
	bullet._on_hit_box_area_entered(other.get_node("Hitbox"))
	check(other.health == before - 10 and bullet.penetration == 1, "Projectile did not pierce another target")
	bullet.deactivate()
	await physics_frame
	await process_frame
	bullet.set_bullet(7, Vector2.RIGHT, 0.0, 5.0, 3, 0, 0, attacker)
	bullet.set_physics_process(false)
	before = target.health
	await wait_real(0.2)
	check(target.health == before - 7, "Pooled projectile retained previous targets")
	bullet.deactivate()
	await physics_frame
	await process_frame
	bullet.flight = 1
	bullet.set_bullet(5, Vector2.RIGHT, 0.0, 1.0, 0, 0, 0, attacker)
	bullet.set_physics_process(false)
	before = target.health
	await wait_real(0.15)
	check(target.health == before - 5, "Returning projectile outbound hit failed")
	bullet._physics_process(0.41)
	bullet._on_hit_box_area_entered(area)
	bullet._on_hit_box_area_entered(proxy)
	await wait_real(0.15)
	check(target.health == before - 10, "Returning projectile must hit once per leg")
	root.get_node("HitStop").cancel()
	world.queue_free()
	await process_frame
	print("SINGLE HIT failures=", failures, " overlap/hit-stop/multiple-hurtboxes/next-swing/piercing/pool/return")
	quit(1 if failures else 0)
