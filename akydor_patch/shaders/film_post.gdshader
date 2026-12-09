shader_type canvas_item;

// Full-screen film look: grain, a touch of chromatic aberration toward the
// edges, and a slow breathing of the image when the creature is close.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float grain = 0.05;
uniform float aberration = 1.0;
uniform float danger = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - vec2(0.5);
	float r2 = dot(c, c);
	float amt = (0.0012 + 0.0045 * danger) * aberration * r2 * 4.0;
	vec2 off = c * amt * 6.0;
	vec3 col;
	col.r = texture(screen_tex, uv + off).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - off).b;

	vec2 px = floor(uv / SCREEN_PIXEL_SIZE);
	float n = hash12(px + vec2(floor(TIME * 24.0) * 17.0, floor(TIME * 24.0) * 31.0));
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	// grain is strongest in the shadows, where film grain lives
	col += (n - 0.5) * grain * (1.15 - lum) * (1.0 + danger * 0.8);
	COLOR = vec4(col, 1.0);
}
