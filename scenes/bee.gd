class_name Bee extends Area2D

@onready var audio_stream_player: AudioStreamPlayer2D = $AudioStreamPlayer2D
@onready var harvest_timer: Timer = $Timer

@export var update_from_bee := 1
@export var level : int = 1
@export var merge_purchase : int = 1
@export var center : Vector2 = Vector2()

enum BeeState {
	AWAKE,
	FLYING_TO_HIVE,
	SLEEPING,
	WAKING,
	FLEEING,
	HIDING,
	HIDDEN,
}

const FLEE_DURATION := 1.0
const FLEE_X_RANGE := 160.0
const FLEE_Y_MIN := -280.0
const FLEE_Y_MAX := -190.0

const SLEEP_FLY_DURATION := 0.7
const SLEEP_FADE_DURATION := 0.2
const SLEEP_TURN_DURATION := 0.2
const SPAWN_ELLIPSE_RADIUS_X_MIN := 60.0
const SPAWN_ELLIPSE_RADIUS_X_MAX := 90.0
const SPAWN_ELLIPSE_RADIUS_Y_MIN := 40.0
const SPAWN_ELLIPSE_RADIUS_Y_MAX := 60.0
const SPAWN_Y_OFFSET_MIN := -60.0
const SPAWN_Y_OFFSET_MAX := 20.0
const WAKE_FLY_DURATION := 0.9
const WAKE_FADE_DURATION := 0.2
const WAKE_START_DELAY_MIN := 0.2
const WAKE_START_DELAY_MAX := 0.4
const RAIN_HOVER_RADIUS_X_MIN := 16.0
const RAIN_HOVER_RADIUS_X_MAX := 26.0
const RAIN_HOVER_RADIUS_Y_MIN := 10.0
const RAIN_HOVER_RADIUS_Y_MAX := 16.0
const RAIN_HOVER_CENTER_Y_OFFSET := -10.0
const RAIN_HOVER_SPEED_SCALE := 0.35
const RAIN_HOVER_ENTRY_DURATION := 0.45
const CENTER_SHIFT_INTERVAL_MIN := 5.0
const CENTER_SHIFT_INTERVAL_MAX := 10.0
const CENTER_SHIFT_TAU := 1.8
const CENTER_SHIFT_ARRIVE_DISTANCE := 1.0
const CENTER_BOUNDS_MARGIN_X := 30.0
const CENTER_BOUNDS_MARGIN_Y := 20.0
const CENTER_WORLD_MARGIN := 40.0
const SMOKE_ENVELOPE_BUFFER := 8.0
const SMOKE_AVOID_EXTRA_DISTANCE := 32.0
const SMOKE_RELEASE_SHIFT_DELAY_MIN := 0.2
const SMOKE_RELEASE_SHIFT_DELAY_MAX := 1.2
const SMOKE_AVOID_DIRECTION_OFFSETS_DEG: Array[float] = [
	0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 120.0, -120.0, 150.0, -150.0, 180.0,
]

var bee_name: String = ""
var is_dragging = false
var is_merging = false
var hive = null
var tooltip: Label = null
var tooltip_hovered := false
var _state: int = BeeState.AWAKE
var _state_tween: Tween
var _sleep_threshold := 0.5
var _wake_threshold := 0.0
var _spawn_position_set := false
var _center_target := Vector2.ZERO
var _center_shift_timer := 0.0
var _center_shifting := false
var _has_smoke_avoid := false
var _smoke_avoid_zone := Rect2()
var _hide_cause: String = ""
var _rain_hover := false
var _rain_hover_anchor_local := Vector2.ZERO
var _rain_hover_anchor_set := false
var _rain_hover_start_offset := Vector2.ZERO
var _rain_hover_entry_progress := 1.0
var _rain_hover_last_offset := Vector2.ZERO
var _rain_hover_has_last_offset := false
var _rain_hover_time := 0.0
var _rain_hover_radius_x := 20.0
var _rain_hover_radius_y := 12.0
var _rain_hover_phase := 0.0

var time := 0.0
var speed := randf_range(1.2, 2.0)  
var a_size := randf_range(-200, 200) 
var b_size := randf_range(-100, 100)  
var offset = Vector2(0,0)

const MAX_ACTIVE_HUM_PLAYERS := 10
const HUM_PITCH_LEVEL_RANGES := {
	1: Vector2(1.0, 1.2),
	2: Vector2(0.85, 1.0),
	3: Vector2(0.7, 0.85),
}
const HUM_PITCH_JITTER := 0.075
const HUM_START_DELAY_MAX := 0.3
const HUM_MOD_AMPLITUDE := 0.03
const HUM_MOD_SPEED_MIN := 0.5
const HUM_MOD_SPEED_MAX := 1.0
const DRAG_MIN_ZOOM := 1.4
const DRAG_ZOOM_EPSILON := 0.01

