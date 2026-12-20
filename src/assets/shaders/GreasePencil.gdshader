// Grease pencil on the map's acetate: a waxy line with grain dragged along it, edges that wander
// a little, rounded ends, and a dull sheen. The stroke's mesh carries, in UV, the distance along
// the stroke (x, metres) and across it (y, 0 to 1), and in UV2 the stroke's length with its ends
// (x) and the mesh's width (y, metres); the ink is the vertex colour, its alpha a per-stroke
// seed for the grain.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

// Width of the line itself, in metres; the mesh is wider so the edge can wander.
uniform float width_m = 0.001;
// Cancels part of the tent bulb's warm light, as on the map under it, so blue and red stay so.
uniform vec3 white_balance = vec3(1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	float along = UV.x;
	float seed = COLOR.a * 1000.0;
	float total = UV2.x;
	float across = (UV.y - 0.5) * UV2.y;  // metres from the middle
	float half_w = width_m * 0.5 * (0.85 + 0.3 * noise(vec2(along * 180.0 + seed, 0.0)));  // pressure
	// distance from the line's spine; round at both ends
	float d = abs(across);
	if (along < half_w) {
		d = length(vec2(along - half_w, across));
	} else if (along > total - half_w) {
		d = length(vec2(along - (total - half_w), across));
	}
	float rough_edge = half_w * (0.8 + 0.35 * noise(vec2(along * 2500.0 + seed, across * 4000.0)));
	float body = 1.0 - smoothstep(rough_edge * 0.75, rough_edge, d);
	// wax drags in streaks along the stroke and skips where the acetate is high
	float streak = noise(vec2(along * 600.0 + seed, across * 9000.0));
	float skip = smoothstep(0.15, 0.45, noise(vec2(along * 3000.0 + seed, across * 3000.0 + seed)) + 0.25);
	float cover = body * mix(0.55, 1.0, streak) * skip;
	ALPHA = cover;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALBEDO = COLOR.rgb * mix(0.8, 1.05, streak) * white_balance;
	ROUGHNESS = 0.45;
	SPECULAR = 0.35;
}
