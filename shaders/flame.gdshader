shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float phase = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y); float t = TIME * 1.7 + phase;
	float n = n2(vec2(p.x * 3.0 + phase, p.y * 3.2 - t * 1.6)) * .65 + n2(vec2(p.x * 7.0, p.y * 7.0 - t * 3.0)) * .35;
	float s = (1.0 - abs(p.x + (n - .5) * .5 * p.y)) * (1.15 - p.y) - p.y * .32 + (n - .5) * .75;
	float a = smoothstep(.28, .8, s) * smoothstep(0.0, .1, p.y);
	ALBEDO = mix(vec3(1.0, .22, .03), vec3(1.0, .8, .35), smoothstep(.5, 1.1, s)) * a * 2.2;
}
