shader_type canvas_item;

uniform float day_time : hint_range(0.0, 1.0) = 0.05;
uniform float night_start : hint_range(0.0, 1.0) = 0.55;
uniform float dawn_start : hint_range(0.0, 1.0) = 0.95;
uniform vec2 rect_size = vec2(56.0, 56.0);
uniform float overall_alpha : hint_range(0.0, 1.0) = 0.92;
uniform vec4 border_color : source_color = vec4(0.90, 0.92, 0.95, 0.42);
uniform vec4 progress_color : source_color = vec4(0.95, 0.93, 0.86, 0.95);

vec3 sky_top_color(float t) {
	vec3 c = vec3(0.98, 0.72, 0.55);
	c = mix(c, vec3(0.55, 0.78, 0.92), smoothstep(0.0, 0.16, t));
	c = mix(c, vec3(0.42, 0.70, 0.93), smoothstep(0.16, 0.30, t));
	c = mix(c, vec3(0.82, 0.68, 0.60), smoothstep(0.30, 0.44, t));
	c = mix(c, vec3(0.52, 0.36, 0.62), smoothstep(0.44, 0.55, t));
	c = mix(c, vec3(0.10, 0.12, 0.30), smoothstep(0.55, 0.64, t));
	c = mix(c, vec3(0.06, 0.08, 0.22), smoothstep(0.64, 0.80, t));
	c = mix(c, vec3(0.24, 0.24, 0.46), smoothstep(0.86, 0.94, t));
	c = mix(c, vec3(0.98, 0.72, 0.55), smoothstep(0.94, 1.0, t));
	return c;
}

vec3 sky_bottom_color(float t) {
	vec3 c = vec3(1.0, 0.85, 0.62);
	c = mix(c, vec3(0.86, 0.93, 0.95), smoothstep(0.0, 0.16, t));
	c = mix(c, vec3(0.78, 0.90, 0.96), smoothstep(0.16, 0.30, t));
	c = mix(c, vec3(1.0, 0.84, 0.58), smoothstep(0.30, 0.44, t));
	c = mix(c, vec3(1.0, 0.58, 0.35), smoothstep(0.44, 0.55, t));
	c = mix(c, vec3(0.20, 0.22, 0.42), smoothstep(0.55, 0.64, t));
	c = mix(c, vec3(0.14, 0.17, 0.34), smoothstep(0.64, 0.80, t));
	c = mix(c, vec3(0.60, 0.46, 0.56), smoothstep(0.86, 0.94, t));
	c = mix(c, vec3(1.0, 0.85, 0.62), smoothstep(0.94, 1.0, t));
	return c;
}

