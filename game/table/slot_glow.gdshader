shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never;
uniform vec4 tint : source_color;
uniform bool exaggerated = false;
uniform float opacity = 1.0;
void fragment(){
	vec2 p = abs((UV - 0.5) * vec2(1.8, 2.6));
	vec2 q = p - vec2(0.68, 1.08);
	float d = length(max(q, vec2(0.0))) + min(max(q.x,q.y),0.0) - 0.12;
	float pulse = 0.5 + 0.5 * sin(TIME * 4.2);
	float corner = smoothstep(1.49,1.68,p.x+p.y);
	float rim = 1.0 - smoothstep(0.01,0.034+0.013*corner,abs(d));
	float echo = exp(-abs(d+0.078)*95.0)*corner;
	float halo = exp(-abs(d)*20.0);
	float wash = 0.055*(1.0-smoothstep(-0.04,0.0,d));
	ALBEDO = mix(tint.rgb, vec3(1.0), rim*(0.21+0.55*corner));
	ALPHA = opacity*min(1.0,wash + halo*0.31 + rim*(0.47+0.24*pulse+corner) + echo*0.77);
	if (exaggerated) {
		float angle = atan(UV.y - 0.5, UV.x - 0.5);
		float chase = pow(0.5 + 0.5*cos(angle*4.0 - TIME*7.0), 6.0);
		float inner = exp(-abs(d + 0.12 + pulse*0.06)*44.0);
		float wave = fract(TIME*0.94 + d*2.1);
		float ripple = exp(-abs(wave-0.5)*17.0) * smoothstep(-0.70,-0.14,d) * (1.0-smoothstep(-0.12,0.0,d));
		ALBEDO += tint.rgb*(chase*1.35 + corner*0.8) + vec3(0.65)*inner + vec3(1.0,0.69,0.21)*ripple;
		ALPHA = min(1.0, ALPHA + opacity*(halo*chase + inner*0.92 + ripple*0.67 + wash*2.1));
	}
}
