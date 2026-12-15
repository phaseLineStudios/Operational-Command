// A scanned prop in another finish. Its shape stays the scan's (normal map, occlusion, roughness);
// its colour becomes [paint], shaded by the scan's own light and dark (scratches, grime, dents),
// or, with [use_cloth], made of a cloth scan tiled over it instead (weave, no print). Vertex colour
// shades it further (dirt, creases) where the mesh has any.
shader_type spatial;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic;
// R: ambient occlusion, G: roughness, B: metallic (Poly Haven "arm").
uniform sampler2D arm_texture : filter_linear_mipmap_anisotropic;
uniform vec3 paint : source_color = vec3(0.2, 0.23, 0.15);
// Linear brightness of the plain parts of the scan (or of the cloth): it maps to [paint].
uniform float reference_luma = 0.088;
uniform bool use_cloth = false;
uniform sampler2D cloth_texture : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D cloth_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform float cloth_tiles = 3.0;
// Weathered paint: the scan is never glossier than this.
uniform float min_roughness : hint_range(0.0, 1.0) = 0.55;

void fragment() {
	vec2 cuv = UV * cloth_tiles;
	vec3 c = use_cloth ? texture(cloth_texture, cuv).rgb : texture(albedo_texture, UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 arm = texture(arm_texture, UV).rgb;
	ALBEDO = paint * clamp(l / reference_luma, 0.0, 2.5) * COLOR.rgb;
	AO = use_cloth ? 1.0 : arm.r;
	ROUGHNESS = use_cloth ? 1.0 : max(arm.g, min_roughness);
	METALLIC = use_cloth ? 0.0 : arm.b;
	NORMAL_MAP = use_cloth ? texture(cloth_normal, cuv).rgb : texture(normal_texture, UV).rgb;
}
