shader_type canvas_item;
// Lines, symbols and lettering on the map sheet, printed: off register and unevenly inked.

#include "res://assets/shaders/MapInk.gdshaderinc"

varying vec2 map_pos;

void vertex() {
	map_pos = VERTEX;
	VERTEX += plate_offset(COLOR.rgb);
}

void fragment() {
	COLOR.a *= ink_density(map_pos, COLOR.rgb);
}
