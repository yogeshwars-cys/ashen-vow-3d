shader_type sky;
render_mode use_debanding;

uniform vec3 zenith_color : source_color = vec3(0.045, 0.008, 0.012);
uniform vec3 horizon_color : source_color = vec3(0.62, 0.16, 0.05);
uniform vec3 ground_color : source_color = vec3(0.03, 0.008, 0.008);
uniform vec3 sun_color : source_color = vec3(1.0, 0.38, 0.1);
uniform float sun_angular = 0.16;
uniform float cloud = 0.62;
uniform float smoke = 0.55;
uniform float grey = 0.0;
uniform vec3 cloud_tint = vec3(0.09, 0.025, 0.015);
uniform float under = 0.45;       // brightness just below the horizon, as a share of the horizon's
uniform float overcast_low = 0.0; // heavy banks of cloud all the way down to the horizon

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.07 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = dir.y;
	vec3 col;
	if (h < 0.0) {
		float share = AT_CUBEMAP_PASS ? min(under, 0.30) : under;  // what metal mirrors is dark ground
		col = mix(horizon_color * share, ground_color * (AT_CUBEMAP_PASS && under > 0.5 ? 0.25 : 1.0), clamp(-h * 2.4, 0.0, 1.0));
	} else {
		float t = pow(clamp(h, 0.0, 1.0), 0.55);
		col = mix(horizon_color, zenith_color, t);
	}
	vec2 stretch = dir.xz / max(abs(dir.y), 0.05);
	float bank = fbm(stretch * 0.12 + vec2(TIME * 0.004, 0.2));
	float smoke_mask = smoothstep(0.42, -0.08, h) * smoke;
	col = mix(col, col * vec3(0.28, 0.16, 0.13) + vec3(0.05, 0.01, 0.0), smoke_mask * bank);
	float cl = fbm(stretch * 0.28 + vec2(4.0, TIME * 0.003));
	float cloud_mask = smoothstep(0.42, 0.78, cl) * cloud * smoothstep(0.02, 0.28, h);
	col = mix(col, zenith_color * 1.6 + cloud_tint, cloud_mask);
	if (overcast_low > 0.0 && h > 0.0) {
		vec2 p = dir.xz / (h + 0.16);
		vec2 drift = vec2(TIME * 0.006, TIME * 0.004);
		float warp = fbm(p * 0.8 + drift);
		float a = fbm(p * vec2(1.3, 1.9) + warp * 1.7 + drift);
		float b = fbm(p * 3.6 + warp * 2.2 - drift * 2.0);
		float belly = smoothstep(0.30, 0.72, a * 0.72 + b * 0.28);
		vec3 dark = mix(horizon_color * 0.42, zenith_color * 0.75, clamp(h * 1.8, 0.0, 1.0));
		vec3 bright = mix(horizon_color * 1.12, horizon_color * 0.62, clamp(h * 1.6, 0.0, 1.0)) + cloud_tint * 0.4;
		col = mix(col, mix(bright, dark, belly), overcast_low * smoothstep(0.0, 0.10, h));
	}
	if (LIGHT0_ENABLED && grey < 0.99) {
		float ang = acos(clamp(dot(dir, normalize(LIGHT0_DIRECTION)), -1.0, 1.0));
		float disc = smoothstep(sun_angular, sun_angular * 0.42, ang);
		float halo = pow(clamp(1.0 - ang / 0.95, 0.0, 1.0), 2.4);
		col += sun_color * disc * 5.5;
		col += sun_color * halo * 1.15;
	}
	vec3 overcast = mix(vec3(0.55, 0.56, 0.58), vec3(0.74, 0.75, 0.77), clamp(h * 0.65 + 0.45, 0.0, 1.0));
	col = mix(col, overcast, grey);
	COLOR = col;
}
