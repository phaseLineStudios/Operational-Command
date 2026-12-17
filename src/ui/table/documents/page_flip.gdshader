// A sheet turning over its hinge (PageFlip). In the mesh's own space the hinge runs along x at
// z = 0 and the flat sheet lies at y = 0 from there to z = sheet_length (32 strips); it turns
// toward -z. turn 0..0.5: it curls up off the page (the free edge leading) until it leaves the
// hinge at rise, the angle its rest pose starts at. 0.5..1: it lays itself into its rest pose
// from the hinge outward (rest_at / rest_dir per strip edge: where it lies, which way it runs),
// the part not laid yet running on straight from the last laid point.
shader_type spatial;
render_mode cull_disabled;

#include "res://ui/table/documents/paper.gdshaderinc"

uniform float turn = 0.0;
uniform float sheet_length = 0.14;
// How much further the free edge has turned than the hinge, at most (mid-curl).
uniform float curl = 0.45;
// The angle (from +z toward +y) the rest pose leaves the hinge at.
uniform float rise = 1.5708;
uniform vec2 rest_at[33];
uniform vec2 rest_dir[33];
// Lifts the sheet off the page under it.
uniform float lift = 0.0003;

// Position (z, y) and direction (z, y) of the sheet at s along it.
void curled(float s, out vec2 at, out vec2 dir) {
	float theta = clamp(turn * 2.0, 0.0, 1.0) * rise;
	float c = curl * sin(PI * theta / rise);  // straight when flat and when risen
	float a0 = theta * (1.0 - c);
	float k = theta * c / sheet_length;
	float a = a0 + k * s;
	if (abs(k) < 1e-4) {
		at = vec2(s * cos(a0), s * sin(a0));
	} else {
		at = vec2((sin(a) - sin(a0)) / k, (cos(a0) - cos(a)) / k);
	}
	dir = vec2(cos(a), sin(a));
}

void vertex() {
	vec2 at;
	vec2 dir;
	if (turn <= 0.5) {
		curled(VERTEX.z, at, dir);
	} else {
		float laid = smoothstep(0.0, 1.0, turn * 2.0 - 1.0) * 32.0;  // strips laid down
		float edge = VERTEX.z / sheet_length * 32.0;
		int i = clamp(int(round(edge)), 0, 32);
		if (edge <= laid) {
			at = rest_at[i];
			dir = rest_dir[i];
		} else {
			int k = clamp(int(floor(laid)), 0, 31);
			float f = laid - float(k);
			vec2 base = mix(rest_at[k], rest_at[k + 1], f);
			dir = normalize(mix(rest_dir[k], rest_dir[k + 1], f));
			at = base + dir * (edge - laid) / 32.0 * sheet_length;
		}
	}
	VERTEX = vec3(VERTEX.x, at.y + lift, at.x);
	NORMAL = vec3(0.0, dir.x, -dir.y);
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, dir.y, dir.x);
}

void fragment() {
	paper_fragment(UV, UV2, FRONT_FACING, ALBEDO, NORMAL_MAP, ROUGHNESS);
	NORMAL_MAP_DEPTH = 0.35;
	SPECULAR = 0.3;
}
