// Piattaforma d'inchiostro: esiste solo vicino alla lanterna di Lumo.
// `reveal` 0..1 la fa emergere come un disegno che si ripassa a penna.
shader_type canvas_item;

uniform float reveal = 0.0;
uniform vec4 ink : source_color = vec4(0.16, 0.22, 0.45, 1.0);
uniform vec4 glint : source_color = vec4(0.75, 0.88, 1.0, 1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	vec3 col = mix(ink.rgb, glint.rgb, smoothstep(0.35, 0.75, lum));
	float edge = 1.0 - smoothstep(0.0, 0.5, texture(TEXTURE, UV + vec2(0.0, 0.08)).a);
	col += glint.rgb * edge * 0.6 * (0.6 + 0.4 * sin(TIME * 3.0 + UV.x * 12.0));
	float n = hash(floor(UV * vec2(60.0, 8.0)));
	float a = c.a * smoothstep(n - 0.1, n + 0.1, reveal * 1.2);
	COLOR = vec4(col, a * 0.95);
}
