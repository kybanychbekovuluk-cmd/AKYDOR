shader_type canvas_item;
// Fullscreen dark vignette that pulses red when the monster is close.

uniform float strength : hint_range(0.0, 2.0) = 1.1;
uniform float softness : hint_range(0.05, 1.0) = 0.42;
uniform vec4 edge_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float danger : hint_range(0.0, 1.0) = 0.0;
uniform vec4 danger_color : source_color = vec4(0.45, 0.0, 0.0, 1.0);
uniform float grain : hint_range(0.0, 0.4) = 0.06;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV - 0.5;
	float d = length(uv * vec2(1.0, 1.0)) * 1.4142;
	float v = smoothstep(1.0 - softness, 1.0, d) * strength;
	v = clamp(v, 0.0, 1.0);

	vec4 col = vec4(edge_color.rgb, v);
	col = mix(col, vec4(danger_color.rgb, 1.0), clamp(danger, 0.0, 1.0) * v);

	// faint animated film grain over everything
	float g = hash(uv * 900.0 + vec2(TIME * 37.0, TIME * 53.0)) - 0.5;
	col.a = clamp(col.a + abs(g) * grain, 0.0, 1.0);
	COLOR = col;
}