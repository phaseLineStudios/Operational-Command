// A sheet turning over its hinge (PageFlip). In the mesh's own space the hinge runs along x at
// z = 0 and the flat sheet lies at y = 0 from there to z = sheet_length. At angle 0 it is flat; at
// PI it lies over the hinge on the other side. Mid-turn it bends: the free edge leads.
shader_type spatial;
render_mode cull_disabled;

#include "res://ui/table/documents/paper.gdshaderinc"

uniform float angle = 0.0;
uniform float sheet_length = 0.14;
// How much further the free edge has turned than the hinge, at most (mid-turn).
uniform float curl = 0.45;
// Lifts the sheet off the page under it.
uniform float lift = 0.0003;

void vertex() {
	float s = VERTEX.z;
	float c = curl * sin(angle);  // flat at both ends of the turn
	float a0 = angle * (1.0 - c);  // the turn at the hinge
	float k = angle * c / sheet_length;  // and how fast it grows toward the free edge
	float a = a0 + k * s;
	float y;
	float z;
	if (abs(k) < 1e-4) {
		y = s * sin(a0);
		z = s * cos(a0);
	} else {
		y = (cos(a0) - cos(a)) / k;
		z = (sin(a) - sin(a0)) / k;
	}
	VERTEX = vec3(VERTEX.x, y + lift, z);
	NORMAL = vec3(0.0, cos(a), -sin(a));
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, sin(a), cos(a));
}

void fragment() {
	paper_fragment(UV, UV2, FRONT_FACING, ALBEDO, NORMAL_MAP, ROUGHNESS);
	NORMAL_MAP_DEPTH = 0.35;
	SPECULAR = 0.3;
}
