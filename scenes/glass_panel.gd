@tool
extends PanelContainer

@export_group("Panel Colors")
@export var panel_color: Color = Color("#777866")
@export_range(0.0, 1.0) var panel_alpha: float = 0.62

@export_group("Border")
@export var border_color: Color = Color("#F4E4C2")
@export var border_width: int = 2

@export_group("Corners")
@export var corner_radius: int = 20

@export_group("Shadow")
@export var shadow_color: Color = Color(0.18, 0.15, 0.10, 0.20)
@export var shadow_size: int = 4
@export var shadow_offset: Vector2 = Vector2(0, 2)

@export_group("Content Margins")
@export var margin_left: int = 9
@export var margin_right: int = 9
@export var margin_top: int = 3
@export var margin_bottom: int = 3


func _ready() -> void:
	update_style()


func update_style() -> void:
	var style := StyleBoxFlat.new()

	# Background
	style.bg_color = Color(
		panel_color.r,
		panel_color.g,
		panel_color.b,
		panel_alpha
	)

	# Border
	style.border_color = border_color
	style.set_border_width_all(border_width)

	# Rounded corners
	style.set_corner_radius_all(corner_radius)

	# Shadow
	style.shadow_color = shadow_color
	style.shadow_size = shadow_size
	style.shadow_offset = shadow_offset

	# Content margins
	style.content_margin_left = margin_left
	style.content_margin_right = margin_right
	style.content_margin_top = margin_top
	style.content_margin_bottom = margin_bottom

	# Anti-aliasing
	style.anti_aliasing = true
	style.anti_aliasing_size = 1.0

	add_theme_stylebox_override("panel", style)
