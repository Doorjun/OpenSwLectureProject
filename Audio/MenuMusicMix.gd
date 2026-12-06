extends Node
## Menu coloration is separate from the Music bus volume controlled by Settings.
@export_range(-30.0, 0.0, 0.5) var menu_volume_db := -9.0
@export_range(200.0, 10000.0, 100.0) var menu_cutoff_hz := 1800.0
@export_range(0.01, 2.0, 0.01) var transition_duration := 0.25
var blend := 0.0
var _filter := AudioEffectLowPassFilter.new()
var _gain := AudioEffectAmplify.new()
var _bus := -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bus = AudioServer.get_bus_index("Music")
	if _bus < 0:
		set_process(false)
		return
	_filter.cutoff_hz = 20500.0
	_filter.resonance = 0.5
	_filter.db = AudioEffectFilter.FILTER_12DB
	_gain.volume_db = 0.0
	AudioServer.add_bus_effect(_bus, _filter)
	AudioServer.add_bus_effect(_bus, _gain)
	_set_effects_enabled(false)

func _process(delta: float) -> void:
	var target := 1.0 if get_tree().paused else 0.0
	blend = move_toward(blend, target, delta / transition_duration)
	_gain.volume_db = menu_volume_db * blend
	_filter.cutoff_hz = exp(lerpf(log(20500.0), log(menu_cutoff_hz), blend))
	_set_effects_enabled(blend > 0.0)

func _set_effects_enabled(enabled: bool) -> void:
	for index in AudioServer.get_bus_effect_count(_bus):
		var effect := AudioServer.get_bus_effect(_bus, index)
		if effect == _filter or effect == _gain:
			AudioServer.set_bus_effect_enabled(_bus, index, enabled)

func _exit_tree() -> void:
	if _bus < 0:
		return
	for index in range(AudioServer.get_bus_effect_count(_bus) - 1, -1, -1):
		var effect := AudioServer.get_bus_effect(_bus, index)
		if effect == _filter or effect == _gain:
			AudioServer.remove_bus_effect(_bus, index)
