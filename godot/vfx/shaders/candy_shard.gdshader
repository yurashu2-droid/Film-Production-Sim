shader_type spatial;
// 飴ガラスの破片（vfx/vfx_glass_break.gd）。1枚の割れ＝1つのメッシュ。動きは全部、割れてからの秒数（age）の式で決まる。
// だから、どの人の画面でも・見返しでも・逆回しでも、同じ破片が同じ所にある（物理の計算も、通信も要らない）。
// 破片1枚の一生：ひびが届く → はがれる（当たった所から順に）→ 回りながら落ちる → 平らに着く → 1回だけ小さく跳ねる → そのまま残る
// CUSTOM0 = 破片の真ん中（xyz）・乱数 / CUSTOM1 = 飛び出す速さ（xyz）・はがれるまでの秒 / CUSTOM2 = 面の向き（xyz）・ひっくり返る回数
// UV.x = 真ん中 0 → ふち 1 / UV.y = 1 なら、割れ口（厚みの面）
render_mode cull_disabled, depth_draw_never, shadows_disabled;

uniform float age = 0.0;
uniform float floor_y = -1.0;            // 床の高さ（このメッシュの原点から見て）
uniform vec4 tint : source_color = vec4(0.72, 0.90, 0.88, 0.20);
uniform vec4 rim : source_color = vec4(0.86, 1.0, 0.97, 0.85);
uniform float gravity = 9.8;
uniform vec3 hit_at = vec3(0.0);         // 当たった所（このメッシュの原点から見て）
uniform float crack_speed = 14.0;        // ひびの走る速さ（m/秒）
varying float v_cracked;
varying float v_flying;
varying float v_seed;

float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }

vec3 turn(vec3 v, vec3 k, float a) {
	return v * cos(a) + cross(k, v) * sin(a) + k * dot(k, v) * (1.0 - cos(a));
}

void vertex() {
	v_cracked = max(smoothstep(-0.06, 0.06, age * crack_speed - length(VERTEX - hit_at)), step(100.0, CUSTOM1.w));
	vec3 c = CUSTOM0.xyz;
	float s = CUSTOM0.w;
	vec3 v = CUSTOM1.xyz;
	vec3 n0 = CUSTOM2.xyz;
	float t = max(age - CUSTOM1.w, 0.0);
	float land = floor_y + 0.006 + 0.014 * h1(s + 3.0);
	float drop = max(c.y - land, 0.0);
	float hit_t = max((v.y + sqrt(v.y * v.y + 2.0 * gravity * drop)) / gravity, 0.02);
	// 着いた時に、必ず平らになるように回る：面の向きと真上の、両方に直角な軸で倒す
	vec3 axis = cross(n0, vec3(0.0, 1.0, 0.0));
	float len = length(axis);
	axis = len > 0.05 ? axis / len : normalize(vec3(h1(s) - 0.5, 0.0, h1(s + 1.0) - 0.5) + vec3(0.001, 0.0, 0.0));
	float flat_turn = atan(len, n0.y) + PI * CUSTOM2.w;
	float yaw_speed = (h1(s + 5.0) - 0.5) * 9.0;
	vec3 at;
	float a;
	float yaw;
	if (t < hit_t) {
		at = c + v * t - vec3(0.0, 0.5 * gravity * t * t, 0.0);
		a = flat_turn * t / hit_t;
		yaw = yaw_speed * t;
	} else {
		float after = t - hit_t;
		float hop = min((gravity * hit_t - v.y) * (0.10 + 0.16 * h1(s + 7.0)), 1.1);
		float hop_t = 2.0 * hop / gravity;
		float k = min(after, hop_t);
		float slide = 0.16 * (1.0 - exp(-after / 0.16));
		at = c + v * hit_t;
		at.xz += v.xz * slide;
		at.y = land + hop * k - 0.5 * gravity * k * k;
		a = flat_turn + 0.34 * sin(after * 24.0) * exp(-after * 9.0) * step(0.4, h1(s + 9.0));
		yaw = yaw_speed * hit_t + yaw_speed * 0.10 * (1.0 - exp(-after / 0.10));
	}
	vec3 p = turn(VERTEX - c, axis, a);
	p = turn(p, vec3(0.0, 1.0, 0.0), yaw);
	VERTEX = at + p;
	NORMAL = turn(turn(NORMAL, axis, a), vec3(0.0, 1.0, 0.0), yaw);
	v_flying = t > 0.0 && t < hit_t ? 1.0 : 0.0;
	v_seed = s;
}

void fragment() {
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	float edge = max(smoothstep(0.84, 0.97, UV.x), UV.y) * v_cracked;
	float graze = pow(1.0 - clamp(abs(dot(n, VIEW)), 0.0, 1.0), 3.0);
	// 回りながら、ある向きの時だけ、ちかっと光る（飛んでいる間は強く、床では弱く）
	vec3 up = (VIEW_MATRIX * vec4(normalize(vec3(0.35, 0.8, 0.45)), 0.0)).xyz;
	float glint = smoothstep(0.90, 0.985, abs(dot(n, normalize(VIEW + up))));
	ALBEDO = mix(tint.rgb, rim.rgb, clamp(edge + graze * 0.6, 0.0, 1.0));
	ALPHA = clamp(mix(tint.a, rim.a, edge) + graze * 0.35 + glint * 0.55, 0.0, 0.95);
	EMISSION = vec3(0.95, 1.0, 0.98) * glint * mix(0.35, 1.5, v_flying) + rim.rgb * edge * 0.12;
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
