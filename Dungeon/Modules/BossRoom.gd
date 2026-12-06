@tool
extends "res://Dungeon/Modules/Room.gd"

signal boss_encounter_started
signal boss_encounter_ended
signal boss_room_cleared

@export var boss_intro_enabled := true
var intro_active := false
var intro_played := false
var _intro: Node2D
var _pending_activation: Array[Dictionary] = []
var _boss_defeated := false
const BossIntro = preload("res://Dungeon/Presentation/BossIntro.gd")

func _start_encounter(player: Node2D) -> void:
	var was_active := encounter_active
	super._start_encounter(player)
	if was_active or not encounter_active:
		return
	for enemy in _enemies:
		if enemy.get_meta(&"is_boss", false):
			boss_encounter_started.emit()
			if intro_played or not boss_intro_enabled:
				break
			intro_played = true
			intro_active = true
			_intro = BossIntro.new()
			add_child(_intro)
			_intro.finished.connect(_on_intro_finished)
			_intro.start(player, enemy)
			break

func _on_enemy_died(enemy: Node2D) -> void:
	var boss_defeated := encounter_active and _enemies.has(enemy) and bool(enemy.get_meta(&"is_boss", false))
	super._on_enemy_died(enemy)
	if boss_defeated:
		_boss_defeated = enemy is Entity and enemy.current_state == Entity.State.DEAD
		boss_encounter_ended.emit()

func _activate_spawned_enemy(reference: WeakRef, original_mode: int) -> void:
	if intro_active:
		_pending_activation.append({"ref": reference, "mode": original_mode})
	else:
		super._activate_spawned_enemy(reference, original_mode)

func _on_enemy_spawned(enemy: Node2D) -> void:
	super._on_enemy_spawned(enemy)
	if intro_active and is_instance_valid(_intro):
		_intro.hold(enemy)

func _on_intro_finished() -> void:
	intro_active = false
	for saved in _pending_activation:
		super._activate_spawned_enemy(saved.ref, saved.mode)
	_pending_activation.clear()

func _finish_encounter() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	var was_cleared := encounter_cleared
	if _enemies.is_empty() and is_instance_valid(_intro):
		_intro.finish_now()
	super._finish_encounter()
	if not was_cleared and encounter_cleared and _boss_defeated:
		boss_room_cleared.emit()
