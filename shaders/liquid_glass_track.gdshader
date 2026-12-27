shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;

// Inner (visible) bar size in local pixels. The node rect must be inner_size + 2 * padding.
uniform vec2 inner_size = vec2(8.0, 48.0);
uniform float padding = 6.0;
uniform float corner_radius = 4.0;

uniform float blur_radius = 2.0;
uniform float glass_alpha : hint_range(0.0, 1.0) = 0.30;
uniform vec4 glass_tint : source_color = vec4(0.86, 0.93, 1.0, 0.26);
uniform float frost : hint_range(0.0, 1.0) = 0.20;
uniform float top_gloss : hint_range(0.0, 1.0) = 0.22;
uniform vec4 gloss_color : source_color = vec4(1.0, 0.97, 0.90, 1.0);
uniform vec4 border_color : source_color = vec4(1.0, 0.96, 0.86, 0.8);
uniform float border_width = 1.0;
uniform vec4 shadow_color : source_color = vec4(0.08, 0.06, 0.04, 0.28);

float rounded_box_sdf(vec2 p, vec2 half_size, float radius) {
	vec2 q = abs(p) - (half_size - vec2(radius));
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
}

vec3 sample_blurred_screen(vec2 uv, float radius, vec2 screen_pixel_size) {
	vec2 px = screen_pixel_size * radius;
	vec3 c = texture(screen_texture, uv).rgb * 0.20;
	c += texture(screen_texture, uv + vec2(px.x, 0.0)).rgb * 0.12;
	c += texture(screen_texture, uv - vec2(px.x, 0.0)).rgb * 0.12;
	c += texture(screen_texture, uv + vec2(0.0, px.y)).rgb * 0.12;
	c += texture(screen_texture, uv - vec2(0.0, px.y)).rgb * 0.12;
	c += texture(screen_texture, uv + vec2(px.x, px.y)).rgb * 0.08;
	c += texture(screen_texture, uv + vec2(-px.x, px.y)).rgb * 0.08;
	c += texture(screen_texture, uv + vec2(px.x, -px.y)).rgb * 0.08;
	c += texture(screen_texture, uv + vec2(-px.x, -px.y)).rgb * 0.08;
	return c;
}

void fragment() {
	vec2 total_size = inner_size + vec2(padding) * 2.0;
	vec2 local = UV * total_size;
	vec2 center = total_size * 0.5;
	vec2 p = local - center;
	float d = rounded_box_sdf(p, inner_size * 0.5, corner_radius);

	float aa = max(fwidth(d), 0.001);
	float inside = 1.0 - smoothstep(-aa, aa, d);
	float shadow_mask = (1.0 - smoothstep(0.0, max(padding, 0.001), d)) * (1.0 - inside);

	// Matte liquid glass: blurred backdrop mixed with a light translucent tint.
	vec3 blurred = sample_blurred_screen(SCREEN_UV, blur_radius, SCREEN_PIXEL_SIZE);
	vec3 glass_rgb = mix(blurred, glass_tint.rgb, glass_tint.a);
	glass_rgb = mix(glass_rgb, vec3(1.0), frost * 0.22);

	vec2 inner_uv = (local - vec2(padding)) / max(inner_size, vec2(1.0));
	float top_band = smoothstep(0.5, 0.0, inner_uv.y);
	glass_rgb += gloss_color.rgb * top_gloss * top_band;

	float border_mask = (1.0 - smoothstep(0.0, border_width + aa, max(-d, 0.0))) * inside;
	glass_rgb = mix(glass_rgb, border_color.rgb, border_mask * border_color.a);
	float glass_a = mix(glass_alpha, max(glass_alpha, border_color.a), border_mask);

	vec4 glass = vec4(glass_rgb, glass_a);
	vec4 shadow = vec4(shadow_color.rgb, shadow_color.a * shadow_mask);
	vec4 result = mix(shadow, glass, inside);
	COLOR = vec4(result.rgb * COLOR.rgb, result.a * COLOR.a);
}
