extends TextureButton
class_name Beehive

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var selection_glow: ColorRect = $SelectionGlow
@onready var selection_shine: ColorRect = $SelectionShine
@onready var shadow: TextureRect = $TextureRect
@onready var stress_indicator: ProgressBar = $StressIndicator
@export var particle := preload("uid://ct7oxmlgd00cn")

const STRESS_INDICATOR_TINT_HIGH := Color(1.0, 0.55, 0.42, 1.0)
const STRESS_INDICATOR_TINT_CRITICAL := Color(1.0, 0.32, 0.28, 1.0)

const HOVER_SCALE := 1.3
const SELECTED_SCALE := 1.12
const SCALE_CHANGE_DURATION := 0.3
const SCALE_TWEEN_TRANS := Tween.TRANS_QUAD
const SCALE_TWEEN_EASE := Tween.EASE_OUT
const GLOW_FADE_DURATION := 0.25
const SHINE_DURATION := 0.55
const SHINE_ALPHA := 0.3
const SHINE_WIDTH := 0.2
const SHINE_PROGRESS_START := -0.4
const SHINE_PROGRESS_END := 1.4

var bee_points_updater := 1
var is_picking := false

var level := 1
var capacity := 10
var used_cells := 0
var bees: Array = []
var stress: float = 0.0
var is_overstressed := false
var is_being_smoked := false
var _smoke_generation := 0
var _pending_smoke_hides: Dictionary = {}
var _pending_smoke_wakes: Dictionary = {}
var stress_source_multipliers: Dictionary = {}
var stress_relief_multipliers: Dictionary = {}
var _time_since_tap: float = 0.0
var _clock: float = 0.0
var _tap_times: Array[float] = []
var _scale_tween: Tween
var _glow_tween: Tween
var _shine_tween: Tween
var _shadow_tween: Tween
var _is_selected := false
var _is_hovered := false
var _glow_wanted := false
var _shadow_base_alpha := 0.29411766

func _ready() -> void:
	stress_source_multipliers = Globals.STRESS_SOURCE_MULTIPLIERS.duplicate()
	stress_relief_multipliers = Globals.STRESS_RELIEF_MULTIPLIERS.duplicate()
	EventBus.hive_selected.connect(_on_hive_selected)
	EventBus.beehive_changed.connect(_on_beehive_changed)
	EventBus.smoker_mode_changed.connect(_on_smoker_mode_changed)
	EventBus.umbrella_mode_changed.connect(_on_umbrella_mode_changed)
	EventBus.weather_changed.connect(_on_weather_changed)
	_shadow_base_alpha = shadow.modulate.a
	selection_glow.visible = false
	selection_glow.modulate = Color(1, 1, 1, 0.0)
	capacity = Globals.HIVE_CAPACITY[level - 1]
	if Globals.selected_hive == null:
		Globals.select_hive(self)
	else:
		_on_hive_selected(Globals.selected_hive)
	_update_stress_indicator()

func _process(delta: float) -> void:
	_tick_stress(delta)
	if is_being_smoked:
		_hide_bees_for_smoke()

func set_smoked(active: bool) -> void:
	if is_being_smoked == active:
		return
	is_being_smoked = active
	_smoke_generation += 1
	_pending_smoke_hides.clear()
	_pending_smoke_wakes.clear()
	if active:
		_apply_smoke_avoid_to_foreign_bees()
		_hide_bees_for_smoke()
	else:
		_wake_bees_from_smoke()
		_release_foreign_bees_from_smoke()

func _hide_bees_for_smoke() -> void:
	if Globals.is_night:
		return
	var zone: Rect2 = SmokerManager.get_smoke_zone_rect(self)
	if zone.size.x <= 0.0 or zone.size.y <= 0.0:
		return
	_apply_smoke_avoid_to_foreign_bees(zone)
	for bee in bees.duplicate():
		if bee == null or not is_instance_valid(bee):
			continue
		if bee._state != bee.BeeState.AWAKE:
			continue
		if bee.is_merging or bee.is_dragging or not bee.visible:
			continue
		if not zone.has_point(bee.global_position):
			continue
		var id: int = bee.get_instance_id()
		if _pending_smoke_hides.has(id):
			continue
		_pending_smoke_hides[id] = true
		_schedule_smoke_hide(bee, id, _smoke_generation)

