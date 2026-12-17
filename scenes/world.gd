extends Node2D

const TAP_MIN_INTERVAL_MS := 100
const HOVER_MIN_INTERVAL_MS := 50
const ERROR_MIN_INTERVAL_MS := 250
const MERGE_POP_DELAY := 0.06

@onready var tap_sound_player: AudioStreamPlayer = $TapSoundPlayer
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

func _process(delta: float) -> void:
	var mouse_pos = get_global_mouse_position()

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
