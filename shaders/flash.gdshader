shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Billboarded light: muzzle flashes (star), glows and sparks
varying flat vec4 c; varying flat float k;
void vertex() {
	c = COLOR; k = INSTANCE_CUSTOM.x; float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float d = length(p), a = pow(max(0.0, 1.0 - d), 2.2);
	if (k > .5) { float s = atan(p.y, p.x); a = pow(max(0.0, 1.0 - d / (.35 + .65 * pow(abs(cos(s * 2.5 + k)), 3.0))), 1.2) * 1.4; }
	ALBEDO = c.rgb * a * c.a;
}
