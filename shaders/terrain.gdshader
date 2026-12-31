shader_type spatial;
render_mode diffuse_burley;
// Sculpted foam board: static grass, gritty earth, carved rock, dug trenches, burnt craters.
// hmap: r = height, g = trench depth, b = scorch, a = rock
uniform sampler2D hmap : filter_linear, repeat_disable;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable; // r flock, g grit, b crags
uniform vec2 board = vec2(72.0, 44.0);
uniform float res = 4.0;
uniform vec3 grass : source_color;
uniform vec3 grass2 : source_color;
uniform vec3 mud : source_color;
uniform vec3 rock : source_color;
uniform float zone = 0.0;          // -1 or 1 lights that player's half during setup
uniform float zone_edge = 9.0;
uniform vec4 brush = vec4(0.0);    // x, z, radius, on
uniform vec4 brush_color : source_color = vec4(1.0);
varying vec3 wp;
varying float skirt;

vec2 to_uv(vec2 p) { return ((p + board * .5) * res + .5) / (board * res + 1.0); }
float hgt(vec2 p) { return textureLod(hmap, to_uv(p), 0.0).r; }
void vertex() {
	skirt = step(VERTEX.y, -.5);
	VERTEX.y = mix(hgt(VERTEX.xz), -2.9, skirt);
	wp = VERTEX;
}
vec3 tri(vec3 p, vec3 w, float s) { return texture(detail, p.zy * s).rgb * w.x + texture(detail, p.xz * s).rgb * w.y + texture(detail, p.xy * s).rgb * w.z; }
void fragment() {
	bool side = max(abs(wp.x) - board.x * .5, abs(wp.z) - board.y * .5) > -.002;
	vec4 m = textureLod(hmap, to_uv(wp.xz), 0.0);
	float e = .17;
	vec3 n = side ? normalize(cross(dFdy(wp), dFdx(wp))) : normalize(vec3(hgt(wp.xz - vec2(e, 0)) - hgt(wp.xz + vec2(e, 0)), 2.0 * e, hgt(wp.xz - vec2(0, e)) - hgt(wp.xz + vec2(0, e))));
	vec3 w = pow(abs(n), vec3(4.0)); w /= w.x + w.y + w.z;
	vec3 near = tri(wp, w, .42), mid = tri(wp + 7.0, w, .11);
	float steep = 1.0 - n.y;
	float bare = max(max(smoothstep(.12, .4, m.g), m.b * 1.15), max(smoothstep(.2, .5, steep), smoothstep(-.12, -.42, m.r)));
	float g = smoothstep(.32, .62, 1.0 - bare + (near.r - .5) * .7 + (mid.r - .5) * .55 - .12);
	vec3 earth = mud * (.62 + .85 * near.g) * mix(.8, 1.15, mid.g);
	vec3 stone = rock * (.45 + .95 * near.b) * mix(.75, 1.2, mid.b);
	vec3 turf = mix(grass, grass2, clamp(near.r * 1.1 + mid.r * .8 - .45, 0.0, 1.0)) * (.68 + .55 * near.r);
	float r = smoothstep(.35, .65, m.a + (near.b - .5) * .4);
	vec3 col = mix(earth, turf, g);
	col = mix(col, mix(stone, turf, smoothstep(.86, .95, n.y) * .55), r);
	float rough = mix(.82, .95, g); float bump = mix(near.g * .55, near.r * 1.1, g); bump = mix(bump, near.b * 1.4, r);
	// boards holding up the trench walls, and wet mud on the floor
	float wall = smoothstep(.12, .3, m.g) * smoothstep(.97, .8, m.g) * smoothstep(.25, .5, steep) * (1.0 - r);
	float plank = smoothstep(.0, .09, fract(wp.y * 2.9)) * smoothstep(1.0, .93, fract(wp.y * 2.9));
	col = mix(col, vec3(.20, .125, .07) * (.35 + .75 * plank) * (.6 + .8 * near.g), wall * .85);
	float floor_ = smoothstep(.85, 1.0, m.g); col = mix(col, earth * .85, floor_); rough = mix(rough, .42, floor_ * smoothstep(.45, .7, mid.g));
	float wet = smoothstep(-.18, -.4, m.r + m.g * 1.35) * (1.0 - floor_); col = mix(col, mud * .5, wet * .8); rough = mix(rough, .35, wet);
	col = mix(col, vec3(.05, .042, .036), clamp(m.b * 1.05 - .34 + (near.g - .5) * .6, 0.0, .78));
	col *= mix(1.0, 1.55, smoothstep(.15, .95, m.g)); // cavity shading in the trench
	if (side) { // cut foam layers round the edge of the board
		float layer = fract(wp.y * .9 + near.b * .08); col = mix(vec3(.17, .115, .075), vec3(.26, .19, .125), step(.5, layer)) * (.6 + .7 * near.g); rough = .8; bump = near.b;
	}
	vec3 pdx = dFdx(wp), pdy = dFdy(wp); // surface bump from the detail height
	float hx = dFdx(bump) * .085, hy = dFdy(bump) * .085; vec3 r1 = cross(pdy, n), r2 = cross(n, pdx); float det = dot(pdx, r1);
	vec3 bn = normalize(abs(det) * n - sign(det) * (hx * r1 + hy * r2));
	NORMAL = normalize((VIEW_MATRIX * vec4(bn, 0.0)).xyz);
	vec3 glow = vec3(0.0);
	if (zone != 0.0 && !side) {
		float d = wp.x * zone - zone_edge;
		if (d < 0.0) { col = mix(col, vec3(dot(col, vec3(.33))), .55) * .55; }
		glow += vec3(1.0, .72, .2) * smoothstep(.13, .05, abs(d)) * step(.35, fract(wp.z * .8)) * .9;
	}
	if (brush.w > .0) { float d = distance(wp.xz, brush.xy); glow += brush_color.rgb * (smoothstep(.16, .04, abs(d - brush.z)) * 1.3 + smoothstep(brush.z, 0.0, d) * .13) * brush.w; }
	ALBEDO = col; ROUGHNESS = rough; SPECULAR = .3; METALLIC = 0.0; EMISSION = glow;
}
