// Dead grass over all of Atarax, its colour taken from the ground it stands on, so that it ends without an edge.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
#include "res://shaders/underfoot.gdshaderinc"
uniform sampler2D blight : repeat_enable, filter_linear_mipmap;

uniform sampler2D heath_a : source_color, repeat_enable, filter_linear_mipmap;
uniform float tall = 0.42;
varying vec3 tint;
varying float up_blade;

void vertex() {
	vec4 kind;
	vec3 up;
	vec4 own = COLOR;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec4 at = stand(o, eye_at.xyz, kind, up);
	at.w *= clamp((share - own.b) * 8.0 + 1.0, 0.0, 1.0);
	float patchy = textureLod(cloud, at.xz / 23.0, 0.0).r;
	float road = smoothstep(0.12, 0.42, kind.r);
	float size = at.w * (1.0 - road) * smoothstep(0.62, 0.80, up.y) * smoothstep(1.2, 3.0, at.y) * mix(1.0, 0.55, kind.g) * smoothstep(0.18, 0.55, patchy + own.r * 0.35);
	vec3 ahead = at.xyz - eye_at.xyz;
	up_blade = UV.y;
	if (size < 0.12 || dot(ahead, INV_VIEW_MATRIX[2].xyz) > 1.5) {
		VERTEX = at.xyz;
	} else {
		float big = textureLod(cloud, at.xz / 340.0, 0.0).r * 0.6 + textureLod(cloud, at.zx / 97.0, 0.0).r * 0.4;
		vec3 c = textureLod(heath_a, at.xz / 2.4, 5.0).rgb * mix(vec3(0.72, 0.74, 0.66), vec3(1.25, 1.12, 0.90), big);
		c = mix(c, c * vec3(1.22, 0.78, 0.54), smoothstep(0.50, 0.70, textureLod(cloud, at.zx / 210.0 + 0.3, 0.0).r) * 0.65);
		c = mix(c, vec3(dot(c, vec3(0.4))) * vec3(1.0, 0.93, 0.74), 0.55) * 0.72;
		c *= mix(vec3(1.0), vec3(0.42, 0.36, 0.34), smoothstep(0.50, 0.68, textureLod(blight, at.xz / 97.0 + 0.4, 0.0).r * 0.75 + textureLod(blight, at.zx / 13.0, 0.0).r * 0.25));
		tint = c * mix(vec3(0.95, 1.0, 0.85), vec3(1.75, 1.55, 1.10), own.g) * mix(0.30, 1.0, kind.b) * mix(0.50, 1.10, kind.a);
		vec3 v = (VERTEX - o) * vec3(1.0, size * tall * (0.55 + 0.9 * own.r) * (0.6 + 0.8 * patchy), 1.0);
		float bend = v.y * v.y;
		float gust = textureLod(cloud, at.xz / 60.0 - vec2(TIME * 0.06, TIME * 0.03), 1.0).r;
		v.xz += vec2(0.8, 0.45) * bend * (gust * 1.7 - 0.35) + sin(TIME * vec2(4.1, 3.3) + at.zx * 1.3) * 0.05 * bend;
		float feet = 1.0 - smoothstep(0.15, 0.85, length(ahead.xz));
		v.xz += normalize(ahead.xz + 1e-4) * feet * v.y * 0.8;
		v.y *= 1.0 - feet * 0.6;
		VERTEX = at.xyz + v - vec3(0.0, 0.02, 0.0);
		NORMAL = normalize(mix(NORMAL, up, 0.8));
		haze = air(CAMERA_POSITION_WORLD, VERTEX, at.xz, TIME);
	}
}

void fragment() {
	ALBEDO = tint * mix(0.35, 1.15, up_blade) * mix(1.0, 0.72, wet);
	ROUGHNESS = mix(0.95, 0.6, wet);
	SPECULAR = 0.12;
	BACKLIGHT = tint * 0.45 * up_blade;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.6));
	FOG = haze;
}