func _apply_smoke_avoid_to_foreign_bees(zone: Rect2 = Rect2()) -> void:
	if zone.size.x <= 0.0 or zone.size.y <= 0.0:
		zone = SmokerManager.get_smoke_zone_rect(self)
	if zone.size.x <= 0.0 or zone.size.y <= 0.0:
		return
	for other in Globals.get_hives():
		if other == null or not is_instance_valid(other) or other == self:
			continue
		for bee in other.bees:
			if bee == null or not is_instance_valid(bee) or bee.is_queued_for_deletion():
				continue
			if bees.has(bee):
				continue
			if bee.has_method("set_smoke_avoid_zone"):
				bee.set_smoke_avoid_zone(zone)

func _release_foreign_bees_from_smoke() -> void:
	for other in Globals.get_hives():
		if other == null or not is_instance_valid(other) or other == self:
			continue
		for bee in other.bees:
			if bee == null or not is_instance_valid(bee) or bee.is_queued_for_deletion():
				continue
			if bee.has_method("clear_smoke_avoid_zone"):
				bee.clear_smoke_avoid_zone()

func _schedule_smoke_hide(bee, id: int, generation: int) -> void:
	await get_tree().create_timer(randf_range(0.0, 0.5)).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	if generation != _smoke_generation or not is_being_smoked:
		return
	_pending_smoke_hides.erase(id)
	if bee == null or not is_instance_valid(bee):
		return
	if not bees.has(bee):
		return
	if Globals.is_night:
		return
	var zone: Rect2 = SmokerManager.get_smoke_zone_rect(self)
	if zone.size.x <= 0.0 or zone.size.y <= 0.0 or not zone.has_point(bee.global_position):
		return
	if bee.is_merging or bee.is_dragging:
		return
	if bee.has_method("hide_from_smoke"):
		bee.hide_from_smoke()

func _wake_bees_from_smoke() -> void:
	for bee in bees.duplicate():
		if bee == null or not is_instance_valid(bee):
			continue
		if bee._state != bee.BeeState.HIDING and bee._state != bee.BeeState.HIDDEN:
			continue
		var id: int = bee.get_instance_id()
		if _pending_smoke_wakes.has(id):
			continue
		_pending_smoke_wakes[id] = true
		_schedule_smoke_wake(bee, id, _smoke_generation)

func _schedule_smoke_wake(bee, id: int, generation: int) -> void:
	await get_tree().create_timer(randf_range(0.0, 0.5)).timeout
	if not is_instance_valid(self) or not is_inside_tree():
		return
	if generation != _smoke_generation or is_being_smoked:
		return
	_pending_smoke_wakes.erase(id)
	if bee == null or not is_instance_valid(bee):
		return
	if not bees.has(bee):
		return
	if bee.has_method("wake_from_smoke"):
		bee.wake_from_smoke()

const RAIN_HIDE_RATIO := 0.7

func _is_storm_weather() -> bool:
	return Globals.weather_today == Globals.WEATHER_STORM or Globals.is_weather_flag("bee_hide")

func _is_rain_weather() -> bool:
	return Globals.weather_today == Globals.WEATHER_RAIN

func _is_weather_hiding() -> bool:
	return _is_storm_weather()

func _on_weather_changed(_weather_type: String) -> void:
	if _is_storm_weather():
		_hide_all_bees_for_weather()
	elif _is_rain_weather():
		_apply_rain_weather()
	else:
		_wake_weather_cleared_bees()
	_update_stress_indicator()

func _get_weather_bee_candidates() -> Array:
	var result: Array = []
	for bee in bees:
		if bee == null or not is_instance_valid(bee) or bee.is_queued_for_deletion():
			continue
		result.append(bee)
	return result

