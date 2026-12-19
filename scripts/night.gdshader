shader_type canvas_item;
uniform vec2 hearth;
uniform vec3 lights[128];
uniform int count;
uniform vec2 viewport_size;
uniform float radius;
uniform float darkness;
uniform float lit;
uniform float morning;
void fragment(){
	float d = distance(UV * viewport_size, hearth) / radius;
	float pool = lit * (1.0 - smoothstep(0.12,1.39,d));
	float glow = lit * (1.0 - smoothstep(0.0,1.02,d));
	
	for(int i=0;i<count;i++){
		float r = distance(UV*viewport_size, lights[i].xy)/lights[i].z;
		pool = max(pool,1.0-smoothstep(0.12,1.39,r));
		glow = max(glow,0.55*(1.0-smoothstep(0.0,1.02,r)));
	}
	float shade = darkness * 0.94 * (1.0-pool);
	vec4 tint = vec4(0.016,0.009,0.095,shade);
	tint = mix(tint,vec4(1.0,0.37,0.07,0.29),glow);
	vec2 p = floor((UV * viewport_size - hearth) * 0.5);
	float stripe = fract((p.x + p.y * 0.62) / 166.0);
	float sun = 1.0 - smoothstep(0.07,0.19,abs(stripe-0.55));
	sun += 0.55 * (1.0 - smoothstep(0.01,0.04,abs(stripe-0.78)));
	float warmth = morning * (1.0-darkness) * (0.035 + 0.065*sun);
	tint = mix(tint, vec4(1.0,0.84,0.36,1.0), warmth / max(0.001, tint.a + warmth));
	tint.a = shade * (1.0-glow) + 0.29*glow + warmth;
	COLOR = tint;
}
