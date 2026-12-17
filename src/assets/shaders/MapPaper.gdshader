// The map sheet on the table: the map printed onto paper that has been folded in the field and
// handled. The map is multiplied into the paper (white leaves the paper, ink darkens it), worn
// off along the folds and edges; the sheet carries fold creases (three upright folds at quarters,
// one across at half: tools/prop_textures.py MAP_FOLDS_*) and lies a little curled, its
// corners lifted. Needs a subdivided plane (the curl moves its vertices).
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D map_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// tools/prop_textures.py map_paper: R grime, G ink rubbed off, B coffee and rain stains.
uniform sampler2D wear_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D fibre_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 paper_color : source_color = vec3(0.95, 0.94, 0.9);
uniform float brightness : hint_range(0.0, 1.0) = 0.95;
uniform float contrast : hint_range(0.0, 2.0) = 1.0;
uniform float unshaded : hint_range(0.0, 1.0) = 0.0;
// Cancels part of the tent bulb's warm light on the sheet, so its inks read as printed.
uniform vec3 white_balance = vec3(1.0);
// A thin film of dirt over the whole sheet, ink and all: months of handling brown it.
uniform vec3 dirt_film : source_color = vec3(0.95, 0.9, 0.81);
// The sheet's size in metres (the plane's), for crease widths and the curl.
uniform vec2 sheet_m = vec2(0.6, 0.45);
// How far the creases stand up or sink, and how far the corners lift, in metres.
uniform float crease_m = 0.0005;
uniform float curl_m = 0.0008;

// Height of the sheet at uv: creases (mountain, valley, mountain upright; valley across) and the
// corners curling up.
float sheet_height(vec2 uv) {
	float h = 0.0;
	vec3 folds = vec3(0.25, 0.5, 0.75);
	vec3 signs = vec3(1.0, -1.0, 1.0);
	for (int i = 0; i < 3; i++) {
		float d = abs(uv.x - folds[i]) * sheet_m.x;
		h += signs[i] * crease_m * exp(-d / 0.012);
	}
	h -= crease_m * exp(-abs(uv.y - 0.5) * sheet_m.y / 0.012);
	vec2 c = clamp((abs(uv - 0.5) * 2.0 - 0.6) / 0.4, 0.0, 1.0);
	h += curl_m * (c.x * c.x + c.y * c.y) * 0.5 + curl_m * c.x * c.y;
	return h;
}

void vertex() {
	vec2 uv = UV;
	float h = sheet_height(uv);
	VERTEX.y += h + 1.2 * crease_m;  // valley creases stay above the table
	vec2 e = vec2(0.002, 0.0);
	float dx = (sheet_height(uv + e.xy) - sheet_height(uv - e.xy)) / (2.0 * e.x * sheet_m.x);
	float dz = (sheet_height(uv + e.yx) - sheet_height(uv - e.yx)) / (2.0 * e.x * sheet_m.y);
	NORMAL = normalize(vec3(-dx, 1.0, -dz));
}

void fragment() {
	vec3 ink = texture(map_tex, UV).rgb;
	ink = clamp((ink - vec3(0.5)) * contrast + vec3(0.5), 0.0, 1.0);
	vec4 wear = texture(wear_tex, UV);
	ink = mix(ink, vec3(1.0), wear.g * 0.55);  // rubbed off along folds and edges
	vec3 paper = paper_color;
	paper = mix(paper, paper * vec3(0.78, 0.64, 0.46), wear.b * 0.7);  // coffee, rain
	// field grime lies over paper and ink alike
	vec3 soil = mix(vec3(1.0), vec3(0.6, 0.52, 0.42), wear.r) * dirt_film;
	// a crease leaves a fine dark line in the paper where it was pressed
	float fold_u = min(min(abs(UV.x - 0.25), abs(UV.x - 0.5)), abs(UV.x - 0.75)) * sheet_m.x;
	float fold_v = abs(UV.y - 0.5) * sheet_m.y;
	float crease = exp(-min(fold_u, fold_v) / 0.0006);
	paper *= 1.0 - 0.13 * crease;
	vec3 col = clamp(paper * ink * soil * white_balance * brightness, 0.0, 1.0);
	ALBEDO = col * (1.0 - unshaded);
	EMISSION = col * unshaded;
	NORMAL_MAP = texture(fibre_tex, UV * sheet_m / 0.12).rgb;
	NORMAL_MAP_DEPTH = 0.4;
	ROUGHNESS = 0.82 - 0.1 * (1.0 - dot(ink, vec3(0.333)));
	SPECULAR = 0.35;
}
