shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

uniform float progress_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float ring_radius : hint_range(0.10, 0.49) = 0.43;
uniform float ring_thickness : hint_range(0.01, 0.20) = 0.075;
uniform vec4 filled_color : source_color = vec4(1.0, 0.22, 0.05, 1.0);
uniform vec4 empty_color : source_color = vec4(1.0, 1.0, 1.0, 0.18);
uniform float start_angle = -1.57079632679;

void fragment() {
	vec2 p = UV - vec2(0.5);
	float d = length(p);
	float half_thickness = ring_thickness * 0.5;
	float aa = max(fwidth(d) * 1.5, 0.001);

	float outer = 1.0 - smoothstep(
		ring_radius + half_thickness - aa,
		ring_radius + half_thickness + aa,
		d
	);
	float inner = smoothstep(
		ring_radius - half_thickness - aa,
		ring_radius - half_thickness + aa,
		d
	);
	float ring_mask = outer * inner;

	float tau = 6.28318530718;
	float angle = atan(p.y, p.x);
	float normalized_angle = mod(angle - start_angle + tau, tau) / tau;

	float fill_mask = 0.0;
	if (progress_ratio >= 0.9999) {
		fill_mask = 1.0;
	} else if (progress_ratio > 0.0001) {
		float edge = 0.003;
		fill_mask = 1.0 - smoothstep(
			progress_ratio - edge,
			progress_ratio + edge,
			normalized_angle
		);
	}

	vec4 final_color = mix(empty_color, filled_color, fill_mask);
	ALBEDO = final_color.rgb;
	ALPHA = final_color.a * ring_mask;
}
