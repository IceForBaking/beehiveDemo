extends CanvasLayer

@onready var honey_counter_label: Label = %HoneyCounterLabel
@onready var coins_counter_label: Label = %CoinsCounterLabel
@onready var bee_counter_label: Label = %BeeCounterLabel
@onready var beehive_counter_label: Label = %BeehiveCounterLabel
@onready var camera: Camera2D = %Camera2D

const PANEL_SLIDE_DURATION := 0.28
const PANEL_SLIDE_TRANS := Tween.TRANS_CUBIC
const PANEL_SLIDE_EASE := Tween.EASE_OUT
const PANEL_WIDTH := 420.0
const PANEL_RIGHT_MARGIN := 34.0
const PANEL_TAB_ARROW_OPEN := "◀"
const PANEL_TAB_ARROW_CLOSED := "▶"

const HUM_ZOOM_MIN := 1.0
const HUM_ZOOM_MAX := 2.0
const HUM_MIN_DB := -15.0
const HUM_MAX_DB := -4.0
const HUM_FADE_DURATION := 0.2
const PAN_LIMIT_WORLD := 200.0
const CAMERA_LIMIT_BOTTOM_MIN := 651.0

const STRESS_LABEL_COLOR_NORMAL := Color(1, 0.92, 0.78, 0.9)
const STRESS_LABEL_COLOR_HIGH := Color(1, 0.72, 0.42, 1.0)
const STRESS_LABEL_COLOR_CRITICAL := Color(1, 0.4, 0.34, 1.0)
const STRESS_BAR_TINT_NORMAL := Color(1, 1, 1, 1)
const STRESS_BAR_TINT_HIGH := Color(1, 0.82, 0.66, 1)
const STRESS_BAR_TINT_CRITICAL := Color(1, 0.58, 0.52, 1)
const STING_FLASH_ALPHA := 0.45
const STING_FLASH_IN_DURATION := 0.06
const STING_FLASH_OUT_DURATION := 0.32
const SMOKER_BAR_GAP := 6.0
const SMOKER_BAR_SCREEN_MARGIN := 6.0
const UMBRELLA_CLOSED_TEXTURE := preload("res://assets/umbrella_closed.png")

@onready var world_background: TextureRect = $TextureRect

@onready var bee_level_labels: Array[Label] = [
	$HoneyShop/ColorRect/VBoxContainer/PanelBodyClip/PanelBody/ContentBlock/HBoxContainer/BeeCounterLabel,
	$HoneyShop/ColorRect/VBoxContainer/PanelBodyClip/PanelBody/ContentBlock/HBoxContainer2/BeeCounterLabel,
	$HoneyShop/ColorRect/VBoxContainer/PanelBodyClip/PanelBody/ContentBlock/HBoxContainer3/BeeCounterLabel,
]

@onready var beehive_shop: GridContainer = %BeehiveShop
@onready var hive_info_label: Label = %HiveInfoLabel
@onready var hive_progress_bar: ProgressBar = %HiveProgressBar
@onready var hive_free_label: Label = %HiveFreeLabel
@onready var upgrade_hive_button: Button = %UpgradeHiveButton
@onready var merge_all_button: Button = $HoneyShop/ColorRect/VBoxContainer/PanelBodyClip/PanelBody/ButtonsBlock/Button
@onready var panel_toggle_button: Button = %PanelToggleButton
@onready var panel_title_label: Button = %PanelTitleLabel
@onready var panel_tab_button: Button = %PanelTabButton
@onready var panel_body_clip: Control = %PanelBodyClip
@onready var panel_body: VBoxContainer = %PanelBody
@onready var honey_shop: HBoxContainer = $HoneyShop
@onready var data_int: VBoxContainer = $BeehiveUI/DataInt
@onready var dev_tools_console: Control = %DevToolsConsole
@onready var stress_value_label: Label = %StressValueLabel
@onready var stress_progress_bar: ProgressBar = %StressProgressBar
@onready var smoker_slot: Control = %SmokerSlot
@onready var smoker_button: Button = %SmokerButton
@onready var smoker_charge_bar: ProgressBar = %SmokerChargeBar
@onready var smoker_refill_button: Button = %SmokerRefillButton
@onready var smoker_cursor: TextureRect = %SmokerCursor
@onready var smoker_particles: CPUParticles2D = %SmokerParticles
@onready var sting_flash: ColorRect = %StingFlash
@onready var umbrella_button: Button = %UmbrellaButton
@onready var umbrella_refill_button: Button = %UmbrellaRefillButton
@onready var umbrella_charge_bar: ProgressBar = %UmbrellaChargeBar
@onready var umbrella_cursor: TextureRect = %UmbrellaCursor

