// Hair, strand by strand: light slides along each one. TANGENT runs from root to tip, vertex colour is pigment and depth.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform float gain = 1.0;
uniform float wet = 0.0;
varying vec3 along;
varying float own;

void vertex() {
	along = (MODELVIEW_MATRIX * vec4(TANGENT.xyz, 0.0)).xyz;
	own = fract(sin(float(VERTEX_ID / 18) * 12.9898) * 43758.5);
	VERTEX.x += sin(TIME * 1.7 + own * 9.0 + VERTEX.y * 20.0) * 0.0009 * UV.y * UV.y;
}

void fragment() {
	ALBEDO = COLOR.rgb * gain * mix(1.0, 0.6, wet);
	ROUGHNESS = 0.6;
	BACKLIGHT = COLOR.rgb * 0.35;
	AO = clamp(dot(COLOR.rgb, vec3(4.0)), 0.25, 1.0);
	AO_LIGHT_AFFECT = 0.5;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}

float streak(vec3 t, vec3 h, float tight) {
	float d = dot(t, h);
	return pow(sqrt(max(1.0 - d * d, 0.0)), tight) * smoothstep(-1.0, 0.0, d);
}

void light() {
	vec3 t = normalize(along);
	vec3 h = normalize(LIGHT + VIEW);
	float tl = dot(t, LIGHT);
	float wrap = clamp((dot(NORMAL, LIGHT) + 0.45) / 1.45, 0.0, 1.0);
	float soft = sqrt(max(1.0 - tl * tl, 0.0)) * wrap;
	DIFFUSE_LIGHT += soft * ATTENUATION * LIGHT_COLOR / PI;
	float a = streak(normalize(t + NORMAL * (0.06 + own * 0.10)), h, 90.0) * 0.030;
	float b = streak(normalize(t - NORMAL * (0.12 + own * 0.12)), h, 28.0) * 0.050;
	SPECULAR_LIGHT += (vec3(a) + ALBEDO * b * 6.0) * wrap * ATTENUATION * LIGHT_COLOR;
}
