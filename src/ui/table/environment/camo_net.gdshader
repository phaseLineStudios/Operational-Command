// Camouflage netting on a subdivided plane: sags between its edges, ripples a little, and lets
// light through its cut garnish (alpha cut), so it throws dappled shade.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic;
// Metres of net one copy of the texture covers.
uniform float texture_metres = 2.0;
// Size of the plane mesh (x, z) in metres.
uniform vec2 size = vec2(6.0, 3.5);
// How far the middle hangs below the edges.
uniform float sag = 0.35;
uniform float ripple = 0.06;

varying vec2 net_uv;

void vertex() {
	vec2 u = UV;
	VERTEX.y -= sag * sin(u.x * PI) * sin(u.y * PI);
	VERTEX.y += ripple * sin(VERTEX.x * 3.1 + VERTEX.z * 1.7) * sin(VERTEX.z * 2.3);
	net_uv = u * size / texture_metres;
}

void fragment() {
	vec4 c = texture(albedo_texture, net_uv);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.95;
	BACKLIGHT = vec3(0.35, 0.4, 0.25);
}
