extends Panel

@onready var icon: TextureRect = $IconFrame/Icon
@onready var cooldown_cover: ColorRect = $IconFrame/CooldownCover
@onready var countdown: Label = $IconFrame/Countdown
@onready var key_label: Label = $IconFrame/KeyBadge/Key
@onready var skill_name: Label = $SkillName
@onready var status: Label = $Status
@onready var progress: ProgressBar = $Progress

func update_skill(player: Node) -> void:
	var data = player.class_data
	if data == null or data.class_skill == null:
		hide()
		return
	show()
	var skill = data.class_skill
	icon.texture = skill.icon
	skill_name.text = skill.display_name
	var bindings := InputMap.action_get_events(&"class_skill")
	key_label.text = "Q"
	if not bindings.is_empty():
		var key := bindings[0] as InputEventKey
		key_label.text = OS.get_keycode_string(key.physical_keycode if key.physical_keycode != 0 else key.keycode) if key != null else bindings[0].as_text()
	var remaining: float = maxf(player.class_skill_time_left,0.0)
	var ratio := clampf(remaining/maxf(skill.cooldown,0.001),0.0,1.0)
	cooldown_cover.size = Vector2(64,64*ratio)
	cooldown_cover.visible = remaining>0.0
	countdown.visible = remaining>0.0
	countdown.text = "%.1f" % remaining
	progress.value = (1.0-ratio)*100.0
	var dead: bool = player.current_state == player.State.DEAD
	var casting := is_instance_valid(player._active_class_skill)
	if dead:
		status.text = "사용 불가"
	elif casting:
		status.text = "시전 중"
	elif remaining>0.0:
		status.text = "재사용 %.1f초" % remaining
	else:
		status.text = "사용 가능"
	icon.modulate = Color(0.4,0.46,0.52) if dead else (Color(0.6,0.68,0.75) if remaining>0.0 else Color.WHITE)
	status.modulate = Color(0.55,0.6,0.66) if dead else (Color(0.7,0.76,0.83) if remaining>0.0 else Color(0.45,1.0,0.8))