static var _hum_active_count := 0
static var _hum_waiters: Array = []

var _base_pitch := 1.0
var _mod_phase := 0.0
var _mod_speed := 0.8
var _mod_time := 0.0
var _hum_active_self := false

func _ready() -> void:
	_sleep_threshold = Globals.SLEEP_THRESHOLD_MAX - (Globals.SLEEP_THRESHOLD_MAX - Globals.EVENING_PHASE_START) * pow(randf(), 2.0)
	_wake_threshold = Globals.WAKE_THRESHOLD_MIN + (Globals.WAKE_THRESHOLD_MAX - Globals.WAKE_THRESHOLD_MIN) * (1.0 - pow(randf(), 2.0))
	_rain_hover_radius_x = randf_range(RAIN_HOVER_RADIUS_X_MIN, RAIN_HOVER_RADIUS_X_MAX)
	_rain_hover_radius_y = randf_range(RAIN_HOVER_RADIUS_Y_MIN, RAIN_HOVER_RADIUS_Y_MAX)
	_rain_hover_phase = randf_range(0.0, TAU)
	_center_shift_timer = randf_range(CENTER_SHIFT_INTERVAL_MIN, CENTER_SHIFT_INTERVAL_MAX)
	_center_target = center
	tooltip = get_node_or_null("Tooltip")
	var button = get_node_or_null("Button")
	if button != null:
		button.mouse_entered.connect(_on_button_mouse_entered)
		button.mouse_exited.connect(_on_button_mouse_exited)
	EventBus.day_night_changed.connect(_on_day_night_changed)
	if Globals.is_night:
		_enter_sleep_immediately()
	else:
		_init_hum()

func _on_day_night_changed(is_night: bool) -> void:
	if is_night:
		go_to_sleep()
	elif _state == BeeState.AWAKE:
		_stop_timer()
		if harvest_timer != null:
			harvest_timer.start()
		_start_hum_delayed()

func _update_sleep_cycle() -> void:
	var t: float = Globals.day_time
	if _state == BeeState.AWAKE:
		if is_merging:
			return
		if (t >= _sleep_threshold and t < Globals.NIGHT_START) or (Globals.is_night and t < Globals.WAKE_THRESHOLD_MIN):
			go_to_sleep()
	elif _state == BeeState.SLEEPING:
		if t >= Globals.EVENING_PHASE_START:
			if t >= _wake_threshold:
				wake_up()
			return
		if t >= Globals.MORNING_PHASE_END:
			wake_up()

func is_awake() -> bool:
	return _state == BeeState.AWAKE and not Globals.is_night

func _get_hive_entrance() -> Vector2:
	if hive != null and is_instance_valid(hive):
		if hive.has_method("get_entrance_position"):
			return hive.get_entrance_position()
		return hive.global_position
	return global_position

static func get_hive_spawn_position(target_hive) -> Vector2:
	if target_hive == null or not is_instance_valid(target_hive):
		return Vector2.ZERO
	var hive_size := Vector2(120.0, 135.0)
	if target_hive is Control:
		var target_size: Vector2 = target_hive.size
		if target_size.x > 0.0 and target_size.y > 0.0:
			hive_size = target_size
	var hive_center: Vector2 = target_hive.global_position + hive_size * 0.5
	var radius_x := randf_range(SPAWN_ELLIPSE_RADIUS_X_MIN, SPAWN_ELLIPSE_RADIUS_X_MAX)
	var radius_y := randf_range(SPAWN_ELLIPSE_RADIUS_Y_MIN, SPAWN_ELLIPSE_RADIUS_Y_MAX)
	var angle := randf_range(0.0, TAU)
	var radius_scale := sqrt(randf())
	var offset := Vector2(cos(angle) * radius_x, sin(angle) * radius_y) * radius_scale
	offset.y += randf_range(SPAWN_Y_OFFSET_MIN, SPAWN_Y_OFFSET_MAX)
	return hive_center + offset

func place_at_spawn(world_pos: Vector2) -> void:
	global_position = world_pos
	center = position
	_center_target = center
	_center_shifting = false
	_spawn_position_set = true

func _get_flight_position() -> Vector2:
	if _rain_hover:
		return _get_rain_hover_position()
	var x = a_size * sin(time)
	var y = b_size * sin(time) * cos(time)
	return center + Vector2(x, y)

func _is_storm_weather() -> bool:
	return Globals.weather_today == Globals.WEATHER_STORM or Globals.is_weather_flag("bee_hide")

func _is_rain_weather() -> bool:
	return Globals.weather_today == Globals.WEATHER_RAIN

func _is_rain_or_storm_weather() -> bool:
	return _is_rain_weather() or _is_storm_weather() or Globals.is_weather_flag("rain_visual")

