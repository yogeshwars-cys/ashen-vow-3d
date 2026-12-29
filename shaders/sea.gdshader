shader_type spatial;
#include "res://shaders/air.gdshaderinc"
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
varying vec3 world;
varying vec2 at;

void vertex() {
	at = VERTEX.xz;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float a = texture(cloud, at / 90.0 + TIME * 0.004).r - 0.5;
	float b = texture(cloud, at.yx / 37.0 - TIME * 0.006).r - 0.5;
	ALBEDO = vec3(0.018, 0.020, 0.022);
	ROUGHNESS = 0.22;
	SPECULAR = 0.5;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(a * 0.25, 0.0, b * 0.25, 0.0)).xyz);
	FOG = air(CAMERA_POSITION_WORLD, world, at, TIME);
}