func _hide_all_bees_for_weather() -> void:
	for bee in _get_weather_bee_candidates():
		if bee.has_method("set_rain_hover"):
			bee.set_rain_hover(false)
		if bee.has_method("hide_from_weather"):
			bee.hide_from_weather()

func _apply_rain_weather() -> void:
	var candidates := _get_weather_bee_candidates()
	if candidates.is_empty():
		return
	candidates.shuffle()
	var hide_count: int = roundi(float(candidates.size()) * RAIN_HIDE_RATIO)
	for i in range(candidates.size()):
		var bee = candidates[i]
		if i < hide_count:
			if bee.has_method("set_rain_hover"):
				bee.set_rain_hover(false)
			if bee.has_method("hide_from_weather"):
				bee.hide_from_weather()
		else:
			if bee.has_method("set_rain_hover"):
				bee.set_rain_hover(true)
			if bee.has_method("wake_from_weather"):
				bee.wake_from_weather()

func _wake_weather_cleared_bees() -> void:
	var candidates := _get_weather_bee_candidates()
	for bee in candidates:
		if bee.has_method("set_rain_hover"):
			bee.set_rain_hover(false)
		if bee.has_method("wake_from_weather"):
			bee.wake_from_weather()
	for bee in candidates:
		if bee == null or not is_instance_valid(bee) or bee.is_queued_for_deletion():
			continue
		if bee._state == bee.BeeState.SLEEPING and bee.has_method("wake_up"):
			bee.wake_up()

func _is_bee_hidden_for_weather(bee) -> bool:
	if bee._state != bee.BeeState.HIDING and bee._state != bee.BeeState.HIDDEN:
		return false
	return bee._hide_cause != "smoke"

func _apply_weather_to_new_bee(bee) -> void:
	if not bee.is_inside_tree():
		return
	if _is_storm_weather():
		if bee.has_method("set_rain_hover"):
			bee.set_rain_hover(false)
		if bee.has_method("hide_from_weather"):
			bee.hide_from_weather()
		return
	if not _is_rain_weather():
		return
	var candidates := _get_weather_bee_candidates()
	if candidates.is_empty():
		return
	var target_hidden: int = roundi(float(candidates.size()) * RAIN_HIDE_RATIO)
	var other_hidden := 0
	for other in candidates:
		if other == bee:
			continue
		if _is_bee_hidden_for_weather(other):
			other_hidden += 1
	if other_hidden >= target_hidden:
		if bee.has_method("set_rain_hover"):
			bee.set_rain_hover(true)
	else:
		if bee.has_method("set_rain_hover"):
			bee.set_rain_hover(false)
		if bee.has_method("hide_from_weather"):
			bee.hide_from_weather()

func reset_stress() -> void:
	var had_stress := stress > 0.0 or is_overstressed
	stress = 0.0
	is_overstressed = false
	_tap_times.clear()
	_time_since_tap = 0.0
	if had_stress:
		EventBus.hive_stress_changed.emit(self, stress)
	_update_stress_indicator()

func _tick_stress(delta: float) -> void:
	_clock += delta
	_time_since_tap += delta
	while not _tap_times.is_empty() and _clock - _tap_times[0] > Globals.STRESS_TAP_RATE_WINDOW:
		_tap_times.pop_front()
	var stress_per_sec := float(Globals.weather_effects.get("stress_per_sec", 0.0))
	var umbrella_per_sec := float(Globals.weather_effects.get("umbrella_stress_per_sec", 0.0))
	# Empty hives never accumulate weather stress; any leftover stress recovers naturally.
	if not bees.is_empty() and (stress_per_sec > 0.0 or umbrella_per_sec != 0.0):
		if UmbrellaManager.is_hive_protected(self):
			if not is_zero_approx(umbrella_per_sec):
				_apply_stress(umbrella_per_sec * delta)
		elif not is_zero_approx(stress_per_sec):
			_apply_stress(stress_per_sec * delta)
		return
	if stress > 0.0 and _time_since_tap >= Globals.STRESS_DECAY_DELAY:
		var decay_mult := float(Globals.weather_effects.get("stress_decay_mult", 1.0))
		if decay_mult > 0.0:
			reduce_stress(Globals.STRESS_DECAY_PER_SEC * decay_mult * delta, "natural")

