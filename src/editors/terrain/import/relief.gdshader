// Shaded relief from Terrarium elevation tiles (height = R * 256 + G + B / 256 - 32768 m),
// in the editors' cold phosphor colours; at or below sea level is dark sea.
shader_type canvas_item;

// Ground metres one tile pixel covers.
uniform float metres_per_px = 1000.0;
// Slopes drawn this many times steeper, so hills read at a glance.
const float EXAGGERATION = 5.0;

float height(vec4 texel) {
	vec3 c = texel.rgb * 255.0;
	return c.r * 256.0 + c.g + c.b / 256.0 - 32768.0;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	float h = height(texture(TEXTURE, UV));
	float dx = height(texture(TEXTURE, UV + vec2(px.x, 0.0)))
		- height(texture(TEXTURE, UV - vec2(px.x, 0.0)));
	float dy = height(texture(TEXTURE, UV + vec2(0.0, px.y)))
		- height(texture(TEXTURE, UV - vec2(0.0, px.y)));
	vec3 n = normalize(vec3(-dx, dy, 2.0 * metres_per_px / EXAGGERATION));
	float shade = clamp(dot(n, normalize(vec3(-1.0, 1.0, 1.2))), 0.0, 1.0);
	float lift = 0.35 + 0.65 * clamp(h / 2500.0, 0.0, 1.0);
	vec3 land = mix(vec3(0.03, 0.04, 0.06), vec3(0.8, 0.92, 1.0), shade * lift);
	COLOR = vec4(h <= 0.0 ? vec3(0.02, 0.05, 0.1) : land, 1.0);
}
