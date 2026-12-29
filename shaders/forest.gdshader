// Trees: bark on the wood, baked sprays of leaves on the cards. Vertex alpha 0 wood, 1 leaf; rgb shade. INSTANCE_CUSTOM: r shade, g hue.
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/tiers.gdshaderinc"

uniform sampler2D spray : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D bark : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 young = vec3(1.0);
uniform vec3 old = vec3(1.0);
uniform mat4 to_map;
uniform float wet = 0.0;
uniform bool picture = false;  // the crossed cards that stand in for the tree far away
varying flat float gone;  // 0 the tree itself, 1 its picture
varying vec3 world;
varying vec3 tint;
varying vec4 haze;  // worked out per corner: a tree is small against the air

void vertex() {
	gone = smoothstep(reach_big.x, reach_big.y, distance(MODEL_MATRIX[3].xyz, eye_at.xyz) + 6.0 * INSTANCE_CUSTOM.r);
	if (picture ? gone <= 0.0 : gone >= 1.0) VERTEX = vec3(0.0);
	vec4 own = INSTANCE_CUSTOM;
	tint = mix(vec3(1.5), mix(young, old, own.g) * (0.70 + 0.6 * own.r), COLOR.a) * COLOR.rgb * 1.2;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 1.3 + world.x * 0.05 + world.z * 0.04) + 0.4 * sin(TIME * 3.1 + world.x * 0.7);
	VERTEX.x += sway * 0.0011 * VERTEX.y * VERTEX.y + COLOR.a * sin(TIME * 4.0 + dot(world, vec3(1.7))) * 0.025;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	haze = air(CAMERA_POSITION_WORLD, world, (to_map * vec4(world, 1.0)).xz, TIME);
}

void fragment() {
	if (gone > 0.0 && gone < 1.0 && (grain(FRAGCOORD.xy, TIME) < gone) != picture) discard;
	vec3 col;
	if (COLOR.a > 0.5) {
		vec4 s = texture(spray, UV);
		vec2 px = fwidth(UV) * vec2(textureSize(spray, 0));
		float mip = max(0.0, 0.5 * log2(max(dot(px, px), 1.0)));
		ALPHA = s.a * (1.0 + mip * 0.16);  // far leaves must not thin out
		ALPHA_SCISSOR_THRESHOLD = 0.42;
		col = s.rgb;
		BACKLIGHT = s.rgb * tint * 0.55;
	} else {
		col = texture(bark, UV).rgb;
	}
	ALBEDO = col * tint * mix(1.0, 0.72, wet);
	ROUGHNESS = mix(0.85, 0.55, wet);
	SPECULAR = 0.2;
	NORMAL = COLOR.a < 0.5 || FRONT_FACING ? NORMAL : -NORMAL;  // leaves are lit as part of the crown, whichever way they face
	FOG = haze;
}
