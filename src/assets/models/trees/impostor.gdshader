// A far tree: a picture of the tree that turns about its upright axis to face the camera.
shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.5;
// Darkens the picture's unlit colours towards what the lit tree looks like.
uniform float albedo_scale : hint_range(0.0, 1.5) = 0.75;
global uniform float snow_cover;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 to_cam = CAMERA_POSITION_WORLD - origin;
	to_cam.y = 0.0;
	to_cam = normalize(to_cam + vec3(1e-5, 0.0, 0.0));
	vec3 right = cross(vec3(0.0, 1.0, 0.0), to_cam);
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 world = origin + right * VERTEX.x * sx + vec3(0.0, VERTEX.y * sy, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	// Foliage lit as a rounded crown: facing the camera, leaning up.
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(to_cam + vec3(0.0, 0.6, 0.0)), 0.0)).xyz);
}

void fragment() {
	vec4 c = texture(albedo_texture, UV);
	// Mipmaps average the alpha down, which thins the tree out with distance; scale it back.
	float mip = textureQueryLod(albedo_texture, UV).x;
	// From afar snow shows as a pale, uneven frosting of the crown.
	float snow = snow_cover * 0.45 * smoothstep(0.2, 0.6, c.g * 4.0);
	ALBEDO = mix(c.rgb * albedo_scale, vec3(0.8, 0.82, 0.86), snow);
	ALPHA = c.a * (1.0 + max(mip, 0.0) * 0.25);
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = 0.9;
	BACKLIGHT = vec3(0.15);
}
