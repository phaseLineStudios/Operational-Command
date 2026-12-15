shader_type canvas_item;
// The player's brightness and gamma over the whole screen.

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float brightness = 1.0;
uniform float gamma = 1.0;

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb * brightness;
	COLOR = vec4(pow(max(c, vec3(0.0)), vec3(1.0 / max(gamma, 0.01))), 1.0);
}
