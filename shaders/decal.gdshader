shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// Flat marks on the board. INSTANCE_CUSTOM.x: 0 contact shadow, 1 ring, 2 dot, 3 dashed ring
varying flat vec4 c; varying flat float k;
void vertex() { c = COLOR; k = INSTANCE_CUSTOM.x; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float d = length(p), a;
	if (k < .5) a = smoothstep(1.0, .45, d) * .72;
	else if (k < 1.5) a = smoothstep(1.0, .95, d) * smoothstep(.76, .82, d) + smoothstep(.9, .2, d) * .16;
	else if (k < 2.5) a = smoothstep(1.0, .8, d);
	else a = smoothstep(1.0, .95, d) * smoothstep(.76, .82, d) * step(.0, sin(atan(p.y, p.x) * 9.0 + TIME * 3.0));
	ALBEDO = c.rgb; ALPHA = a * c.a;
}
