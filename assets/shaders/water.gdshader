// Acqua del ruscello: superficie mossa, trasparenza che si scurisce in profondità,
// riflessi del tramonto che scorrono.
shader_type canvas_item;

uniform vec4 shallow : source_color = vec4(0.62, 0.78, 0.80, 0.45);
uniform vec4 deep : source_color = vec4(0.22, 0.38, 0.45, 0.78);
uniform vec4 sparkle : source_color = vec4(1.0, 0.86, 0.68, 1.0);
uniform vec2 origin = vec2(0.0);      // angolo in alto a sinistra della superficie
uniform float height_px = 68.0;

varying vec2 local_pos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec2 px = local_pos - origin + vec2(0.0, 6.0);
	float wave = 3.0 + sin(px.x * 0.06 + TIME * 1.8) * 1.6 + sin(px.x * 0.13 - TIME * 1.1) * 0.9;
	if (px.y < wave) {
		discard;
	}
	float d = clamp((px.y - wave) / height_px, 0.0, 1.0);
	vec4 c = mix(shallow, deep, d);
	float line = smoothstep(2.2, 0.0, abs(px.y - wave - 1.0));
	c.rgb = mix(c.rgb, sparkle.rgb, line * 0.6);
	vec2 cell = floor(vec2(px.x * 0.08 + TIME * 0.6, px.y * 0.25));
	float s = step(0.965, hash(cell)) * (1.0 - d) * (0.5 + 0.5 * sin(TIME * 3.0 + hash(cell) * 6.28));
	c.rgb += sparkle.rgb * s * 0.5;
	COLOR = c;
}
