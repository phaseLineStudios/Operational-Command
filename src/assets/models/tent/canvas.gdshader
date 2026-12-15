// Tent canvas: the model's folds (albedo, normal, occlusion) in olive-drab cotton duck, with a fine
// weave laid over it in the tent's own space (its UVs stretch), matte, and lit through from behind:
// daylight glows through the walls, the bulbs inside show on the outside at night.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D ao_texture : filter_linear_mipmap;
uniform sampler2D roughness_texture : filter_linear_mipmap;
// The model's sage green moved toward olive drab: desaturated, then tinted.
uniform float desaturate : hint_range(0.0, 1.0) = 0.45;
uniform vec3 tint : source_color = vec3(0.74, 0.78, 0.6);
uniform sampler2D weave_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D weave_albedo : source_color, filter_linear_mipmap_anisotropic;
// Metres of canvas one weave tile covers.
uniform float weave_size = 0.35;
uniform float weave_strength : hint_range(0.0, 1.0) = 0.6;
// Light coming through the cloth from the far side.
uniform vec3 backlight_color : source_color = vec3(0.32, 0.33, 0.2);

varying vec3 obj_pos;
varying vec3 obj_normal;

void vertex() {
	obj_pos = VERTEX;
	obj_normal = NORMAL;
}

vec4 triplanar(sampler2D tex, vec3 p, vec3 w) {
	return texture(tex, p.zy) * w.x + texture(tex, p.xz) * w.y + texture(tex, p.xy) * w.z;
}

void fragment() {
	vec3 w = pow(abs(normalize(obj_normal)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 p = obj_pos / weave_size;
	vec3 c = texture(albedo_texture, UV).rgb;
	c = mix(c, vec3(dot(c, vec3(0.299, 0.587, 0.114))), desaturate) * tint;
	float weave = dot(triplanar(weave_albedo, p, w).rgb, vec3(0.333));
	ALBEDO = c * mix(1.0, weave * 1.6, weave_strength * 0.35);
	AO = texture(ao_texture, UV).r;
	ROUGHNESS = max(texture(roughness_texture, UV).r, 0.85);
	SPECULAR = 0.3;
	// the weave rides on the folds: blend the two tangent-space normals
	vec3 n1 = texture(normal_texture, UV).rgb * 2.0 - 1.0;
	vec3 n2 = triplanar(weave_normal, p, w).rgb * 2.0 - 1.0;
	vec3 n = normalize(vec3(n1.xy + n2.xy * weave_strength, n1.z));
	NORMAL_MAP = n * 0.5 + 0.5;
	BACKLIGHT = backlight_color * c * 2.5;
}
