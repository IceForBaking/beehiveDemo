extends TextureButton
class_name Beehive

@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var selection_glow: ColorRect = $SelectionGlow
@onready var selection_shine: ColorRect = $SelectionShine
@onready var shadow: TextureRect = $TextureRect
@export var particle := preload("uid://ct7oxmlgd00cn")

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
var _scale_tween: Tween
var _glow_tween: Tween
var _shine_tween: Tween
var _shadow_tween: Tween
var _is_selected := false
var _is_hovered := false
var _glow_wanted := false
var _shadow_base_alpha := 0.29411766

func _ready() -> void:
	EventBus.hive_selected.connect(_on_hive_selected)
	EventBus.beehive_changed.connect(_on_beehive_changed)
	_shadow_base_alpha = shadow.modulate.a
	selection_glow.visible = false
	selection_glow.modulate = Color(1, 1, 1, 0.0)
	capacity = Globals.HIVE_CAPACITY[level - 1]
	if Globals.selected_hive == null:
		Globals.select_hive(self)
	else:
		_on_hive_selected(Globals.selected_hive)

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

func remove_bee(bee) -> void:
	if bee == null:
		return
	if bees.has(bee):
		bees.erase(bee)
		used_cells -= Globals.bee_cell_cost(bee.level)
		used_cells = maxi(used_cells, 0)
		Globals.hive_cells_update(self)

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
	if is_picking:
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
	if event is InputEventMouseButton and is_picking == false:
		if event.button_mask == MOUSE_BUTTON_LEFT and event.is_pressed():
			var was_selected: bool = Globals.selected_hive == self
			Globals.select_hive(self)
			if was_selected:
				_hide_selection_glow()
			if Globals.is_night:
				return
			Globals.honey_points_update(bee_points_updater)
			EventBus.tap_sound_requested.emit()
			honey_spawn(get_local_mouse_position())
			await get_tree().create_timer(0.2).timeout
			animation_player.play("drag")

	
