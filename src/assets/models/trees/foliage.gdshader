// Spruce branch cards: needles cut out of the card, lit as part of a rounded crown, and carrying
// snow on their upper side while the snow_cover global is up.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.45;
uniform vec3 backlight_color : source_color = vec3(0.12, 0.16, 0.08);
uniform vec3 snow_color : source_color = vec3(0.86, 0.88, 0.92);
global uniform float snow_cover;

void fragment() {
	vec4 c = texture(albedo_texture, UV);
	vec3 albedo = c.rgb * COLOR.rgb;
	// Snow lies where the card faces the sky: back faces already have their normal flipped.
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	float snow = snow_cover * smoothstep(0.1, 0.45, up) * smoothstep(0.2, 0.6, c.g * 4.0);
	ALBEDO = mix(albedo, snow_color, snow * 0.85);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = mix(0.85, 0.6, snow);
	SPECULAR = 0.25;
	BACKLIGHT = backlight_color * (1.0 - snow);
}
