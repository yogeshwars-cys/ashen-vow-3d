// The sky over Atarax: heavy cloud in two decks, torn open low in one place so the light comes from behind whatever stands there.
shader_type sky;
render_mode use_debanding;

uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform vec3 toward = vec3(0.0, 0.05, -1.0);   // where the sky is torn open
uniform vec3 glow_color = vec3(0.9, 0.5, 0.25);  // light through the tear
uniform vec3 low_color = vec3(0.35, 0.25, 0.18); // near the horizon, away from the light
uniform vec3 high_color = vec3(0.10, 0.09, 0.09);
uniform vec3 dark_color = vec3(0.05, 0.04, 0.04); // bellies of the clouds
uniform vec3 ground_color = vec3(0.06, 0.05, 0.04);
uniform float open = 1.0;  // how wide the tear is
uniform float haze = 0.6;  // how far the haze climbs up the sky
uniform float flash = 0.0; // far lightning
// Over the open land every place has a sky of its own: x grey rain, y orange, z blood red. The columns below are in that order.
uniform float zoned = 0.0;
uniform sampler2D zones : repeat_disable, filter_linear;
uniform vec2 stand;   // where one stands, in metres
uniform float across = 5120.0;
uniform vec3 here = vec3(1.0, 0.0, 0.0);
uniform mat3 glows;
uniform mat3 lows;
uniform mat3 highs;
uniform mat3 darks;

float deck(vec2 p, float t) {
	vec2 w = vec2(texture(cloud, p * 0.11 + t * 0.6).r, texture(cloud, p.yx * 0.13 - t * 0.4).r) - 0.5;
	p += w * 1.1;
	float v = texture(cloud, p * 0.16 + t).r * 0.50;
	v += texture(cloud, p * 0.37 - t * 1.3).r * 0.27;
	v += texture(cloud, p.yx * 0.83 + t * 1.7).r * 0.15;
	v += texture(cloud, p * 1.9 - t * 2.0).r * 0.08;
	return clamp((v - 0.5) * 1.75 + 0.5, 0.0, 1.0);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = max(d.y, 0.0);
	vec3 glow_c = glow_color;
	vec3 low_c = low_color;
	vec3 high_c = high_color;
	vec3 dark_c = dark_color;
	if (zoned > 0.5) {
		vec3 z = texture(zones, (stand + d.xz / (h + 0.13) * 300.0) / across + 0.5).rgb;
		z = mix(z, here, 0.92 * here.x);  // from under the rain the other skies cannot be seen
		z /= z.x + z.y + z.z + 1e-4;
		glow_c = glows * z;
		low_c = lows * z;
		high_c = highs * z;
		dark_c = darks * z;
	}
	vec3 to = normalize(toward);
	vec2 flat_d = normalize(d.xz + 1e-5);
	float along = dot(flat_d, normalize(to.xz)) * 0.5 + 0.5;  // 1 toward the light
	float near = max(dot(d, to), 0.0);
	float t = TIME * 0.0016;
	// two decks: a high grey one and torn banks under it
	vec2 p = d.xz / (h + 0.13);
	float high = deck(p * 0.55 + 3.0, t * 0.5);
	float low = deck(p * vec2(0.95, 1.15), t);
	vec2 s = normalize(to.xz) * 0.16;
	float lit = clamp((low - deck(p * vec2(0.95, 1.15) + s, t)) * 5.0 + 0.45, 0.0, 1.0);  // edges that face the light
	float bank = smoothstep(0.40, 0.66, low);
	float gap = pow(near, 9.0) * 0.55 + pow(near, 60.0) * 0.7;
	vec3 back = mix(mix(low_c, high_c, smoothstep(0.0, 0.55, h)), low_c, 0.35 * high);
	back *= 0.72 + 0.7 * high;
	back += glow_c * gap * open * (0.55 + 0.9 * high);
	vec3 belly = mix(dark_c, low_c * 0.55, smoothstep(0.35, 0.0, h));
	vec3 rim = mix(low_c * 0.95, glow_c, pow(near, 4.0) * open);
	vec3 front = mix(belly, rim, lit * (0.30 + 0.70 * pow(along, 2.0)) * (1.0 - 0.55 * bank));
	front += glow_c * pow(near, 14.0) * 0.18 * open;
	vec3 col = mix(back, front, bank * smoothstep(0.0, 0.12, h) * 0.93);
	// haze gathers toward the horizon, warm on the side of the light
	vec3 veil = mix(low_c, glow_c * 0.75 + low_c * 0.3, pow(along, 5.0) * open * 0.75);
	col = mix(col, veil, exp(-h / (0.055 + 0.10 * haze)) * (0.60 + 0.38 * haze));
	col += vec3(0.75, 0.62, 0.66) * flash * (0.25 + 1.6 * low * low) * pow(max(dot(d, normalize(to + vec3(0.5, 0.25, 0.0))), 0.0), 5.0);
	if (d.y < 0.0) {
		float share = AT_CUBEMAP_PASS ? 0.28 : 1.0;
		col = mix(veil * share, ground_color * share, clamp(-d.y * 3.0, 0.0, 1.0));
	}
	COLOR = col;
}
