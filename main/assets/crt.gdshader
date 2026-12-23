shader_type canvas_item;
uniform float scanline_alpha : hint_range(0.0, 0.25) = 0.06;
uniform float vignette_strength : hint_range(0.0, 0.8) = 0.28;
void fragment() {
	float scan = sin(FRAGCOORD.y * 1.5) * 0.5 + 0.5;
	vec2 uv = SCREEN_UV - 0.5;
	float vig = dot(uv, uv) * vignette_strength;
	float alpha = clamp(scan * scanline_alpha + vig, 0.0, 0.6);
	COLOR = vec4(0.0, 0.0, 0.0, alpha);
}
