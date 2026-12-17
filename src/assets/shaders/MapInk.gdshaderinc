// Offset printing on the map sheet: each colour is laid down by its own plate (cyan, magenta,
// yellow, black), and the plates never line up perfectly; the press lays ink unevenly.

// How far each plate sits off true, in map px.
uniform vec2 plate_cyan = vec2(0.45, -0.2);
uniform vec2 plate_magenta = vec2(-0.25, 0.4);
uniform vec2 plate_yellow = vec2(0.15, 0.3);
// Tiling ink evenness (0.5 = even), and its size in map px.
uniform sampler2D ink_grain : repeat_enable, filter_linear;
uniform float grain_px = 48.0;

// Where an ink of colour c lands: its plates' offsets weighted by how much each carries.
vec2 plate_offset(vec3 c) {
	vec3 cmy = 1.0 - c;
	float k = min(cmy.r, min(cmy.g, cmy.b));
	cmy -= k;
	float total = cmy.r + cmy.g + cmy.b + k;
	if (total < 0.001) {
		return vec2(0.0);
	}
	vec2 off = (cmy.r * plate_cyan + cmy.g * plate_magenta + cmy.b * plate_yellow) / total;
	return off * clamp(total * 4.0, 0.0, 1.0);  // pale tints (the paper) stay put
}

// How much ink the press left at p (map px) for ink of colour c: 1 about even, less where it
// ran thin; paper-pale colours are not ink and stay whole.
float ink_density(vec2 p, vec3 c) {
	float g = texture(ink_grain, p / grain_px).r;
	float inkiness = clamp((1.0 - min(c.r, min(c.g, c.b)) - 0.12) * 3.0, 0.0, 1.0);
	return mix(1.0, clamp(0.72 + 0.55 * g, 0.0, 1.0), inkiness);
}