func is_rain_hover_enabled() -> bool:
	return _rain_hover

func _compute_rain_hover_center_local() -> Vector2:
	var entrance := _get_hive_entrance() + Vector2(0.0, RAIN_HOVER_CENTER_Y_OFFSET)
	return _global_to_parent_local(entrance)

func _get_rain_hover_center_local() -> Vector2:
	if _rain_hover and _rain_hover_anchor_set:
		return _rain_hover_anchor_local
	return _compute_rain_hover_center_local()

func _get_rain_hover_orbit_offset() -> Vector2:
	var angle := _rain_hover_time + _rain_hover_phase
	return Vector2(_rain_hover_radius_x * sin(angle), _rain_hover_radius_y * sin(angle) * cos(angle))

func _get_rain_hover_position() -> Vector2:
	return _get_rain_hover_center_local() + _get_rain_hover_orbit_offset()

func _start_rain_hover_entry() -> void:
	var anchor := _get_rain_hover_center_local()
	_rain_hover_start_offset = position - anchor
	_rain_hover_entry_progress = 0.0
	_rain_hover_has_last_offset = false

func _reset_rain_hover_lock() -> void:
	_rain_hover = false
	_rain_hover_anchor_local = Vector2.ZERO
	_rain_hover_anchor_set = false
	_rain_hover_start_offset = Vector2.ZERO
	_rain_hover_entry_progress = 1.0
	_rain_hover_last_offset = Vector2.ZERO
	_rain_hover_has_last_offset = false

func _pin_rain_hover_center() -> void:
	if _rain_hover and _rain_hover_anchor_set:
		center = _rain_hover_anchor_local
	else:
		center = _get_rain_hover_center_local()
	_center_shifting = false
	_center_target = center

func set_rain_hover(enabled: bool) -> void:
	if _rain_hover == enabled:
		if enabled:
			if not _rain_hover_anchor_set:
				_rain_hover_anchor_local = _compute_rain_hover_center_local()
				_rain_hover_anchor_set = true
			_pin_rain_hover_center()
		return
	if enabled:
		_rain_hover = true
		_rain_hover_time = 0.0
		_rain_hover_anchor_local = _compute_rain_hover_center_local()
		_rain_hover_anchor_set = true
		_pin_rain_hover_center()
		if _state == BeeState.AWAKE and not is_dragging:
			_start_rain_hover_entry()
		else:
			_rain_hover_start_offset = Vector2.ZERO
			_rain_hover_entry_progress = 1.0
			_rain_hover_has_last_offset = false
	else:
		_reset_rain_hover_lock()
		_rain_hover_time = 0.0
		time = 0.0
		if _state == BeeState.AWAKE and not is_dragging and not is_merging and not Globals.is_night:
			_center_target = _pick_center_target()
			_center_shifting = true
			_center_shift_timer = randf_range(CENTER_SHIFT_INTERVAL_MIN, CENTER_SHIFT_INTERVAL_MAX)

func _set_button_disabled(disabled: bool) -> void:
	var button = get_node_or_null("Button")
	if button != null:
		button.disabled = disabled

func _stop_timer() -> void:
	if harvest_timer != null:
		harvest_timer.stop()

func _release_drag() -> void:
	if not is_dragging:
		return
	is_dragging = false
	z_index = 0
	monitoring = false
	if _rain_hover and _state == BeeState.AWAKE:
		_start_rain_hover_entry()

func _stop_hum() -> void:
	if _hum_active_self:
		_hum_active_self = false
		_hum_active_count = maxi(_hum_active_count - 1, 0)
		_promote_next_hum()
	else:
		_hum_waiters.erase(self)
	if audio_stream_player != null:
		audio_stream_player.stop()

func _can_hum() -> bool:
	return _state == BeeState.AWAKE and not Globals.is_night

func _enter_sleep_immediately() -> void:
	_hide_cause = ""
	_reset_rain_hover_lock()
	_state = BeeState.SLEEPING
	_center_shifting = false
	_center_target = center
	monitoring = false
	monitorable = false
	_set_button_disabled(true)
	_stop_timer()
	if audio_stream_player != null:
		audio_stream_player.stop()
	_hide_tooltip()
	if hive != null and is_instance_valid(hive):
		global_position = _get_hive_entrance()
	modulate.a = 0.0
	visible = false

