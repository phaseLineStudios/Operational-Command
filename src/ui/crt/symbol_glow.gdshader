// Unit symbols as on a colour vector display: the dark ink (frame, icon, marks) becomes bright,
// thickened strokes with a glow and a slight red / blue fringe, the fill keeps its colour but
// dimmed. The symbol is drawn inset so the glow has room.
shader_type canvas_item;

// Margin around the symbol, as a share of the rect on each side.
uniform float inset : hint_range(0.0, 0.3) = 0.14;
// Stroke colour.
uniform vec4 ink_color : source_color = vec4(0.62, 0.88, 1.0, 1.0);
// The fill keeps its colour, scaled by this.
uniform float fill_level : hint_range(0.0, 1.0) = 0.45;
// How far strokes are thickened, in texture pixels.
uniform float stroke : hint_range(0.0, 6.0) = 2.2;
// Glow radius in texture pixels.
uniform float glow_radius : hint_range(0.0, 16.0) = 5.0;
uniform float glow_strength : hint_range(0.0, 2.0) = 0.8;
// Red / blue offset in texture pixels.
uniform float fringe : hint_range(0.0, 4.0) = 1.5;

// The built-in TEXTURE can't be passed to functions, so sampling is a macro.
#define SAMPLE(p) (all(greaterThanEqual(p, vec2(0.0))) && all(lessThanEqual(p, vec2(1.0))) ? texture(TEXTURE, p) : vec4(0.0))

// How much of a sample is dark ink.
float ink_of(vec4 s) {
	return s.a * (1.0 - smoothstep(0.08, 0.3, dot(s.rgb, vec3(0.299, 0.587, 0.114))));
}

void fragment() {
	vec2 uv = (UV - 0.5) / (1.0 - 2.0 * inset) + 0.5;
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 shift = vec2(fringe * px.x, 0.0);
	vec4 s = SAMPLE(uv);
	// ink thickened by [stroke], here and shifted left / right for the fringe
	float ink = ink_of(s);
	float ink_r = ink_of(SAMPLE(uv + shift));
	float ink_b = ink_of(SAMPLE(uv - shift));
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7854;
		vec2 d = vec2(cos(a), sin(a)) * px * stroke;
		ink = max(ink, ink_of(SAMPLE(uv + d)));
		ink_r = max(ink_r, ink_of(SAMPLE(uv + shift + d)));
		ink_b = max(ink_b, ink_of(SAMPLE(uv - shift + d)));
	}
	float red_edge = max(ink_r - ink, 0.0);
	float blue_edge = max(ink_b - ink, 0.0);
	float glow = 0.0;
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 0.5236;
		vec2 d = vec2(cos(a), sin(a)) * px * glow_radius;
		glow += ink_of(SAMPLE(uv + d)) + ink_of(SAMPLE(uv + d * 2.0)) * 0.5;
	}
	glow = clamp(glow / 18.0 * glow_strength * 2.0, 0.0, 1.0);
	vec3 rgb = mix(s.rgb * fill_level, ink_color.rgb, ink) * max(s.a, ink);
	rgb += ink_color.rgb * glow * (1.0 - ink) * 0.6;
	rgb += vec3(red_edge * 0.5, 0.0, blue_edge * 0.5);
	float edge = max(red_edge, blue_edge) * 0.5;
	float alpha = clamp(max(max(s.a, ink), max(glow * 0.6, edge)), 0.0, 1.0);
	COLOR = vec4(alpha > 0.0 ? rgb / alpha : vec3(0.0), alpha * COLOR.a);
}
