// The map sheet between two of its picture levels (each half the size of the last, averaged
// from it), blended by how far the zoom is between them: mipmapping, so thin lines and print
// dots fade evenly instead of popping in and out as the zoom changes.
shader_type canvas_item;

uniform sampler2D fine : filter_linear;
uniform sampler2D coarse : filter_linear;
// 0 shows only fine, 1 only coarse.
uniform float blend = 0.0;

void fragment() {
	COLOR = mix(texture(fine, UV), texture(coarse, UV), blend);
}
