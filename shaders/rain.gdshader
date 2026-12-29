// Rain round the wagon, none inside it. Each instance finds its own place from its number, so nothing is moved by script.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform float amount = 0.0;
uniform float gone = 0.0;        // metres travelled
uniform bool follow = false;
uniform float ash = 0.0;         // 1: burnt flakes that sink slowly, a few of them still glowing
uniform float drip = 0.0;        // 1: drops off the edge of the cover instead
uniform vec3 half_wagon = vec3(1.28, 2.15, 1.78);
uniform float edge = 1.55;
uniform vec3 tint = vec3(0.5, 0.45, 0.42);
varying float show;
varying float ember;

float hash(uint n) {
	n = n * 747796405u + 2891336453u;
	n = ((n >> ((n >> 28u) + 4u)) ^ n) * 277803737u;
	return float((n >> 22u) ^ n) / 4294967295.0;
}

void vertex() {
	float id = float(INSTANCE_ID);
	uint u = uint(INSTANCE_ID) * 4u;  // the speed needs its own number: tied to the place, the rain gathers into bands
	vec3 r = vec3(hash(u), hash(u + 1u), hash(u + 2u));
	vec3 fall = normalize(vec3(-0.10, -1.0, 0.13));
	vec3 p;
	float tall;
	float wide;
	show = step(hash(u + 2000001u), amount);
	ember = step(0.90, hash(u + 3000001u));
	if (ash > 0.5) {
		vec3 box = vec3(30.0, 13.0, 30.0);
		float n = hash(u + 3u);
		p = r * box + vec3(0.55, -0.35 - 0.5 * n, 0.35) * TIME + vec3(sin(TIME * 0.7 + r.y * 40.0), 0.3 * sin(TIME * 1.3 + r.x * 40.0), cos(TIME * 0.6 + r.z * 40.0)) * 0.6;
		vec3 low = CAMERA_POSITION_WORLD - box * vec3(0.5, 0.35, 0.5);
		p = low + mod(p - low, box);
		fall = normalize(vec3(sin(TIME * 1.7 + r.x * 50.0), cos(TIME * 2.1 + r.y * 50.0), 0.4));
		tall = mix(0.012 + 0.030 * n * n, 0.012, ember);
		wide = tall * 0.7;
	} else if (drip > 0.5) {
		float t = fract(TIME * (0.5 + 0.5 * r.y) + r.x);
		float side = mod(id, 2.0) * 2.0 - 1.0;
		p = vec3(side * (half_wagon.x - 0.05), edge - 5.2 * t * t, (r.z - 0.5) * 2.0 * half_wagon.z);
		fall = vec3(0.0, -1.0, 0.0);
		tall = 0.014 + 0.10 * t;
		wide = 0.0035;
		show *= step(-0.95, p.y);
	} else {
		vec3 box = vec3(34.0, 13.0, 34.0);
		p = r * box + fall * TIME * (9.0 + 2.5 * hash(u + 3u));
		p.z += gone;
		if (follow) {
			vec3 low = CAMERA_POSITION_WORLD - box * vec3(0.5, 0.35, 0.5);
			p = low + mod(p - low, box);
		} else {
			p = mod(p, box) - vec3(box.x * 0.5, 1.2, box.z * 0.5);
		}
		tall = 0.30 + 0.25 * r.y;
		wide = 0.0055 + 0.0011 * length(follow ? p.xz - CAMERA_POSITION_WORLD.xz : p.xz) * 0.5;
		vec3 a = abs(p);
		if (!follow && a.x < half_wagon.x && a.z < half_wagon.z && p.y < half_wagon.y) show = 0.0;
	}
	vec3 look = normalize(p - CAMERA_POSITION_WORLD);
	vec3 side_way = normalize(cross(look, fall));
	VERTEX = p + side_way * VERTEX.x * wide + fall * VERTEX.y * tall;
	if (follow && distance(p, CAMERA_POSITION_WORLD) < 1.4) show = 0.0;
	VERTEX *= show;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	ALBEDO = tint;
	float soft = smoothstep(0.5, 0.0, abs(UV.y - 0.5));
	ALPHA = show * soft * mix(0.42, 0.6, drip);
	if (ash > 0.5) {
		ALBEDO = mix(tint, vec3(4.5, 0.75, 0.15), ember);
		ALPHA = show * 0.85;
	}
}