void fragment() {
	vec2 px = UV * rect_size;
	float max_radius = min(rect_size.x, rect_size.y) * 0.5;
	vec2 center = rect_size * 0.5;
	float badge_radius = max_radius * 0.86;
	vec2 q = (px - center) / badge_radius;
	float r = length(q);
	float aa = 1.5 / badge_radius;
	float inside = 1.0 - smoothstep(1.0 - aa, 1.0, r);
	float max_r = 1.0 / 0.86;
	float shadow = (1.0 - smoothstep(1.0, max_r, r)) * 0.38;
	if (inside <= 0.001 && shadow <= 0.001) {
		COLOR = vec4(0.0);
	} else {
		float t = clamp(day_time, 0.0, 1.0);
		float night_amt = smoothstep(night_start - 0.02, night_start + 0.05, t)
			* (1.0 - smoothstep(dawn_start - 0.04, dawn_start + 0.03, t));

		float inner_r = 0.80;
		float inside_circle = 1.0 - smoothstep(inner_r - aa, inner_r + aa, r);

		float sky_t = clamp((q.y / inner_r) * 0.5 + 0.5, 0.0, 1.0);
		vec3 col = mix(sky_top_color(t), sky_bottom_color(t), sky_t);

		// Soft glass gloss at the top
		float gloss = smoothstep(0.15, -0.75, q.y) * (1.0 - smoothstep(0.20, 0.85, r));
		col += vec3(1.0, 0.97, 0.92) * gloss * 0.10;

		// Mini landscape (simple field / grass strip)
		float horizon_y = 0.24 + 0.03 * sin(q.x * 3.2 + 0.5);
		float ground = smoothstep(horizon_y - 0.012, horizon_y + 0.012, q.y);
		float hill_y = 0.42 + 0.025 * sin(q.x * 5.0 + 1.7);
		float near_field = smoothstep(hill_y - 0.012, hill_y + 0.012, q.y);
		vec3 grass_far = mix(vec3(0.52, 0.74, 0.34), vec3(0.10, 0.16, 0.24), night_amt);
		vec3 grass_near = mix(vec3(0.32, 0.58, 0.26), vec3(0.06, 0.10, 0.18), night_amt);
		vec3 ground_col = mix(grass_far, grass_near, near_field);
		col = mix(col, ground_col, ground * inside_circle);

		// A few tiny flowers on the near field
		vec2 flower_cells = floor(q * 9.0);
		vec2 flower_local = fract(q * 9.0) - vec2(0.5);
		float flower_hash = fract(sin(dot(flower_cells, vec2(12.9898, 78.233))) * 43758.5453);
		float flower_mask = step(0.80, flower_hash) * (1.0 - smoothstep(0.11, 0.16, length(flower_local)));
		vec3 flower_col = mix(vec3(1.0, 0.95, 0.72), vec3(0.16, 0.20, 0.32), night_amt);
		col = mix(col, flower_col, flower_mask * near_field * ground * inside_circle);

		// Sun (simple disc, no rays)
		float day_len = 1.0 - dawn_start + night_start;
		float sun_p = 0.0;
		float sun_vis = 0.0;
		if (t >= dawn_start) {
			sun_p = clamp((t - dawn_start) / max(day_len, 0.001), 0.0, 1.0);
			sun_vis = 1.0;
		} else if (t <= night_start) {
			sun_p = clamp((t + (1.0 - dawn_start)) / max(day_len, 0.001), 0.0, 1.0);
			sun_vis = 1.0;
		}
		if (sun_vis > 0.5) {
			float sun_alt = sin(sun_p * 3.14159265);
			vec2 sun_pos = vec2(mix(-0.34, 0.34, sun_p), mix(0.16, -0.24, sun_alt));
			float sd = length(q - sun_pos);
			float sun_col_mask = inside_circle * smoothstep(horizon_y + 0.04, horizon_y - 0.02, q.y);
			float sun_disc = 1.0 - smoothstep(0.17 - aa, 0.17 + aa, sd);
			vec3 sun_col = mix(vec3(1.0, 0.62, 0.34), vec3(1.0, 0.90, 0.56), sun_alt);
			col = mix(col, sun_col, sun_disc * sun_col_mask);
		}

		// Moon
		if (t >= night_start) {
			float moon_p = clamp((t - night_start) / max(1.0 - night_start, 0.001), 0.0, 1.0);
			float moon_alt = sin(moon_p * 3.14159265);
			float moon_alpha = 1.0 - smoothstep(dawn_start - 0.03, dawn_start + 0.05, t);
			vec2 moon_pos = vec2(mix(-0.32, 0.34, moon_p), mix(0.20, -0.20, moon_alt));
			vec2 mq = q - moon_pos;
			float md = length(mq);
			float moon_disc = 1.0 - smoothstep(0.21 - aa, 0.21 + aa, md);
			float moon_cut = 1.0 - smoothstep(0.17 - aa, 0.17 + aa, length(mq - vec2(0.10, -0.07)));
			float crescent = clamp(moon_disc - moon_cut, 0.0, 1.0) * moon_alpha;
			float moon_mask = inside_circle * smoothstep(horizon_y + 0.04, horizon_y - 0.02, q.y);
			col = mix(col, vec3(0.93, 0.94, 1.0), crescent * moon_mask);
		}

		// Ring background (progress zone)
		col = mix(col, vec3(0.14, 0.14, 0.16), smoothstep(inner_r - aa, inner_r + aa, r));

		// Neutral glass-like border ring
		float border_mask = smoothstep(inner_r - aa, inner_r + aa, r) * (1.0 - smoothstep(0.88 - aa, 0.88 + aa, r));
		col = mix(col, border_color.rgb, border_mask * border_color.a);

		// Progress arc
		float a = atan(q.x, -q.y) / 6.2831853;
		if (a < 0.0) {
			a += 1.0;
		}
		float prog = t;
		float in_arc = smoothstep(0.90 - aa, 0.90 + aa, r) * (1.0 - smoothstep(0.965 - aa, 0.965 + aa, r));
		float filled = 1.0 - smoothstep(prog - 0.004, prog + 0.004, a);
		col = mix(col, progress_color.rgb, in_arc * filled * progress_color.a);

		// Subtle outer glass rim
		float rim = smoothstep(0.975 - aa, 0.975 + aa, r) * (1.0 - smoothstep(1.0 - aa, 1.0, r));
		col = mix(col, vec3(0.90, 0.92, 0.95), rim * 0.35);

		vec3 final_col = mix(vec3(0.04, 0.04, 0.05), col, inside);
		COLOR = vec4(final_col, max(inside, shadow) * overall_alpha);
	}
}
