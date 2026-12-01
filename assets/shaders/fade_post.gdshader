// Post-elaborazione del mondo "che sbiadisce": desatura tutto un po', molto in una zona,
// e durante l'onda di colore riporta i colori dove è passata, con un fronte luminoso.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform float global_fade = 0.0;
uniform vec4 zone = vec4(0.0, 0.0, 0.0, 120.0);   // x0, x1 (pixel schermo), forza, sfumatura
uniform float wave_on = 0.0;
uniform float wave_x = 0.0;
uniform float wave_r = 0.0;
uniform vec2 screen_size = vec2(1280.0, 720.0);
uniform vec3 lantern = vec3(-9999.0, -9999.0, 0.0);  // la lanterna di Lumo ricorda i colori

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float px = SCREEN_UV.x * screen_size.x;
	float zf = smoothstep(zone.x - zone.w, zone.x, px) * (1.0 - smoothstep(zone.y, zone.y + zone.w, px)) * zone.z;
	float f = max(global_fade, zf);
	vec2 pp = SCREEN_UV * screen_size;
	f *= smoothstep(lantern.z * 0.45, lantern.z, distance(pp, lantern.xy));
	if (wave_on > 0.5) {
		float d = abs(px - wave_x);
		f *= smoothstep(wave_r - 90.0, wave_r + 30.0, d);
		float band = smoothstep(70.0, 0.0, abs(d - wave_r));
		c += vec3(1.0, 0.88, 0.62) * band * 0.4;
		c *= 1.0 + 0.08 * smoothstep(wave_r, 0.0, d);
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 faded = vec3(l) * vec3(0.97, 0.95, 1.02) * 0.88 + 0.07;
	COLOR = vec4(mix(c, faded, f), 1.0);
}
