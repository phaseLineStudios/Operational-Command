// A printed sheet: the page drawn in a viewport, inked onto paper. The page is multiplied into the
// paper (white leaves the paper, black is ink) with the ribbon's unevenness from the paper's alpha,
// over its fibres. Its back is printed with back_page (a book's leaf) or shows the front faintly
// through; uv_back is where the back's point lies on its page (the front mirrored across the
// hinge).

uniform sampler2D page : source_color, filter_linear, repeat_disable;
uniform sampler2D back_page : source_color, filter_linear, repeat_disable;
uniform bool back_printed = false;
uniform sampler2D paper_albedo : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D paper_normal : hint_normal, filter_linear_mipmap, repeat_enable;
// Where the page lies in the mesh's UV: origin, size.
uniform vec4 page_rect = vec4(0.1521, 0.0017, 0.6976, 0.9966);
// Mirror the paper (x, y) so sheets side by side are not handled the same.
uniform vec2 paper_flip = vec2(0.0);
uniform float ink_strength = 0.9;
// How much of the front's print shows through on an unprinted back.
uniform float show_through = 0.1;

void paper_fragment(
	vec2 uv, vec2 uv_back, bool front, out vec3 albedo, out vec3 normal_map, out float rough
) {
	vec2 side = front ? uv : uv_back;
	vec2 p = (side - page_rect.xy) / page_rect.zw;
	vec2 q = mix(p, 1.0 - p, paper_flip);
	vec4 sheet = texture(paper_albedo, q);
	vec3 ink = front ? texture(page, uv).rgb
		: (back_printed ? texture(back_page, uv_back).rgb : texture(page, uv_back).rgb);
	float amount = front || back_printed ? sheet.a * ink_strength : show_through;
	vec3 printed = mix(vec3(1.0), ink, amount);
	albedo = sheet.rgb * printed;
	normal_map = texture(paper_normal, q * 2.0).rgb;
	float inked = 1.0 - dot(printed, vec3(0.333));
	rough = 0.9 - 0.15 * inked;
}
