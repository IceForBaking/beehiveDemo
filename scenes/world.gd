extends Node2D

const TAP_MIN_INTERVAL_MS := 100
const HOVER_MIN_INTERVAL_MS := 50
const ERROR_MIN_INTERVAL_MS := 250
const MERGE_POP_DELAY := 0.06

const BG_TINT_KEYS := [
	[0.0, Color(1.0, 0.85, 0.78)],
	[0.12, Color(1.0, 0.95, 0.86)],
	[0.25, Color(1.0, 1.0, 0.98)],
	[0.40, Color(1.0, 0.88, 0.72)],
	[0.50, Color(1.0, 0.66, 0.50)],
	[0.62, Color(0.62, 0.56, 0.82)],
	[0.75, Color(0.32, 0.36, 0.66)],
	[0.90, Color(0.72, 0.64, 0.82)],
	[1.0, Color(1.0, 0.85, 0.78)],
]

const LIGHT_COLOR_KEYS := [
	[0.0, Color(1.0, 0.72, 0.42, 0.55)],
	[0.12, Color(1.0, 0.76, 0.42, 0.55)],
	[0.25, Color(1.0, 0.78, 0.40, 0.52)],
	[0.42, Color(1.0, 0.62, 0.32, 0.48)],
	[0.52, Color(0.62, 0.60, 0.92, 0.34)],
	[0.62, Color(0.50, 0.64, 1.0, 0.30)],
	[0.75, Color(0.48, 0.62, 1.0, 0.30)],
	[0.90, Color(0.72, 0.62, 0.95, 0.34)],
	[1.0, Color(1.0, 0.72, 0.42, 0.55)],
]

const HIVE_NIGHT_ALPHA := 0.55
const WORLD_TINT_WHITEN := 0.35
const LIGHT_RAY2_DAY := 0.35
const LIGHT_RAY2_NIGHT := 0.18
const LIGHT_SPEED_DAY := 1.0
const LIGHT_SPEED_NIGHT := 0.35
const MUSIC_NIGHT_START := 0.55
const MUSIC_DAY_START := 0.95
const MUSIC_LEVEL_DB := -10.0
const MUSIC_NIGHT_LEVEL_DB := 18.5
const MUSIC_SILENCE_DB := -60.0
const MUSIC_CROSSFADE_DURATION := 2.5
const NIGHT_MUSIC_PATH := "res://sounds/NIGHTTIME_AMBIENCE.wav"
const GLOW_COLOR_DAY := Color(1.0, 0.80, 0.65, 1.0)
const GLOW_COLOR_NIGHT := Color(0.70, 0.82, 1.0, 1.0)
const GLOW_NIGHT_START := 0.53
const GLOW_NIGHT_FULL := 0.57
const GLOW_DAY_START := 0.95
const RAIN_SOUND_PATH := "res://sounds/Thunder.wav"
const RAIN_AMBIENT_DB := -13.0
const RAIN_AMBIENT_SILENCE_DB := -60.0
const RAIN_CROSSFADE_DURATION := 1.2
const THUNDER_VOLUME_DB := -6.0
const THUNDER_DELAY_MIN := 0.1
const THUNDER_DELAY_MAX := 0.7
const LIGHTNING_INTERVAL_MIN := 3.0
const LIGHTNING_INTERVAL_MAX := 8.0
const LIGHTNING_FLASH_ALPHA := 0.55
const WEATHER_TINT_SPEED := 1.2
const WEATHER_TRANSITION_DURATION := 2.5
const UMBRELLA_SOUND_DB := -16.0
const RAIN_GLASS_RAIN_AMOUNT := 0.17
const RAIN_GLASS_RAIN_BLUE := 0.6
const RAIN_GLASS_STORM_AMOUNT := 0.17
const RAIN_GLASS_STORM_BLUE := 1.0
const BLUR_DEFAULT_SAMPLES := 20
const BLUR_DEFAULT_LOD := 2
const BLUR_DEFAULT_TINT := Color(0.0, 0.0, 0.0, 0.0)
const UMBRELLA_DOME_CENTER_Y_FRAC := 47.0 / 112.0
const UMBRELLA_DOME_RX_FRAC := 46.5 / 112.0
const UMBRELLA_DOME_RY_FRAC := 40.0 / 112.0

