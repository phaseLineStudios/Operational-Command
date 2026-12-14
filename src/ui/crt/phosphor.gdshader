// Shows a picture as a phosphor screen does: its brightness in the screen's green.
shader_type canvas_item;

uniform vec4 dark : source_color = vec4(0.008, 0.03, 0.018, 1.0);
uniform vec4 light : source_color = vec4(0.62, 1.0, 0.75, 1.0);
uniform float contrast : hint_range(0.5, 2.0) = 1.15;
// Brightness multiplier before the contrast, for dark pictures such as the maps.
uniform float gain : hint_range(0.5, 12.0) = 1.0;
uniform float mix_original : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float l = dot(t.rgb, vec3(0.299, 0.587, 0.114));
	l = clamp((l * gain - 0.5) * contrast + 0.5, 0.0, 1.0);
	vec3 g = mix(dark.rgb, light.rgb, l);
	COLOR = vec4(mix(g, t.rgb, mix_original), COLOR.a);
}
