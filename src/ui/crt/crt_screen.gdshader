// The look of a phosphor terminal over everything drawn below: glow, scanlines, a little colour
// fringing, flicker and noise, darker corners.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float glow : hint_range(0.0, 2.0) = 0.55;
uniform float scanlines : hint_range(0.0, 1.0) = 0.22;
uniform float fringe : hint_range(0.0, 4.0) = 0.5;
uniform float vignette : hint_range(0.0, 1.0) = 0.45;
uniform float flicker : hint_range(0.0, 0.1) = 0.012;
uniform float noise : hint_range(0.0, 0.2) = 0.035;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE * fringe;
	vec3 c = vec3(
		texture(screen, uv + vec2(px.x, 0.0)).r,
		texture(screen, uv).g,
		texture(screen, uv - vec2(px.x, 0.0)).b
	);
	vec3 bloom = textureLod(screen, uv, 2.0).rgb * 0.5 + textureLod(screen, uv, 4.0).rgb * 0.5;
	c += bloom * glow;
	float line = 0.5 + 0.5 * cos(FRAGCOORD.y * 3.14159265);
	c *= 1.0 - scanlines * line;
	vec2 d = uv - 0.5;
	c *= 1.0 - vignette * dot(d, d) * 2.2;
	c *= 1.0 - flicker * (0.5 + 0.5 * sin(TIME * 47.0));
	c += (hash(FRAGCOORD.xy + fract(TIME) * 100.0) - 0.5) * noise;
	COLOR = vec4(c, 1.0);
}
