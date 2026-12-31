shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled;
void fragment() {
	vec2 p = vec2(abs(UV.x-0.5)*2.0,UV.y);
	float border = max(p.x+0.15*p.y-0.94, max(0.04+0.14*p.x-p.y,p.y+0.5*p.x*p.x-0.96));
	vec3 enamel = mix(vec3(0.006,0.03,0.13),vec3(0.01,0.27,0.52),p.y);
	vec3 silver = mix(vec3(0.06,0.58,1.0), vec3(0.94,1.0,1.0),1.0-p.y);
	ALBEDO = mix(enamel,silver,smoothstep(-0.135,-0.10,border));
	ALPHA = 1.0-smoothstep(-0.025,0.0,border);
}
