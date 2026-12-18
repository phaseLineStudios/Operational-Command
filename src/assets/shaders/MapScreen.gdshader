shader_type canvas_item;
// Area fills on the map sheet, printed as halftone screens: dots of a darker ink, white paper
// between them, so from a little way off they read as the fill colour. Ink multiplies into
// what lies under it, as overprinted ink does. UV.x carries the screen's coverage and UV.y its
// angle in radians (each colour's screen is turned so they do not beat against each other).
render_mode blend_mul;

#include "res://assets/shaders/MapInk.gdshaderinc"

// Distance between dots, in map px.
uniform float pitch = 1.7;

varying vec2 map_pos;

void vertex() {
	map_pos = VERTEX;
	VERTEX += plate_offset(COLOR.rgb);
}

void fragment() {
	float cov = clamp(UV.x, 0.05, 0.9);
	vec3 ink = clamp(1.0 - (1.0 - COLOR.rgb) / cov, 0.0, 1.0);
	float c = cos(UV.y);
	float s = sin(UV.y);
	vec2 q = mat2(vec2(c, s), vec2(-s, c)) * map_pos / pitch;
	float d = length(fract(q) - 0.5);
	// dots up to half cover, then white holes in solid ink
	float r = cov <= 0.5 ? sqrt(cov / PI) : sqrt((1.0 - cov) / PI);
	float aa = max(fwidth(d), 0.001);
	float spot = 1.0 - smoothstep(r - aa, r + aa, d);
	float inked = cov <= 0.5 ? spot : 1.0 - spot;
	// dots smaller than a rendered pixel would beat into false large ones (moire): fade to the
	// even tint they make from a distance, as the printed sheet does
	float px_per_dot = 1.0 / max(length(fwidth(q)), 1e-4);
	inked = mix(cov, inked, smoothstep(2.0, 4.0, px_per_dot));
	inked *= COLOR.a * ink_density(map_pos, ink);
	COLOR = vec4(mix(vec3(1.0), ink, inked), 1.0);
}