func go_to_sleep() -> void:
	if _state == BeeState.SLEEPING or _state == BeeState.FLYING_TO_HIVE or _state == BeeState.FLEEING:
		return
	if _state == BeeState.HIDING or _state == BeeState.HIDDEN:
		_enter_sleep_from_hidden()
		return
	if is_merging:
		return
	_reset_rain_hover_lock()
	if not _spawn_position_set and hive != null and is_instance_valid(hive):
		place_at_spawn(get_hive_spawn_position(hive))
	_state = BeeState.FLYING_TO_HIVE
	_center_shifting = false
	_center_target = center
	_release_drag()
	_stop_timer()
	_stop_hum()
	_hide_tooltip()
	_set_button_disabled(true)
	monitoring = false
	monitorable = false
	var entrance := _get_hive_entrance()
	var direction := entrance - global_position
	var start_rotation := rotation
	_state_tween = create_tween()
	_state_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_state_tween.tween_property(self, "global_position", entrance, SLEEP_FLY_DURATION)
	if direction.length_squared() > 0.0001:
		_state_tween.parallel().tween_method(
			_apply_sleep_rotation.bind(start_rotation, direction.angle()),
			0.0, 1.0, SLEEP_TURN_DURATION
		)
	_state_tween.tween_property(self, "modulate:a", 0.0, SLEEP_FADE_DURATION)
	await _state_tween.finished
	if _state != BeeState.FLYING_TO_HIVE:
		return
	global_position = entrance
	modulate.a = 0.0
	visible = false
	_state = BeeState.SLEEPING

func _apply_sleep_rotation(t: float, start_angle: float, target_angle: float) -> void:
	rotation = lerp_angle(start_angle, target_angle, t)

func _kill_state_tween() -> void:
	if _state_tween != null and _state_tween.is_valid():
		_state_tween.kill()

func _enter_sleep_from_hidden() -> void:
	_kill_state_tween()
	_hide_cause = ""
	_reset_rain_hover_lock()
	_state = BeeState.SLEEPING
	_center_shifting = false
	_center_target = center
	monitoring = false
	monitorable = false
	_set_button_disabled(true)
	_stop_timer()
	_stop_hum()
	_hide_tooltip()
	if hive != null and is_instance_valid(hive):
		global_position = _get_hive_entrance()
	modulate.a = 0.0
	visible = false

func hide_from_smoke() -> void:
	_begin_hide("smoke")

func hide_from_weather() -> void:
	_begin_hide("weather")

func _begin_hide(cause: String) -> void:
	if Globals.is_night:
		return
	if _state == BeeState.HIDING or _state == BeeState.HIDDEN:
		return
	if _state != BeeState.AWAKE:
		return
	if is_merging or is_dragging or not visible:
		return
	_hide_cause = cause
	_state = BeeState.HIDING
	_center_shifting = false
	_center_target = center
	_stop_timer()
	_stop_hum()
	_hide_tooltip()
	_set_button_disabled(true)
	monitoring = false
	monitorable = false
	_kill_state_tween()
	var entrance := _get_hive_entrance()
	var direction := entrance - global_position
	var start_rotation := rotation
	_state_tween = create_tween()
	_state_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_state_tween.tween_property(self, "global_position", entrance, SLEEP_FLY_DURATION)
	if direction.length_squared() > 0.0001:
		_state_tween.parallel().tween_method(
			_apply_sleep_rotation.bind(start_rotation, direction.angle()),
			0.0, 1.0, SLEEP_TURN_DURATION
		)
	_state_tween.tween_property(self, "modulate:a", 0.0, SLEEP_FADE_DURATION)
	await _state_tween.finished
	if _state != BeeState.HIDING:
		return
	global_position = entrance
	modulate.a = 0.0
	visible = false
	_state = BeeState.HIDDEN

func wake_from_smoke() -> void:
	_wake_from_hide("smoke")

func wake_from_weather() -> void:
	_wake_from_hide("weather")

func _wake_from_hide(cause: String) -> void:
	if _state != BeeState.HIDING and _state != BeeState.HIDDEN:
		return
	if not _hide_cause.is_empty() and _hide_cause != cause:
		return
	if Globals.is_night:
		_enter_sleep_from_hidden()
		return
	if _is_rain_or_storm_weather():
		var can_wake_to_rain_hover := cause == "weather" and _rain_hover and not _is_storm_weather()
		if not can_wake_to_rain_hover:
			if cause == "smoke":
				_hide_cause = "weather"
			return
	var from_hidden: bool = _state == BeeState.HIDDEN
	_hide_cause = ""
	_kill_state_tween()
	_state = BeeState.WAKING
	monitorable = true
	visible = true
	if from_hidden:
		global_position = _get_hive_entrance()
		modulate.a = 0.0
	var target := _get_flight_position()
	var direction := target - global_position
	if direction.length_squared() > 0.0001:
		rotation = direction.angle()
	_state_tween = create_tween()
	_state_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if from_hidden:
		_state_tween.tween_interval(randf_range(WAKE_START_DELAY_MIN, WAKE_START_DELAY_MAX))
	_state_tween.tween_property(self, "modulate:a", 1.0, WAKE_FADE_DURATION)
	_state_tween.parallel().tween_property(self, "global_position", target, WAKE_FLY_DURATION)
	await _state_tween.finished
	if _state != BeeState.WAKING:
		return
	global_position = target
	modulate.a = 1.0
	_set_button_disabled(false)
	_state = BeeState.AWAKE
	if not Globals.is_night:
		_stop_timer()
		harvest_timer.start()
		_start_hum_delayed()
	_rehide_after_wake()

