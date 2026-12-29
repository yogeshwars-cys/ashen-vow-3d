// How near things give way to far ones. Both are drawn for a while, each on the points the other leaves out; the upscaler blends them.
global uniform vec4 eye_at;       // where the player's eyes are; shadow maps have a camera of their own, so this is told
global uniform vec4 reach_big;    // metres: trees turn into pictures from, to; buildings turn into pictures from, to
global uniform vec4 reach_small;  // metres: opened buildings close from, to; small things go from, to

float grain(vec2 px, float time) {
	px = floor(px) + 5.588238 * mod(floor(time * 60.0), 64.0);
	return fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715))));
}
