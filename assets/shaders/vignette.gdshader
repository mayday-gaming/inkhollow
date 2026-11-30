// Vignettatura calda: incornicia la scena come le pagine di un libro illustrato.
shader_type canvas_item;

uniform vec4 tint : source_color = vec4(0.16, 0.10, 0.18, 1.0);
uniform float intensity = 0.55;
uniform float softness = 0.55;

void fragment() {
	vec2 p = UV - 0.5;
	p.x *= 1.4;
	float v = smoothstep(0.75 - softness, 0.95, length(p) * 1.25);
	COLOR = vec4(tint.rgb, v * intensity);
}
