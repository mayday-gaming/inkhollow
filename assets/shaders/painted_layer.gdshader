// Livello dipinto della parallasse: foschia atmosferica che cambia con l'ora
// (più lontano = più velato) e, per il primo piano, ondeggiamento nel vento.
shader_type canvas_item;

global uniform float wind_strength;
uniform vec4 haze_color : source_color = vec4(1.0);
uniform float haze = 0.0;
uniform float sway = 0.0;
uniform float sway_speed = 1.1;
uniform float sway_freq = 9.0;

void fragment() {
	vec2 uv = UV;
	if (sway > 0.0) {
		float h = 1.0 - uv.y;
		float s = sway * (1.0 + wind_strength * 2.5);
		uv.x += sin(TIME * sway_speed * (1.0 + wind_strength) + uv.x * sway_freq) * s * h * h;
	}
	vec4 c = texture(TEXTURE, uv);
	c.rgb = mix(c.rgb, haze_color.rgb, haze);
	COLOR = c * COLOR;
}
