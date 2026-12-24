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
@onready var info_panel: PanelContainer = $InfoPanel
@onready var info_label: Label = $InfoPanel/InfoLabel

var _is_info_visible := false
var _icon_material: ShaderMaterial
var _last_day_count: int = -1
var _last_weather: String = ""

func _ready() -> void:
	_icon_material = compact_icon.material as ShaderMaterial
	_apply_thresholds(_icon_material)
	compact_button.pressed.connect(_on_compact_pressed)
	compact_icon.resized.connect(_update_layout_sizes)
	compact_button.resized.connect(_update_layout_sizes)
	_update_layout_sizes()
	info_panel.visible = false
	compact_button.visible = true
	compact_button.modulate.a = 1.0
	compact_button.scale = Vector2.ONE
	_apply_time_of_day()
	_update_time_display()

func _process(_delta: float) -> void:
	_apply_time_of_day()
	if Globals != null and (Globals.day_count != _last_day_count or Globals.weather_forecast != _last_weather):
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
	_last_weather = Globals.weather_forecast
	var weekday := WEEKDAYS[posmod(Globals.day_count, 7)]
	var forecast := Globals.weather_forecast if not Globals.weather_forecast.is_empty() else "—"
	info_label.text = "%s\nЗавтра: %s" % [weekday, forecast]
