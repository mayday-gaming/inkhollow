// Controluce: un bordo di luce calda sul lato del personaggio rivolto al sole.
// Il bordo si ricava dall'alfa della texture: un pixel è "bordo" se, spostandosi
// verso la luce, si esce dalla sagoma.
shader_type canvas_item;

uniform vec2 light_dir = vec2(1.0, -0.3);
uniform vec4 rim_color : source_color = vec4(1.0, 0.82, 0.58, 1.0);
uniform float strength = 0.8;
uniform float width = 6.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 d = normalize(light_dir + vec2(0.0001)) * TEXTURE_PIXEL_SIZE * width;
	float a1 = texture(TEXTURE, UV + d).a;
	float a2 = texture(TEXTURE, UV + d * 2.0).a;
	float rim = c.a * (1.0 - min(a1, a2));
	c.rgb = mix(c.rgb, rim_color.rgb, clamp(rim * strength, 0.0, 1.0));
	COLOR = c * COLOR;
}
