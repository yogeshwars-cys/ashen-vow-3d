// The air of Atarax. Everything that stands in the land shares it, so distance reads the same on rock, roof and spire.
// Haze thickens evenly with distance, one colour toward the light and another away from it; mist lies in low ground and moves.
global uniform vec4 air_near;    // colour of the haze away from the light; a = metres at which two thirds of a thing is lost
global uniform vec4 air_far;     // colour of the haze toward the light; a = how narrow that side is
global uniform vec4 air_light;   // direction to the light in the scene (flat); a = metres of clear air before the haze begins
global uniform vec4 mist;        // colour of the low mist; a = how thick (per metre at its floor)
global uniform vec4 mist_shape;  // x = floor height in the scene, y = metres over which it thins out, z = drift

float air_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float air_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(air_hash(i), air_hash(i + vec2(1.0, 0.0)), f.x), mix(air_hash(i + vec2(0.0, 1.0)), air_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// What to put in FOG: colour and share. `eye` and `at` are places in the scene; `ground_at` is the place on the map, so the mist stays with the land.
vec4 air(vec3 eye, vec3 at, vec2 ground_at, float time) {
	vec3 way = at - eye;
	float far = length(way);
	float haze = 1.0 - exp(-pow(max(far - air_light.a, 0.0) / air_near.a, 1.25));
	haze *= mix(1.0, 0.66, smoothstep(60.0, 520.0, at.y));  // high things stand clearer
	float sunward = pow(clamp(dot(normalize(way.xz + 1e-4), air_light.xz) * 0.5 + 0.5, 0.0, 1.0), air_far.a);
	vec3 col = mix(air_near.rgb, air_far.rgb, sunward);
	float thin = mist_shape.y;
	float rise = way.y / thin;
	float slab = abs(rise) < 0.001 ? 1.0 : (1.0 - exp(-rise)) / rise;
	vec2 drift = vec2(time * 3.0, time * 1.3) * mist_shape.z;
	float puff = air_noise((ground_at + drift) / 230.0) * 0.6 + air_noise((ground_at - drift * 0.6) / 81.0) * 0.4;
	float low = mist.a * exp(-max(eye.y - mist_shape.x, -40.0) / thin) * slab * max(far - air_light.a, 0.0) * (0.15 + 3.2 * puff * puff * puff);
	float lost = 1.0 - exp(-low);
	return vec4(mix(col, mix(mist.rgb, air_far.rgb, sunward * 0.6), lost * (1.0 - haze * 0.7)), 1.0 - (1.0 - haze) * (1.0 - lost));
}
