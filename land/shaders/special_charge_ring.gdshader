shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 filled_color : source_color = vec4(1.0, 0.72, 0.12, 1.0);
uniform vec4 empty_color : source_color = vec4(0.14, 0.14, 0.14, 0.45);
uniform float inner_radius : hint_range(0.0, 0.5) = 0.405;
uniform float outer_radius : hint_range(0.0, 0.5) = 0.485;
uniform float edge_softness : hint_range(0.0001, 0.05) = 0.006;

void fragment() {
	vec2 p = UV - vec2(0.5);
	float radius = length(p);

	float inner_mask = smoothstep(
		inner_radius - edge_softness,
		inner_radius + edge_softness,
		radius
	);
	float outer_mask = 1.0 - smoothstep(
		outer_radius - edge_softness,
		outer_radius + edge_softness,
		radius
	);
	float ring_mask = inner_mask * outer_mask;

	if (ring_mask <= 0.001) {
		discard;
	}

	float angle = atan(p.x, -p.y);
	if (angle < 0.0) {
		angle += TAU;
	}

	float clockwise_ratio = angle / TAU;
	float filled = step(clockwise_ratio, progress);
	vec4 ring_color = mix(empty_color, filled_color, filled);

	ALBEDO = ring_color.rgb;
	ALPHA = ring_color.a * ring_mask;
}