func _rehide_after_wake() -> void:
	if hive != null and is_instance_valid(hive) and hive.is_being_smoked:
		hide_from_smoke()
		return
	if _is_storm_weather():
		hide_from_weather()
	elif _is_rain_weather() and not _rain_hover:
		hide_from_weather()

func wake_up() -> void:
	if Globals.is_night and Globals.day_time < Globals.WAKE_THRESHOLD_MIN:
		return
	if _is_rain_or_storm_weather():
		return
	if _state == BeeState.AWAKE or _state == BeeState.WAKING:
		return
	_center_shifting = false
	_center_target = center
	_center_shift_timer = randf_range(CENTER_SHIFT_INTERVAL_MIN, CENTER_SHIFT_INTERVAL_MAX)
	_state = BeeState.WAKING
	monitorable = true
	var entrance := _get_hive_entrance()
	global_position = entrance
	visible = true
	modulate.a = 0.0
	var target := _get_flight_position()
	var direction := target - entrance
	if direction.length_squared() > 0.0001:
		rotation = direction.angle()
	_state_tween = create_tween()
	_state_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_state_tween.tween_interval(randf_range(WAKE_START_DELAY_MIN, WAKE_START_DELAY_MAX))
	_state_tween.tween_property(self, "modulate:a", 1.0, WAKE_FADE_DURATION)
	_state_tween.parallel().tween_property(self, "global_position", target, WAKE_FLY_DURATION)
	await _state_tween.finished
	if _state != BeeState.WAKING:
		return
	global_position = target
	modulate.a = 1.0
	_set_button_disabled(false)
	_state = BeeState.AWAKE
	if not Globals.is_night:
		_stop_timer()
		harvest_timer.start()
		_start_hum_delayed()
	_rehide_after_wake()

func _init_hum() -> void:
	var scene_pitch := audio_stream_player.pitch_scale
	var pitch_range: Vector2 = HUM_PITCH_LEVEL_RANGES.get(level, Vector2(1.0, 1.2))
	var level_pitch := randf_range(pitch_range.x, pitch_range.y)
	var jitter_mult := randf_range(1.0 - HUM_PITCH_JITTER, 1.0 + HUM_PITCH_JITTER)
	_base_pitch = maxf(0.05, scene_pitch * level_pitch * jitter_mult)
	_mod_phase = randf_range(0.0, TAU)
	_mod_speed = randf_range(HUM_MOD_SPEED_MIN, HUM_MOD_SPEED_MAX)
	_mod_time = 0.0
	audio_stream_player.pitch_scale = _base_pitch
	_start_hum_delayed()

func _start_hum_delayed() -> void:
	await get_tree().create_timer(randf_range(0.0, HUM_START_DELAY_MAX)).timeout
	if not is_inside_tree() or not _can_hum():
		return
	if _hum_active_count < MAX_ACTIVE_HUM_PLAYERS:
		_activate_hum()
	elif not _hum_waiters.has(self):
		_hum_waiters.append(self)

func _activate_hum() -> void:
	if _hum_active_self or not is_inside_tree():
		return
	if not _can_hum():
		_hum_waiters.erase(self)
		return
	if _hum_active_count >= MAX_ACTIVE_HUM_PLAYERS:
		if not _hum_waiters.has(self):
			_hum_waiters.append(self)
		return
	_hum_active_count += 1
	_hum_active_self = true
	audio_stream_player.pitch_scale = _base_pitch
	audio_stream_player.play()

func _exit_tree() -> void:
	if _hum_active_self:
		_hum_active_self = false
		_hum_active_count = maxi(_hum_active_count - 1, 0)
		_promote_next_hum()
	else:
		_hum_waiters.erase(self)

static func _promote_next_hum() -> void:
	while not _hum_waiters.is_empty():
		var next_bee = _hum_waiters.pop_front()
		if is_instance_valid(next_bee) and next_bee.is_inside_tree() and not next_bee._hum_active_self and next_bee._can_hum():
			next_bee._activate_hum()
			return

func _update_hum_modulation(delta: float) -> void:
	_mod_time += delta
	audio_stream_player.pitch_scale = _base_pitch + sin(_mod_time * _mod_speed + _mod_phase) * HUM_MOD_AMPLITUDE

func get_display_name() -> String:
	if bee_name.is_empty():
		return "Пчела %d ур." % level
	return bee_name

