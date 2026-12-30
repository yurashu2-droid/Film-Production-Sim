shader_type spatial;
// 恐竜の後ろ足の人の、目の前の布（scripts/kyo_look.gd）。目を中心にした球の内側。向きは胴に付いているので、顔を振っても動かない。
// あいているのは2か所：足もと（裾の下。床と、2人の足が見える）と、真後ろのチャックのすき間（しっぽの先が見える）。ほかは、布ごしにぼんやり
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float sway = 0.0;             // 歩くと、裾がゆれる
uniform float pull = 0.0;             // 胴が伸びると、布が張って、すき間が細くなる
uniform float peek = 0.0;             // 1＝チャックから顔を出している（すき間が、目の前で大きく開く）
uniform vec3 thread : source_color = vec3(0.19, 0.25, 0.12);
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
	float back = atan(d.x, -d.z);                 // 真後ろが 0
	float az = atan(d.x, d.z);                    // 前が 0
	float el = asin(clamp(d.y, -1.0, 1.0));
	vec3 seen = vec3(0.0);
	for (int i = 0; i < 9; i++) {
		vec2 o = vec2(float(i % 3) - 1.0, float(i / 3) - 1.0) * 0.024;
		seen += textureLod(screen, clamp(SCREEN_UV + o, 0.0, 1.0), 4.4).rgb;
	}
	seen /= 9.0;
	vec2 w = vec2(az, el) * 170.0;
	float weave = 0.86 + 0.14 * sin(w.x + w.y) * sin(w.x - w.y);
	float fold = 0.72 + 0.40 * noise(vec2(az * 7.0, el * 1.6 + 3.0));
	float seam = 1.0 - 0.45 * smoothstep(0.018, 0.0, abs(abs(az) - 0.95) - 0.004);
	float lum = dot(seen, vec3(0.3, 0.5, 0.2));
	vec3 through = seen * mix(vec3(1.0), thread * 2.6, 0.70);
	float day = 0.55 + 0.45 * smoothstep(-0.5, 0.9, el);           // 上ほど、日の光が布を通る
	vec3 cloth = (through * 0.75 + thread * lum * 0.7 + thread * 0.85 * day) * weave * fold * seam;
	// 足もと：裾の下。前の方が、少し広くあく
	float hem = -0.62 + 0.10 * cos(az) + 0.035 * sin(az * 3.0 + sway) + 0.02 * noise(vec2(az * 6.0, sway * 0.3));
	float low = smoothstep(0.0, 0.03, hem - el);
	float low_rim = smoothstep(-0.10, 0.0, hem - el) * (1.0 - low);
	// 真後ろ：チャックのすき間。たてに細長い
	float tall = mix(0.42, 1.15, peek);
	float open_ = mix(0.075 - 0.045 * pull, 0.70, peek) * sqrt(max(0.0, 1.0 - pow((el + 0.06) / tall, 2.0)));
	float teeth = 0.006 * step(0.5, fract(el * 46.0)) + 0.003 * noise(vec2(el * 60.0, 1.0));
	float slit_edge = open_ - teeth - abs(back + 0.02 * sin(el * 5.0));
	float slit = smoothstep(0.0, 0.006, slit_edge) * step(0.001, open_);
	float zip = smoothstep(-0.034, -0.028, slit_edge) * (1.0 - slit) * step(abs(el + 0.06), tall + 0.05);
	cloth = mix(cloth, cloth * 0.35 + vec3(0.05) * lum * step(0.5, fract(el * 46.0)), zip);
	cloth += low_rim * seen * 0.35;
	ALBEDO = cloth;
	ALPHA = 1.0 - max(low, slit);
}
