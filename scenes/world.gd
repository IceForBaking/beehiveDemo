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

var _background_rect: TextureRect
var _light_material: ShaderMaterial
var _night_music_player: AudioStreamPlayer
var _is_night_music := false
var _music_tween: Tween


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
	_background_rect = $HUD/TextureRect
	var light_rect = get_node_or_null("HUD/ColorRect2")
	if light_rect != null and light_rect.material is ShaderMaterial:
		_light_material = light_rect.material.duplicate()
		light_rect.material = _light_material
	_setup_music()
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
	_is_night_music = _is_night_music_time(Globals.day_time)
	if _is_night_music:
		if day_music_player != null:
			day_music_player.stop()
			day_music_player.volume_db = MUSIC_SILENCE_DB
		_night_music_player.volume_db = MUSIC_NIGHT_LEVEL_DB
		if _night_music_player.stream != null:
			_night_music_player.play()
	else:
		_night_music_player.stop()
		if day_music_player != null and not day_music_player.playing and day_music_player.stream != null:
			day_music_player.play()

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

func _update_music_mode() -> void:
	var want_night := _is_night_music_time(Globals.day_time)
	if want_night == _is_night_music:
		return
	_is_night_music = want_night
	_start_music_crossfade(want_night)

func _start_music_crossfade(to_night: bool) -> void:
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	var incoming: AudioStreamPlayer = _night_music_player if to_night else day_music_player
	var outgoing: AudioStreamPlayer = day_music_player if to_night else _night_music_player
	if incoming == null or outgoing == null or incoming.stream == null:
		return
	if not incoming.playing:
		incoming.play()
	var incoming_target_db := MUSIC_NIGHT_LEVEL_DB if to_night else MUSIC_LEVEL_DB
	_music_tween = create_tween()
	_music_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_music_tween.set_parallel(true)
	_music_tween.tween_property(incoming, "volume_db", incoming_target_db, MUSIC_CROSSFADE_DURATION)
	_music_tween.tween_property(outgoing, "volume_db", MUSIC_SILENCE_DB, MUSIC_CROSSFADE_DURATION)
	_music_tween.chain().tween_callback(_finish_music_crossfade.bind(outgoing))

func _finish_music_crossfade(player: AudioStreamPlayer) -> void:
	if player != null and is_instance_valid(player):
		player.stop()

func _process(_delta: float) -> void:
	_apply_day_night_visuals()
	_update_music_mode()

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