var _background_rect: TextureRect
var _light_rect: ColorRect
var _light_material: ShaderMaterial
var _rain_glass_rect: ColorRect
var _rain_glass_material: ShaderMaterial
var _rain_glass_mode: String = ""
var _rain_glass_overrides: Dictionary = {}
var _blur_rect: ColorRect
var _blur_material: ShaderMaterial
var _blur_default_samples: int = BLUR_DEFAULT_SAMPLES
var _blur_default_lod: int = BLUR_DEFAULT_LOD
var _blur_default_tint: Color = BLUR_DEFAULT_TINT
var _blur_overrides: Dictionary = {}
var debug_mode_enabled: bool = false
var _night_music_player: AudioStreamPlayer
var _is_night_music := false
var _is_day_music := true
var _music_tween: Tween
var _rain_particles
var _umbrella_cursor: Control
var _lightning_flash: ColorRect
var _thunder_player: AudioStreamPlayer
var _rain_ambient_player: AudioStreamPlayer
var _umbrella_sound_player: AudioStreamPlayer
var _weather_tint_current := Color.WHITE
var _rain_glass_rain_current := 0.0
var _rain_glass_blue_current := 0.0
var _rain_glass_alpha := 0.0
var _light_alpha := 1.0
var _storm_progress := 0.0
var _is_rain_ambient := false
var _rain_tween: Tween
var _lightning_timer := 0.0
var _lightning_tween: Tween
var _umbrella_open_stream: AudioStreamWAV
var _umbrella_close_stream: AudioStreamWAV


@onready var tap_sound_player: AudioStreamPlayer = $TapSoundPlayer
@onready var day_music_player: AudioStreamPlayer = $AudioStreamPlayer
@onready var tap_sound_player2: AudioStreamPlayer = $TapSoundPlayer2
@onready var tap_sound_player3: AudioStreamPlayer = $TapSoundPlayer3
@onready var sell_sound_player: AudioStreamPlayer = $SellSoundPlayer
@onready var merge_swoosh_player: AudioStreamPlayer = $MergeSwooshPlayer
@onready var merge_pop_player: AudioStreamPlayer = $MergePopPlayer
@onready var buy_bee_sound_player: AudioStreamPlayer = $BuyBeeSoundPlayer
@onready var buy_hive_sound_player: AudioStreamPlayer = $BuyHiveSoundPlayer
@onready var upgrade_hive_sound_player: AudioStreamPlayer = $UpgradeHiveSoundPlayer
@onready var panel_open_sound_player: AudioStreamPlayer = $PanelOpenSoundPlayer
@onready var panel_close_sound_player: AudioStreamPlayer = $PanelCloseSoundPlayer
@onready var error_sound_player: AudioStreamPlayer = $ErrorSoundPlayer
@onready var hover_sound_player: AudioStreamPlayer = $HoverSoundPlayer

var _last_tap_ms := -1000
var _last_hover_ms := -1000
var _last_error_ms := -1000

func _ready() -> void:
	EventBus.tap_sound_requested.connect(_on_tap_sound_requested)
	EventBus.sell_sound_requested.connect(_on_sell_sound_requested)
	EventBus.buy_bee_sound_requested.connect(_on_buy_bee_sound_requested)
	EventBus.buy_hive_sound_requested.connect(_on_buy_hive_sound_requested)
	EventBus.upgrade_sound_requested.connect(_on_upgrade_sound_requested)
	EventBus.merge_sound_requested.connect(_on_merge_sound_requested)
	EventBus.merge_all_sound_requested.connect(_on_merge_all_sound_requested)
	EventBus.merge_all_pair_sound_requested.connect(_on_merge_all_pair_sound_requested)
	EventBus.panel_sound_requested.connect(_on_panel_sound_requested)
	EventBus.error_sound_requested.connect(_on_error_sound_requested)
	EventBus.hover_sound_requested.connect(_on_hover_sound_requested)
	EventBus.umbrella_open_changed.connect(_on_umbrella_open_changed)
	EventBus.weather_changed.connect(_on_weather_changed)
	_background_rect = $HUD/TextureRect
	_rain_particles = get_node_or_null("WeatherLayer/RainParticles")
	_umbrella_cursor = get_node_or_null("HUD/UmbrellaCursor") as Control
	_lightning_flash = get_node_or_null("WeatherLayer/LightningFlash") as ColorRect
	_thunder_player = get_node_or_null("ThunderPlayer") as AudioStreamPlayer
	_rain_ambient_player = get_node_or_null("RainAmbientPlayer") as AudioStreamPlayer
	_umbrella_sound_player = get_node_or_null("UmbrellaSoundPlayer") as AudioStreamPlayer
	_layout_weather_fx()
	if get_viewport() != null:
		get_viewport().size_changed.connect(_layout_weather_fx)
	if _lightning_flash != null:
		_lightning_flash.visible = false
		_lightning_flash.modulate.a = 0.0
	_weather_tint_current = _get_weather_target_tint()
	_setup_weather_audio()
	var light_rect = get_node_or_null("HUD/ColorRect2")
	if light_rect != null and light_rect.material is ShaderMaterial:
		_light_rect = light_rect as ColorRect
		_light_material = light_rect.material.duplicate()
		light_rect.material = _light_material
	_rain_glass_rect = get_node_or_null("HUD/RainGlassRect") as ColorRect
	if _rain_glass_rect != null and _rain_glass_rect.material is ShaderMaterial:
		_rain_glass_material = _rain_glass_rect.material
	_setup_blur_material()
	_setup_music()
	_init_weather_transition_state()
	_update_rain_glass_visuals()
	_apply_day_night_visuals()

