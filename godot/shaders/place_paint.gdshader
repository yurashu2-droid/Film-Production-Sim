shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// 地図の大きな部品の塗り。1色の面に、焼いた影・大きな色むら・雨だれ・細かいざらつき・すその汚れを重ねる
// （模様は世界の座標から取るので、UV は影の絵にだけ使う）
uniform vec3 tint : source_color = vec3(1.0);
uniform float rough = 0.8;
uniform float metal = 0.0;
uniform sampler2D kage : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wear = 1.0;
uniform bool by_vertex = false;      // 色と粗さを頂点の色から取る（yaku.py が焼き込む。1つの材質で全部の色を描ける）
varying vec3 wpos;
varying vec3 wnor;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnor = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 a = abs(wnor);
	bool flat_up = a.y > a.x && a.y > a.z;
	vec2 p = flat_up ? wpos.xz : (a.x > a.z ? wpos.zy : wpos.xy);
	float big = texture(grain, p * 0.13).r - 0.5;
	float fine = texture(grain, p * 1.7 + 0.37).r - 0.5;
	float drip = flat_up ? 0.0 : texture(grain, p * vec2(0.9, 0.05) + 0.71).r - 0.5;
	float ao = texture(kage, UV).r;
	// くぼみは黒くせず、少し紫がかった濃い色へ
	vec3 shade = mix(vec3(0.40, 0.37, 0.48), vec3(1.0), smoothstep(-0.10, 0.88, ao));
	vec3 base = tint;
	float r = rough;
	float m = metal;
	if (by_vertex) {
		base = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
		m = COLOR.a < 0.5 ? 1.0 : 0.0;
		r = fract(COLOR.a * 2.0);
	}
	vec3 col = base * shade;
	col *= 1.0 + wear * (big * 0.34 + drip * 0.26 + fine * 0.20);
	// 地面の近くの汚れ（高さ 0.5 m くらいまで、ふちは波打つ）
	float low = 1.0 - smoothstep(0.02, 0.62, wpos.y + big * 0.7);
	col = mix(col, col * vec3(0.70, 0.62, 0.52), low * 0.62 * (1.0 - a.y) * wear);
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(r + fine * 0.35, 0.15, 1.0);
	METALLIC = m;
	SPECULAR = 0.35;
}