var panel_tween: Tween
var hum_tween: Tween
var _sting_tween: Tween
var _smoker_icon_texture: Texture2D
var _umbrella_icon_texture: Texture2D
var _umbrella_open_texture: Texture2D
var is_panel_open := false
var _is_panning := false
var _pan_origin_center := Vector2.ZERO

func _ready() -> void:
	EventBus.honey_changed.connect(honey_update)
	EventBus.coin_changed.connect(coins_update)
	EventBus.bee_changed.connect(bee_update)
	EventBus.beehive_changed.connect(beehive_update)
	EventBus.hive_selected.connect(hive_selected_update)
	EventBus.hive_cells_changed.connect(hive_cells_update)
	EventBus.day_night_changed.connect(_on_day_night_changed)
	EventBus.hive_stress_changed.connect(_on_hive_stress_changed)
	EventBus.hive_stress_collapsed.connect(_on_hive_stress_collapsed)
	EventBus.smoker_mode_changed.connect(_on_smoker_mode_changed)
	EventBus.smoker_charge_changed.connect(_on_smoker_charge_changed)
	EventBus.weather_changed.connect(_on_weather_changed)
	EventBus.umbrella_mode_changed.connect(_on_umbrella_mode_changed)
	EventBus.umbrella_charge_changed.connect(_on_umbrella_charge_changed)
	smoker_button.pressed.connect(_on_smoker_button_pressed)
	smoker_refill_button.pressed.connect(_on_smoker_refill_pressed)
	umbrella_button.pressed.connect(_on_umbrella_button_pressed)
	umbrella_refill_button.pressed.connect(_on_umbrella_refill_pressed)
	merge_all_button.pressed.connect(_on_merge_all_pressed)
	panel_toggle_button.pressed.connect(_on_panel_close_pressed)
	panel_title_label.pressed.connect(_on_panel_close_pressed)
	panel_tab_button.pressed.connect(_on_panel_tab_pressed)
	panel_tab_button.mouse_entered.connect(_on_panel_tab_hover)
	panel_body_clip.custom_minimum_size.y = panel_body.get_combined_minimum_size().y
	set_panel_open(false, false)
	_sync_hum_volume_to_zoom(false)
	
	bee_update(Globals.current_bee)
	hive_selected_update(Globals.selected_hive)
	_smoker_icon_texture = smoker_button.icon
	_umbrella_icon_texture = umbrella_button.icon
	_umbrella_open_texture = umbrella_cursor.texture
	_update_stress_ui()
	_update_smoker_ui()
	_update_smoker_cursor()
	_update_umbrella_ui()
	_update_umbrella_cursor()
	if sting_flash != null:
		sting_flash.visible = false
	_clamp_camera_to_world(false)
	_pan_origin_center = camera.global_position

func _on_panel_tab_pressed() -> void:
	set_panel_open(not is_panel_open)

func _on_panel_close_pressed() -> void:
	if is_panel_open:
		set_panel_open(false)

func _on_panel_tab_hover() -> void:
	EventBus.hover_sound_requested.emit()

