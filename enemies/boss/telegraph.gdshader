shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;

// A lit rim and rising bands over the model, so its face and volume stay readable.
uniform vec4 tint : source_color = vec4(1.0, 0.9, 0.5, 1.0);
uniform float strength = 0.0;
uniform float hit = 0.0;

varying float height;

void vertex() {
	height = VERTEX.y;
	VERTEX += NORMAL * 0.012;
}

void fragment() {
	if (strength + hit <= 0.01) {
		discard;
	}
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float band = smoothstep(0.55, 1.0, sin(height * 9.0 - TIME * 11.0) * 0.5 + 0.5);
	float glow = strength * (0.10 + 0.85 * rim + 0.16 * band);
	ALBEDO = mix(tint.rgb * 1.15, vec3(1.0, 0.98, 0.92), clamp(hit + rim * 0.35, 0.0, 1.0));
	ALPHA = clamp(glow + hit * 0.75, 0.0, 0.92);
}
