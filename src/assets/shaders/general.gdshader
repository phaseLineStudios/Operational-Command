shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear;
uniform bool vignette = true;
uniform float vignette_intensity : hint_range(0.0, 2.0) = 0.35;
uniform float vignette_softness  : hint_range(0.0, 1.0) = 0.5;
uniform bool chromatic_abberation = true;
uniform float ca_intensity       : hint_range(0.0, 5.0) = 1.25;
uniform bool sharpen = true;
uniform float sharpen_strength   : hint_range(0.0, 3.0) = 0.6;
// Grading: tired, desaturated colour with cool shadows and warm highlights.
uniform bool grade = true;
uniform float grade_desaturate : hint_range(0.0, 1.0) = 0.22;
uniform vec3 grade_shadows : source_color = vec3(0.9, 0.97, 0.98);
uniform vec3 grade_highlights : source_color = vec3(1.04, 1.0, 0.9);
uniform float grade_contrast : hint_range(0.5, 2.0) = 1.12;
// Film grain, last: in this pass, so the screen is read and drawn once.
uniform bool grain = true;
uniform float grain_amount : hint_range(0.0, 1.0) = 0.035;
uniform float grain_size : hint_range(0.1, 10.0) = 1.0;

varying vec2 pixel_pos;

void vertex() {
    pixel_pos = VERTEX;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 src = texture(screen_texture, uv).rgb;

	// Chromatic aberration (radial, subtle)
	vec3 ca_col = src;
	vec2 center = vec2(0.5);
	vec2 to_center = uv - center;
	float r = length(to_center);
	float ca = ca_intensity * r * r;
	
	if (chromatic_abberation) {
		ca_col.r = textureLod(screen_texture, uv - to_center * ca * 0.003, 0.0).r;
		ca_col.g = src.g;
		ca_col.b = textureLod(screen_texture, uv + to_center * ca * 0.003, 0.0).b;
	}

	// Sharpen (simple unsharp mask)
	vec3 col = ca_col;
	if (sharpen) {
		vec2 px = 1.0 / (pixel_pos / UV);
		vec3 blur = (
			textureLod(screen_texture, uv + vec2(px.x, 0.0), 0.0).rgb +
			textureLod(screen_texture, uv - vec2(px.x, 0.0), 0.0).rgb +
			textureLod(screen_texture, uv + vec2(0.0, px.y), 0.0).rgb +
			textureLod(screen_texture, uv - vec2(0.0, px.y), 0.0).rgb
		) * 0.25;
		col = mix(ca_col, ca_col * 2.0 - blur, clamp(sharpen_strength, 0.0, 1.0));
	}

	// Vignette
	if (grade) {
		float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
		col = mix(col, vec3(l), grade_desaturate);
		col *= mix(grade_shadows, grade_highlights, smoothstep(0.05, 0.75, l));
		col = (col - 0.5) * grade_contrast + 0.5;
		col = max(col, vec3(0.0));
	}

	if (vignette) {
		float vig = smoothstep(1.0, 1.0 - vignette_softness, r);
		col *= mix(1.0, 1.0 - vignette_intensity, vig);
	}

	if (grain) {
		float noise = (fract(sin(dot(UV * TIME, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) * 2.0;
		col += noise * grain_amount * grain_size;
	}

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