func set_panel_open(open: bool, animate: bool = true) -> void:
	var was_open := is_panel_open
	is_panel_open = open
	panel_tab_button.text = PANEL_TAB_ARROW_OPEN if open else PANEL_TAB_ARROW_CLOSED
	panel_tab_button.tooltip_text = "Закрыть панель" if open else "Открыть панель"
	if animate and was_open != open:
		EventBus.panel_sound_requested.emit(open)
	var target_left := -(PANEL_WIDTH + PANEL_RIGHT_MARGIN) if open else 0.0
	var target_right := -PANEL_RIGHT_MARGIN if open else PANEL_WIDTH
	if panel_tween and panel_tween.is_running():
		panel_tween.kill()
	if not animate:
		honey_shop.offset_left = target_left
		honey_shop.offset_right = target_right
		return
	panel_tween = create_tween().set_parallel(true)
	panel_tween.set_trans(PANEL_SLIDE_TRANS).set_ease(PANEL_SLIDE_EASE)
	panel_tween.tween_property(honey_shop, "offset_left", target_left, PANEL_SLIDE_DURATION)
	panel_tween.tween_property(honey_shop, "offset_right", target_right, PANEL_SLIDE_DURATION)

func _on_upgrade_hive_pressed() -> void:
	var hive = Globals.selected_hive
	if hive == null:
		return
	var old_level: int = hive.level
	Globals.upgrade_hive(hive)
	if hive.level > old_level:
		EventBus.upgrade_sound_requested.emit(old_level)

func _on_day_night_changed(_is_night: bool) -> void:
	update_merge_all_button()

func _on_merge_all_pressed() -> void:
	if MergeManager.is_merging_all or Globals.is_night or SmokerManager.is_active or UmbrellaManager.is_active:
		return
	if not MergeManager.is_weather_merge_allowed():
		return
	merge_all_button.disabled = true
	await MergeManager.merge_all()
	update_merge_all_button()

func hive_selected_update(hive) -> void:
	if hive == null:
		hive_cells_update(0, 0)
	else:
		hive_cells_update(hive.used_cells, hive.capacity)
	_update_stress_ui()

func hive_cells_update(used_cells: int, capacity: int) -> void:
	var hive = Globals.selected_hive
	var hive_level := 0
	if hive != null:
		hive_level = hive.level
	hive_info_label.text = "Lv. %d   %d / %d" % [hive_level, used_cells, capacity]
	hive_progress_bar.max_value = max(capacity, 1)
	hive_progress_bar.value = clamp(used_cells, 0, max(capacity, 1))
	hive_free_label.text = "Free: %d cells" % max(capacity - used_cells, 0)
	update_upgrade_button()
	update_merge_all_button()
	update_selected_hive_counts()

func update_upgrade_button() -> void:
	var hive = Globals.selected_hive
	if hive == null or hive.level >= Globals.HIVE_CAPACITY.size():
		upgrade_hive_button.text = "Upgrade Hive"
		upgrade_hive_button.disabled = true
		return
	var cost: int = Globals.HIVE_UPGRADE_COST.get(hive.level, 0)
	upgrade_hive_button.text = "Upgrade Hive  %d" % cost
	upgrade_hive_button.disabled = hive.used_cells < hive.capacity or Globals.coins < cost

func update_merge_all_button() -> void:
	var plan := MergeManager.get_merge_plan(Globals.get_hives())
	var pair_count: int = plan["pairs"].size()
	var total_cost: int = plan["total_cost"]
	merge_all_button.text = "Merge All"
	merge_all_button.tooltip_text = "Стоимость: %d монет за %d пар (все ульи)" % [total_cost, pair_count]
	merge_all_button.disabled = pair_count == 0 or MergeManager.is_merging_all or Globals.is_night or SmokerManager.is_active or UmbrellaManager.is_active or not MergeManager.is_weather_merge_allowed()

func update_selected_hive_counts() -> void:
	var counts := {1: 0, 2: 0, 3: 0}
	var hive = Globals.selected_hive
	if hive != null:
		for bee in hive.bees:
			if counts.has(bee.level):
				counts[bee.level] += 1
	for i in bee_level_labels.size():
		bee_level_labels[i].text = "× %d" % counts.get(i + 1, 0)

func _process(_delta: float) -> void:
	_clamp_camera_to_world()
	_update_smoker_cursor()
	_update_umbrella_cursor()

func _on_hive_stress_changed(hive, stress: float) -> void:
	if hive != Globals.selected_hive:
		return
	_update_stress_ui(stress)

