@tool
extends Button

# ==========================================
# GLASS BUTTON - Godot 4.x
# ==========================================

@export_group("Glass Colors")
@export var base_color: Color = Color("#EBA23B")
@export var hover_color: Color = Color("#FFC15C")
@export var pressed_color: Color = Color("#C98227")
@export var disabled_color: Color = Color("#929292")


@export_group("Transparency")
@export_range(0.0, 1.0) var normal_alpha: float = 0.28
@export_range(0.0, 1.0) var hover_alpha: float = 0.32
@export_range(0.0, 1.0) var pressed_alpha: float = 0.35
@export_range(0.0, 1.0) var disabled_alpha: float = 0.25


@export_group("Border Settings")
@export var border_size: int = 2
@export_range(0.0, 1.0) var normal_border_alpha: float = 0.65
@export_range(0.0, 1.0) var hover_border_alpha: float = 0.75
@export_range(0.0, 1.0) var pressed_border_alpha: float = 0.55
@export_range(0.0, 1.0) var disabled_border_alpha: float = 0.45


@export_group("Shadow Settings")
@export var normal_shadow_size: int = 8
@export var hover_shadow_size: int = 10
@export var pressed_shadow_size: int = 2
@export var normal_shadow_offset: int = 4
@export var hover_shadow_offset: int = 5
@export var pressed_shadow_offset: int = 1
@export var shadow_color: Color = Color(0, 0, 0, 0.18)


@export_group("Appearance")
@export var corner_radius: int = 20
@export var content_padding: int = 18


@export_group("Animation")
@export var hover_scale: float = 1.035
@export var pressed_scale: float = 0.97
@export var animation_time: float = 0.15


@export_group("Honey Shine")
@export var shine_enabled: bool = true
@export var shine_duration: float = 0.65
@export_range(0.0, 1.0) var shine_alpha: float = 0.13
@export_range(0.01, 0.5) var shine_width: float = 0.12


var tween: Tween
var shine_tween: Tween

var shine_overlay: ColorRect
var shine_material: ShaderMaterial

var is_hovered: bool = false
var is_holding: bool = false
var was_disabled: bool = false


func _ready():
	custom_minimum_size = Vector2(240, 0)

	add_theme_font_size_override("font_size", 23)
	add_theme_color_override("font_color", Color.WHITE)

	add_theme_color_override(
		"font_disabled_color",
		Color(1, 1, 1, 0.55)
	)

	_create_styles()
	_create_shine()

	mouse_entered.connect(_on_hover)
	mouse_exited.connect(_on_exit)

	button_down.connect(_on_button_down)
	button_up.connect(_on_button_up)

	resized.connect(_update_pivot)

	_update_pivot()

	set_process(true)


# ==========================================
# STYLE GENERATION
# ==========================================

func _make_style(
	color: Color,
	alpha: float,
	border_alpha: float,
	shadow_size: int,
	shadow_offset: int
) -> StyleBoxFlat:

	var style = StyleBoxFlat.new()

	var bg = color
	bg.a = alpha

	style.bg_color = bg

	style.corner_radius_top_left = corner_radius
	style.corner_radius_top_right = corner_radius
	style.corner_radius_bottom_left = corner_radius
	style.corner_radius_bottom_right = corner_radius

	style.border_width_left = border_size
	style.border_width_right = border_size
	style.border_width_top = border_size
	style.border_width_bottom = border_size

	style.border_color = Color(1, 1, 1, border_alpha)

	style.shadow_color = shadow_color
	style.shadow_size = shadow_size
	style.shadow_offset = Vector2(0, shadow_offset)

	style.content_margin_left = content_padding
	style.content_margin_right = content_padding
	style.content_margin_top = 12
	style.content_margin_bottom = 12

	return style