func add_stress(amount: float, source: String = "tap") -> void:
	if amount <= 0.0 or bees.is_empty():
		return
	var mult: float = float(stress_source_multipliers.get(source, 1.0))
	if mult <= 0.0:
		return
	_apply_stress(amount * mult)

func reduce_stress(amount: float, source: String = "natural") -> void:
	if amount <= 0.0:
		return
	if source == "smoker" and not bool(Globals.weather_effects.get("smoker_works", true)):
		return
	var mult: float = float(stress_relief_multipliers.get(source, 1.0))
	if mult <= 0.0:
		return
	_apply_stress(-amount * mult)

func _apply_stress(delta_stress: float) -> void:
	if is_zero_approx(delta_stress):
		return
	if delta_stress > 0.0 and bees.is_empty():
		return
	var previous := stress
	stress = clampf(stress + delta_stress, 0.0, Globals.STRESS_MAX)
	if delta_stress > 0.0 and previous < Globals.STRESS_MAX and stress >= Globals.STRESS_MAX:
		_enter_overstress()
	if is_overstressed and stress <= Globals.STRESS_OVERSTRESS_RECOVERY:
		_exit_overstress()
	if delta_stress < 0.0 and bees.is_empty() and stress <= Globals.STRESS_OVERSTRESS_RECOVERY:
		stress = 0.0
	if not is_equal_approx(previous, stress):
		EventBus.hive_stress_changed.emit(self, stress)
		_update_stress_indicator()

func _enter_overstress() -> void:
	if is_overstressed:
		return
	is_overstressed = true
	_on_stress_collapsed()
	_apply_bee_loss()
	EventBus.hive_stress_collapsed.emit(self)
	_update_stress_indicator()

func _exit_overstress() -> void:
	if not is_overstressed:
		return
	is_overstressed = false
	_update_stress_indicator()

func _on_stress_collapsed() -> void:
	# Extension hook for future consequences (sound, penalties, etc.).
	pass

func _get_bee_loss_count(bee_count: int) -> int:
	if bee_count <= 0:
		return 0
	var pct := randf_range(Globals.STRESS_BEE_LOSS_MIN_PCT, Globals.STRESS_BEE_LOSS_MAX_PCT)
	var exact := float(bee_count) * pct
	var lose := int(floor(exact))
	if randf() < exact - float(lose):
		lose += 1
	lose = maxi(lose, 1)
	return clampi(lose, 0, bee_count)

func _apply_bee_loss() -> void:
	var candidates: Array = []
	for bee in bees:
		if bee == null or not is_instance_valid(bee) or bee.is_queued_for_deletion():
			continue
		if bee.is_merging:
			continue
		candidates.append(bee)
	if candidates.is_empty():
		return
	var lose_count: int = _get_bee_loss_count(bees.size())
	lose_count = mini(lose_count, candidates.size())
	if lose_count <= 0:
		return
	candidates.sort_custom(func(a, b): return a.level < b.level)
	for i in range(lose_count):
		var bee = candidates[i]
		remove_bee(bee)
		Globals.bee_update(-1, bee.level)
		if bee.has_method("flee_from_hive"):
			bee.flee_from_hive()

func is_production_blocked() -> bool:
	return is_overstressed or stress >= Globals.STRESS_MAX

func get_stress_ratio() -> float:
	return clampf(stress / Globals.STRESS_MAX, 0.0, 1.0)

func _register_tap_stress() -> void:
	if bees.is_empty():
		return
	_time_since_tap = 0.0
	_tap_times.append(_clock)
	while not _tap_times.is_empty() and _clock - _tap_times[0] > Globals.STRESS_TAP_RATE_WINDOW:
		_tap_times.pop_front()
	var tps := float(_tap_times.size()) / Globals.STRESS_TAP_RATE_WINDOW
	var rate_mult := clampf(1.0 + tps * Globals.STRESS_TAP_RATE_BONUS_PER_TPS, 1.0, Globals.STRESS_TAP_RATE_MAX_MULT)
	var bee_mult := 1.0 + float(bees.size()) * Globals.STRESS_TAP_PER_BEE
	var weather_mult := float(Globals.weather_effects.get("stress_tap_mult", 1.0))
	add_stress(Globals.STRESS_TAP_BASE * rate_mult * bee_mult * weather_mult, "tap")

