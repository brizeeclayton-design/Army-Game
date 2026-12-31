shader_type spatial;
render_mode diffuse_lambert_wrap, depth_draw_never, shadows_disabled;
// Cotton-wool smoke and fire. INSTANCE_CUSTOM.x = heat
varying flat vec4 c; varying flat float heat; varying vec3 l;
void vertex() { c = COLOR; heat = INSTANCE_CUSTOM.x; l = NORMAL; VERTEX *= 1.0 + .16 * sin(VERTEX.x * 9.0 + INSTANCE_CUSTOM.y * 6.0) * sin(VERTEX.y * 8.0 + INSTANCE_CUSTOM.y * 9.0) * sin(VERTEX.z * 7.0); }
void fragment() {
	float rim = clamp(dot(NORMAL, VIEW), 0.0, 1.0); ALBEDO = c.rgb; ALPHA = smoothstep(.02, .95, rim) * mix(.62, .92, heat); ROUGHNESS = 1.0; SPECULAR = 0.0;
	float core = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	EMISSION = mix(vec3(1.0, .16, .02), vec3(1.0, .72, .28), core * heat) * heat * 2.6;
}
