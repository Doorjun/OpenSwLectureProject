extends CanvasLayer

@onready var player = get_parent()
@onready var health_bar: ProgressBar = $Panel/HealthBar
@onready var stamina_bar: ProgressBar = $Panel/StaminaBar
@onready var health_value: Label = $Panel/HealthValue
@onready var stamina_value: Label = $Panel/StaminaValue
@onready var class_status: Label = $Panel/ClassStatus
@onready var experience_bar: ProgressBar = $ExperienceBar
@onready var experience_label: Label = $ExperienceLabel

func _ready() -> void:
	player.gold_changed.connect(_update_gold)
	_update_gold()
	player.experience_changed.connect(_update_experience)
	_update_experience()
	if player.class_data != null:
		class_status.show()
		$Panel.offset_bottom += 28.0

func _update_gold() -> void:
	$Panel/GoldValue.text = str(player.gold)

func _update_experience() -> void:
	var required: int = player.experience_for_next_level()
	experience_bar.max_value = required
	experience_bar.value = player.experience
	experience_label.text = "레벨 %d  ·  %d / %d" % [player.level, player.experience, required]

func _process(_delta: float) -> void:
	health_bar.max_value = player.max_health
	health_bar.value = clampi(player.health, 0, player.max_health)
	health_value.text = "%d / %d" % [health_bar.value, player.max_health]
	if player.shield_health > 0:
		health_value.text += "  +%d" % player.shield_health
	stamina_bar.max_value = maxf(player.max_stamina, 0.001)
	stamina_bar.value = clampf(player.cur_stamina, 0.0, player.max_stamina)
	stamina_value.text = "%.1f / %.1f" % [stamina_bar.value, player.max_stamina]
	stamina_bar.modulate.a = 0.55 if player.cur_stamina < 1.0 else 1.0
	$SkillSlot.update_skill(player)
	if class_status.visible:
		_update_class_status()

func _update_class_status() -> void:
	var data: PlayerClassData = player.class_data
	if player.current_state == Entity.State.DEAD:
		class_status.text = data.display_name
	elif data.class_skill != null:
		class_status.text = data.display_name
		if player.dash_hit_time_left > 0.0:
			class_status.text += " · 대시 연계 %.1f초" % player.dash_hit_time_left
	elif data.focus_penetration > 0:
		if is_instance_valid(player.equipped_weapon) and player.equipped_weapon.next_volley_penetration_bonus > 0:
			class_status.text = "%s  ·  집중 완료" % data.display_name
		elif player.focus_time_left > 0.0:
			class_status.text = "%s  ·  집중 재사용 %.1f초" % [data.display_name, player.focus_time_left]
		else:
			var bindings := InputMap.action_get_events(&"class_skill")
			var binding := bindings[0].as_text().trim_suffix(" (Physical)") if not bindings.is_empty() else ""
			class_status.text = "%s  ·  집중 사격 [%s]" % [data.display_name, binding]
	elif player.dash_hit_time_left > 0.0:
		class_status.text = "%s  ·  대시 연계 %.1f초" % [data.display_name, player.dash_hit_time_left]
	else:
		class_status.text = data.display_name
