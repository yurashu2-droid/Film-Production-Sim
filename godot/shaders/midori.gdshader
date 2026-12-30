shader_type spatial;
render_mode cull_disabled;
// 木・茂み・草（assets/stage/midori/midori.glb）の塗りと、風のゆれ。
// 頂点の色（sRGB）＝葉の色。A＝葉のゆれの大きさ、UV.x＝ゆれのずれ（塊ごと）、UV.y＝葉の根もと 0 → 先 1
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float whole = 1.0;           // 幹ごとのしなり（草をまとめて1つのメッシュにした時は 0）
uniform float leafy = 1.0;           // 葉のゆれ
uniform vec3 wind = vec3(0.0);       // 突風（vfx_site_gust.gd が草へ入れる）
uniform float gust_time = 0.0;
uniform float leaf_bias = 0.45;       // 葉が自分の影を落とす時に、日の奥へずらす長さ
uniform float leaf_shadow = 0.62;     // となりの葉の影の濃さ（奥の暗さは、頂点の色に入っている）
varying vec3 nor;
varying vec3 wpos;
varying float tint;
varying float tip;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float seed = fract(sin(dot(at.xz, vec2(12.9898, 78.233))) * 43758.5453);
	tint = seed - 0.5;
	tip = UV.y;
	// 幹がゆっくりしなり、塊が少し遅れて付いてきて、葉先がいちばん遅れて細かくゆれる
	float slow = TIME * 0.85 + seed * 6.28;
	float gust = 0.6 + 0.4 * sin(TIME * 0.31 + at.x * 0.08 + at.z * 0.05);
	vec2 bend = vec2(sin(slow), 0.6 * sin(slow * 0.83 + 1.1)) * 0.0022 * VERTEX.y * VERTEX.y * whole;
	float ph = UV.x * 6.28 + wpos.x * 0.35 + wpos.z * 0.27;
	float a = COLOR.a * leafy * gust;
	vec3 lag = vec3(sin(slow - 0.7 + ph * 0.5), 0.55 * sin(TIME * 1.6 + ph), sin(slow * 0.9 - 0.9 + ph * 0.6)) * 0.030;
	vec3 flick = vec3(sin(TIME * 3.7 + ph * 5.0), sin(TIME * 4.6 + ph * 7.0), sin(TIME * 4.1 + ph * 6.0)) * 0.012 * tip;
	VERTEX.xz += bend;
	VERTEX += (lag + flick) * a;
	// 突風：先ほど大きく倒れて、少し沈む
	float push = COLOR.a * COLOR.a * (0.73 + 0.27 * sin(gust_time * 18.0 + wpos.x * 1.1 + wpos.z * 0.8));
	VERTEX.xz += wind.xz * push;
	VERTEX.y -= length(wind.xz) * push * 0.30;
	nor = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// 日の影を描く時だけ、葉を日の奥へずらす：となりの葉どうしの細かい影（点々）を出さず、大きな影は残す
	if (PROJECTION_MATRIX[3][3] > 0.5) {
		VERTEX += (inverse(MODEL_MATRIX) * vec4(-INV_VIEW_MATRIX[2].xyz * leaf_bias * step(0.02, COLOR.a), 0.0)).xyz;
	}
}

void fragment() {
	vec3 c = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
	// 1本ごと・場所ごとの、わずかな色ちがい
	float big = texture(grain, wpos.xz * 0.05 + wpos.y * 0.03).r - 0.5;
	float fine = texture(grain, wpos.xy * 0.9 + wpos.zz * 0.7).r - 0.5;
	c *= 1.0 + tint * 0.14 + big * 0.26 + fine * 0.22;
	c = mix(c, c * vec3(1.16, 1.02, 0.72), clamp(tint * 0.8 + big, 0.0, 0.6));
	ALBEDO = clamp(c, vec3(0.0), vec3(1.0));
	// 葉は裏表で同じ向きとして照らす（塊がまとまって見える）
	NORMAL = normalize((VIEW_MATRIX * vec4(nor, 0.0)).xyz);
	ROUGHNESS = 0.86;
	SPECULAR = 0.18;
}

// 日の当たり方：回りこませてやわらかく。葉は、日に透ける分を足す
void light() {
	float leaf = step(0.01, tip);
	float d = dot(NORMAL, LIGHT);
	float lit = clamp((d + 0.35) / 1.35, 0.0, 1.0) + leaf * 0.40 * clamp(0.35 - d, 0.0, 1.0);
	float shade = LIGHT_IS_DIRECTIONAL ? mix(1.0, ATTENUATION, mix(1.0, leaf_shadow, leaf)) : ATTENUATION;
	DIFFUSE_LIGHT += lit * shade * LIGHT_COLOR / PI;
}
