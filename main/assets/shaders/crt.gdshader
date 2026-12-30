shader_type canvas_item;
uniform float scanline_alpha : hint_range(0.0, 0.35) = 0.04;
uniform float vignette_strength : hint_range(0.0, 0.8) = 0.18;
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}
void fragment() {
	// Fine speckled paper grain (ramps up slightly when signal drops)
	float grain = (hash(floor(FRAGCOORD.xy * 0.75) + fract(TIME * 2.0) * 100.0) - 0.5) * 0.12;
	float faint_line = (sin(FRAGCOORD.y * 1.2) * 0.5 + 0.5) * scanline_alpha * 0.5;
	vec2 uv = SCREEN_UV - 0.5;
	float vig = dot(uv, uv) * vignette_strength;
	float alpha = clamp(abs(grain) * (0.6 + scanline_alpha * 4.0) + faint_line + vig, 0.0, 0.38);
	COLOR = vec4(0.16, 0.13, 0.10, alpha);
}