func _setup_music() -> void:
	if day_music_player != null:
		day_music_player.stream = _make_looped_stream(day_music_player.stream)
		day_music_player.volume_db = MUSIC_LEVEL_DB
	_night_music_player = AudioStreamPlayer.new()
	_night_music_player.name = "NightMusicPlayer"
	_night_music_player.bus = &"Music"
	_night_music_player.volume_db = MUSIC_SILENCE_DB
	_night_music_player.stream = _make_looped_stream(load(NIGHT_MUSIC_PATH))
	add_child(_night_music_player)
	var in_night_time := _is_night_music_time(Globals.day_time)
	var music_allowed := _is_weather_music_allowed()
	_is_night_music = in_night_time and music_allowed
	_is_day_music = not in_night_time and music_allowed
	if _is_night_music:
		if day_music_player != null:
			day_music_player.stop()
			day_music_player.volume_db = MUSIC_SILENCE_DB
		_night_music_player.volume_db = MUSIC_NIGHT_LEVEL_DB
		if _night_music_player.stream != null:
			_night_music_player.play()
	elif _is_day_music:
		_night_music_player.stop()
		_night_music_player.volume_db = MUSIC_SILENCE_DB
		if day_music_player != null and not day_music_player.playing and day_music_player.stream != null:
			day_music_player.volume_db = MUSIC_LEVEL_DB
			day_music_player.play()
	else:
		# Rain/storm: all background music is muted, only rain/thunder remains.
		if day_music_player != null:
			day_music_player.stop()
			day_music_player.volume_db = MUSIC_SILENCE_DB
		_night_music_player.stop()
		_night_music_player.volume_db = MUSIC_SILENCE_DB

func _make_looped_stream(source: AudioStream) -> AudioStream:
	if source == null:
		return null
	var stream := source.duplicate()
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(round(wav.get_length() * maxi(wav.mix_rate, 1)))
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	return stream

func _is_night_music_time(t: float) -> bool:
	return t >= MUSIC_NIGHT_START and t < MUSIC_DAY_START

func _is_weather_music_allowed() -> bool:
	return Globals.weather_today == Globals.WEATHER_SUNNY or Globals.weather_today == Globals.WEATHER_CLOUDY

func _on_weather_changed(_weather_type: String) -> void:
	_update_music_mode()

func _update_music_mode() -> void:
	var in_night_time := _is_night_music_time(Globals.day_time)
	var music_allowed := _is_weather_music_allowed()
	var want_night := in_night_time and music_allowed
	var want_day := (not in_night_time) and music_allowed
	if want_night == _is_night_music and want_day == _is_day_music:
		return
	_is_night_music = want_night
	_is_day_music = want_day
	_start_music_crossfade(want_day, want_night)

func _start_music_crossfade(want_day: bool, want_night: bool) -> void:
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	if want_day and day_music_player != null and day_music_player.stream != null:
		if not day_music_player.playing:
			day_music_player.play()
	if want_night and _night_music_player != null and _night_music_player.stream != null:
		if not _night_music_player.playing:
			_night_music_player.play()
	if day_music_player == null and _night_music_player == null:
		return
	_music_tween = create_tween()
	_music_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_music_tween.set_parallel(true)
	if day_music_player != null:
		var day_target_db := MUSIC_LEVEL_DB if want_day else MUSIC_SILENCE_DB
		_music_tween.tween_property(day_music_player, "volume_db", day_target_db, MUSIC_CROSSFADE_DURATION)
	if _night_music_player != null:
		var night_target_db := MUSIC_NIGHT_LEVEL_DB if want_night else MUSIC_SILENCE_DB
		_music_tween.tween_property(_night_music_player, "volume_db", night_target_db, MUSIC_CROSSFADE_DURATION)
	_music_tween.chain().tween_callback(_finish_music_crossfade.bind(want_day, want_night))

func _finish_music_crossfade(want_day: bool, want_night: bool) -> void:
	if not want_day and day_music_player != null and is_instance_valid(day_music_player):
		day_music_player.stop()
	if not want_night and _night_music_player != null and is_instance_valid(_night_music_player):
		_night_music_player.stop()

