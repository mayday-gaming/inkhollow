// Vento su erba e foglie: la parte alta della texture ondeggia, la base resta ferma.
// Il vento del meteo (wind_strength) rende l'oscillazione più ampia e veloce.
shader_type canvas_item;

global uniform float wind_strength;
uniform float strength = 0.01;
uniform float speed = 1.2;
uniform float frequency = 6.0;
uniform float phase = 0.0;

void fragment() {
	vec2 uv = UV;
	float h = 1.0 - uv.y;
	float gust = 0.6 + 0.4 * sin(TIME * speed * 0.37 + phase);
	float s = strength * (1.0 + wind_strength * 2.2);
	uv.x += sin(TIME * speed * (1.0 + wind_strength) + uv.x * frequency + phase) * s * h * h * gust;
	COLOR = texture(TEXTURE, uv) * COLOR;
}
