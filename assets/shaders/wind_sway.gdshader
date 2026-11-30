// Vento su erba e foglie: la parte alta della texture ondeggia, la base resta ferma.
shader_type canvas_item;

uniform float strength = 0.01;
uniform float speed = 1.2;
uniform float frequency = 6.0;
uniform float phase = 0.0;

void fragment() {
	vec2 uv = UV;
	float h = 1.0 - uv.y;
	float gust = 0.6 + 0.4 * sin(TIME * speed * 0.37 + phase);
	uv.x += sin(TIME * speed + uv.x * frequency + phase) * strength * h * h * gust;
	COLOR = texture(TEXTURE, uv) * COLOR;
}
