// The breath of the swamp: sheets of low, foul mist that crawl over the water.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
#include "res://shaders/air.gdshaderinc"
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 tint : source_color = vec3(0.34, 0.36, 0.25);
uniform float thick = 1.0;
varying vec3 world;

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float z = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float behind = -v.z / v.w + VERTEX.z;  // metres between the sheet and what stands behind it
	float d = length(world - CAMERA_POSITION_WORLD);
	vec2 p = world.xz + world.y * 17.0;
	float n = texture(cloud, p / 31.0 + TIME * vec2(0.006, 0.003)).r * 0.6 + texture(cloud, p.yx / 11.0 - TIME * vec2(0.004, 0.009)).r * 0.4;
	vec2 e = abs(UV - 0.5) * 2.0;
	float rim = 1.0 - smoothstep(0.55, 1.0, length(e));
	ALBEDO = tint * 0.34;
	ALPHA = smoothstep(0.52, 0.78, n) * rim * smoothstep(0.0, 1.6, behind) * smoothstep(1.0, 7.0, d) * 0.36 * thick * smoothstep(0.02, 0.10, abs(dot(normalize(world - CAMERA_POSITION_WORLD), vec3(0.0, 1.0, 0.0))));
	FOG = air(CAMERA_POSITION_WORLD, world, world.xz, TIME);
}
