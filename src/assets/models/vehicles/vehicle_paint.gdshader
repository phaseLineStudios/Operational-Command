// US Army MERDC "winter verdant" camouflage of the early 1980s, mapped in the vehicle's own space
// (no UVs needed): hard-edged blotches of forest green and field drab with a little sand and black,
// matt paint, mud thrown up along the lower body, and road dust on top.
shader_type spatial;

uniform vec3 forest_green : source_color = vec3(0.235, 0.275, 0.18);
uniform vec3 field_drab : source_color = vec3(0.37, 0.31, 0.21);
uniform vec3 sand : source_color = vec3(0.6, 0.53, 0.4);
uniform vec3 black : source_color = vec3(0.09, 0.09, 0.08);
uniform vec3 mud : source_color = vec3(0.26, 0.21, 0.15);
uniform sampler2D pattern : filter_linear_mipmap;
// Metres a pattern tile covers.
uniform float pattern_metres = 5.5;
// Mud reaches this high, in metres above the ground.
uniform float mud_height = 0.8;
// Plain green over the whole body (wheels, small parts) instead of the pattern.
uniform bool plain = false;

varying vec3 obj_pos;
varying vec3 obj_normal;

void vertex() {
	obj_pos = VERTEX;
	obj_normal = NORMAL;
}

float tri(vec3 p, vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	return texture(pattern, p.zy).r * w.x + texture(pattern, p.xz).r * w.y
			+ texture(pattern, p.xy).r * w.z;
}

void fragment() {
	vec3 p = obj_pos / pattern_metres;
	float n = tri(p, obj_normal);
	vec3 c = forest_green;
	if (!plain) {
		c = n < 0.48 ? forest_green : (n < 0.64 ? field_drab : (n < 0.68 ? sand : black));
	}
	float grime = tri(obj_pos * 1.7 + 3.1, obj_normal);
	float mud_line = mud_height * (0.75 + grime * 0.5);
	float m = smoothstep(mud_line, mud_line - 0.25, obj_pos.y) * 0.85;
	float dust = smoothstep(0.4, 0.9, obj_normal.y) * 0.25;
	c = mix(c, mud, m);
	c = mix(c, mud * 1.6, dust);
	ALBEDO = c * (0.9 + grime * 0.2);
	ROUGHNESS = mix(0.72, 0.9, m);
	SPECULAR = 0.35;
}