func _show_tooltip() -> void:
	if tooltip == null:
		return
	if bee_name.is_empty():
		tooltip.text = get_display_name()
	else:
		tooltip.text = "%s, %d ур." % [bee_name, level]
	tooltip.reset_size()
	tooltip.visible = true
	_update_tooltip_transform()

func _hide_tooltip() -> void:
	if tooltip != null:
		tooltip.visible = false

func _update_tooltip_transform() -> void:
	if tooltip == null or not tooltip.visible:
		return
	tooltip.global_position = global_position + Vector2(12, -30)
	tooltip.rotation = -rotation

func flee_from_hive() -> void:
	if _state == BeeState.FLEEING:
		return
	_state = BeeState.FLEEING
	is_merging = false
	_release_drag()
	_stop_timer()
	_stop_hum()
	_hide_tooltip()
	_set_button_disabled(true)
	monitoring = false
	monitorable = false
	if _state_tween != null and _state_tween.is_valid():
		_state_tween.kill()
	visible = true
	modulate.a = 1.0
	var flee_target := global_position + Vector2(
		randf_range(-FLEE_X_RANGE, FLEE_X_RANGE),
		randf_range(FLEE_Y_MIN, FLEE_Y_MAX)
	)
	_state_tween = create_tween()
	_state_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_state_tween.set_parallel(true)
	_state_tween.tween_property(self, "global_position", flee_target, FLEE_DURATION)
	_state_tween.tween_property(self, "modulate:a", 0.0, FLEE_DURATION)
	_state_tween.tween_property(self, "scale", scale * 0.6, FLEE_DURATION)
	await _state_tween.finished
	if is_instance_valid(self):
		queue_free()

func _on_button_mouse_entered() -> void:
	if _state != BeeState.AWAKE or SmokerManager.is_active or UmbrellaManager.is_active:
		return
	tooltip_hovered = true
	if not is_dragging and not is_merging:
		_show_tooltip()

func _on_button_mouse_exited() -> void:
	tooltip_hovered = false
	_hide_tooltip()

func _update_center_shift(delta: float) -> void:
	if _state != BeeState.AWAKE or is_dragging or is_merging or _rain_hover:
		return
	if _has_smoke_avoid:
		var center_global := _center_to_global()
		if not _center_shifting:
			if not _is_envelope_clear_of_zone(center_global, _smoke_avoid_zone):
				_retarget_away_from_smoke_zone()
		else:
			var target_global := _parent_local_to_global(_center_target)
			if not _is_envelope_clear_of_zone(target_global, _smoke_avoid_zone):
				_retarget_away_from_smoke_zone()
	if _center_shifting:
		center = center.lerp(_center_target, 1.0 - exp(-delta / CENTER_SHIFT_TAU))
		if center.distance_to(_center_target) <= CENTER_SHIFT_ARRIVE_DISTANCE:
			center = _center_target
			_center_shifting = false
		return
	_center_shift_timer -= delta
	if _center_shift_timer <= 0.0:
		_center_target = _pick_center_target()
		_center_shifting = true
		_center_shift_timer = randf_range(CENTER_SHIFT_INTERVAL_MIN, CENTER_SHIFT_INTERVAL_MAX)

func _pick_center_target() -> Vector2:
	if _rain_hover:
		return _get_rain_hover_center_local()
	if _has_smoke_avoid:
		return _global_to_parent_local(_pick_smoke_avoid_target(_smoke_avoid_zone))
	var hives := Globals.get_hives()
	if hives.is_empty():
		return center
	var has_bounds := false
	var bounds := Rect2()
	for hive in hives:
		if hive == null or not is_instance_valid(hive):
			continue
		var hive_rect: Rect2
		if hive is Control:
			hive_rect = hive.get_global_rect()
		else:
			hive_rect = Rect2(hive.global_position, Vector2(120.0, 135.0))
		if hive_rect.size.x <= 0.0 or hive_rect.size.y <= 0.0:
			continue
		if not has_bounds:
			bounds = hive_rect
			has_bounds = true
		else:
			bounds = bounds.merge(hive_rect)
	if not has_bounds:
		return center
	bounds = bounds.grow_individual(
		CENTER_BOUNDS_MARGIN_X,
		CENTER_BOUNDS_MARGIN_Y,
		CENTER_BOUNDS_MARGIN_X,
		CENTER_BOUNDS_MARGIN_Y
	)
	var safe_rect := _get_world_safe_rect_global()
	if safe_rect.size.x > 0.0 and safe_rect.size.y > 0.0:
		bounds = bounds.intersection(safe_rect)
		if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
			bounds = safe_rect
	var global_point := Vector2(
		randf_range(bounds.position.x, bounds.end.x),
		randf_range(bounds.position.y, bounds.end.y)
	)
	return _global_to_parent_local(global_point)

