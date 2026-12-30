shader_type spatial;
// 後ろの人の目の前の布（scripts/nini_look.gd）。布ごしに、外の色がぼんやり透ける。襟の所だけ、細くあいている。
// 目を中心にした球の内側。布は前の人の体に付いているので、顔を振っても、すき間は動かない
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float gap = 1.0;              // すき間の広さ
uniform float sway = 0.0;             // 歩くと、すき間がずれる
uniform vec3 thread : source_color = vec3(0.42, 0.20, 0.15);
varying vec3 way;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 4375.85); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { way = VERTEX; }

void fragment() {
	vec3 d = normalize(way);
	float az = atan(d.x, d.z);                    // 前が 0
	float el = asin(clamp(d.y, -1.0, 1.0));
	// 布ごしの外：大きくぼかす
	vec3 seen = vec3(0.0);
	for (int i = 0; i < 9; i++) {
		vec2 o = vec2(float(i % 3) - 1.0, float(i / 3) - 1.0) * 0.022;
		seen += textureLod(screen, clamp(SCREEN_UV + o, 0.0, 1.0), 4.2).rgb;
	}
	seen /= 9.0;
	// しま（表のもようが、裏から透ける）と、織り目
	float band = fract(az * 5.2 + 0.03 * noise(vec2(az * 30.0, el * 30.0)));
	float dark = 0.75 + 0.25 * smoothstep(0.28, 0.32, band) - 0.18 * smoothstep(0.62, 0.64, band) * (1.0 - smoothstep(0.68, 0.70, band));
	vec2 w = vec2(az, el) * 190.0;
	float weave = 0.86 + 0.14 * sin(w.x + w.y) * sin(w.x - w.y);
	float fold = 0.80 + 0.30 * noise(vec2(az * 6.0 + el * 1.5, el * 2.0));
	float lum = dot(seen, vec3(0.3, 0.5, 0.2));
	// 糸の色に染まるのは半分だけ。外の物の色と形が、ぼんやり残る（何かがある、は分かる。何かは分からない）
	vec3 through = seen * mix(vec3(1.0), thread * 2.2, 0.62);
	vec3 cloth = (through * 0.62 + thread * lum * 0.35 + thread * 0.018) * dark * weave * fold;
	// すき間：襟の後ろ。まん中は前の人の首が入るので狭く、左右の肩の上が広い
	float mid = 0.07 + 0.05 * sin(sway) + 0.02 * noise(vec2(az * 9.0, 3.0)) - 0.10 * az * az;
	float open_ = (0.030 + 0.055 * smoothstep(0.10, 0.45, abs(az)) * (1.0 - smoothstep(0.75, 1.05, abs(az)))) * gap;
	open_ *= 1.0 - smoothstep(0.95, 1.12, abs(az));
	float fray = 0.006 * noise(vec2(az * 140.0, 1.0)) + 0.012 * noise(vec2(az * 22.0, 8.0));
	float edge = open_ - abs(el - mid) - fray;
	float hole = smoothstep(0.0, 0.010, edge);
	float rim = smoothstep(-0.05, 0.0, edge) * (1.0 - hole);
	cloth += rim * seen * 0.30;
	ALBEDO = cloth;
	ALPHA = 1.0 - hole;
}