func _should_show_stress_indicator() -> bool:
	if bees.is_empty():
		return is_overstressed or stress > Globals.STRESS_OVERSTRESS_RECOVERY
	return _is_selected or SmokerManager.is_active or is_overstressed or float(Globals.weather_effects.get("stress_per_sec", 0.0)) > 0.0

func _update_stress_indicator() -> void:
	if stress_indicator == null:
		return
	stress_indicator.visible = _should_show_stress_indicator()
	stress_indicator.max_value = Globals.STRESS_MAX
	stress_indicator.value = stress
	if is_overstressed:
		stress_indicator.modulate = STRESS_INDICATOR_TINT_CRITICAL
	elif stress >= Globals.STRESS_OVERSTRESS_RECOVERY:
		stress_indicator.modulate = STRESS_INDICATOR_TINT_HIGH
	else:
		stress_indicator.modulate = Color.WHITE

func _on_smoker_mode_changed(active: bool) -> void:
	if active:
		_is_hovered = false
		_update_scale()
	_update_stress_indicator()

func _on_umbrella_mode_changed(active: bool) -> void:
	if active:
		_is_hovered = false
		_update_scale()
	_update_stress_indicator()

func _should_glow() -> bool:
	return _is_selected and Globals.get_hives().size() > 1

func _on_hive_selected(hive) -> void:
	var selected: bool = hive == self
	if selected == _is_selected:
		return
	_is_selected = selected
	_update_scale()
	if selected:
		if _should_glow():
			_show_selection_glow()
			_play_shine()
		else:
			_hide_selection_glow()
			_reset_shine()
	else:
		_hide_selection_glow()
		_reset_shine()
	_update_stress_indicator()

func _on_beehive_changed(_count: int) -> void:
	if not _is_selected:
		return
	if _should_glow():
		if not _glow_wanted:
			_show_selection_glow()
	else:
		_hide_selection_glow()
		_reset_shine()

func _get_target_scale() -> float:
	if _is_hovered:
		return HOVER_SCALE
	if _is_selected:
		return SELECTED_SCALE
	return 1.0

func _update_scale() -> void:
	var target := Vector2.ONE * _get_target_scale()
	if _scale_tween and _scale_tween.is_running():
		_scale_tween.kill()
	if not is_inside_tree():
		scale = target
		return
	_scale_tween = create_tween()
	_scale_tween.set_trans(SCALE_TWEEN_TRANS).set_ease(SCALE_TWEEN_EASE)
	_scale_tween.tween_property(self, "scale", target, SCALE_CHANGE_DURATION)

func _show_selection_glow() -> void:
	if not _should_glow():
		_hide_selection_glow()
		return
	if _glow_tween and _glow_tween.is_running():
		_glow_tween.kill()
	_glow_wanted = true
	_fade_shadow(0.0)
	if selection_glow.visible and selection_glow.modulate.a >= 0.999:
		selection_glow.modulate = Color(1, 1, 1, 1)
		return
	if not selection_glow.visible:
		selection_glow.modulate = Color(1, 1, 1, 0.0)
	selection_glow.visible = true
	_glow_tween = create_tween()
	_glow_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_glow_tween.tween_property(selection_glow, "modulate:a", 1.0, GLOW_FADE_DURATION)

func _hide_selection_glow() -> void:
	if _glow_tween and _glow_tween.is_running():
		_glow_tween.kill()
	_glow_wanted = false
	_fade_shadow(_shadow_base_alpha)
	if not selection_glow.visible:
		selection_glow.modulate = Color(1, 1, 1, 0.0)
		return
	_glow_tween = create_tween()
	_glow_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_glow_tween.tween_property(selection_glow, "modulate:a", 0.0, GLOW_FADE_DURATION)
	_glow_tween.tween_callback(_finish_hide_selection_glow)

