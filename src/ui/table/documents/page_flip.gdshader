// A sheet turning over its hinge (PageFlip). In the mesh's own space the hinge runs along x at
// z = 0 and the flat sheet lies at y = 0 from there to z = sheet_length; it turns toward -z.
// turn 0..0.5: it curls up off the page to stand upright (the free edge leads). 0.5..1: it
// wraps over a cylinder of wrap_radius behind the hinge (over a clipboard's clip, or round a
// book's spine) up to rest_angle, the rest running straight on; with use_floor it lies down
// where it reaches floor_y (the table) and runs on along -z.
shader_type spatial;
render_mode cull_disabled;

#include "res://ui/table/documents/paper.gdshaderinc"

uniform float turn = 0.0;
uniform float sheet_length = 0.14;
// How much further the free edge has turned than the hinge, at most (mid-curl).
uniform float curl = 0.45;
uniform float wrap_radius = 0.024;
// How far round the cylinder the sheet lies at rest: PI over the top and down, 1.5 PI down
// the back.
uniform float rest_angle = 3.14159;
uniform bool use_floor = false;
uniform float floor_y = -0.004;
// Lifts the sheet off the page under it.
uniform float lift = 0.0003;

// Position (z, y) and direction (z, y) of the sheet at s along it.
void curled(float s, out vec2 at, out vec2 dir) {
	float theta = clamp(turn * 2.0, 0.0, 1.0) * PI * 0.5;
	float c = curl * sin(2.0 * theta);  // straight when flat and when upright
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

void wrapped(float s, out vec2 at, out vec2 dir) {
	float phi_k = clamp(turn * 2.0 - 1.0, 0.0, 1.0) * rest_angle;
	float r = wrap_radius;
	float phi = min(s / r, phi_k);
	at = vec2(-r + r * cos(phi), r * sin(phi));
	dir = vec2(-sin(phi), cos(phi));
	float rest = s - phi * r;
	if (rest > 0.0) {
		vec2 line = at + dir * rest;
		if (use_floor && line.y < floor_y && dir.y < -1e-4) {
			float down = (at.y - floor_y) / -dir.y;  // the straight run to the floor
			at = at + dir * down + vec2(-1.0, 0.0) * (rest - down);
			dir = vec2(-1.0, 0.0);
		} else {
			at = line;
		}
	}
}

void vertex() {
	vec2 at;
	vec2 dir;
	if (turn <= 0.5) {
		curled(VERTEX.z, at, dir);
	} else {
		wrapped(VERTEX.z, at, dir);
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
