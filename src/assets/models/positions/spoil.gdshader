// Dug-out soil, shaded by the vertex rgb (dark down in the hole) and faded into the forest floor by
// the vertex alpha (dithered, so it stays in the opaque pass). Snow settles on it while the
// snow_cover global is up.
shader_type spatial;

uniform sampler2D soil_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_arm : filter_linear_mipmap_anisotropic;
uniform float soil_tile = 1.5;
uniform vec3 soil_tint : source_color = vec3(0.55, 0.5, 0.45);
uniform float soil_desaturate : hint_range(0.0, 1.0) = 0.45;
uniform vec3 snow_color : source_color = vec3(0.84, 0.86, 0.9);
global uniform float snow_cover;

varying vec3 world_pos;
varying float world_up;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	vec2 suv = world_pos.xz / soil_tile + vec2(0.0, world_pos.y);
	vec3 soil = texture(soil_albedo, suv).rgb;
	soil = mix(soil, vec3(dot(soil, vec3(0.299, 0.587, 0.114))), soil_desaturate) * soil_tint;
	vec3 arm = texture(soil_arm, suv).rgb;
	float snow = snow_cover * smoothstep(0.35, 0.75, world_up) * COLOR.r;
	ALBEDO = mix(soil * COLOR.rgb, snow_color, snow);
	ALPHA = COLOR.a;
	ALPHA_HASH_SCALE = 1.0;
	AO = arm.r;
	// loose dry earth: never the wet sheen of the mud scan; nothing to reflect down in the hole
	ROUGHNESS = mix(max(arm.g, 0.75), 0.8, snow);
	SPECULAR = 0.5 * COLOR.r;
	NORMAL_MAP = texture(soil_normal, suv).rgb;
	NORMAL_MAP_DEPTH = 1.0 - snow * 0.7;
}