func _on_hive_stress_collapsed(_hive) -> void:
	_play_sting_flash()

func _update_stress_ui(stress_value: float = -1.0) -> void:
	if stress_progress_bar == null or stress_value_label == null:
		return
	var hive = Globals.selected_hive
	var stress := 0.0
	var overstressed := false
	if hive != null and is_instance_valid(hive):
		stress = stress_value if stress_value >= 0.0 else float(hive.stress)
		overstressed = hive.is_overstressed
	stress_progress_bar.max_value = Globals.STRESS_MAX
	stress_progress_bar.value = stress
	var pct := int(round(stress))
	if overstressed:
		stress_value_label.text = "%d%%  STING" % pct
		stress_value_label.add_theme_color_override("font_color", STRESS_LABEL_COLOR_CRITICAL)
		stress_progress_bar.modulate = STRESS_BAR_TINT_CRITICAL
	elif stress >= Globals.STRESS_OVERSTRESS_RECOVERY:
		stress_value_label.text = "%d%%" % pct
		stress_value_label.add_theme_color_override("font_color", STRESS_LABEL_COLOR_HIGH)
		stress_progress_bar.modulate = STRESS_BAR_TINT_HIGH
	else:
		stress_value_label.text = "%d%%" % pct
		stress_value_label.add_theme_color_override("font_color", STRESS_LABEL_COLOR_NORMAL)
		stress_progress_bar.modulate = STRESS_BAR_TINT_NORMAL

func _play_sting_flash() -> void:
	if sting_flash == null:
		return
	if _sting_tween != null and _sting_tween.is_running():
		_sting_tween.kill()
	sting_flash.visible = true
	sting_flash.modulate = Color(1, 1, 1, 0)
	_sting_tween = create_tween()
	_sting_tween.tween_property(sting_flash, "modulate:a", STING_FLASH_ALPHA, STING_FLASH_IN_DURATION)
	_sting_tween.tween_property(sting_flash, "modulate:a", 0.0, STING_FLASH_OUT_DURATION)
	_sting_tween.tween_callback(_finish_sting_flash)

func _finish_sting_flash() -> void:
	if sting_flash != null:
		sting_flash.visible = false

func _on_smoker_button_pressed() -> void:
	SmokerManager.toggle_mode()
	_update_smoker_ui()

func _on_smoker_refill_pressed() -> void:
	SmokerManager.try_refill()
	_update_smoker_ui()

func _on_smoker_mode_changed(_active: bool) -> void:
	_update_smoker_ui()
	update_merge_all_button()
	_update_smoker_cursor()

func _on_smoker_charge_changed(_charge: float) -> void:
	_update_smoker_ui()

func _update_smoker_ui() -> void:
	if smoker_charge_bar == null:
		return
	smoker_charge_bar.max_value = SmokerManager.MAX_CHARGE
	smoker_charge_bar.value = SmokerManager.charge
	smoker_charge_bar.visible = SmokerManager.is_active
	var charge_pct := int(round(SmokerManager.charge / SmokerManager.MAX_CHARGE * 100.0))
	if smoker_slot != null:
		smoker_slot.visible = true
		smoker_slot.modulate = Color(1, 1, 1, 1)
	if smoker_button != null:
		var smoker_available: bool = SmokerManager.is_available()
		smoker_button.disabled = not smoker_available
		smoker_button.button_pressed = SmokerManager.is_active
		smoker_button.icon = null if SmokerManager.is_active else _smoker_icon_texture
		if smoker_available:
			smoker_button.tooltip_text = "Дымарь (заряд %d%%)\nЛКМ — выпуск дыма, ПКМ — убрать" % charge_pct
		else:
			smoker_button.tooltip_text = "Дымарь не работает в грозу"
		if (SmokerManager.charge <= 0.0 and not SmokerManager.is_active) or not smoker_available:
			smoker_button.modulate = Color(1, 1, 1, 0.55)
		else:
			smoker_button.modulate = Color(1, 1, 1, 1)
	if smoker_refill_button != null:
		var is_full := SmokerManager.charge >= SmokerManager.MAX_CHARGE - SmokerManager.CHARGE_EPSILON
		smoker_refill_button.visible = not SmokerManager.is_active
		smoker_refill_button.disabled = SmokerManager.is_active or is_full or Globals.coins < SmokerManager.REFILL_COST
		smoker_refill_button.tooltip_text = "Перезарядка дымаря: %d монет" % SmokerManager.REFILL_COST

