extends Control

const WEEKDAYS: Array[String] = [
	"Понедельник",
	"Вторник",
	"Среда",
	"Четверг",
	"Пятница",
	"Суббота",
	"Воскресенье",
]

@onready var compact_button: Button = $CompactButton
@onready var compact_icon: ColorRect = $CompactButton/CompactIcon
@onready var weather_mini_icon: TextureRect = $CompactButton/WeatherMiniIcon
@onready var weather_mini_symbol: Label = $CompactButton/WeatherMiniSymbol
@onready var info_panel: PanelContainer = $InfoPanel
@onready var info_label: Label = $InfoPanel/InfoVBox/InfoLabel
@onready var weather_icon: TextureRect = $InfoPanel/InfoVBox/WeatherRow/WeatherIcon
@onready var weather_symbol: Label = $InfoPanel/InfoVBox/WeatherRow/WeatherSymbol
@onready var weather_name_label: Label = $InfoPanel/InfoVBox/WeatherRow/WeatherNameLabel
@onready var weather_effect_label: Label = $InfoPanel/InfoVBox/WeatherEffectLabel

var _is_info_visible := false
var _icon_material: ShaderMaterial
var _last_day_count: int = -1
var _last_weather_tomorrow: String = ""
var _texture_cache: Dictionary = {}

func _ready() -> void:
	_icon_material = compact_icon.material as ShaderMaterial
	_apply_thresholds(_icon_material)
	compact_button.pressed.connect(_on_compact_pressed)
	compact_icon.resized.connect(_update_layout_sizes)
	compact_button.resized.connect(_update_layout_sizes)
	EventBus.weather_changed.connect(_on_weather_changed)
	_update_layout_sizes()
	info_panel.visible = false
	compact_button.visible = true
	compact_button.modulate.a = 1.0
	compact_button.scale = Vector2.ONE
	_apply_time_of_day()
	_update_time_display()

func _process(_delta: float) -> void:
	_apply_time_of_day()
	if Globals == null:
		return
	if Globals.day_count != _last_day_count or Globals.weather_tomorrow != _last_weather_tomorrow:
		_update_time_display()

func _on_weather_changed(_weather_type: String) -> void:
	_update_time_display()

func _apply_time_of_day() -> void:
	if Globals == null:
		return
	if _icon_material != null:
		_icon_material.set_shader_parameter("day_time", Globals.day_time)

func _apply_thresholds(material: ShaderMaterial) -> void:
	if material == null:
		return
	material.set_shader_parameter("night_start", Globals.NIGHT_START)
	material.set_shader_parameter("dawn_start", Globals.DAWN_START)

func _update_layout_sizes() -> void:
	if _icon_material != null:
		_icon_material.set_shader_parameter("rect_size", compact_icon.size)
	compact_button.pivot_offset = compact_button.size * 0.5

func _on_compact_pressed() -> void:
	_is_info_visible = not _is_info_visible
	info_panel.visible = _is_info_visible
	if _is_info_visible:
		_update_time_display()

func _update_time_display() -> void:
	if info_label == null or Globals == null:
		return
	_last_day_count = Globals.day_count
	_last_weather_tomorrow = Globals.weather_tomorrow
	var weekday := WEEKDAYS[posmod(Globals.day_count, 7)]
	info_label.text = weekday
	var forecast := Globals.weather_tomorrow
	_apply_weather_icon(forecast, weather_icon, weather_symbol)
	_apply_weather_icon(forecast, weather_mini_icon, weather_mini_symbol)
	if forecast.is_empty():
		weather_name_label.text = "Завтра: —"
		weather_effect_label.text = ""
	else:
		weather_name_label.text = "Завтра: %s" % Globals.get_weather_display_name(forecast)
		weather_effect_label.text = Globals.get_weather_short_effect(forecast)

func _apply_weather_icon(weather_type: String, icon_rect: TextureRect, symbol_label: Label) -> void:
	if icon_rect == null or symbol_label == null:
		return
	if weather_type.is_empty():
		icon_rect.visible = false
		symbol_label.visible = false
		return
	var texture := _get_weather_texture(weather_type)
	if texture != null:
		icon_rect.texture = texture
		icon_rect.visible = true
		symbol_label.visible = false
	else:
		icon_rect.visible = false
		symbol_label.text = Globals.get_weather_symbol(weather_type)
		symbol_label.visible = true

func _get_weather_texture(weather_type: String) -> Texture2D:
	if _texture_cache.has(weather_type):
		return _texture_cache[weather_type]
	var path := Globals.get_weather_icon_path(weather_type)
	var texture: Texture2D = null
	if not path.is_empty() and ResourceLoader.exists(path):
		texture = load(path) as Texture2D
	_texture_cache[weather_type] = texture
	return texture
