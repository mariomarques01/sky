shader_type spatial;

// Stone plates in two tones, with flat facets and pale seams.
uniform vec4 plate : source_color = vec4(0.07, 0.40, 0.47, 1.0);
uniform vec4 stripe : source_color = vec4(0.13, 0.62, 0.62, 1.0);
uniform float segments = 8.0;

varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	facet *= facet.z < 0.0 ? -1.0 : 1.0;
	NORMAL = normalize(mix(NORMAL, facet, 0.75));
	float turn = (atan(local.z, local.x) / TAU + 0.5) * segments;
	float cell = fract(turn);
	float seam = smoothstep(0.04, 0.10, min(cell, 1.0 - cell));
	float band = step(0.5, fract(floor(turn) * 0.5));
	vec3 color = mix(plate.rgb, stripe.rgb, band);
	ALBEDO = color * mix(0.42, 1.0, seam);
	EMISSION = color * 0.10;
	ROUGHNESS = 0.55;
}
