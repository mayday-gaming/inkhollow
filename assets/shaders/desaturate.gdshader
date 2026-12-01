// Sbiadisce uno sprite verso il grigio-polvere (amount 0 = colori pieni).
shader_type canvas_item;

uniform float amount = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(c.rgb, vec3(l) * vec3(0.96, 0.94, 1.0) * 0.92 + 0.06, amount);
	COLOR = c * COLOR;
}
