// Unit symbols as on a colour vector display: drawn as they are, with a soft glow of their own
// colour around them. The symbol is drawn inset so the glow has room.
shader_type canvas_item;

// Margin around the symbol, as a share of the rect on each side.
uniform float inset : hint_range(0.0, 0.3) = 0.12;
// Glow radius in texture pixels.
uniform float glow_radius : hint_range(0.0, 16.0) = 5.0;
uniform float glow_strength : hint_range(0.0, 2.0) = 0.7;

// The built-in TEXTURE can't be passed to functions, so sampling is a macro.
#define SAMPLE(p) (all(greaterThanEqual(p, vec2(0.0))) && all(lessThanEqual(p, vec2(1.0))) ? texture(TEXTURE, p) : vec4(0.0))

void fragment() {
	vec2 uv = (UV - 0.5) / (1.0 - 2.0 * inset) + 0.5;
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec4 s = SAMPLE(uv);
	// glow: the symbol's colour (without its black ink) spread around it
	vec4 glow = vec4(0.0);
	for (int i = 0; i < 12; i++) {
		float a = float(i) * 0.5236;
		vec2 d = vec2(cos(a), sin(a)) * px * glow_radius;
		vec4 near = SAMPLE(uv + d);
		vec4 far = SAMPLE(uv + d * 2.0);
		glow += vec4(near.rgb, 1.0) * near.a + vec4(far.rgb, 1.0) * far.a * 0.5;
	}
	vec3 halo = glow.a > 0.0 ? glow.rgb / glow.a : vec3(0.0);
	halo = max(halo, vec3(0.35)) * 1.2;  // black ink glows too, as a faint light
	float halo_a = clamp(glow.a / 18.0 * glow_strength, 0.0, 1.0) * (1.0 - s.a);
	float alpha = s.a + halo_a;
	vec3 rgb = s.rgb * s.a + halo * halo_a;
	COLOR = vec4(alpha > 0.0 ? rgb / alpha : vec3(0.0), alpha * COLOR.a);
}
