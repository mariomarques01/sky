shader_type spatial;

// Flat facets and a bright edge, so a simple mesh reads as a cut gem.
uniform vec4 deep : source_color = vec4(0.33, 0.07, 0.62, 1.0);
uniform vec4 bright : source_color = vec4(0.86, 0.56, 1.0, 1.0);

void fragment() {
	vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	facet *= facet.z < 0.0 ? -1.0 : 1.0;
	NORMAL = facet;
	float rim = pow(1.0 - clamp(facet.z, 0.0, 1.0), 1.6);
	float spark = pow(clamp(dot(facet, normalize(vec3(0.35, 0.6, 0.72))), 0.0, 1.0), 14.0);
	ALBEDO = mix(deep.rgb, bright.rgb, clamp(facet.y * 0.45 + 0.5, 0.0, 1.0));
	EMISSION = bright.rgb * (0.18 + 0.55 * rim) + vec3(spark * 0.7);
	ROUGHNESS = 0.22;
}
