shader_type spatial;
// 天窓から床に落ちた日だまり（格子の影つき）。日の光の強さに合わせて明るくなり、夜は月の弱い光だけ。
// 天窓の細い桟は、日の影の細かさでは床にくっきり出ないので、形だけここで描く
render_mode blend_add, cull_disabled, depth_draw_never, ambient_light_disabled, specular_disabled, shadows_disabled;

uniform float power = 0.16;
uniform vec2 panes = vec2(2.0, 5.0);    // 横と縦の、ガラスの枚数
uniform vec2 size = vec2(2.36, 3.9);    // 広さ（m）

void fragment() {
	vec2 cell = fract(UV * panes);
	vec2 edge = min(cell, 1.0 - cell) * size / panes;      // 桟までの距離（m）
	vec2 pane = smoothstep(vec2(0.02), vec2(0.075), edge);
	vec2 rim = smoothstep(vec2(0.0), vec2(0.05), min(UV, 1.0 - UV) * size);
	float k = pane.x * pane.y * rim.x * rim.y;
	ALBEDO = vec3(1.0, 0.86, 0.62);
	ALPHA = k * power;
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		DIFFUSE_LIGHT += LIGHT_COLOR * max(dot(vec3(0.0, 1.0, 0.0), (INV_VIEW_MATRIX * vec4(LIGHT, 0.0)).xyz), 0.0);
	}
}