func _get_world_safe_rect_global() -> Rect2:
	var rect := Rect2()
	var world := get_tree().current_scene
	if world != null:
		var background := world.get_node_or_null("HUD/TextureRect")
		if background is Control:
			rect = (background as Control).get_global_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		rect = get_viewport().get_visible_rect()
	if rect.size.x <= CENTER_WORLD_MARGIN * 2.0 or rect.size.y <= CENTER_WORLD_MARGIN * 2.0:
		return rect
	return rect.grow(-CENTER_WORLD_MARGIN)

func _global_to_parent_local(global_point: Vector2) -> Vector2:
	var parent_node := get_parent()
	if parent_node is CanvasItem:
		return (parent_node as CanvasItem).get_global_transform().affine_inverse() * global_point
	return global_point

func _parent_local_to_global(local_point: Vector2) -> Vector2:
	var parent_node := get_parent()
	if parent_node is CanvasItem:
		return (parent_node as CanvasItem).get_global_transform() * local_point
	return local_point

func _center_to_global() -> Vector2:
	return _parent_local_to_global(center)

func _get_flight_envelope_rect(center_global: Vector2) -> Rect2:
	var half_w := absf(a_size)
	var half_h := absf(b_size) * 0.5
	return Rect2(center_global - Vector2(half_w, half_h), Vector2(half_w * 2.0, half_h * 2.0))

func _is_envelope_clear_of_zone(center_global: Vector2, zone: Rect2) -> bool:
	if zone.size.x <= 0.0 or zone.size.y <= 0.0:
		return true
	var envelope := _get_flight_envelope_rect(center_global).grow(SMOKE_ENVELOPE_BUFFER)
	return not envelope.intersects(zone)

func _get_envelope_overlap_area(center_global: Vector2, zone: Rect2) -> float:
	var envelope := _get_flight_envelope_rect(center_global).grow(SMOKE_ENVELOPE_BUFFER)
	var overlap := envelope.intersection(zone)
	if overlap.size.x <= 0.0 or overlap.size.y <= 0.0:
		return 0.0
	return overlap.size.x * overlap.size.y

func set_smoke_avoid_zone(zone: Rect2) -> void:
	if zone.size.x <= 0.0 or zone.size.y <= 0.0:
		clear_smoke_avoid_zone()
		return
	_smoke_avoid_zone = zone
	_has_smoke_avoid = true
	if _state != BeeState.AWAKE or is_dragging or is_merging or _rain_hover:
		return
	if not _is_envelope_clear_of_zone(_center_to_global(), zone):
		_retarget_away_from_smoke_zone()
		return
	if _center_shifting and not _is_envelope_clear_of_zone(_parent_local_to_global(_center_target), zone):
		_retarget_away_from_smoke_zone()

func clear_smoke_avoid_zone() -> void:
	if not _has_smoke_avoid:
		return
	_has_smoke_avoid = false
	_smoke_avoid_zone = Rect2()
	if _rain_hover:
		return
	if _state == BeeState.AWAKE and not is_dragging and not is_merging:
		_center_shift_timer = minf(
			_center_shift_timer,
			randf_range(SMOKE_RELEASE_SHIFT_DELAY_MIN, SMOKE_RELEASE_SHIFT_DELAY_MAX)
		)

func _retarget_away_from_smoke_zone() -> void:
	if not _has_smoke_avoid or _rain_hover:
		return
	_center_target = _global_to_parent_local(_pick_smoke_avoid_target(_smoke_avoid_zone))
	_center_shifting = true
	_center_shift_timer = randf_range(CENTER_SHIFT_INTERVAL_MIN, CENTER_SHIFT_INTERVAL_MAX)

func _pick_smoke_avoid_target(zone: Rect2) -> Vector2:
	var center_global := _center_to_global()
	var zone_center := zone.get_center()
	var direction := center_global - zone_center
	if direction.length() < 1.0:
		direction = global_position - zone_center
	if direction.length() < 1.0:
		direction = Vector2.from_angle(randf_range(0.0, TAU))
	var base_angle := direction.angle()
	var safe_rect := _get_world_safe_rect_global()
	var has_safe_rect := safe_rect.size.x > 0.0 and safe_rect.size.y > 0.0
	var envelope_half := Vector2(absf(a_size), absf(b_size) * 0.5)
	var avoid_half := zone.size * 0.5 + envelope_half + Vector2.ONE * (SMOKE_ENVELOPE_BUFFER + SMOKE_AVOID_EXTRA_DISTANCE)
	var best_target := zone_center
	var best_overlap := INF
	for offset_deg in SMOKE_AVOID_DIRECTION_OFFSETS_DEG:
		var dir := Vector2.from_angle(base_angle + deg_to_rad(offset_deg))
		var dist_x := INF
		var dist_y := INF
		if absf(dir.x) > 0.0001:
			dist_x = avoid_half.x / absf(dir.x)
		if absf(dir.y) > 0.0001:
			dist_y = avoid_half.y / absf(dir.y)
		var candidate := zone_center + dir * minf(dist_x, dist_y)
		if has_safe_rect:
			candidate.x = clampf(candidate.x, safe_rect.position.x, safe_rect.end.x)
			candidate.y = clampf(candidate.y, safe_rect.position.y, safe_rect.end.y)
		if _is_envelope_clear_of_zone(candidate, zone):
			return candidate
		var overlap := _get_envelope_overlap_area(candidate, zone)
		if overlap < best_overlap:
			best_overlap = overlap
			best_target = candidate
	return best_target

