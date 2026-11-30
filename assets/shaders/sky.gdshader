// Cielo: gradiente a tre colori guidato dall'ora, stelle che brillano di notte,
// nuvole dipinte che scorrono piano e si tingono con la luce del momento.
shader_type canvas_item;

uniform vec4 top_color : source_color;
uniform vec4 mid_color : source_color;
uniform vec4 low_color : source_color;
uniform vec4 cloud_color : source_color = vec4(1.0);
uniform float stars = 0.0;
uniform float overcast = 0.0;
uniform float cloud_offset = 0.0;
uniform sampler2D clouds : repeat_enable, filter_linear;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5453); }

void fragment() {
	float y = UV.y;
	vec3 c = y < 0.55 ? mix(top_color.rgb, mid_color.rgb, smoothstep(0.0, 0.55, y))
	                  : mix(mid_color.rgb, low_color.rgb, smoothstep(0.55, 1.0, y));
	// Stelle: celle casuali con scintillio, più rade verso l'orizzonte.
	vec2 g = UV * vec2(160.0, 90.0);
	vec2 cell = floor(g);
	float h = hash(cell);
	vec2 off = vec2(hash(cell + 3.1), hash(cell + 7.7));
	float d = length(fract(g) - off);
	float star = step(0.93, h) * smoothstep(0.12, 0.0, d) * (0.6 + 0.4 * sin(TIME * (1.0 + h * 3.0) + h * 40.0));
	c += vec3(1.0, 0.95, 0.85) * star * stars * (1.0 - overcast) * smoothstep(0.75, 0.2, y);
	// Nuvole: la texture copre la fascia alta del cielo.
	vec2 cuv = vec2(UV.x * 0.625 + cloud_offset, y / 0.6);
	if (cuv.y < 1.0) {
		vec4 cl = texture(clouds, cuv);
		vec3 tint = mix(cloud_color.rgb, vec3(0.55, 0.57, 0.62), overcast);
		c = mix(c, cl.rgb * tint, cl.a * (0.75 + overcast * 0.25));
	}
	// Coltre grigia quando piove o nevica.
	c = mix(c, vec3(0.5, 0.53, 0.6) * (0.6 + 0.4 * mid_color.rgb), overcast * 0.55);
	COLOR = vec4(c, 1.0);
}
