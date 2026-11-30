// Banco di nebbia che scivola lentamente; densità e colore arrivano dal meteo e dall'ora.
shader_type canvas_item;

uniform vec4 fog_color : source_color = vec4(1.0);
uniform float density = 0.0;
uniform float drift = 0.004;

void fragment() {
	float a = texture(TEXTURE, UV + vec2(TIME * drift, 0.0)).a;
	float b = texture(TEXTURE, UV * vec2(0.7, 1.0) + vec2(-TIME * drift * 0.6, 0.0)).a;
	COLOR = vec4(fog_color.rgb, (a * 0.6 + b * 0.4) * density * COLOR.a);
}
