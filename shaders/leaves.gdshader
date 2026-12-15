shader_type spatial;
// Feuillage texturé (cartes de feuilles Quaternius) pour MultiMesh : découpe alpha, teinte réglable,
// variation de teinte par zone, balancement au vent (même vent global que foliage.gdshader),
// lumière traversant les feuilles.
render_mode cull_disabled, diffuse_burley, specular_disabled;

global uniform float wind_strength;
global uniform vec3 season_foliage;     // teinte saisonnière (SeasonManager)
global uniform float season_snow;       // couverture de neige 0..1
global uniform float season_leafdrop;   // chute des feuilles 0..1 (arbres caducs seulement)

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float alpha_cut = 0.5;
uniform float sway_height = 6.0;   // hauteur de référence (m, espace objet)
uniform float sway_amount = 1.0;
uniform float deciduous = 0.0;     // 1 = arbre à feuilles caduques (perd ses feuilles en automne / hiver)   // 0 = rigide (buissons bas : mettre une petite valeur)

varying float hgt;
varying float zone;

void vertex() {
	hgt = clamp(VERTEX.y / sway_height, 0.0, 1.0);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	zone = fract(sin(dot(floor(wp.xz * 0.15), vec2(12.9898, 78.233))) * 43758.5453);
	float amp = (0.02 + wind_strength * 0.14) * hgt * hgt * sway_amount;
	VERTEX.x += sin(TIME * 1.3 + wp.x * 0.2 + wp.z * 0.15 + VERTEX.y * 0.8) * amp;
	VERTEX.z += cos(TIME * 1.1 + wp.z * 0.2 + VERTEX.y * 0.6) * amp * 0.7;
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	float h = fract(sin(dot(floor(UV * 23.0) + vec2(zone * 91.0), vec2(12.9898, 78.233))) * 43758.5453);
	float alpha_thr = alpha_cut;
	if (deciduous > 0.5 && h < season_leafdrop) {
		alpha_thr = 2.0;   // feuille tombée
	}
	ALPHA_SCISSOR_THRESHOLD = alpha_thr;
	ALPHA = t.a;
	vec3 c = t.rgb * tint * (0.82 + zone * 0.34);
	c *= mix(vec3(1.0), season_foliage, deciduous);
	c = mix(c, vec3(0.82, 0.88, 0.95), season_snow * 0.55 * (1.0 - 0.5 * deciduous));
	c *= 0.7 + 0.3 * hgt;   // base des arbres un peu plus sombre (fausse occlusion)
	ALBEDO = c;
	ROUGHNESS = 0.8;
	BACKLIGHT = c * vec3(0.55, 0.75, 0.3) * 0.5;
}
