extends RefCounted

const RarityWeights = preload("res://Entity/Player/Augments/AugmentRarityWeights.gd")
const DEFAULT_RARITY_WEIGHTS = preload("res://Entity/Player/Augments/DefaultRarityWeights.tres")

const Vitality = preload("res://Entity/Player/Augments/Common/Vitality.gd")
const Power = preload("res://Entity/Player/Augments/Common/Power.gd")
const Agility = preload("res://Entity/Player/Augments/Unique/Agility.gd")
const Endurance = preload("res://Entity/Player/Augments/Rare/Endurance.gd")
const Recovery = preload("res://Entity/Player/Augments/Legendary/Recovery.gd")
const Precision = preload("res://Entity/Player/Augments/Rare/Precision.gd")
const FatalBlow = preload("res://Entity/Player/Augments/Unique/FatalBlow.gd")
const ArmorBreak = preload("res://Entity/Player/Augments/Rare/ArmorBreak.gd")
const SpellPierce = preload("res://Entity/Player/Augments/Rare/SpellPierce.gd")
const PiercingShot = preload("res://Entity/Player/Augments/Legendary/PiercingShot.gd")
const IronSkin = preload("res://Entity/Player/Augments/Common/IronSkin.gd")
const ArcaneGuard = preload("res://Entity/Player/Augments/Common/ArcaneGuard.gd")
const HonedEdge = preload("res://Entity/Player/Augments/Common/HonedEdge.gd")
const Spellcraft = preload("res://Entity/Player/Augments/Rare/Spellcraft.gd")
const ImpactPadding = preload("res://Entity/Player/Augments/Rare/ImpactPadding.gd")
const QuickHands = preload("res://Entity/Player/Augments/Rare/QuickHands.gd")
const WideSwing = preload("res://Entity/Player/Augments/Unique/WideSwing.gd")
const DualWard = preload("res://Entity/Player/Augments/Unique/DualWard.gd")
const TitanReach = preload("res://Entity/Player/Augments/Legendary/TitanReach.gd")
const RecklessMight = preload("res://Entity/Player/Augments/Legendary/RecklessMight.gd")
const VampiricEdge = preload("res://Entity/Player/Augments/Common/VampiricEdge.gd")
const DesperateRecovery = preload("res://Entity/Player/Augments/Common/DesperateRecovery.gd")
const PursuitInstinct = preload("res://Entity/Player/Augments/Rare/PursuitInstinct.gd")
const Fracture = preload("res://Entity/Player/Augments/Rare/Fracture.gd")
const BloodReserve = preload("res://Entity/Player/Augments/Unique/BloodReserve.gd")
const ChainShot = preload("res://Entity/Player/Augments/Unique/ChainShot.gd")
const BloodPrice = preload("res://Entity/Player/Augments/Legendary/BloodPrice.gd")
const Aftershock = preload("res://Entity/Player/Augments/Legendary/Aftershock.gd")
const VenomCoating = preload("res://Entity/Player/Augments/Common/VenomCoating.gd")
const SerratedEdge = preload("res://Entity/Player/Augments/Common/SerratedEdge.gd")
const ToxinBuildup = preload("res://Entity/Player/Augments/Rare/ToxinBuildup.gd")
const DeepWound = preload("res://Entity/Player/Augments/Rare/DeepWound.gd")
const Contagion = preload("res://Entity/Player/Augments/Unique/Contagion.gd")
const BloodTrail = preload("res://Entity/Player/Augments/Unique/BloodTrail.gd")
const ToxicBloodBurst = preload("res://Entity/Player/Augments/Legendary/ToxicBloodBurst.gd")
const BloodVeil = preload("res://Entity/Player/Augments/Legendary/BloodVeil.gd")

static var _random := RandomNumberGenerator.new()

static func get_all() -> Array[PlayerAugment]:
	return [
		Vitality.new(), Power.new(), Agility.new(), Endurance.new(), Recovery.new(),
		Precision.new(), FatalBlow.new(), ArmorBreak.new(), SpellPierce.new(), PiercingShot.new(),
		IronSkin.new(), ArcaneGuard.new(), HonedEdge.new(), Spellcraft.new(), ImpactPadding.new(),
		QuickHands.new(), WideSwing.new(), DualWard.new(), TitanReach.new(), RecklessMight.new(),
		VampiricEdge.new(), DesperateRecovery.new(), PursuitInstinct.new(), Fracture.new(),
		BloodReserve.new(), ChainShot.new(), BloodPrice.new(), Aftershock.new(),
		VenomCoating.new(), SerratedEdge.new(), ToxinBuildup.new(), DeepWound.new(),
		Contagion.new(), BloodTrail.new(), ToxicBloodBurst.new(), BloodVeil.new(),
	]

static func draw(
	count: int, settings: RarityWeights = null, acquired_once: Dictionary[Script, bool] = {}
) -> Array[PlayerAugment]:
	var pool := get_all()
	var by_rarity: Array[Array] = [[], [], [], []]
	for augment in pool:
		if not acquired_once.has(augment.get_script()):
			by_rarity[augment.rarity].append(augment)

	var weights := (settings if settings != null else DEFAULT_RARITY_WEIGHTS).get_weights()
	for rarity in range(weights.size()):
		if by_rarity[rarity].is_empty():
			weights[rarity] = 0.0

	var choices: Array[PlayerAugment] = []
	for index in range(count):
		if weights.count(0.0) == weights.size():
			break
		var rarity := _random.rand_weighted(weights)
		var candidates := by_rarity[rarity]
		choices.append(candidates.pop_at(_random.randi_range(0, candidates.size() - 1)))
		if candidates.is_empty():
			weights[rarity] = 0.0
	return choices
