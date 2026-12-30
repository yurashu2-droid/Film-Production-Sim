shader_type spatial;
render_mode cull_back;
#include "res://shaders/star_gem_light.gdshaderinc"
// 紫水晶の頭。面で曲がった光が、石の中で何度か跳ね返って出て来る所まで計算する（色を塗っただけだと、プラスチックに見えた）
uniform mat4 to_rest = mat4(1.0);          // 今の頭 → 骨組みの形の頭（star_wrap.gd が毎コマ渡す）
uniform vec3 soak = vec3(3.6, 5.6, 2.9);   // 1m あたりに吸う色（赤・緑・青）
uniform float ior = 1.55;
uniform float gain = 1.0;
uniform float crack = 0.0;                 // ひび：0 無し → 1 いまにも割れる
varying vec3 at;
varying vec3 eye;
const int N = 37;
const vec4 PL[N] = vec4[N](vec4(0.0000, 0.0000, 1.0000, 0.2100), vec4(0.8183, 0.0901, -0.5678, 0.4683), vec4(0.9941, 0.1085, 0.0000, 0.5553), vec4(0.0000, 0.0000, -1.0000, 0.1400), vec4(0.9253, 0.1020, 0.3654, 0.5479), vec4(-0.4918, 0.6000, -0.6310, 2.0939), vec4(-0.6470, 0.7625, 0.0000, 2.6455), vec4(-0.0762, -0.7071, -0.7030, -1.9820), vec4(0.6536, 0.0398, 0.7558, 0.3573), vec4(-0.5993, 0.6948, 0.3976, 2.4432), vec4(-0.7684, -0.2090, -0.6049, -0.4424), vec4(-0.0602, -0.5499, 0.8331, -1.4490), vec4(-0.9642, -0.2653, 0.0000, -0.5762), vec4(-0.0468, -0.4262, -0.9034, -1.1517), vec4(-0.1057, -0.9944, 0.0000, -2.8024), vec4(-0.6342, -0.1700, 0.7543, -0.2746), vec4(-0.0925, -0.8577, 0.5058, -2.3789), vec4(-0.8789, -0.2389, 0.4129, -0.4849), vec4(0.7032, 0.0134, -0.7109, 0.2161), vec4(0.8099, 0.0154, 0.5864, 0.2808), vec4(-0.3861, 0.4902, 0.7814, 1.7952), vec4(-0.5099, -0.1367, -0.8493, -0.2474), vec4(0.5335, 0.0324, -0.8452, 0.2631), vec4(-0.3111, 0.3949, -0.8645, 1.4174), vec4(-0.4764, 0.6749, 0.5635, 2.3892), vec4(0.7034, -0.2436, -0.6677, -0.5426), vec4(0.9481, -0.3180, 0.0000, -0.7159), vec4(0.8408, -0.2919, 0.4560, -0.6286), vec4(-0.1712, 0.6674, -0.7247, 2.3493), vec4(-0.2571, 0.9664, 0.0000, 3.3843), vec4(-0.2127, 0.8314, 0.5134, 2.9514), vec4(0.5284, -0.1974, 0.8258, -0.3547), vec4(0.4113, -0.1533, -0.8985, -0.3035), vec4(-0.1136, 0.4880, 0.8654, 1.8180), vec4(-0.0867, 0.3722, -0.9241, 1.3575), vec4(-0.9649, 0.2627, 0.0000, 1.1195), vec4(-0.7968, -0.6042, 0.0000, -1.5731));
// 割れ目の種。かけら（tools/build_star_tape.gd の shards）と同じ場所＝ひびの通りに割れる
const vec3 SEED[9] = vec3[9](vec3(0.102, 3.409, 0.043), vec3(-0.036, 3.019, -0.072), vec3(-0.137, 3.117, 0.050), vec3(0.116, 3.081, -0.011), vec3(0.004, 3.274, 0.005), vec3(0.040, 3.318, 0.146), vec3(0.136, 2.933, 0.063), vec3(0.028, 3.067, 0.133), vec3(-0.014, 2.889, 0.053));
const vec3 HIT = vec3(0.13, 3.02, 0.18);      // ひびの始まる所（右の頬）
vec3 zig(vec3 x) { return abs(fract(x) - 0.5) * 4.0 - 1.0; }
void vertex() {
	mat4 m = to_rest;
	at = (m * vec4(VERTEX, 1.0)).xyz;
	eye = (m * inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}
void fragment() {
	vec3 v = normalize(at - eye);
	vec3 n = normalize(cross(dFdy(at), dFdx(at)));          // 平らな面の向き
	if (dot(n, v) > 0.0) n = -n;
	vec3 r = refract(v, n, 1.0 / ior), p = at, got = vec3(0.0);
	float left = 1.0, way = 0.0;
	for (int k = 0; k < 5; k++) {
		float t = 9.0; vec3 q = vec3(0.0);
		for (int i = 0; i < N; i++) {
			float a = dot(r, PL[i].xyz);
			if (a > 0.0001) { float s = (PL[i].w - dot(p, PL[i].xyz)) / a; if (s < t && s > -0.02) { t = s; q = PL[i].xyz; } }
		}
		t = max(t, 0.0); p += r * t; way += t;
		vec3 o = refract(r, -q, ior);
		float f = 1.0;
		if (dot(o, o) > 0.01) { float c = 1.0 - max(dot(o, q), 0.0); f = 0.046 + 0.954 * c * c * c * c * c; got += left * (1.0 - f) * around(o) * exp(-soak * way); }
		left *= f; r = reflect(r, -q);
		if (left < 0.03) break;
	}
	got += left * around(r) * exp(-soak * way) * 0.6;
	got *= gain;
	got = got / (1.0 + 0.45 * got);
	if (crack > 0.001) {
		vec3 w = at + 0.020 * zig(at.yzx * 4.6 + at.zxy * 2.2) + 0.005 * zig(at.zxy * 11.0 + at.yzx * 5.0);      // まっすぐ進んでは、かくっと折れる
		float a = 9.0, b = 9.0, c = 9.0, who = 0.0, next = 0.0;
		for (int i = 0; i < 9; i++) {
			float d = distance(w, SEED[i]);
			if (d < a) { c = b; b = a; next = who; a = d; who = float(i); } else if (d < b) { c = b; b = d; next = float(i); } else if (d < c) c = d;
		}
		float open = smoothstep(0.0, 0.14, crack * 0.80 - distance(at, HIT));      // 頬から、ひびが広がっていく
		float side = step(who, next);                                              // 割れ目の片側は光る角、もう片側は暗い溝
		float wide = (0.0035 + 0.0060 * crack * open) * (0.55 + 0.45 * zig(at.zxy * 3.1 + 0.2).x);     // 太い所と細い所
		wide = max(wide, 0.0022) * mix(1.5, 1.0, side);
		float soft = max(fwidth(b - a), 0.0008);                                   // 遠くでは細くなりすぎない
		float line = 1.0 - smoothstep(wide, wide + soft * 1.4, b - a);
		float hair = (1.0 - smoothstep(0.0015, 0.0015 + soft * 1.4, c - b)) * (1.0 - smoothstep(0.03, 0.08, b - a));      // 枝分かれした、細いひび
		got *= 1.0 + open * (0.34 * sin(who * 2.4 + 0.6));                          // 割れた所ごとに、光の通り方がずれる
		got *= 1.0 - open * 0.45 * (1.0 - smoothstep(wide, wide + 0.016, b - a));   // 割れ目のきわは暗い
		got = mix(got, vec3(0.62, 0.56, 0.72), open * hair * 0.45);
		got = mix(got, mix(vec3(0.035, 0.015, 0.055), vec3(0.80, 0.75, 0.88), side), open * line);
	}
	ALBEDO = clamp(got, 0.0, 1.0);
	BACKLIGHT = ALBEDO * 0.45;
	ROUGHNESS = 0.06; SPECULAR = 0.6; METALLIC = 0.0;
}
