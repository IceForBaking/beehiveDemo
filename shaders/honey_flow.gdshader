shader_type canvas_item;
render_mode unshaded;

// Translucent liquid-honey fill. The rounded alpha mask and modulate come from
// honey_fill.png (StyleBoxTexture), while this shader builds a readable amber
// gradient with a light static refraction, soft gloss and a warm edge contour.
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;

uniform float vertical : hint_range(0.0, 1.0) = 1.0;
uniform float fill_alpha_top : hint_range(0.0, 1.0) = 0.90;
uniform float fill_alpha_bottom : hint_range(0.0, 1.0) = 0.85;
uniform vec4 top_color : source_color = vec4(1.0, 0.88, 0.50, 1.0);
uniform vec4 mid_color : source_color = vec4(0.98, 0.68, 0.18, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.78, 0.42, 0.08, 1.0);
uniform float tint_amount : hint_range(0.0, 1.0) = 0.75;
uniform float refraction_strength : hint_range(0.0, 0.02) = 0.0015;
uniform vec4 gloss_color : source_color = vec4(1.0, 0.96, 0.82, 1.0);
uniform float gloss_strength : hint_range(0.0, 1.0) = 0.28;
uniform float gloss_center : hint_range(0.0, 1.0) = 0.17;
uniform float gloss_width : hint_range(0.01, 0.5) = 0.06;
uniform float glow_strength : hint_range(0.0, 0.5) = 0.05;
uniform vec4 contour_color : source_color = vec4(1.0, 0.95, 0.78, 1.0);
uniform float contour_strength : hint_range(0.0, 1.0) = 0.40;
uniform float contour_width_x : hint_range(0.0, 0.5) = 0.12;
uniform float contour_width_y : hint_range(0.0, 0.5) = 0.015;

void fragment() {
	// COLOR already contains texture * modulate; recover the modulate tint so
	// the existing StressIndicator color cues still apply to the honey.
	vec4 tex = texture(TEXTURE, UV);
	vec3 mod_rgb = clamp(COLOR.rgb / max(tex.rgb, vec3(0.02)), vec3(0.0), vec3(1.5));

	// Nine-patch margins are 4 px of a 16 px texture. For tall vertical bars,
	// remap the stretched center so the gradient spans the whole column.
	float t = UV.y;
	if (vertical > 0.5) {
		float remapped = clamp((UV.y - 0.25) / 0.5, 0.0, 1.0);
		t = mix(UV.y, remapped, 0.85);
	}
	t = clamp(t, 0.0, 1.0);

	vec3 honey = mix(top_color.rgb, mid_color.rgb, smoothstep(0.0, 0.55, t));
	honey = mix(honey, bottom_color.rgb, smoothstep(0.55, 1.0, t));

	// Static lens-like refraction: gently bend the backdrop near the glass edges.
	vec2 centered = UV - vec2(0.5);
	vec2 warp = vec2(0.0);
	if (vertical > 0.5) {
		warp = vec2(centered.x * 0.65, (t - 0.5) * 0.35);
	} else {
		warp = vec2(centered.x * 0.25, (t - 0.5) * 0.80);
	}
	vec3 refracted = texture(screen_texture, SCREEN_UV + warp * refraction_strength).rgb;

	// Semi-transparent amber: the refracted backdrop shows through the honey.
	vec3 liquid = mix(refracted, honey, tint_amount);

	// Soft static specular band + faint broad glow.
	float narrow = exp(-pow((t - gloss_center) / max(gloss_width, 0.001), 2.0));
	float broad = exp(-pow((t - 0.42) / 0.24, 2.0));
	float sheen = clamp(narrow * gloss_strength + broad * glow_strength, 0.0, 0.55);
	liquid = mix(liquid, gloss_color.rgb, sheen);

	// Warm inner contour along the fill edges so the honey reads inside the glass.
	float edge_x = min(UV.x, 1.0 - UV.x);
	float edge_y = min(UV.y, 1.0 - UV.y);
	float contour_x = 1.0 - smoothstep(0.0, max(contour_width_x, 0.001), edge_x);
	float contour_y = 1.0 - smoothstep(0.0, max(contour_width_y, 0.001), edge_y);
	float contour = max(contour_x, contour_y);
	liquid = mix(liquid, contour_color.rgb, contour * contour_strength);

	float alpha = mix(fill_alpha_top, fill_alpha_bottom, smoothstep(0.0, 1.0, t));
	COLOR.rgb = liquid * mod_rgb;
	COLOR.a *= alpha;
}