func _get_weather_target_tint() -> Color:
	var tint: Color = Globals.weather_effects.get("tint", Color.WHITE)
	return tint

func _layout_weather_fx() -> void:
	if _rain_particles == null:
		return
	var view_size := get_viewport().get_visible_rect().size
	_rain_particles.set_view_size(view_size)

func _setup_weather_audio() -> void:
	if _rain_ambient_player != null:
		var rain_stream: AudioStream = null
		if ResourceLoader.exists(RAIN_SOUND_PATH):
			rain_stream = load(RAIN_SOUND_PATH)
		_rain_ambient_player.stream = _make_looped_stream(rain_stream)
		_rain_ambient_player.bus = &"Ambient"
		_is_rain_ambient = bool(Globals.weather_effects.get("rain_visual", false))
		if _is_rain_ambient and _rain_ambient_player.stream != null:
			_rain_ambient_player.volume_db = RAIN_AMBIENT_DB
			_rain_ambient_player.play()
		else:
			_rain_ambient_player.volume_db = RAIN_AMBIENT_SILENCE_DB
			_rain_ambient_player.stop()
	if _umbrella_sound_player != null:
		_umbrella_sound_player.bus = &"UI"
		_umbrella_sound_player.volume_db = UMBRELLA_SOUND_DB
		_umbrella_open_stream = _make_whoosh_stream(0.16, true)
		_umbrella_close_stream = _make_whoosh_stream(0.15, false)
	if _thunder_player != null:
		_thunder_player.bus = &"SFX"
		_thunder_player.volume_db = THUNDER_VOLUME_DB
	_lightning_timer = randf_range(LIGHTNING_INTERVAL_MIN, LIGHTNING_INTERVAL_MAX)

