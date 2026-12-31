shader_type canvas_item;
// Macro-lens finish: blurs the top and bottom of the picture, then vignette, grain and a battle grade.
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float strength = 1.0;
uniform float focus = .54;
uniform float band = .2;
uniform float grit = 0.0;
uniform vec4 flash : source_color = vec4(1.0, 1.0, 1.0, 0.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float d = abs(SCREEN_UV.y - focus), k = smoothstep(band, .56, d) * strength;
	vec3 c = textureLod(screen, SCREEN_UV, 0.0).rgb;
	if (k > .01) {
		float rad = k * 15.0 / 1080.0; vec2 asp = vec2(SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y, 1.0); vec3 sum = c; float tot = 1.0; float a = h(FRAGCOORD.xy) * .9;
		for (int i = 1; i < 30; i++) { float r = sqrt(float(i) / 30.0); a += 2.39996; vec3 s = textureLod(screen, SCREEN_UV + vec2(cos(a), sin(a)) * r * rad * asp, k * 1.6).rgb; float w = 1.0 + 3.0 * smoothstep(.7, 1.0, dot(s, vec3(.33))); sum += s * w; tot += w; }
		c = sum / tot;
	}
	vec2 v = SCREEN_UV - .5; float g = dot(c, vec3(.3, .59, .11));
	c = mix(c, vec3(g) * vec3(1.04, 1.0, .93), grit * .26); c = mix(c, c * c * (3.0 - 2.0 * c), grit * .16);
	c *= 1.0 - dot(v, v) * mix(.5, .8, grit); c += (h(FRAGCOORD.xy + fract(TIME) * 91.0) - .5) * mix(.01, .024, grit);
	COLOR = vec4(mix(c, flash.rgb, flash.a), 1.0);
}
