shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform float opacity = 0.4;

void fragment() {
	float radius = length(UV - vec2(0.5)) * 2.0;
	ALBEDO = vec3(0.06, 0.04, 0.11);
	ALPHA = opacity * (1.0 - smoothstep(0.25, 1.0, radius));
}
