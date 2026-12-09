shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Skin, cloth, glowing eyes and the stretching neck of the long-neck creature.
// Vertex data baked by the model generator:
//   COLOR.rgb = base colour
//   COLOR.a   = region tag: 0.00 body, 0.35 bio glow, 0.70 eye, 1.00 neck tube
//   UV.x      = how rigidly the vertex follows the head (0 torso .. 1 head)

// ---- driven from long_neck_model.gd every frame
uniform float stretch = 0.0;     // neck extension, metres (model space)
uniform float bend = 0.0;        // neck leans forward, metres
uniform float drop_y = 0.0;      // head sinks, metres
uniform float tilt = 0.0;        // head pitch, radians (positive = looks down)
uniform float sway = 0.0;        // sideways neck writhe, metres
uniform float look_x = 0.0;      // head pulled sideways toward what it hears, metres
uniform float walk_phase = 0.0;
uniform float leg_amp = 0.0;     // radians
uniform float arm_amp = 0.0;     // 0..2
uniform vec4 rig_head = vec4(0.0, 1.8, 0.0, 0.0);  // head centre at rest
uniform vec4 rig_body = vec4(0.0, 0.95, 0.0, 0.0); // x = leg axis, y = hip height, z = hip z, w = torso z

// ---- look
uniform vec3 skin_tint = vec3(1.0, 1.0, 1.0);
uniform vec3 cloth_tint = vec3(1.0, 1.0, 1.0);
uniform vec3 eye_color = vec3(0.8, 0.9, 1.0);
uniform vec3 bio_color = vec3(0.5, 0.9, 0.2);
uniform vec3 rim_color = vec3(0.12, 0.16, 0.24);
uniform float eye_energy = 3.0;
uniform float bio_energy = 1.2;
uniform float wetness = 1.0;

varying vec3 v_pos;
varying vec4 v_col;

void vertex() {
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	v_pos = VERTEX;
	v_col = COLOR;

	float w = UV.x;
	float is_neck = step(0.85, COLOR.a);
	float head_w = w * (1.0 - is_neck);

	// ---- legs swing about the hips, opposite sides in opposite phase
	float side = clamp((VERTEX.x - rig_body.x) / 0.12, -1.0, 1.0);
	float leg_w = (1.0 - smoothstep(rig_body.y - 0.25, rig_body.y, VERTEX.y)) * abs(side);
	float la = leg_amp * sin(walk_phase) * side * leg_w;
	float ly = p.y - rig_body.y;
	float lz = p.z - rig_body.z;
	p.y = rig_body.y + ly * cos(la) - lz * sin(la);
	p.z = rig_body.z + ly * sin(la) + lz * cos(la);

	// ---- arms writhe, more the further they reach from the torso
	float reach = abs(VERTEX.z - rig_body.w);
	float arm_m = smoothstep(0.10, 0.50, reach) * smoothstep(rig_body.y + 0.05, rig_body.y + 0.25, VERTEX.y) * (1.0 - w);
	p.y += sin(TIME * 2.1 + VERTEX.z * 5.0 + sign(VERTEX.x) * 1.7) * 0.06 * arm_amp * arm_m;
	p.x += cos(TIME * 1.6 + VERTEX.z * 4.0) * 0.04 * arm_amp * arm_m;

	// ---- neck: stretch, lean forward, sink and writhe
	p.y += (stretch - drop_y) * w;
	p.z -= bend * w * w;
	p.x += sway * (sin(TIME * 1.9 + p.y * 6.0) * (1.0 - w) * w * 3.0 + 0.4 * w * sin(TIME * 1.3));
	p.x -= look_x * w;

	// ---- head pitch about the head's moved centre
	vec3 hc = vec3(rig_head.x, rig_head.y + stretch - drop_y, rig_head.z - bend);
	float a = -tilt * head_w;
	float ca = cos(a);
	float sa = sin(a);
	float ry = p.y - hc.y;
	float rz = p.z - hc.z;
	p.y = hc.y + ry * ca - rz * sa;
	p.z = hc.z + ry * sa + rz * ca;
	n = vec3(n.x, n.y * ca - n.z * sa, n.y * sa + n.z * ca);

	VERTEX = p;
	NORMAL = normalize(n);
}

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash13(i);
	float n100 = hash13(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash13(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash13(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash13(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash13(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash13(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash13(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(n000, n100, f.x), mix(n010, n110, f.x), f.y),
			mix(mix(n001, n101, f.x), mix(n011, n111, f.x), f.y), f.z);
}

void fragment() {
	float tag = v_col.a;
	float bio = step(0.2, tag) * (1.0 - step(0.5, tag));
	float eye = step(0.5, tag) * (1.0 - step(0.85, tag));
	float neck = step(0.85, tag);

	vec3 base = v_col.rgb;
	float lum = dot(base, vec3(0.3333));
	float skin = smoothstep(0.2, 0.38, lum);          // pale parts are flesh, dark parts are cloth

	float n1 = vnoise(v_pos * 7.0);
	float n2 = vnoise(v_pos * 26.0);
	float mott = n1 * 0.65 + n2 * 0.35;

	// mottled, bruised flesh with dark veins
	vec3 skin_col = base * skin_tint * (0.45 + 0.95 * mott);
	skin_col = mix(skin_col, vec3(0.20, 0.05, 0.10), smoothstep(0.62, 0.90, vnoise(v_pos * 4.0 + 7.3)) * 0.55);
	float vn = vnoise(v_pos * 15.0 + 3.1);
	float vein = smoothstep(0.88, 1.0, 1.0 - abs(vn * 2.0 - 1.0));
	skin_col = mix(skin_col, vec3(0.13, 0.015, 0.03), vein * 0.7);

	vec3 cloth_col = base * cloth_tint * (0.5 + 0.8 * n2);
	vec3 col = mix(cloth_col, skin_col, skin);

	// the neck is all tendon: long wet striations
	float ang = atan(v_pos.z - rig_head.z, v_pos.x - rig_head.x);
	float tendon = 0.5 + 0.5 * sin(ang * 6.0 + sin(v_pos.y * 22.0) * 0.8);
	col = mix(col, skin_col * (0.55 + 0.6 * tendon), neck);

	ALBEDO = mix(col, vec3(0.02), eye);
	METALLIC = 0.0;
	float wet_k = clamp(max(skin, neck) * wetness * (0.4 + 0.6 * n1), 0.0, 1.0);
	ROUGHNESS = mix(0.82, 0.30, wet_k);
	ROUGHNESS = mix(ROUGHNESS, 0.12, eye);
	SPECULAR = 0.55;

	float pulse = 0.65 + 0.35 * sin(TIME * 2.6 + v_pos.y * 9.0);
	float fres = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	EMISSION = eye_color * eye_energy * eye
			+ bio_color * bio_energy * bio * pulse
			+ rim_color * fres * 0.6;
}
