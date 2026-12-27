shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;

// UV.y goes from the ground to the crest and UV.x along the depth of the arena.
uniform vec4 deep : source_color = vec4(0.05, 0.30, 0.86, 1.0);
uniform vec4 crest : source_color = vec4(0.86, 1.0, 1.0, 1.0);

void fragment() {
	float ripple = 0.10 * sin(UV.x * 17.0 + TIME * 14.0) + 0.06 * sin(UV.x * 31.0 - TIME * 19.0);
	float height = UV.y + ripple * UV.y;
	float foam = smoothstep(0.62, 0.80, height);
	float streak = smoothstep(0.35, 0.95, sin(UV.x * 24.0 + height * 9.0 - TIME * 10.0) * 0.5 + 0.5);
	ALBEDO = mix(mix(deep.rgb, vec3(0.16, 0.74, 1.0), height), crest.rgb, max(foam, streak * 0.45));
	float side = smoothstep(0.0, 0.10, UV.x) * smoothstep(1.0, 0.90, UV.x);
	ALPHA = side * (1.0 - smoothstep(0.92, 1.0, height)) * mix(0.80, 1.0, foam);
}
