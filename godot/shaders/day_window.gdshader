shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, specular_disabled, shadows_disabled;
// くもりガラスの高窓：外の日の光の強さと色だけで光る（向きや影に関係なく）。夜は、月の弱い青になる
uniform vec3 tint : source_color = vec3(1.0);

void fragment() {
	ALBEDO = tint;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += LIGHT_COLOR * 0.34;
	}
}