func _update_smoker_cursor() -> void:
	if smoker_cursor == null:
		return
	var active: bool = SmokerManager.is_active
	if smoker_cursor.visible != active:
		smoker_cursor.visible = active
	if not active:
		if smoker_particles != null and smoker_particles.emitting:
			smoker_particles.emitting = false
		return
	var mouse_canvas: Vector2 = smoker_cursor.get_global_mouse_position()
	smoker_cursor.global_position = mouse_canvas - smoker_cursor.size * 0.5
	if smoker_particles != null:
		smoker_particles.emitting = SmokerManager.is_smoking
	_update_smoker_charge_bar_position()

func _on_weather_changed(_weather_type: String) -> void:
	_update_smoker_ui()
	_update_umbrella_ui()
	update_merge_all_button()

func _on_umbrella_button_pressed() -> void:
	UmbrellaManager.toggle_mode()
	_update_umbrella_ui()

func _on_umbrella_refill_pressed() -> void:
	UmbrellaManager.try_refill()
	_update_umbrella_ui()

func _on_umbrella_mode_changed(_active: bool) -> void:
	_update_umbrella_ui()
	update_merge_all_button()
	_update_umbrella_cursor()

func _on_umbrella_charge_changed(_charge: float) -> void:
	_update_umbrella_ui()

func _update_umbrella_ui() -> void:
	if umbrella_charge_bar == null:
		return
	umbrella_charge_bar.max_value = UmbrellaManager.MAX_CHARGE
	umbrella_charge_bar.value = UmbrellaManager.charge
	umbrella_charge_bar.visible = UmbrellaManager.is_active
	var charge_pct := int(round(UmbrellaManager.charge / UmbrellaManager.MAX_CHARGE * 100.0))
	if umbrella_button != null:
		umbrella_button.button_pressed = UmbrellaManager.is_active
		umbrella_button.icon = null if UmbrellaManager.is_active else _umbrella_icon_texture
		umbrella_button.tooltip_text = "Зонт (заряд %d%%)\nЛКМ — раскрыть зонт, ПКМ — убрать" % charge_pct
		if UmbrellaManager.charge <= 0.0 and not UmbrellaManager.is_active:
			umbrella_button.modulate = Color(1, 1, 1, 0.55)
		else:
			umbrella_button.modulate = Color(1, 1, 1, 1)
	if umbrella_refill_button != null:
		var is_full := UmbrellaManager.charge >= UmbrellaManager.MAX_CHARGE - UmbrellaManager.CHARGE_EPSILON
		umbrella_refill_button.visible = not UmbrellaManager.is_active
		umbrella_refill_button.disabled = UmbrellaManager.is_active or is_full or Globals.coins < UmbrellaManager.REFILL_COST
		umbrella_refill_button.tooltip_text = "Перезарядка зонта: %d монет" % UmbrellaManager.REFILL_COST

func _update_umbrella_cursor() -> void:
	if umbrella_cursor == null:
		return
	var active: bool = UmbrellaManager.is_active
	if umbrella_cursor.visible != active:
		umbrella_cursor.visible = active
	if not active:
		umbrella_cursor.scale = Vector2.ONE
		_set_umbrella_cursor_open(false)
		return
	var is_open: bool = UmbrellaManager.is_open
	_set_umbrella_cursor_open(is_open)
	var mouse_canvas: Vector2 = umbrella_cursor.get_global_mouse_position()
	umbrella_cursor.global_position = mouse_canvas - umbrella_cursor.size * 0.5
	umbrella_cursor.modulate.a = 1.0 if is_open else 0.8
	var target_scale := Vector2(1.08, 1.08) if is_open else Vector2.ONE
	umbrella_cursor.scale = target_scale
	_update_umbrella_charge_bar_position()

