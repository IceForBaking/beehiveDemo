extends Control

const DEV_MONEY_ADD := 100000

@onready var _toggle_button: Button = %DevToolsToggleButton
@onready var _panel: PanelContainer = %DevToolsPanel
@onready var _weather_buttons: Dictionary = {
	Globals.WEATHER_SUNNY: %WeatherSunnyButton,
	Globals.WEATHER_CLOUDY: %WeatherCloudyButton,
	Globals.WEATHER_RAIN: %WeatherRainButton,
	Globals.WEATHER_STORM: %WeatherStormButton,
}
@onready var _next_day_button: Button = %NextDayButton
@onready var _add_money_button: Button = %DevAddMoneyButton
@onready var _debug_mode_toggle: CheckButton = %DebugModeToggle
@onready var _rain_amount_slider: HSlider = %RainAmountSlider
@onready var _rain_amount_value: Label = %RainAmountValue
@onready var _blue_amount_slider: HSlider = %BlueAmountSlider
@onready var _blue_amount_value: Label = %BlueAmountValue
@onready var _bounce_slider: HSlider = %BounceSlider
@onready var _bounce_value: Label = %BounceValue
@onready var _rain_glass_reset_button: Button = %RainGlassResetButton
@onready var _reset_initial_button: Button = %ResetInitialButton
@onready var _blur_samples_slider: HSlider = %BlurSamplesSlider
@onready var _blur_samples_value: Label = %BlurSamplesValue
@onready var _blur_lod_slider: HSlider = %BlurLodSlider
@onready var _blur_lod_value: Label = %BlurLodValue
@onready var _blur_tint_r_slider: HSlider = %BlurTintRSlider
@onready var _blur_tint_r_value: Label = %BlurTintRValue
@onready var _blur_tint_g_slider: HSlider = %BlurTintGSlider
@onready var _blur_tint_g_value: Label = %BlurTintGValue
@onready var _blur_tint_b_slider: HSlider = %BlurTintBSlider
@onready var _blur_tint_b_value: Label = %BlurTintBValue
@onready var _blur_tint_a_slider: HSlider = %BlurTintASlider
@onready var _blur_tint_a_value: Label = %BlurTintAValue

@onready var _blur_material: ShaderMaterial = _get_blur_material()

var _syncing := false
var _initial_rain_amount := 0.17
var _initial_blue_amount := 0.6
var _initial_blur_samples := 20.0
var _initial_blur_lod := 2.0
var _initial_blur_tint := Color(0.0, 0.0, 0.0, 0.0)

func _ready() -> void:
	_toggle_button.pressed.connect(_on_toggle_pressed)
	for weather_key in _weather_buttons:
		(_weather_buttons[weather_key] as Button).pressed.connect(_on_weather_button_pressed.bind(str(weather_key)))
	_next_day_button.pressed.connect(_on_next_day_pressed)
	_add_money_button.pressed.connect(_on_add_money_pressed)
	_debug_mode_toggle.toggled.connect(_on_debug_mode_toggled)
	_rain_amount_slider.value_changed.connect(_on_rain_amount_changed)
	_blue_amount_slider.value_changed.connect(_on_blue_amount_changed)
	_bounce_slider.value_changed.connect(_on_bounce_changed)
	_rain_glass_reset_button.pressed.connect(_on_rain_glass_reset_pressed)
	_reset_initial_button.pressed.connect(_on_reset_initial_pressed)
	_blur_samples_slider.value_changed.connect(_on_blur_slider_changed)
	_blur_lod_slider.value_changed.connect(_on_blur_slider_changed)
	_blur_tint_r_slider.value_changed.connect(_on_blur_slider_changed)
	_blur_tint_g_slider.value_changed.connect(_on_blur_slider_changed)
	_blur_tint_b_slider.value_changed.connect(_on_blur_slider_changed)
	_blur_tint_a_slider.value_changed.connect(_on_blur_slider_changed)
	EventBus.weather_changed.connect(_on_weather_changed)
	EventBus.rain_glass_defaults_changed.connect(_on_rain_glass_defaults_changed)
	_panel.visible = false
	_debug_mode_toggle.set_pressed_no_signal(false)
	_update_toggle_text()
	_sync_weather_buttons()
	_update_rain_labels()
	_on_bounce_changed(_bounce_slider.value)
	_sync_blur_from_material()
	_capture_initial_values()

func _capture_initial_values() -> void:
	_initial_rain_amount = _rain_amount_slider.value
	_initial_blue_amount = _blue_amount_slider.value
	_initial_blur_samples = _blur_samples_slider.value
	_initial_blur_lod = _blur_lod_slider.value
	_initial_blur_tint = Color(
		_blur_tint_r_slider.value,
		_blur_tint_g_slider.value,
		_blur_tint_b_slider.value,
		_blur_tint_a_slider.value
	)

func _get_blur_material() -> ShaderMaterial:
	var blur_rect := get_node_or_null("../ColorRect") as ColorRect
	if blur_rect == null:
		return null
	return blur_rect.material as ShaderMaterial

func _get_world() -> Node:
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("set_rain_glass_parameter"):
		return scene
	if owner != null and owner.has_method("set_rain_glass_parameter"):
		return owner
	return null

func _on_toggle_pressed() -> void:
	_panel.visible = not _panel.visible
	_update_toggle_text()

func _update_toggle_text() -> void:
	_toggle_button.text = "⚙ Dev ▾" if _panel.visible else "⚙ Dev ▸"

