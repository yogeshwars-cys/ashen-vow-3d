// The wagon's cover: waxed canvas, stained, a little light coming through, never quite still.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grime : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wind = 1.0;
uniform float through = 1.0;
varying vec3 at;

void vertex() {
	at = VERTEX;
	float loose = COLOR.r;  // tied down along the hoops
	float w = sin(TIME * 3.1 + VERTEX.z * 4.0 + VERTEX.x * 3.0) + 0.6 * sin(TIME * 7.3 + VERTEX.z * 9.0);
	VERTEX += NORMAL * w * 0.011 * loose * wind;
}

void fragment() {
	vec2 uv = vec2(at.z, at.x + at.y);
	float stain = texture(grime, uv * 0.33).r;
	float fine = texture(grime, uv * 1.9).r;
	float thread = 0.5 + 0.25 * sin(uv.x * 1500.0) + 0.25 * sin(uv.y * 1500.0);
	float close = smoothstep(2.4, 0.6, length(VERTEX));
	vec3 col = mix(vec3(0.17, 0.155, 0.13), vec3(0.075, 0.066, 0.055), smoothstep(0.35, 0.75, stain));
	col *= 0.75 + 0.5 * fine;
	col *= mix(1.0, 0.8 + 0.4 * thread, close * 0.6);
	ALBEDO = col * mix(0.55, 1.0, through);
	ROUGHNESS = 0.94;
	SPECULAR = 0.2;
	BACKLIGHT = vec3(0.10, 0.095, 0.085) * through;
}
