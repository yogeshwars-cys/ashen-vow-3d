// The cut line where the blade's plane meets the world, plus the filament through the crosshair. Adds light only.
shader_type spatial;
render_mode unshaded, blend_add, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec2 stroke = vec2(1.0, 0.0);
uniform float amount = 0.0;
uniform float reach = 3.2;
uniform float slash = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	vec2 ndc = SCREEN_UV * 2.0 - 1.0;
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(ndc, raw, 1.0);
	vec3 p = v.xyz / v.w;
	vec3 plane_n = normalize(cross(vec3(0.0, 0.0, -1.0), vec3(stroke, 0.0)));
	float dist = length(p);
	float off = abs(dot(p, plane_n));
	float inside = raw > 0.9 ? 0.0 : 1.0 - smoothstep(reach * 0.85, reach * 1.15, dist);
	float geo = (1.0 - smoothstep(0.004, 0.014, off)) * inside + (1.0 - smoothstep(0.0, 0.11, off)) * inside * 0.16;
	// filament: the same plane seen edge-on is a straight line on screen
	vec2 sc = ndc * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, -1.0);
	vec2 dir = normalize(stroke);
	float across = abs(dot(sc, vec2(-dir.y, dir.x)));
	float along = abs(dot(sc, dir));
	float fil = (1.0 - smoothstep(0.0010, 0.0032, across)) * (1.0 - smoothstep(0.35, 1.25, along)) * 0.85;
	fil += (1.0 - smoothstep(0.0, 0.05, across)) * (1.0 - smoothstep(0.1, 1.1, along)) * 0.07;
	float flash = (1.0 - smoothstep(0.002, 0.004 + 0.06 * slash, across)) * slash;
	float hands = raw > 0.9 ? 0.25 : 1.0;
	fil *= hands;
	ALBEDO = vec3(1.0, 0.83, 0.52) * (geo * 1.6 + fil) + vec3(1.0, 0.95, 0.84) * flash * 1.8;
	ALPHA = amount;
}