func _create_styles():

	if not has_theme_stylebox_override("normal"):
		add_theme_stylebox_override(
			"normal",
			_make_style(
				base_color,
				normal_alpha,
				normal_border_alpha,
				normal_shadow_size,
				normal_shadow_offset
			)
		)

	if not has_theme_stylebox_override("hover"):
		add_theme_stylebox_override(
			"hover",
			_make_style(
				hover_color,
				hover_alpha,
				hover_border_alpha,
				hover_shadow_size,
				hover_shadow_offset
			)
		)

	if not has_theme_stylebox_override("pressed"):
		add_theme_stylebox_override(
			"pressed",
			_make_style(
				pressed_color,
				pressed_alpha,
				pressed_border_alpha,
				pressed_shadow_size,
				pressed_shadow_offset
			)
		)

	if not has_theme_stylebox_override("disabled"):
		add_theme_stylebox_override(
			"disabled",
			_make_style(
				disabled_color,
				disabled_alpha,
				disabled_border_alpha,
				0,
				0
			)
		)

	if not has_theme_stylebox_override("focus"):
		add_theme_stylebox_override(
			"focus",
			StyleBoxEmpty.new()
		)


# ==========================================
# HONEY SHINE
# ==========================================

func _create_shine():

	if not shine_enabled:
		return

	shine_overlay = ColorRect.new()

	shine_overlay.name = "HoneyShine"
	shine_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shine_overlay.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	shine_overlay.z_index = 1

	var shader = Shader.new()

	shader.code = """
    shader_type canvas_item;

    uniform float shine_progress = -0.4;
    uniform float shine_width = 0.12;
    uniform float shine_alpha = 0.13;

    void fragment() {

        vec2 uv = UV;

        float diagonal = uv.x - uv.y * 0.35;

        float band = 1.0 - smoothstep(
            shine_width * 0.25,
            shine_width,
            abs(diagonal - shine_progress)
        );

        float vertical_fade =
            smoothstep(0.0, 0.12, uv.y) *
            (1.0 - smoothstep(0.55, 0.95, uv.y));

        float edge_fade =
            smoothstep(0.0, 0.035, uv.x) *
            (1.0 - smoothstep(0.965, 1.0, uv.x));

        float alpha = band *
                      vertical_fade *
                      edge_fade *
                      shine_alpha;

        COLOR = vec4(1.0, 1.0, 1.0, alpha);
    }
	"""

	shine_material = ShaderMaterial.new()
	shine_material.shader = shader

	shine_material.set_shader_parameter(
		"shine_width",
		shine_width
	)

	shine_material.set_shader_parameter(
		"shine_alpha",
		shine_alpha
	)

	shine_overlay.material = shine_material

	add_child(shine_overlay)


func _play_shine():

	if not shine_enabled or shine_material == null:
		return

	if shine_tween and shine_tween.is_running():
		shine_tween.kill()

	shine_material.set_shader_parameter(
		"shine_progress",
		-0.4
	)

	shine_tween = create_tween()

	shine_tween.set_trans(Tween.TRANS_SINE)
	shine_tween.set_ease(Tween.EASE_IN_OUT)

	shine_tween.tween_method(
		_set_shine_progress,
		-0.4,
		1.4,
		shine_duration
	)


func _set_shine_progress(value: float):

	if shine_material:
		shine_material.set_shader_parameter(
			"shine_progress",
			value
		)


# ==========================================
# SCALE ANIMATION
# ==========================================

func _update_pivot():

	pivot_offset = size / 2.0


func _animate(target_scale: float):

	if tween and tween.is_running():
		tween.kill()

	tween = create_tween()

	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)

	tween.tween_property(
		self,
		"scale",
		Vector2.ONE * target_scale,
		animation_time
	)


# ==========================================
# INTERACTION STATES
# ==========================================

func _on_hover():

	is_hovered = true

	if Engine.is_editor_hint():
		return

	if disabled or is_holding:
		return

	EventBus.hover_sound_requested.emit()
	_animate(hover_scale)
	_play_shine()


func _on_exit():

	is_hovered = false

	if disabled or is_holding:
		return

	_animate(1.0)


func _on_button_down():

	is_holding = true

	if not disabled:
		_animate(pressed_scale)


func _on_button_up():

	is_holding = false

	if disabled:
		return

	if is_hovered:
		_animate(hover_scale)
		_play_shine()
	else:
		_animate(1.0)


# ==========================================
# DISABLED STATE
# ==========================================

func _process(_delta):

	if disabled and not was_disabled:

		_animate(1.0)
		is_holding = false

		if shine_tween and shine_tween.is_running():
			shine_tween.kill()

	was_disabled = disabled