func _fade_shadow(target_alpha: float) -> void:
	if _shadow_tween and _shadow_tween.is_running():
		_shadow_tween.kill()
	if is_equal_approx(shadow.modulate.a, target_alpha):
		shadow.modulate.a = target_alpha
		return
	_shadow_tween = create_tween()
	_shadow_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_shadow_tween.tween_property(shadow, "modulate:a", target_alpha, GLOW_FADE_DURATION)

func _finish_hide_selection_glow() -> void:
	if _glow_wanted:
		return
	selection_glow.visible = false
	selection_glow.modulate = Color(1, 1, 1, 0.0)

func _play_shine() -> void:
	if selection_shine.material == null:
		return
	if _shine_tween and _shine_tween.is_running():
		_shine_tween.kill()
	_set_shine_progress(SHINE_PROGRESS_START)
	_shine_tween = create_tween()
	_shine_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_shine_tween.tween_method(_set_shine_progress, SHINE_PROGRESS_START, SHINE_PROGRESS_END, SHINE_DURATION)

func _set_shine_progress(value: float) -> void:
	var mat := selection_shine.material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter("shine_width", SHINE_WIDTH)
	mat.set_shader_parameter("shine_alpha", SHINE_ALPHA)
	mat.set_shader_parameter("shine_progress", value)

func _reset_shine() -> void:
	if _shine_tween and _shine_tween.is_running():
		_shine_tween.kill()
	_set_shine_progress(SHINE_PROGRESS_START)

func add_bee(bee) -> void:
	if bee == null:
		return
	bees.append(bee)
	used_cells += Globals.bee_cell_cost(bee.level)
	Globals.hive_cells_update(self)
	_update_stress_indicator()
	_apply_weather_to_new_bee(bee)

func remove_bee(bee) -> void:
	if bee == null:
		return
	if bees.has(bee):
		bees.erase(bee)
		used_cells -= Globals.bee_cell_cost(bee.level)
		used_cells = maxi(used_cells, 0)
		Globals.hive_cells_update(self)
		_update_stress_indicator()

func can_add_bee(bee_level: int) -> bool:
	return used_cells + Globals.bee_cell_cost(bee_level) <= capacity

func get_entrance_position() -> Vector2:
	var hive_size := size
	if hive_size.x <= 0.0 or hive_size.y <= 0.0:
		hive_size = Vector2(120.0, 135.0)
	return global_position + Vector2(hive_size.x * 0.5, hive_size.y * 0.907)

func upgrade_hive() -> void:
	Globals.upgrade_hive(self)

func honey_spawn(pos: Vector2) -> void:
	var honey = particle.instantiate()
	honey.global_position = pos
	honey.emitting = true
	add_child(honey)

func _on_mouse_entered() -> void:
	if is_picking or SmokerManager.is_active or UmbrellaManager.is_active:
		return
	_is_hovered = true
	_update_scale()

func _on_mouse_exited() -> void:
	if is_picking:
		return
	_is_hovered = false
	await get_tree().create_timer(0.2).timeout
	if is_picking or _is_hovered:
		return
	_update_scale()
	if _is_selected and _should_glow():
		_show_selection_glow()

func _on_gui_input(event: InputEvent) -> void:
	if SmokerManager.is_active or UmbrellaManager.is_active:
		return
	if event is InputEventMouseButton and is_picking == false:
		if event.button_mask == MOUSE_BUTTON_LEFT and event.is_pressed():
			var was_selected: bool = Globals.selected_hive == self
			Globals.select_hive(self)
			if was_selected:
				_hide_selection_glow()
			if Globals.is_night:
				return
			if is_production_blocked():
				EventBus.error_sound_requested.emit()
				return
			Globals.add_weather_honey(bee_points_updater)
			EventBus.tap_sound_requested.emit()
			honey_spawn(get_local_mouse_position())
			_register_tap_stress()
			await get_tree().create_timer(0.2).timeout
			animation_player.play("drag")

	
