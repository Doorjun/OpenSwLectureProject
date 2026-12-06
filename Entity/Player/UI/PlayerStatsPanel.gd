extends PanelContainer

const STAT_NAMES := [
	"체력", "스태미나", "스태미나 회복 속도", "이동 속도", "공격 속도", "공격 범위",
	"힘", "방어력", "마법 공격력", "마법 방어력", "고정 공격력", "고정 방어력",
	"치명타 확률", "치명타 피해", "물리 관통력", "마법 관통력", "투사체 관통 횟수",
	"생명력 흡수",
]

@onready var player := get_parent().get_parent() as Player
@onready var rows: GridContainer = $Margin/Content/Rows

var _values: Array[Label] = []

func _ready() -> void:
	for stat_name: String in STAT_NAMES:
		var name_label := Label.new()
		name_label.text = stat_name
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows.add_child(name_label)
		var value_label := Label.new()
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value_label.add_theme_color_override("font_color", Color("#a8e9df"))
		rows.add_child(value_label)
		_values.append(value_label)
	set_process(false)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed("toggle_stats"):
		return
	get_viewport().set_input_as_handled()
	visible = not visible
	set_process(visible)
	if visible:
		_refresh_values()

func _process(_delta: float) -> void:
	_refresh_values()

func _refresh_values() -> void:
	var values := [
		"%d / %d" % [maxi(player.health, 0), player.max_health],
		"%.1f / %.1f" % [player.cur_stamina, player.max_stamina],
		"%.2f / 초" % player.stamina_regen,
		"%.1f" % player.move_speed,
		"%.0f%%" % (player.attack_speed * 100.0),
		"%.0f%%" % (player.attack_range_multiplier * 100.0),
		str(player.strength), str(player.defense), str(player.magic_power), str(player.magic_defense),
		str(player.flat_attack), str(player.flat_defense),
		"%.1f%%" % player.critical_chance, "%.1f%%" % player.critical_damage,
		str(player.physical_penetration), str(player.magic_penetration), str(player.projectile_penetration),
		"%.1f%%" % player.life_steal,
	]
	for index in range(_values.size()):
		var label := _values[index]
		if label.text != values[index]:
			label.text = values[index]
