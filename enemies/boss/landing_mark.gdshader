shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;

// The disc fills up while the shard is on its way.
uniform float charge = 0.0;

void fragment() {
	vec2 point = UV * 2.0 - 1.0;
	float radius = length(point);
	float edge = smoothstep(0.78, 0.84, radius) * (1.0 - smoothstep(0.93, 0.99, radius));
	float fill = 1.0 - smoothstep(charge * 0.78 - 0.04, charge * 0.78, radius);
	float spokes = step(0.55, sin(atan(point.y, point.x) * 8.0 + TIME * 5.0)) * smoothstep(0.55, 0.62, radius) * (1.0 - smoothstep(0.70, 0.76, radius));
	ALBEDO = mix(vec3(1.0, 0.20, 0.34), vec3(1.0, 0.86, 0.42), clamp(edge * 0.35 + charge * fill * 0.55, 0.0, 1.0));
	ALPHA = clamp(edge + spokes * 0.8 + fill * (0.28 + 0.35 * charge), 0.0, 0.95);
}
