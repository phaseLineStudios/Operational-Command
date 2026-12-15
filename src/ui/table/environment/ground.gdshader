// Forest floor: pine needles, moss in large patches, and mud where the HQ's people and vehicles
// have trampled it (painted in trample_mask). Layers meet by height, so needles fill the hollows of
// the moss rather than fading into it. Mapped in world space: any ground mesh tiles seamlessly.
shader_type spatial;

group_uniforms needles;
uniform sampler2D needles_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D needles_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D needles_arm : filter_linear_mipmap_anisotropic;
uniform sampler2D needles_height : filter_linear_mipmap;
uniform float needles_tile = 2.5;
uniform vec3 needles_tint : source_color = vec3(0.72, 0.7, 0.64);
group_uniforms moss;
uniform sampler2D moss_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D moss_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D moss_arm : filter_linear_mipmap_anisotropic;
uniform sampler2D moss_height : filter_linear_mipmap;
uniform float moss_tile = 3.0;
uniform vec3 moss_tint : source_color = vec3(0.75, 0.75, 0.65);
uniform sampler2D moss_mask : filter_linear_mipmap;
uniform float moss_mask_tile = 70.0;
uniform float moss_amount : hint_range(0.0, 1.0) = 0.45;
group_uniforms mud;
uniform sampler2D mud_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D mud_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D mud_arm : filter_linear_mipmap_anisotropic;
uniform sampler2D mud_height : filter_linear_mipmap;
uniform float mud_tile = 3.0;
uniform vec3 mud_tint : source_color = vec3(0.42, 0.4, 0.39);
// Trampled ground keeps this much of the needles mixed into the mud.
uniform float trample_needles : hint_range(0.0, 1.0) = 0.5;
// Red: trampled ground, over trample_rect (world x, z, width, depth).
uniform sampler2D trample_mask : filter_linear, repeat_disable;
uniform vec4 trample_rect = vec4(-20.0, -40.0, 40.0, 40.0);
group_uniforms look;
// Large, slow changes in tone so the floor doesn't read as one repeated picture.
uniform sampler2D tone_noise : filter_linear_mipmap;
uniform float tone_tile = 23.0;
uniform float tone_strength : hint_range(0.0, 1.0) = 0.25;
uniform float blend_sharpness : hint_range(0.01, 1.0) = 0.15;
// Set by Surroundings: 1 dry, lower when it rains (wet ground darkens and shines).
uniform float roughness_scale = 1.0;
group_uniforms snow;
uniform vec3 snow_color : source_color = vec3(0.84, 0.86, 0.9);
// Trodden snow: grey slush over the mud.
uniform vec3 slush_color : source_color = vec3(0.42, 0.42, 0.44);
global uniform float snow_cover;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 uv_n = p / needles_tile;
	vec2 uv_m = p / moss_tile + vec2(0.37, 0.71);
	vec2 uv_d = p / mud_tile;
	vec2 trample_uv = (p - trample_rect.xy) / trample_rect.zw;
	float trample = texture(trample_mask, trample_uv).r;
	float moss = smoothstep(1.0 - moss_amount, 1.0, texture(moss_mask, p / moss_mask_tile).r * 1.3);
	moss *= 1.0 - trample;
	vec3 h = vec3(texture(needles_height, uv_n).r, texture(moss_height, uv_m).r,
			texture(mud_height, uv_d).r);
	trample *= 1.0 - trample_needles * texture(tone_noise, p / 4.0).r;
	vec3 layer = vec3((1.0 - moss) * (1.0 - trample), moss, trample) + h * 0.5;
	vec3 w = max(layer - (max(max(layer.x, layer.y), layer.z) - blend_sharpness), 0.0);
	w /= w.x + w.y + w.z;

	vec3 albedo = texture(needles_albedo, uv_n).rgb * needles_tint * w.x
			+ texture(moss_albedo, uv_m).rgb * moss_tint * w.y
			+ texture(mud_albedo, uv_d).rgb * mud_tint * w.z;
	vec3 arm = texture(needles_arm, uv_n).rgb * w.x + texture(moss_arm, uv_m).rgb * w.y
			+ texture(mud_arm, uv_d).rgb * w.z;
	vec3 nrm = texture(needles_normal, uv_n).rgb * w.x + texture(moss_normal, uv_m).rgb * w.y
			+ texture(mud_normal, uv_d).rgb * w.z;

	float tone = texture(tone_noise, p / tone_tile).r - 0.5;
	albedo *= 1.0 + tone * tone_strength * 2.0;
	float wet = 1.0 - roughness_scale;
	ALBEDO = albedo * (1.0 - wet * (0.3 + 0.25 * w.z));
	AO = arm.r;
	ROUGHNESS = arm.g * mix(1.0, roughness_scale, 0.6 + 0.4 * w.z);
	METALLIC = 0.0;
	NORMAL_MAP = nrm;
	if (snow_cover > 0.0) {
		// Thin where needles and roots poke through (high spots of the layers), full elsewhere.
		float lumps = texture(tone_noise, p / 1.7).r;
		float cover = smoothstep(0.25, 0.6, snow_cover * 1.2 - (h.x * w.x + h.y * w.y) * 0.4
				+ lumps * 0.3);
		vec3 snow = mix(snow_color, slush_color, smoothstep(0.2, 0.7, w.z));
		ALBEDO = mix(ALBEDO, snow * (0.94 + lumps * 0.08), cover);
		ROUGHNESS = mix(ROUGHNESS, mix(0.55, 0.3, w.z), cover);
		AO = mix(AO, 1.0, cover * 0.7);
		NORMAL_MAP = mix(NORMAL_MAP, vec3(0.5, 0.5, 1.0), cover * 0.75);
	}
}
