shader_type spatial;
// Injection-moulded plastic. Vertex colour holds cavity shading and dry-brushed edges (stored at half strength).
// INSTANCE_CUSTOM: rgb = army colour, a = how burnt the piece is.
varying vec3 local;
varying flat vec4 inst;
uniform float glow = 0.0;

float hash(vec3 p) { p = fract(p * .3183 + .1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float noise(vec3 x) {
	vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void vertex() { local = VERTEX; inst = INSTANCE_CUSTOM; }
void fragment() {
	vec3 vc = COLOR.rgb * 2.0;
	vec3 col = mix(vc, inst.rgb * vc, COLOR.a);
	float g = noise(local * 9.0), fine = noise(local * 42.0);
	col *= .92 + .16 * g;
	col = mix(col, vec3(.13, .09, .06), smoothstep(.55, .16, local.y + g * .25) * .28);
	float burnt = inst.a * smoothstep(.15, .75, g + inst.a * .45);
	col = mix(col, vec3(.025, .022, .02), burnt * .88);
	ALBEDO = col;
	ROUGHNESS = mix(.36, .54, fine) + burnt * .3;
	METALLIC = .08;
	SPECULAR = .55;
	EMISSION = inst.rgb * glow + vec3(1.0, .25, .04) * smoothstep(.93, 1.0, inst.a) * smoothstep(.62, .8, fine) * .9;
}
