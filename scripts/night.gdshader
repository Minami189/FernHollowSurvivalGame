shader_type canvas_item;
uniform vec2 hearth;
uniform vec3 lights[128];
uniform int count;
uniform vec2 viewport_size;
uniform float radius;
uniform float darkness;
uniform float lit;
uniform float morning;
void fragment() {
	vec2 pixel = UV * viewport_size;
	float d = distance(pixel, hearth) / radius;
	// Each source removes a fraction of the remaining darkness.
	float shadow = mix(1.0, smoothstep(0.12, 1.39, d), lit);
	float cool = mix(1.0, smoothstep(0.0, 1.02, d), lit);
	for (int i = 0; i < count; i++) {
		float r = distance(pixel, lights[i].xy) / abs(lights[i].z);
		shadow *= smoothstep(0.12, 1.39, r);
		// A negative radius marks a hearth with the starter fire's full glow.
		cool *= mix(lights[i].z < 0.0 ? 0.0 : 0.45, 1.0, smoothstep(0.0, 1.02, r));
	}

	float shade = darkness * 0.94 * shadow;
	float glow = 0.29 * (1.0 - cool);
	vec2 p = floor((pixel - hearth) * 0.5);
	float stripe = fract((p.x + p.y * 0.62) / 166.0);
	float sun = 1.0 - smoothstep(0.07, 0.19, abs(stripe - 0.55));
	sun += 0.55 * (1.0 - smoothstep(0.01, 0.04, abs(stripe - 0.78)));
	float warmth = morning * (1.0 - darkness) * (0.035 + 0.065 * sun);

	// Composite the tints by opacity so a dim halo cannot recolor the shadows.
	shade *= (1.0 - glow) * (1.0 - warmth);
	glow *= 1.0 - warmth;
	float alpha = shade + glow + warmth;
	vec3 tint = vec3(0.016, 0.009, 0.095) * shade
		+ vec3(1.0, 0.37, 0.07) * glow + vec3(1.0, 0.84, 0.36) * warmth;
	COLOR = vec4(tint / max(0.0001, alpha), alpha);
}
