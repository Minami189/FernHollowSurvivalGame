shader_type canvas_item;

uniform float seconds;
uniform bool submerged;
uniform bool rock;

varying vec4 sprite_tint;

void vertex() {
	sprite_tint = COLOR;
	// A slow gust crosses the grove. Each tree responds a little differently.
	vec2 base = MODEL_MATRIX[3].xy;
	float phase = dot(base, vec2(0.017, -0.024));
	float gust = 0.66 + 0.34 * sin(seconds * 0.59 - dot(base, vec2(0.005, 0.002)));
	float sway = sin(seconds * 1.46 - phase) + 0.24 * sin(seconds * 2.37 + phase * 1.7);
	// The foot remains at 71/88 of the image height at any texture density.
	if (!rock) VERTEX.x += (71.0 / 88.0 - UV.y) / TEXTURE_PIXEL_SIZE.y * 0.014 * gust * sway;
}

void fragment() {
	// Blend only at a texel boundary, within one screen pixel. The interiors
	// stay flat while scrolling at fractional speeds along either axis.
	vec2 texel = UV / TEXTURE_PIXEL_SIZE;
	vec2 span = max(fwidth(texel), vec2(0.001));
	vec2 edge = floor(texel + 0.5);
	vec2 sample_at = edge + clamp((texel - edge) / span, vec2(-0.5), vec2(0.5));
	COLOR = texture(TEXTURE, sample_at * TEXTURE_PIXEL_SIZE) * sprite_tint;
	if (submerged) {
		float row = floor(UV.y / TEXTURE_PIXEL_SIZE.y);
		float depth = rock ? row - 18.0 : UV.y * 88.0 - 68.0;
		if (depth >= 0.0) {
			COLOR.rgb = mix(COLOR.rgb,vec3(0.32,0.47,0.36),0.6);
			COLOR.a *= max(0.0,0.74-depth*0.11);
		}
	}
}
