shader_type spatial;
render_mode cull_disabled;
// Static-grass tufts. They read the board's height map, so digging and shelling removes them for free.
uniform sampler2D hmap : filter_linear, repeat_disable;
uniform vec2 board = vec2(72.0, 44.0);
uniform float res = 4.0;
uniform vec3 grass : source_color;
uniform vec3 grass2 : source_color;
varying vec3 tint;
void vertex() {
	vec2 at = MODEL_MATRIX[3].xz; vec4 m = textureLod(hmap, ((at + board * .5) * res + .5) / (board * res + 1.0), 0.0);
	float keep = step(m.g, .06) * step(m.b, .3) * step(m.a, .4) * step(-.16, m.r);
	tint = mix(grass, grass2, INSTANCE_CUSTOM.x) * mix(.45, 1.35, VERTEX.y / .3);
	VERTEX *= keep; VERTEX.y += (m.r - .02) / length(MODEL_MATRIX[1].xyz);
	NORMAL = mix(NORMAL, vec3(0, 1, 0), .7);
}
void fragment() { ALBEDO = tint; NORMAL = normalize((VIEW_MATRIX * vec4(.1, 1.0, .1, 0.0)).xyz); ROUGHNESS = .9; SPECULAR = .2; }
