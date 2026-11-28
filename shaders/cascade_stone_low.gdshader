shader_type spatial;
render_mode unshaded;

void fragment() {
	ALBEDO = COLOR.rgb * (.68 + .22 * max(NORMAL.y, 0.0));
}
