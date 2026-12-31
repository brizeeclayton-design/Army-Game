shader_type spatial;
// One material for the furniture. kind: 0 planks, 1 brick, 2 fabric, 3 plaster, 4 rug
uniform int kind = 0;
uniform vec3 tint : source_color = vec3(.4, .25, .15);
uniform vec3 tint2 : source_color = vec3(.3, .2, .1);
uniform float scale = 1.0;
uniform float gloss = .5;
uniform float ember = 0.0;
varying vec3 wp; varying vec3 wn;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { wp = VERTEX * mat3(vec3(length(MODEL_MATRIX[0].xyz), 0, 0), vec3(0, length(MODEL_MATRIX[1].xyz), 0), vec3(0, 0, length(MODEL_MATRIX[2].xyz))); wn = NORMAL; }
void fragment() {
	vec3 a = abs(wn); vec2 p = a.y > a.x && a.y > a.z ? wp.xz : (a.x > a.z ? wp.zy : wp.xy); p *= scale; vec3 c = tint; float r = gloss;
	if (kind == 0) { float row = floor(p.y / 7.0), x = p.x + h(vec2(row, 3.0)) * 40.0, col = floor(x / 46.0); float g = n2(vec2(x * .12 + row * 9.0, p.y * 2.4)) * .6 + n2(vec2(x * .5, p.y * 9.0)) * .4;
		c = mix(tint, tint2, g) * mix(.75, 1.2, h(vec2(row, col))); float gap = min(fract(p.y / 7.0) * 7.0, fract(x / 46.0) * 46.0); c *= smoothstep(.0, .22, gap) * .75 + .25; r = gloss + g * .15; }
	else if (kind == 1) { float row = floor(p.y / 3.0); vec2 q = vec2(p.x + mod(row, 2.0) * 3.5, p.y); vec2 f = vec2(fract(q.x / 7.0) * 7.0, fract(q.y / 3.0) * 3.0); float mort = smoothstep(.1, .35, min(min(f.x, 7.0 - f.x), min(f.y, 3.0 - f.y)));
		c = mix(vec3(.36, .33, .29), mix(tint, tint2, h(vec2(floor(q.x / 7.0), row))) * (.7 + .5 * n2(p * 2.5)), mort); r = .9; }
	else if (kind == 2) { c = mix(tint, tint2, n2(p * .25) * .6 + .4 * n2(p * 5.0)) * (.88 + .12 * sin(p.x * 9.0) * sin(p.y * 9.0)); r = .92; }
	else if (kind == 3) { float s = step(.5, fract(p.x / 12.0)); c = mix(tint, tint2, s) * (.92 + .1 * n2(p * .6)); r = .9; }
	else { vec2 q = abs(p); float b = max(q.x / 95.0, q.y / 66.0); c = mix(tint, tint2, step(.8, b) * step(b, .92)); c = mix(c, vec3(.62, .52, .36), step(.945, b) + step(.93, fract(max(q.x + q.y, 0.0) / 24.0)) * step(b, .78) * .7); c *= .7 + .4 * n2(p * 4.0); r = .97; }
	ALBEDO = c; ROUGHNESS = r; SPECULAR = .35; EMISSION = vec3(1.0, .25, .04) * ember * n2(p * 1.5 + TIME * .3);
}
