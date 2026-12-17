// A printed sheet: the page drawn in a viewport, inked onto paper. The page is multiplied into the
// paper (white leaves the paper, black is ink) with the ribbon's unevenness from the paper's alpha,
// over its fibres; its back shows the print faintly through, mirrored.

uniform sampler2D page : source_color, filter_linear, repeat_disable;
uniform sampler2D paper_albedo : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D paper_normal : hint_normal, filter_linear_mipmap, repeat_enable;
// Where the page lies in the mesh's UV: origin, size.
uniform vec4 page_rect = vec4(0.1521, 0.0017, 0.6976, 0.9966);
// Mirror the paper (x, y) so sheets side by side are not handled the same.
uniform vec2 paper_flip = vec2(0.0);
uniform float ink_strength = 0.9;

void paper_fragment(vec2 uv, bool front, out vec3 albedo, out vec3 normal_map, out float rough) {
	vec2 p = (uv - page_rect.xy) / page_rect.zw;
	vec2 q = mix(p, 1.0 - p, paper_flip);
	vec4 sheet = texture(paper_albedo, q);
	vec2 page_uv = front ? uv : vec2(2.0 * page_rect.x + page_rect.z - uv.x, uv.y);
	vec3 ink = texture(page, page_uv).rgb;
	float amount = front ? sheet.a * ink_strength : 0.1;
	vec3 printed = mix(vec3(1.0), ink, amount);
	albedo = sheet.rgb * printed;
	normal_map = texture(paper_normal, q * 2.0).rgb;
	float inked = 1.0 - dot(printed, vec3(0.333));
	rough = 0.9 - 0.15 * inked;
}