func _on_weather_button_pressed(weather_key: String) -> void:
	Globals.set_weather_today_debug(weather_key)
	_sync_weather_buttons()

func _on_next_day_pressed() -> void:
	Globals.debug_advance_day()
	_sync_weather_buttons()

func _on_add_money_pressed() -> void:
	Globals.coins_update(DEV_MONEY_ADD)

func _on_debug_mode_toggled(enabled: bool) -> void:
	var world := _get_world()
	if world != null and world.has_method("set_debug_mode"):
		world.set_debug_mode(enabled)

func _on_weather_changed(_weather_type: String) -> void:
	_sync_weather_buttons()

func _sync_weather_buttons() -> void:
	for weather_key in _weather_buttons:
		var button := _weather_buttons[weather_key] as Button
		if button != null:
			button.button_pressed = (str(weather_key) == Globals.weather_today)

func _on_rain_amount_changed(value: float) -> void:
	_rain_amount_value.text = "%.2f" % value
	if _syncing:
		return
	_set_world_rain_glass_parameter("rain_amount", value)

func _on_blue_amount_changed(value: float) -> void:
	_blue_amount_value.text = "%.2f" % value
	if _syncing:
		return
	_set_world_rain_glass_parameter("blue_amount", value)

func _on_bounce_changed(value: float) -> void:
	if _bounce_value != null:
		_bounce_value.text = "%.2f" % value
	if _syncing:
		return
	var world := _get_world()
	if world != null and world.has_method("set_rain_bounce"):
		world.set_rain_bounce(value)

func _set_world_rain_glass_parameter(param: String, value: float) -> void:
	var world := _get_world()
	if world != null and world.has_method("set_rain_glass_parameter"):
		world.set_rain_glass_parameter(param, value)

func _on_rain_glass_reset_pressed() -> void:
	var world := _get_world()
	if world != null and world.has_method("reset_rain_glass_overrides"):
		world.reset_rain_glass_overrides()

func _on_reset_initial_pressed() -> void:
	_syncing = true
	_rain_amount_slider.set_value_no_signal(_initial_rain_amount)
	_blue_amount_slider.set_value_no_signal(_initial_blue_amount)
	_blur_samples_slider.set_value_no_signal(_initial_blur_samples)
	_blur_lod_slider.set_value_no_signal(_initial_blur_lod)
	_blur_tint_r_slider.set_value_no_signal(_initial_blur_tint.r)
	_blur_tint_g_slider.set_value_no_signal(_initial_blur_tint.g)
	_blur_tint_b_slider.set_value_no_signal(_initial_blur_tint.b)
	_blur_tint_a_slider.set_value_no_signal(_initial_blur_tint.a)
	_syncing = false
	_update_rain_labels()
	_set_world_rain_glass_parameter("rain_amount", _initial_rain_amount)
	_set_world_rain_glass_parameter("blue_amount", _initial_blue_amount)
	_apply_blur_params()

func _on_rain_glass_defaults_changed(rain_amount: float, blue_amount: float) -> void:
	_syncing = true
	_rain_amount_slider.set_value_no_signal(rain_amount)
	_blue_amount_slider.set_value_no_signal(blue_amount)
	_syncing = false
	_update_rain_labels()

func _update_rain_labels() -> void:
	_rain_amount_value.text = "%.2f" % _rain_amount_slider.value
	_blue_amount_value.text = "%.2f" % _blue_amount_slider.value

func _on_blur_slider_changed(_value: float) -> void:
	if _syncing:
		return
	_apply_blur_params()

func _sync_blur_from_material() -> void:
	if _blur_material == null:
		_update_blur_labels()
		return
	_syncing = true
	var samples_value = _blur_material.get_shader_parameter("samples")
	if samples_value != null:
		_blur_samples_slider.set_value_no_signal(float(samples_value))
	var lod_value = _blur_material.get_shader_parameter("lod")
	if lod_value != null:
		_blur_lod_slider.set_value_no_signal(float(lod_value))
	var tint_value = _blur_material.get_shader_parameter("tint_color")
	if tint_value is Color:
		var tint_color: Color = tint_value
		_blur_tint_r_slider.set_value_no_signal(tint_color.r)
		_blur_tint_g_slider.set_value_no_signal(tint_color.g)
		_blur_tint_b_slider.set_value_no_signal(tint_color.b)
		_blur_tint_a_slider.set_value_no_signal(tint_color.a)
	_syncing = false
	_update_blur_labels()

func _apply_blur_params() -> void:
	_update_blur_labels()
	var world := _get_world()
	if world == null or not world.has_method("set_blur_parameters"):
		return
	var tint_color := Color(
		_blur_tint_r_slider.value,
		_blur_tint_g_slider.value,
		_blur_tint_b_slider.value,
		_blur_tint_a_slider.value
	)
	world.set_blur_parameters(
		int(round(_blur_samples_slider.value)),
		int(round(_blur_lod_slider.value)),
		tint_color
	)

func _update_blur_labels() -> void:
	_blur_samples_value.text = str(int(round(_blur_samples_slider.value)))
	_blur_lod_value.text = str(int(round(_blur_lod_slider.value)))
	_blur_tint_r_value.text = "%.2f" % _blur_tint_r_slider.value
	_blur_tint_g_value.text = "%.2f" % _blur_tint_g_slider.value
	_blur_tint_b_value.text = "%.2f" % _blur_tint_b_slider.value
	_blur_tint_a_value.text = "%.2f" % _blur_tint_a_slider.value
