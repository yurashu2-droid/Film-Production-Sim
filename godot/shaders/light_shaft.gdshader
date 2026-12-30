shader_type spatial;
// 明かり取りから差す光の筋。日の光に照らされた時だけ見える（夜は弱い月の色、梁の影で途切れる）
render_mode blend_add, cull_disabled, depth_draw_never, ambient_light_disabled, specular_disabled;

uniform float power = 0.037;

void fragment() {
	float side = smoothstep(0.0, 0.42, UV.x) * smoothstep(1.0, 0.58, UV.x);
	float along = smoothstep(0.0, 0.10, UV.y) * mix(1.0, 0.25, UV.y) * smoothstep(1.0, 0.80, UV.y);
	// 目のすぐ前と、板を真横から見る時は消す（板だと分からないように）
	float near = smoothstep(0.8, 3.5, length(VERTEX));
	float face = smoothstep(0.05, 0.45, abs(dot(normalize(NORMAL), normalize(VIEW))));
	ALBEDO = vec3(1.0);
	ALPHA = side * along * near * face * power;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION;
	}
}
