shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;

// A column of light: warns before the fall and becomes the trail behind it.
uniform vec4 tint : source_color = vec4(0.66, 0.16, 0.98, 1.0);
uniform float strength = 0.3;

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = smoothstep(0.0, 0.25, UV.y);
	ALBEDO = mix(tint.rgb, vec3(1.0, 0.92, 1.0), across * across * 0.55);
	ALPHA = across * across * along * strength;
}