func _set_umbrella_cursor_open(is_open: bool) -> void:
	if umbrella_cursor == null:
		return
	var target_texture: Texture2D = _umbrella_open_texture if is_open else UMBRELLA_CLOSED_TEXTURE
	if umbrella_cursor.texture != target_texture:
		umbrella_cursor.texture = target_texture

func _update_umbrella_charge_bar_position() -> void:
	_update_charge_bar_position(umbrella_charge_bar, umbrella_cursor)

func _update_smoker_charge_bar_position() -> void:
	_update_charge_bar_position(smoker_charge_bar, smoker_cursor)

func _update_charge_bar_position(bar: ProgressBar, cursor: Control) -> void:
	if bar == null or cursor == null or not bar.visible:
		return
	var bar_size: Vector2 = bar.size
	var cursor_rect := Rect2(cursor.global_position, cursor.size)
	var view_rect := cursor.get_viewport_rect()
	var min_x := view_rect.position.x + SMOKER_BAR_SCREEN_MARGIN
	var max_x := maxf(min_x, view_rect.end.x - bar_size.x - SMOKER_BAR_SCREEN_MARGIN)
	var min_y := view_rect.position.y + SMOKER_BAR_SCREEN_MARGIN
	var max_y := maxf(min_y, view_rect.end.y - bar_size.y - SMOKER_BAR_SCREEN_MARGIN)
	var x := cursor_rect.position.x - bar_size.x - SMOKER_BAR_GAP
	if x < min_x:
		x = cursor_rect.end.x + SMOKER_BAR_GAP
	x = clampf(x, min_x, max_x)
	var y := cursor_rect.position.y + cursor_rect.size.y * 0.5 - bar_size.y * 0.5
	y = clampf(y, min_y, max_y)
	bar.global_position = Vector2(x, y)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_is_panning = false

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_try_clear_hive_selection()
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			_is_panning = event.pressed
		elif event.button_index == 4 and camera.zoom < Vector2(2.0, 2.0):
			camera.zoom += Vector2(0.1, 0.1)
			_clamp_camera_to_world()
			_sync_hum_volume_to_zoom()
			
			if camera.zoom >= Vector2(1.4, 1.4):
				Globals.bee_speed  = 0.1
				
		elif event.button_index == 5 and camera.zoom > Vector2(1.0, 1.0):
			camera.zoom -= Vector2(0.1, 0.1)
			Globals.bee_speed  = randf_range(1.2, 2.0)
			_clamp_camera_to_world()
			_sync_hum_volume_to_zoom()
	elif event is InputEventMouseMotion and _is_panning:
		if event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			var world_delta: Vector2 = event.relative / camera.zoom
			camera.position -= world_delta
			_clamp_camera_to_world()
		else:
			_is_panning = false

func _get_world_bounds() -> Rect2:
	var bounds := world_background.get_global_rect()
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		bounds = get_viewport().get_visible_rect()
	return bounds

func _sync_camera_limits(bounds: Rect2) -> void:
	camera.limit_left = int(floor(bounds.position.x))
	camera.limit_top = int(floor(bounds.position.y))
	camera.limit_right = int(ceil(bounds.end.x))
	camera.limit_bottom = int(max(CAMERA_LIMIT_BOTTOM_MIN, ceil(bounds.end.y)))

