// A clipboard's page: see paper.gdshaderinc.
shader_type spatial;

#include "res://ui/table/documents/paper.gdshaderinc"

void fragment() {
	paper_fragment(UV, UV, FRONT_FACING, ALBEDO, NORMAL_MAP, ROUGHNESS);
	NORMAL_MAP_DEPTH = 0.35;
	SPECULAR = 0.3;
}
