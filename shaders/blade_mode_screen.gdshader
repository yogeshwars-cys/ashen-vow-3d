// Grade for blade mode: charcoal and bone, but reds, golds and embers keep their colour. Also hurt and absolution flashes.
shader_type canvas_item;

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float amount = 0.0;
uniform float smear = 0.0;
uniform vec2 stroke = vec2(1.0, 0.0);
uniform float flash = 0.0;
uniform float hurt = 0.0;
uniform float low = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = length(c * vec2(1.0, 0.72));
	vec3 col = texture(screen, uv).rgb;
	if (smear > 0.001) {
		vec2 step_uv = vec2(stroke.x, -stroke.y) * smear * 0.018 * smoothstep(0.08, 0.5, r);
		for (int i = 1; i < 6; i++) {
			col += texture(screen, uv + step_uv * float(i)).rgb + texture(screen, uv - step_uv * float(i)).rgb;
		}
		col /= 11.0;
	}
	float l = dot(col, vec3(0.3, 0.59, 0.11));
	float red = smoothstep(0.52, 0.30, col.g / max(col.r, 0.001)) * smoothstep(0.10, 0.30, col.r);
	float gold = smoothstep(0.72, 0.95, col.r) * smoothstep(0.75, 0.45, col.b / max(col.r, 0.001));
	float warm = clamp(red + gold, 0.0, 1.0);
	vec3 bone = mix(vec3(0.03, 0.033, 0.04), vec3(0.93, 0.89, 0.82), pow(clamp(l * 1.18, 0.0, 1.0), 0.86));
	vec3 graded = mix(bone * (0.25 + l * 0.95), col * vec3(1.25, 0.95, 0.85), warm);
	graded *= 1.0 - smoothstep(0.34, 0.74, r) * 0.72;
	col = mix(col, graded, amount);
	float rim = smoothstep(0.30, 0.68, r);
	col = mix(col, vec3(0.30, 0.0, 0.0), rim * clamp(hurt + low * (0.35 + 0.15 * sin(TIME * 5.0)), 0.0, 0.85));
	col = mix(col, vec3(1.0, 0.83, 0.5), flash * (0.55 + 0.45 * (1.0 - r)));
	COLOR = vec4(col, 1.0);
}
