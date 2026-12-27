shader_type spatial;
// 割れていない飴ガラスの板（features/candy_glass.gd）。UV は板の面いっぱいに 0〜1、UV2 = 板の大きさ（m）。
// ガラスだと一目で分かるのは、ななめの白い照り返し2本と、青緑のふち。安物の飴なので、小さな泡が少し入っている
render_mode cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.70, 0.90, 0.87, 0.13);
uniform vec4 rim : source_color = vec4(0.36, 0.74, 0.70, 0.85);
uniform vec4 shine : source_color = vec4(1.0, 1.0, 1.0, 0.34);

float bar(float x, float at, float half_wide) {
	return smoothstep(half_wide, half_wide * 0.86, abs(x - at));
}

vec2 h2(vec2 p) {
	return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453);
}

void fragment() {
	vec2 m = UV * UV2;
	vec2 from_edge = min(m, UV2 - m);
	float edge = 1.0 - smoothstep(0.010, 0.024, min(from_edge.x, from_edge.y));
	// 見る場所で少しずれる照り返し（板の前を歩くと、照りが板の上をすべる）
	vec3 eye = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 here = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 side = normalize((INV_VIEW_MATRIX * vec4(dFdx(VERTEX), 0.0)).xyz);
	float slip = dot(normalize(eye - here), side) * 0.35;
	float d = m.x - (UV2.y - m.y) * 0.42 + slip;
	float glare = bar(d, UV2.x * 0.16, 0.075) + bar(d, UV2.x * 0.16 + 0.17, 0.028);
	glare *= smoothstep(0.10, 0.55, UV.y) * smoothstep(1.0, 0.80, UV.y) + 0.12;
	vec2 cell = floor(m / 0.16);
	vec2 r = h2(cell);
	float bubble = step(0.86, h2(cell + 7.0).x) * smoothstep(0.012, 0.008, abs(length(m / 0.16 - cell - 0.25 - r * 0.5) * 0.16 - 0.010));
	// 目の前まで寄ると、照り返しと泡が画面いっぱいに広がって、向こうが真っ白になる。近いほど消す
	float far = smoothstep(0.35, 2.2, length(VERTEX));
	glare *= mix(0.12, 1.0, far);
	bubble *= far;
	float graze = pow(1.0 - clamp(abs(dot(normalize(NORMAL), VIEW)), 0.0, 1.0), 4.0);
	// 撮影のライトは強い。板の地の色を暗めにしておかないと、ライトの当たる側から撮った時に白くかぶる
	ALBEDO = mix(mix(tint.rgb * 0.45, shine.rgb, clamp(glare, 0.0, 1.0)), rim.rgb, edge);
	ALPHA = clamp(tint.a + shine.a * clamp(glare, 0.0, 1.0) + edge * rim.a + bubble * 0.25 + graze * 0.30, 0.0, 0.92);
	EMISSION = shine.rgb * clamp(glare, 0.0, 1.0) * 0.14;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
}
