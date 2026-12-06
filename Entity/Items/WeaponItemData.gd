extends Resource

enum Rarity { COMMON, RARE, UNIQUE, LEGENDARY }

const RARITY_LABELS := ["일반", "희귀", "유니크", "레전더리"]
const RARITY_COLORS := [
	Color("#b4bdcf"), Color("#82baff"), Color("#d1a0ff"), Color("#ffd080"),
]

@export var display_name: String
@export var icon: Texture2D
@export var weapon_scene: PackedScene
@export var rarity: Rarity = Rarity.COMMON