func _clamp_camera_to_world(apply_pan_limit: bool = true) -> void:
	var bounds := _get_world_bounds()
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		return
	_sync_camera_limits(bounds)
	var half_view: Vector2 = get_viewport().get_visible_rect().size * 0.5 / camera.zoom
	var world_min: Vector2 = bounds.position + half_view
	var world_max: Vector2 = bounds.end - half_view
	if world_min.x > world_max.x:
		var center_x := bounds.get_center().x
		world_min.x = center_x
		world_max.x = center_x
	if world_min.y > world_max.y:
		var center_y := bounds.get_center().y
		world_min.y = center_y
		world_max.y = center_y
	var min_center := world_min
	var max_center := world_max
	if apply_pan_limit:
		var pan_limit := Vector2(PAN_LIMIT_WORLD, PAN_LIMIT_WORLD)
		var pan_min: Vector2 = _pan_origin_center - pan_limit
		var pan_max: Vector2 = _pan_origin_center + pan_limit
		min_center = Vector2(maxf(world_min.x, pan_min.x), maxf(world_min.y, pan_min.y))
		max_center = Vector2(minf(world_max.x, pan_max.x), minf(world_max.y, pan_max.y))
		if min_center.x > max_center.x:
			var fixed_x := clampf(_pan_origin_center.x, world_min.x, world_max.x)
			min_center.x = fixed_x
			max_center.x = fixed_x
		if min_center.y > max_center.y:
			var fixed_y := clampf(_pan_origin_center.y, world_min.y, world_max.y)
			min_center.y = fixed_y
			max_center.y = fixed_y
	var current_center := camera.global_position
	var clamped_center := current_center.clamp(min_center, max_center)
	if not clamped_center.is_equal_approx(current_center):
		camera.position += clamped_center - current_center

func _try_clear_hive_selection() -> void:
	if Globals.selected_hive == null:
		return
	if _is_pointer_over_ui_or_entity():
		return
	Globals.select_hive(null)

func _is_pointer_over_ui_or_entity() -> bool:
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered == null:
		return false
	var node: Node = hovered
	while node != null:
		if node is BaseButton:
			return true
		if node == honey_shop or node == beehive_shop or node == data_int or node == dev_tools_console:
			return true
		node = node.get_parent()
	return false

func _get_hum_target_db() -> float:
	var zoom_x := clampf(camera.zoom.x, HUM_ZOOM_MIN, HUM_ZOOM_MAX)
	var t := inverse_lerp(HUM_ZOOM_MIN, HUM_ZOOM_MAX, zoom_x)
	var target_linear := lerpf(db_to_linear(HUM_MIN_DB), db_to_linear(HUM_MAX_DB), t)
	return linear_to_db(target_linear)

func _sync_hum_volume_to_zoom(animate: bool = true) -> void:
	var bus_idx := AudioServer.get_bus_index("SFX")
	if bus_idx == -1:
		return
	var target_db := _get_hum_target_db()
	if hum_tween and hum_tween.is_running():
		hum_tween.kill()
	if not animate:
		AudioServer.set_bus_volume_db(bus_idx, target_db)
		return
	var current_db := AudioServer.get_bus_volume_db(bus_idx)
	hum_tween = create_tween()
	hum_tween.tween_method(_set_sfx_bus_volume_db, current_db, target_db, HUM_FADE_DURATION)

func _set_sfx_bus_volume_db(value_db: float) -> void:
	var bus_idx := AudioServer.get_bus_index("SFX")
	if bus_idx != -1:
		AudioServer.set_bus_volume_db(bus_idx, value_db)

## Scroll into beehive container
	#if event is InputEventMouseMotion and camera.zoom > Vector2(1.2, 1.2):
		#if event.screen_velocity.x > 0:
	#if Input.is_action_pressed("ui_right") and camera.zoom > Vector2(1.2, 1.2):
			#camera.offset.x += 5.0
			#if camera.offset.x >= 78.0:
				#camera.offset.x = 78.0
	#elif Input.is_action_pressed("ui_left") and camera.zoom > Vector2(1.2, 1.2):
		#if event.velocity.x < 0:
			#camera.offset.x -= 5.0
			#if camera.offset.x <= -104.0:
				#camera.offset.x = -104.0
	#elif camera.zoom <= Vector2(1.2, 1.2):
		#camera.offset.x = 0.0

func honey_update(honey_points: int):
	honey_counter_label.text = str(honey_points)
	
func coins_update(coins: int):
	coins_counter_label.text = str(coins)
	update_upgrade_button()
	update_merge_all_button()
	_update_smoker_ui()
	_update_umbrella_ui()

func bee_update(bee: int):
	bee_counter_label.text = str(bee)
	update_selected_hive_counts()
	update_merge_all_button()

func beehive_update(beehive: int):
	beehive_counter_label.text = str(beehive)
