// Clear plastic and the ink printed on it (the table's protractor). It lies on the map sheet,
// whose creases and curl rise a few millimetres off the table, and on the acetate over it: so
// its depth is taken as if it lay lift_m higher, and it is always drawn over the sheet while
// anything really in front of it still hides it.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

uniform sampler2D print_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Ink from print_tex (alpha is ink) instead of the plastic's tint.
uniform bool use_print = false;
uniform vec4 tint : source_color = vec4(0.9, 0.93, 0.92, 0.07);
uniform float roughness : hint_range(0.0, 1.0) = 0.05;
// How far above where it is the protractor counts as lying, in metres.
uniform float lift_m = 0.006;

void fragment() {
	vec4 c = use_print ? texture(print_tex, UV) : tint;
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ROUGHNESS = roughness;
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec4 clip = PROJECTION_MATRIX * vec4(VERTEX + up * lift_m, 1.0);
	DEPTH = clip.z / clip.w;
}
