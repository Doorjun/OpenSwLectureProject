extends RefCounted

enum Perk { VENOM, SERRATED, TOXIN, DEEP_WOUND, CONTAGION, BLOOD_TRAIL, BURST, VEIL }

const POISON = preload("res://Entity/Player/Augments/StatusResources/CoatedPoison.tres")
const BLEED = preload("res://Entity/Player/Augments/StatusResources/SerratedBleed.tres")
const POISON_KIND = preload("res://Entity/StatusEffects/Poison.gd")
const BLEED_KIND = preload("res://Entity/StatusEffects/Bleed.gd")
const SPREAD_RADIUS := 200.0

var _perks: Dictionary[Perk, bool] = {}
var _tracking_attack := -1

func enable(perk: Perk) -> void:
	_perks[perk] = true

func after_dash(next_attack: int) -> void:
	if _perks.has(Perk.BLOOD_TRAIL):
		_tracking_attack = next_attack

func get_stack_bonus(effect: Entity.StatusEffectData) -> int:
	if effect.get_script() == POISON_KIND and _perks.has(Perk.TOXIN):
		return 2
	if effect.get_script() == BLEED_KIND and _perks.has(Perk.DEEP_WOUND):
		return 1
	return 0

func on_hit(source: Entity, target: Entity, attack: Vector2i) -> void:
	if _perks.has(Perk.BURST):
		_detonate(target)
		if target.current_state == Entity.State.DEAD:
			return
	var bleed := target.get_status_effect(BLEED_KIND)
	if attack.x == _tracking_attack and bleed != null:
		_tracking_attack = -1
		var stack_bonus := source.get_status_stack_bonus(bleed.definition)
		target.apply_status_effect(bleed.definition, bleed.damage_per_stack, stack_bonus, bleed.get_source())
		source.cur_stamina = minf(source.cur_stamina + 0.5, source.max_stamina)
	if _perks.has(Perk.VENOM) and randf() < 0.25:
		_apply_scaled(source, target, POISON, source.magic_power, 0.1)
	if _perks.has(Perk.SERRATED) and randf() < 0.25:
		_apply_scaled(source, target, BLEED, source.strength, 0.1)
	if _perks.has(Perk.DEEP_WOUND) and attack.y != 0:
		_apply_scaled(source, target, BLEED, source.strength, 0.2)

func _apply_scaled(
	source: Entity, target: Entity, effect: Entity.StatusEffectData, power: int, ratio: float
) -> void:
	var damage := maxi(1, roundi(power * ratio))
	target.apply_status_effect(effect, damage, source.get_status_stack_bonus(effect), source)

func _detonate(target: Entity) -> void:
	var poison := target.get_status_effect(POISON_KIND)
	var bleed := target.get_status_effect(BLEED_KIND)
	if poison == null or bleed == null:
		return
	if poison.stacks < poison.max_stacks or bleed.stacks < bleed.max_stacks:
		return
	var poison_damage := floori(poison.remaining_damage() * 0.7)
	var bleed_damage := floori(bleed.remaining_damage() * 0.7)
	target.remove_status_effect(POISON_KIND)
	target.remove_status_effect(BLEED_KIND)
	poison.definition.apply_tick(target, poison_damage)
	bleed.definition.apply_tick(target, bleed_damage)

func restores_health(effect: Entity.StatusEffectData) -> bool:
	return _perks.has(Perk.VEIL) and effect.get_script() == BLEED_KIND

func spread_poison(source: Entity, victim: Entity, poison: Entity.ActiveStatusEffect) -> void:
	if not _perks.has(Perk.CONTAGION) or poison.definition.get_script() != POISON_KIND:
		return
	if poison.time_left <= 0.0:
		return
	var candidates: Array[Entity] = []
	var origin := victim.global_position
	for node in victim.get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Entity
		if enemy == null or enemy == source or enemy.is_queued_for_deletion():
			continue
		if enemy.current_state != Entity.State.DEAD and origin.distance_squared_to(enemy.global_position) <= SPREAD_RADIUS * SPREAD_RADIUS:
			candidates.append(enemy)
	candidates.sort_custom(func(a: Entity, b: Entity) -> bool:
		return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(b.global_position)
	)
	var transferred := poison.definition.duplicate() as Entity.StatusEffectData
	transferred.duration = poison.time_left
	for index in range(mini(2, candidates.size())):
		candidates[index].apply_status_effect(
			transferred, poison.damage_per_stack, source.get_status_stack_bonus(transferred), source
		)