func _process(delta):
	_update_sleep_cycle()
	if _state != BeeState.AWAKE:
		return
	if is_merging:
		_hide_tooltip()
		return
	_update_hum_modulation(delta)
	if (SmokerManager.is_active or UmbrellaManager.is_active) and is_dragging:
		_release_drag()
	if is_dragging:
		_hide_tooltip()
		monitoring = true
		position = get_global_mouse_position() - offset
	else:
		monitoring = false
		randomize()
		if _rain_hover:
			# Hover is locked to a cached anchor near the entrance: position is always anchor + orbit offset.
			_pin_rain_hover_center()
			_rain_hover_time += delta * Globals.bee_speed * RAIN_HOVER_SPEED_SCALE
			var orbit_offset := _get_rain_hover_orbit_offset()
			var target_offset := orbit_offset
			if _rain_hover_entry_progress < 1.0:
				_rain_hover_entry_progress = minf(
					1.0,
					_rain_hover_entry_progress + delta / maxf(RAIN_HOVER_ENTRY_DURATION, 0.001)
				)
				var blend := smoothstep(0.0, 1.0, _rain_hover_entry_progress)
				target_offset = _rain_hover_start_offset.lerp(orbit_offset, blend)
			if _rain_hover_has_last_offset:
				var motion := target_offset - _rain_hover_last_offset
				if motion.length_squared() > 0.000001:
					rotation = motion.angle()
			else:
				_rain_hover_has_last_offset = true
			_rain_hover_last_offset = target_offset
			position = center + target_offset
			_spawn_position_set = true
		else:
			_update_center_shift(delta)
			time += delta * Globals.bee_speed
			var x = a_size * sin(time)
			var y = b_size * sin(time) * cos(time)
			position = center + Vector2(x, y)
			_spawn_position_set = true

			var dx = a_size * cos(time) * Globals.bee_speed
			var dy = b_size * (cos(time)*cos(time) - sin(time)*sin(time)) * Globals.bee_speed

			if Vector2(dx, dy).length() > 0:
				rotation = Vector2(dx, dy).angle()
		
		_update_tooltip_transform()
			
func merg_obj(other_merge_obj):
	await MergeManager.merge_bees(self, other_merge_obj)
		
func _on_timer_timeout() -> void:
	if Globals.is_night or _state != BeeState.AWAKE:
		return
	if hive != null and is_instance_valid(hive) and hive.has_method("is_production_blocked") and hive.is_production_blocked():
		return
	Globals.add_weather_honey(update_from_bee)
	
func _get_camera_zoom() -> float:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return 1.0
	return maxf(camera.zoom.x, camera.zoom.y)

func _can_start_drag() -> bool:
	return not Globals.is_night and _state == BeeState.AWAKE and not SmokerManager.is_active and not UmbrellaManager.is_active and _get_camera_zoom() > DRAG_MIN_ZOOM + DRAG_ZOOM_EPSILON

func _on_button_button_down() -> void:
	if not _can_start_drag():
		return
	z_index = 1
	is_dragging = true
	offset = get_global_mouse_position() - global_position
	_hide_tooltip()

func _on_button_button_up() -> void:
	z_index = 0
	is_dragging = false
	if _state != BeeState.AWAKE:
		return
	if _rain_hover:
		_start_rain_hover_entry()
	if tooltip_hovered and not is_merging:
		_show_tooltip()

func _on_area_entered(area: Area2D) -> void:
	if _state != BeeState.AWAKE or Globals.is_night or SmokerManager.is_active or UmbrellaManager.is_active:
		return
	if is_merging or MergeManager.is_merging_all:
		return
	if not MergeManager.is_weather_merge_allowed():
		return
	if not (area is Bee) or not area.is_awake():
		return
	if area.is_in_group("merge") and area.level == level and level < MergeManager.max_level and not area.is_merging and Globals.coins < merge_purchase:
		EventBus.error_sound_requested.emit()
		return
	if area.is_in_group("merge") and Globals.coins >= merge_purchase and level < MergeManager.max_level:
		if area.is_merging:
			return
		area.is_dragging = true
		if area.level == level:
			if area.get_instance_id() > get_instance_id():
				return
			call_deferred("merg_obj", area)
