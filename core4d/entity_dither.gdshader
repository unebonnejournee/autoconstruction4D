shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 glow : source_color = vec4(0.0);
uniform float coverage : hint_range(0.0, 1.0) = 1.0;
float bayer2(vec2 p) {
    return 2.0 * p.x + 3.0 * p.y - 4.0 * p.x * p.y;
}
float bayer8(vec2 p) {
    return 16.0 * bayer2(mod(p, 2.0))
        + 4.0 * bayer2(mod(floor(p / 2.0), 2.0))
        + bayer2(floor(p / 4.0));
}
void fragment() {
	vec2 p = mod(floor(FRAGCOORD.xy / 3.0), 8.0);
	if (coverage < (bayer8(p) + 0.5) / 64.0) { discard; }
	ALBEDO = tint.rgb;
	EMISSION = glow.rgb;
}
