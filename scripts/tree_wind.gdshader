shader_type canvas_item;

uniform float seconds;
uniform bool submerged;
uniform bool rock;

void vertex() {
	// A slow gust crosses the grove. Each tree responds a little differently.
	vec2 base = MODEL_MATRIX[3].xy;
	float phase = dot(base, vec2(0.017, -0.024));
	float gust = 0.66 + 0.34 * sin(seconds * 0.59 - dot(base, vec2(0.005, 0.002)));
	float sway = sin(seconds * 1.46 - phase) + 0.24 * sin(seconds * 2.37 + phase * 1.7);
	// The foot is at row 71 of an 88-pixel sprite. Shear around that anchor.
	if (!rock) VERTEX.x += (71.0 - UV.y * 88.0) * 0.014 * gust * sway;
}

void fragment() {
	if (submerged) {
		float row = floor(UV.y / TEXTURE_PIXEL_SIZE.y);
		float depth = row - (rock ? 18.0 : 68.0);
		if (depth >= 0.0) {
			COLOR.rgb = mix(COLOR.rgb,vec3(0.32,0.47,0.36),0.6);
			COLOR.a *= max(0.0,0.74-depth*0.11);
		}
	}
}
