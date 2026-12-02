shader_type spatial;
render_mode depth_draw_never, shadows_disabled;

uniform vec4 eye;
uniform vec4 lid_color : source_color;
uniform float closure = 0.0;

varying vec3 model_position;
varying vec3 model_normal;

void vertex() {
	model_position = VERTEX;
	model_normal = NORMAL;
}

void fragment() {
	vec2 eye_position = (vec2(abs(model_position.x), model_position.y) - eye.xy) / eye.zw;
	if (closure <= 0.0 || model_position.z <= 0.0 || model_normal.z < 0.1 ||
			dot(eye_position, eye_position) > 1.0) {
		discard;
	}
	float edge = mix(1.0, -1.0, closure) + 0.15 * eye_position.x * eye_position.x;
	if (closure < 0.99 && eye_position.y < edge) {
		discard;
	}
	float seam = -0.45 + 0.25 * eye_position.x * eye_position.x;
	float crease = closure >= 0.8 ? 1.0 - smoothstep(0.04, 0.15, abs(eye_position.y - seam)) : 0.0;
	ALBEDO = lid_color.rgb * mix(1.0, 0.24, crease);
	ROUGHNESS = 0.5;
}