func _make_whoosh_stream(duration: float, rising: bool) -> AudioStreamWAV:
	var mix_rate := 22050
	var frames := maxi(int(duration * float(mix_rate)), 1)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210 if rising else 40320
	var filtered := 0.0
	for i in frames:
		var t := float(i) / float(frames)
		var envelope := sin(t * PI)
		var noise := rng.randf_range(-1.0, 1.0)
		var alpha := lerpf(0.04, 0.30, t if rising else 1.0 - t)
		filtered += alpha * (noise - filtered)
		var sample := int(clampf(filtered * envelope * 1.6, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = mix_rate
	stream.stereo = false
	stream.data = data
	return stream

func _on_umbrella_open_changed(open: bool) -> void:
	if _umbrella_sound_player == null:
		return
	_umbrella_sound_player.stream = _umbrella_open_stream if open else _umbrella_close_stream
	_umbrella_sound_player.pitch_scale = 1.0 if open else 0.9
	_umbrella_sound_player.play()

func _update_weather_state(delta: float) -> void:
	var target_tint := _get_weather_target_tint()
	var weight := 1.0 - exp(-delta * WEATHER_TINT_SPEED)
	_weather_tint_current = _weather_tint_current.lerp(target_tint, weight)
	_update_weather_transition(delta)
	_update_rain_glass_visuals()
	var want_rain := bool(Globals.weather_effects.get("rain_visual", false))
	if _rain_particles != null:
		if _rain_particles.has_method("set_rain_intensity"):
			_rain_particles.set_rain_intensity(1.0 if want_rain else 0.0)
		elif _rain_particles.emitting != want_rain:
			_rain_particles.emitting = want_rain
		_update_rain_umbrella_dome()
		_update_rain_hive_roofs()
	var storm := bool(Globals.weather_effects.get("lightning", false))
	_storm_progress = move_toward(_storm_progress, 1.0 if storm else 0.0, delta / maxf(WEATHER_TRANSITION_DURATION, 0.001))
	if storm:
		_lightning_timer -= delta
		if _storm_progress >= 1.0 and _lightning_timer <= 0.0:
			_lightning_timer = randf_range(LIGHTNING_INTERVAL_MIN, LIGHTNING_INTERVAL_MAX)
			_trigger_lightning()
	else:
		_lightning_timer = randf_range(LIGHTNING_INTERVAL_MIN, LIGHTNING_INTERVAL_MAX)

func set_rain_bounce(value: float) -> void:
	if _rain_particles != null and _rain_particles.has_method("set_bounce_restitution"):
		_rain_particles.set_bounce_restitution(value)

func get_umbrella_dome_state() -> Dictionary:
	if not UmbrellaManager.is_open or _umbrella_cursor == null or not _umbrella_cursor.visible:
		return {}
	var dome_xform := _umbrella_cursor.get_global_transform_with_canvas()
	var cursor_size := _umbrella_cursor.size
	var dome_center: Vector2 = dome_xform * Vector2(
		cursor_size.x * 0.5,
		cursor_size.y * UMBRELLA_DOME_CENTER_Y_FRAC
	)
	var dome_scale := dome_xform.get_scale().abs()
	var dome_radii := Vector2(
		cursor_size.x * UMBRELLA_DOME_RX_FRAC * dome_scale.x,
		cursor_size.y * UMBRELLA_DOME_RY_FRAC * dome_scale.y
	)
	return {"center": dome_center, "radii": dome_radii}

func _update_rain_umbrella_dome() -> void:
	if _rain_particles == null:
		return
	var dome := get_umbrella_dome_state()
	if dome.is_empty():
		_rain_particles.clear_umbrella_dome()
		return
	_rain_particles.set_umbrella_dome(dome["center"], dome["radii"])

func _update_rain_hive_roofs() -> void:
	if _rain_particles == null or not _rain_particles.has_method("set_hive_roofs"):
		return
	var roofs: Array = []
	for hive in Globals.get_hives():
		if hive == null or not is_instance_valid(hive) or not (hive is Control):
			continue
		var control := hive as Control
		if control.size.x <= 0.0 or control.size.y <= 0.0:
			continue
		roofs.append(control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size))
	_rain_particles.set_hive_roofs(roofs)

func _init_weather_transition_state() -> void:
	var rain_visual := bool(Globals.weather_effects.get("rain_visual", false))
	var storm_visual := bool(Globals.weather_effects.get("lightning", false))
	var targets := _get_rain_glass_target_params(storm_visual)
	_rain_glass_rain_current = targets.x
	_rain_glass_blue_current = targets.y
	_rain_glass_alpha = 1.0 if rain_visual else 0.0
	_light_alpha = 0.0 if rain_visual else 1.0
	_storm_progress = 1.0 if storm_visual else 0.0
	_write_rain_glass_shader()
	if _rain_glass_rect != null:
		_rain_glass_rect.visible = rain_visual
		_rain_glass_rect.modulate.a = _ease_weather_transition(_rain_glass_alpha)
	if _light_rect != null:
		_light_rect.visible = not rain_visual
		_light_rect.modulate.a = _ease_weather_transition(_light_alpha)

func _ease_weather_transition(value: float) -> float:
	var t := clampf(value, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func _update_weather_transition(delta: float) -> void:
	var rain_visual := bool(Globals.weather_effects.get("rain_visual", false))
	var storm_visual := bool(Globals.weather_effects.get("lightning", false))
	var step := delta / maxf(WEATHER_TRANSITION_DURATION, 0.001)
	var targets := _get_rain_glass_target_params(storm_visual)
	_rain_glass_rain_current = move_toward(_rain_glass_rain_current, targets.x, step)
	_rain_glass_blue_current = move_toward(_rain_glass_blue_current, targets.y, step)
	_rain_glass_alpha = move_toward(_rain_glass_alpha, 1.0 if rain_visual else 0.0, step)
	_light_alpha = move_toward(_light_alpha, 0.0 if rain_visual else 1.0, step)
	_write_rain_glass_shader()
	var glass_alpha := _ease_weather_transition(_rain_glass_alpha)
	var light_alpha := _ease_weather_transition(_light_alpha)
	if _rain_glass_rect != null:
		if rain_visual and not _rain_glass_rect.visible:
			_rain_glass_rect.visible = true
		_rain_glass_rect.modulate.a = glass_alpha
		if not rain_visual and _rain_glass_alpha <= 0.0001:
			_rain_glass_rect.visible = false
	if _light_rect != null:
		var want_light := not rain_visual
		if want_light and not _light_rect.visible:
			_light_rect.visible = true
		_light_rect.modulate.a = light_alpha
		if not want_light and _light_alpha <= 0.0001:
			_light_rect.visible = false

func _update_rain_glass_visuals() -> void:
	var rain_visual := bool(Globals.weather_effects.get("rain_visual", false))
	var storm_visual := bool(Globals.weather_effects.get("lightning", false))
	var mode := "dry"
	if rain_visual:
		mode = "storm" if storm_visual else "rain"
	if mode != _rain_glass_mode:
		_rain_glass_mode = mode
		_apply_rain_glass_params(storm_visual, true)

func _get_rain_glass_default(param: String, storm_visual: bool) -> float:
	if param == "blue_amount":
		return RAIN_GLASS_STORM_BLUE if storm_visual else RAIN_GLASS_RAIN_BLUE
	return RAIN_GLASS_STORM_AMOUNT if storm_visual else RAIN_GLASS_RAIN_AMOUNT

func _get_effective_rain_glass_param(param: String, storm_visual: bool) -> float:
	if _rain_glass_overrides.has(param):
		return clampf(float(_rain_glass_overrides[param]), 0.0, 1.0)
	return _get_rain_glass_default(param, storm_visual)

func _get_rain_glass_target_params(storm_visual: bool) -> Vector2:
	if debug_mode_enabled:
		return Vector2(
			_get_effective_rain_glass_param("rain_amount", storm_visual),
			_get_effective_rain_glass_param("blue_amount", storm_visual)
		)
	return Vector2(
		_get_rain_glass_default("rain_amount", storm_visual),
		_get_rain_glass_default("blue_amount", storm_visual)
	)

func _write_rain_glass_shader() -> void:
	if _rain_glass_material == null:
		return
	_rain_glass_material.set_shader_parameter("rain_amount", _rain_glass_rain_current)
	_rain_glass_material.set_shader_parameter("blue_amount", _rain_glass_blue_current)

func _apply_rain_glass_params(storm_visual: bool, notify: bool = false, immediate: bool = false) -> void:
	var targets := _get_rain_glass_target_params(storm_visual)
	var display_rain_amount := _get_effective_rain_glass_param("rain_amount", storm_visual)
	var display_blue_amount := _get_effective_rain_glass_param("blue_amount", storm_visual)
	if immediate:
		_rain_glass_rain_current = targets.x
		_rain_glass_blue_current = targets.y
		_write_rain_glass_shader()
	if notify:
		EventBus.rain_glass_defaults_changed.emit(display_rain_amount, display_blue_amount)

func set_rain_glass_parameter(param: String, value: float) -> void:
	if param != "rain_amount" and param != "blue_amount":
		return
	var clamped := clampf(value, 0.0, 1.0)
	_rain_glass_overrides[param] = clamped
	if debug_mode_enabled:
		if param == "rain_amount":
			_rain_glass_rain_current = clamped
		else:
			_rain_glass_blue_current = clamped
		_write_rain_glass_shader()

func reset_rain_glass_overrides() -> void:
	_rain_glass_overrides.clear()
	_apply_rain_glass_params(_rain_glass_mode == "storm", true, true)

func _setup_blur_material() -> void:
	_blur_rect = get_node_or_null("HUD/ColorRect") as ColorRect
	if _blur_rect == null or not (_blur_rect.material is ShaderMaterial):
		return
	_blur_material = _blur_rect.material as ShaderMaterial
	var samples_value = _blur_material.get_shader_parameter("samples")
	if samples_value != null:
		_blur_default_samples = int(round(float(samples_value)))
	var lod_value = _blur_material.get_shader_parameter("lod")
	if lod_value != null:
		_blur_default_lod = int(round(float(lod_value)))
	var tint_value = _blur_material.get_shader_parameter("tint_color")
	if tint_value is Color:
		_blur_default_tint = tint_value
	_apply_blur_params()

func _get_effective_blur_param(param: String, default_value):
	if _blur_overrides.has(param):
		return _blur_overrides[param]
	return default_value

func _apply_blur_params() -> void:
	if _blur_material == null:
		return
	var samples_value = _get_effective_blur_param("samples", _blur_default_samples)
	var lod_value = _get_effective_blur_param("lod", _blur_default_lod)
	var tint_value: Color = _get_effective_blur_param("tint_color", _blur_default_tint)
	if debug_mode_enabled:
		_blur_material.set_shader_parameter("samples", int(round(float(samples_value))))
		_blur_material.set_shader_parameter("lod", int(round(float(lod_value))))
		_blur_material.set_shader_parameter("tint_color", tint_value)
	else:
		_blur_material.set_shader_parameter("samples", _blur_default_samples)
		_blur_material.set_shader_parameter("lod", _blur_default_lod)
		_blur_material.set_shader_parameter("tint_color", _blur_default_tint)

func set_blur_parameters(samples: int, lod: int, tint: Color) -> void:
	_blur_overrides["samples"] = samples
	_blur_overrides["lod"] = lod
	_blur_overrides["tint_color"] = tint
	if debug_mode_enabled:
		_apply_blur_params()

func reset_blur_overrides() -> void:
	_blur_overrides.clear()
	_apply_blur_params()

func set_debug_mode(enabled: bool) -> void:
	if debug_mode_enabled == enabled:
		return
	debug_mode_enabled = enabled
	_apply_rain_glass_params(_rain_glass_mode == "storm", true, true)
	_apply_blur_params()

func is_debug_mode_enabled() -> bool:
	return debug_mode_enabled

func _trigger_lightning() -> void:
	if _lightning_flash == null or _storm_progress <= 0.0:
		return
	if _lightning_tween != null and _lightning_tween.is_valid():
		_lightning_tween.kill()
	var flash_alpha := LIGHTNING_FLASH_ALPHA * clampf(_storm_progress, 0.0, 1.0)
	_lightning_flash.visible = true
	_lightning_flash.color = Color(1.0, 0.97, 0.82, 1.0)
	_lightning_flash.modulate = Color(1, 1, 1, 0)
	_lightning_tween = create_tween()
	_lightning_tween.tween_property(_lightning_flash, "modulate:a", flash_alpha, 0.04)
	_lightning_tween.tween_property(_lightning_flash, "modulate:a", 0.08 * clampf(_storm_progress, 0.0, 1.0), 0.07)
	_lightning_tween.tween_property(_lightning_flash, "modulate:a", flash_alpha * 0.75, 0.05)
	_lightning_tween.tween_property(_lightning_flash, "modulate:a", 0.0, 0.3)
	_lightning_tween.tween_callback(_finish_lightning_flash)
	var delay := randf_range(THUNDER_DELAY_MIN, THUNDER_DELAY_MAX)
	get_tree().create_timer(delay).timeout.connect(_play_thunder)

func _finish_lightning_flash() -> void:
	if _lightning_flash != null:
		_lightning_flash.visible = false
		_lightning_flash.modulate.a = 0.0

func _play_thunder() -> void:
	if not bool(Globals.weather_effects.get("lightning", false)):
		return
	if _thunder_player == null or _thunder_player.stream == null:
		return
	var stream_length := _thunder_player.stream.get_length()
	var offset := 0.0
	if stream_length > 6.0:
		offset = randf_range(0.0, stream_length - 6.0)
	_thunder_player.pitch_scale = randf_range(0.85, 1.05)
	_thunder_player.volume_db = THUNDER_VOLUME_DB + randf_range(-2.0, 1.0)
	_thunder_player.play(offset)

func _update_weather_audio() -> void:
	var want_rain := bool(Globals.weather_effects.get("rain_visual", false))
	if want_rain == _is_rain_ambient:
		return
	_is_rain_ambient = want_rain
	_start_rain_crossfade(want_rain)

func _start_rain_crossfade(to_rain: bool) -> void:
	if _rain_ambient_player == null or _rain_ambient_player.stream == null:
		return
	if _rain_tween != null and _rain_tween.is_valid():
		_rain_tween.kill()
	if to_rain and not _rain_ambient_player.playing:
		_rain_ambient_player.play()
	_rain_tween = create_tween()
	_rain_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var target_db := RAIN_AMBIENT_DB if to_rain else RAIN_AMBIENT_SILENCE_DB
	_rain_tween.tween_property(_rain_ambient_player, "volume_db", target_db, RAIN_CROSSFADE_DURATION)
	if not to_rain:
		_rain_tween.tween_callback(_stop_rain_ambient)

func _stop_rain_ambient() -> void:
	if _rain_ambient_player != null and not bool(Globals.weather_effects.get("rain_visual", false)):
		_rain_ambient_player.stop()

func _process(delta: float) -> void:
	_update_weather_state(delta)
	_apply_day_night_visuals()
	_update_music_mode()
	_update_weather_audio()

func _sample_color(keys: Array, t: float) -> Color:
	for i in range(keys.size() - 1):
		var t0: float = keys[i][0]
		var t1: float = keys[i + 1][0]
		if t >= t0 and t <= t1:
			var weight := smoothstep(t0, t1, t) if t1 > t0 else 0.0
			var c0: Color = keys[i][1]
			var c1: Color = keys[i + 1][1]
			return c0.lerp(c1, weight)
	var last_color: Color = keys[keys.size() - 1][1]
	return last_color

func _get_night_factor(t: float) -> float:
	if t < 0.42:
		return 0.0
	if t < 0.60:
		return smoothstep(0.42, 0.60, t)
	if t < 0.88:
		return 1.0
	return 1.0 - smoothstep(0.88, 1.0, t)

func _get_glow_night_mix(t: float) -> float:
	if t < GLOW_NIGHT_START:
		return 0.0
	if t < GLOW_NIGHT_FULL:
		return smoothstep(GLOW_NIGHT_START, GLOW_NIGHT_FULL, t)
	if t < GLOW_DAY_START:
		return 1.0
	return 1.0 - smoothstep(GLOW_DAY_START, 1.0, t)

func _apply_day_night_visuals() -> void:
	var t: float = Globals.day_time
	var bg_tint := _sample_color(BG_TINT_KEYS, t)
	var weather_tint := _weather_tint_current
	bg_tint = Color(bg_tint.r * weather_tint.r, bg_tint.g * weather_tint.g, bg_tint.b * weather_tint.b, bg_tint.a)
	var night_factor := _get_night_factor(t)
	if _background_rect != null:
		_background_rect.modulate = bg_tint
	var world_tint := bg_tint.lerp(Color.WHITE, WORLD_TINT_WHITEN)
	var hive_alpha := lerpf(1.0, HIVE_NIGHT_ALPHA, night_factor)
	var glow_color := GLOW_COLOR_DAY.lerp(GLOW_COLOR_NIGHT, _get_glow_night_mix(t))
	for hive in get_tree().get_nodes_in_group("beehive"):
		if hive != null and is_instance_valid(hive) and hive is CanvasItem:
			hive.self_modulate = Color(world_tint.r, world_tint.g, world_tint.b, hive_alpha)
			var selection_glow := hive.get_node_or_null("SelectionGlow")
			if selection_glow != null and selection_glow.material is ShaderMaterial:
				(selection_glow.material as ShaderMaterial).set_shader_parameter("glow_color", glow_color)
	for bee in get_tree().get_nodes_in_group("merge"):
		if bee != null and is_instance_valid(bee) and bee is CanvasItem:
			bee.modulate = Color(world_tint.r, world_tint.g, world_tint.b, bee.modulate.a)
	if _light_material != null:
		_light_material.set_shader_parameter("color", _sample_color(LIGHT_COLOR_KEYS, t))
		_light_material.set_shader_parameter("ray2_intensity", lerpf(LIGHT_RAY2_DAY, LIGHT_RAY2_NIGHT, night_factor))
		_light_material.set_shader_parameter("speed", lerpf(LIGHT_SPEED_DAY, LIGHT_SPEED_NIGHT, night_factor))

func _play(player: AudioStreamPlayer, pitch: float) -> void:
	if player == null or player.stream == null:
		return
	player.pitch_scale = pitch
	player.play()

func _on_tap_sound_requested() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_tap_ms < TAP_MIN_INTERVAL_MS:
		return
	_last_tap_ms = now
	var variants: Array = [
		[tap_sound_player, 1.0],
		[tap_sound_player2, 1.0],
		[tap_sound_player3, 1.05],
	]
	var variant: Array = variants[randi() % variants.size()]
	_play(variant[0], variant[1] + randf_range(-0.07, 0.07))

func _on_sell_sound_requested() -> void:
	_play(sell_sound_player, 1.0 + randf_range(-0.03, 0.03))

func _on_buy_bee_sound_requested() -> void:
	_play(buy_bee_sound_player, randf_range(1.0, 1.12))

func _on_buy_hive_sound_requested() -> void:
	_play(buy_hive_sound_player, 1.20 + randf_range(-0.03, 0.03))

func _on_upgrade_sound_requested(old_level: int) -> void:
	var base_pitch := 0.95
	if old_level == 2:
		base_pitch = 0.85
	elif old_level >= 3:
		base_pitch = 0.75
	_play(upgrade_hive_sound_player, base_pitch + randf_range(-0.03, 0.03))

func _on_merge_sound_requested(level: int) -> void:
	var base_pitch := 1.25 if level == 1 else 0.90
	_play_merge_sounds(base_pitch + randf_range(-0.04, 0.04))

func _on_merge_all_sound_requested() -> void:
	_play_merge_sounds(1.10)

func _on_merge_all_pair_sound_requested(pair_index: int) -> void:
	var capped_index := mini(maxi(pair_index, 0), 12)
	var pitch := 1.10 + capped_index * 0.02 + randf_range(-0.01, 0.01)
	_play(merge_pop_player, pitch)

func _play_merge_sounds(pitch: float) -> void:
	_play(merge_swoosh_player, pitch)
	get_tree().create_timer(MERGE_POP_DELAY).timeout.connect(_play_merge_pop.bind(pitch))

func _play_merge_pop(pitch: float) -> void:
	if is_inside_tree():
		_play(merge_pop_player, pitch)

func _on_panel_sound_requested(open: bool) -> void:
	var pitch := 1.0 + randf_range(-0.03, 0.03)
	if open:
		_play(panel_open_sound_player, pitch)
	else:
		_play(panel_close_sound_player, pitch)

func _on_error_sound_requested() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_error_ms < ERROR_MIN_INTERVAL_MS:
		return
	_last_error_ms = now
	_play(error_sound_player, 1.30 + randf_range(-0.03, 0.03))

func _on_hover_sound_requested() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_hover_ms < HOVER_MIN_INTERVAL_MS:
		return
	_last_hover_ms = now
	_play(hover_sound_player, 1.3 + randf_range(-0.03, 0.03))
