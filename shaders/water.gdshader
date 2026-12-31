shader_type spatial;
render_mode blend_mix;
uniform sampler2D hmap : filter_linear, repeat_disable;
uniform float res = 4.0;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() { // poured resin, trimmed at the edge of the board
	if (abs(wp.x) > 36.0 || abs(wp.z) > 22.0) discard;
	vec4 m = textureLod(hmap, ((wp.xz + vec2(36.0, 22.0)) * res + .5) / (vec2(72.0, 44.0) * res + 1.0), 0.0);
	if (m.g > .04 || m.b > .25) discard;
	float a = texture(detail, wp.xz * .06 + TIME * .006).r, b = texture(detail, wp.zx * .09 - TIME * .008).r;
	vec3 n = normalize(vec3((a - .5) * .16, 1.0, (b - .5) * .16)); NORMAL = (VIEW_MATRIX * vec4(n, 0.0)).xyz;
	ALBEDO = vec3(.05, .10, .095); ROUGHNESS = .06; METALLIC = .15; SPECULAR = .8; ALPHA = .86;
}
