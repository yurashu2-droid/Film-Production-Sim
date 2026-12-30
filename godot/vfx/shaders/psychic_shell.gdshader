shader_type spatial;
// 念力のオーラ（物用）：つかんだ物の本当の輪郭に沿って出る「念の膜」（vfx_psychic.gd）。手・人・一点のまわりは psychic_aura。
// 物の形の地図（vfx_shape_field.gd：格子の点ごとに、いちばん近い表面への向きと長さ）を引いて、
// 「その画素の視線が、物のどこから何 m の所を通るか」＝ d を求める。椅子の脚の1本ずつ、台車の取っ手にも沿い、すき間は埋めない。
// 膜の見た目（ギザギザ・ゆらぎ・波紋・もや・色ずれ・ゆがみ）は psychic_aura と同じ決まりで、d だけが違う。
//   ギザギザは、物の表面の場所で決める（カメラや物が動いても、歯が輪郭の上を滑らない）
//   物そのものには重ならない：画面の奥行きを1回読み、そこに写っているのが物なら「物の後ろ」に描く
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler3D field : repeat_disable, filter_linear;
uniform vec3 field_from = vec3(0.0);    // 地図の最初の点（物のローカル）
uniform float field_cell = 0.05;        // 地図の目（m）
uniform vec3 field_count = vec3(2.0);   // 地図の点の数
uniform mat4 body = mat4(1.0);          // 物のワールド変換
uniform vec3 center = vec3(0.0);        // 物の中心（ワールド）
uniform float radius = 0.5;             // 中心から、いちばん遠い角まで（m）
uniform vec3 box_from = vec3(-0.5);     // 物を囲む箱（物のローカル）
uniform vec3 box_to = vec3(0.5);

uniform float band = 0.02;              // 帯の、いつもある太さ（m）
uniform float amp = 0.06;               // 帯の、沸いて伸びる長さ（m）
uniform float jag = 1.0;                // 1＝ギザギザ ／ 0＝ゆらゆら
uniform float teeth = 9.0;              // ギザギザの数（1m あたり）
uniform float sharp = 1.2;
uniform float rise = 0.5;               // 上側を長くする割合（炎のように立つ）
uniform float frame = 0.0;              // コマ番号（ギザギザを描き替える）
uniform float boil = 0.0;               // ゆらゆらの進み
uniform vec3 trail_world = vec3(0.0);   // 物の動きの向き × 強さ（ワールド。動く向きの後ろ側が伸びる）
uniform float split = 0.0;              // 色ずれの幅（m）
uniform vec3 color = vec3(0.5, 0.3, 1.0);
uniform vec3 color_core = vec3(1.3, 1.25, 1.45);
uniform vec3 color_a = vec3(1.0, 0.35, 0.8);
uniform vec3 color_b = vec3(0.3, 0.85, 1.0);
uniform float opacity = 0.9;
uniform float haze = 0.0;               // 帯の外の、やわらかいもやの濃さ
uniform float haze_reach = 0.25;

uniform vec3 rings = vec3(2.0);         // 波紋3本の進み具合（0〜1。1以上は出さない）
uniform float ring_reach = 0.4;         // 波紋が進む距離（m）
uniform float ring_width = 0.012;
uniform float ring_gain = 1.0;
uniform float warp = 0.0;               // ゆがみの強さ

uniform vec3 grip = vec3(0.0);          // つかんだ点（ワールド）
uniform float reveal = 100.0;           // つかんだ点からこの距離まで見せる
uniform float drain = -1.0;             // つかんだ点からこの距離まで消す

const int STEPS = 14;

varying vec2 q;                         // 物の中心の奥行きの面での、中心からの位置（m）
varying vec2 grip_q;
varying float away;
varying vec2 trail;
varying vec3 eye;                       // カメラ（物のローカル）
varying vec3 ray;                       // カメラから、その面の上の点まで（物のローカル。長さはそのまま）
varying vec3 heart;                     // 物の中心（物のローカル）
varying flat float grow;                // 遠くの物ほど、帯も波紋も少し太く（画面の上で細くなりすぎない）
varying flat mat4 to_body;               // ワールド → 物のローカル
varying flat float lowest;              // 物の箱の、いちばん低い所（ワールドの高さ）
varying flat float widest;              // 膜・もや・波紋が、輪郭からいちばん遠くまで出る距離（m）

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	vec3 c = (VIEW_MATRIX * vec4(center, 1.0)).xyz;
	float cz = min(c.z, -0.05);
	to_body = inverse(body);
	vec3 g = (VIEW_MATRIX * vec4(grip, 1.0)).xyz;
	grip_q = g.xy * (cz / min(g.z, -0.05)) - c.xy;
	away = -cz;
	grow = clamp(away / 4.0, 0.85, 2.2);
	widest = (band + amp * (1.0 + rise + 1.3 * length(trail_world))) * grow + split * grow + field_cell * 0.3;
	widest = max(widest, haze > 0.0 ? haze_reach * 1.5 : 0.0);
	if (any(lessThan(rings, vec3(1.0)))) {
		widest = max(widest, (band + ring_reach) * grow + 0.09);
	}
	// 板は、画面に写した物の箱に合わせて切る（細長い物で、何も無い所まで塗らない）
	vec2 lo = vec2(1000.0);
	vec2 hi = vec2(-1000.0);
	mat4 to_view = VIEW_MATRIX * body;
	lowest = 100000.0;
	for (int i = 0; i < 8; i++) {
		vec3 k = vec3(float(i & 1), float((i >> 1) & 1), float((i >> 2) & 1));
		vec4 corner = vec4(mix(box_from, box_to, k), 1.0);
		vec3 p = (to_view * corner).xyz;
		lowest = min(lowest, (body * corner).y);
		vec2 v = p.xy * (cz / min(p.z, -0.05)) - c.xy;
		lo = min(lo, v);
		hi = max(hi, v);
	}
	float far = radius * 3.0 + widest;
	q = clamp(mix(lo - widest, hi + widest, VERTEX.xy + 0.5), vec2(-far), vec2(far));
	trail = (VIEW_MATRIX * vec4(trail_world, 0.0)).xy;
	VERTEX = vec3(c.xy + q, cz);
	eye = (to_body * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	ray = (to_body * (INV_VIEW_MATRIX * vec4(VERTEX, 1.0))).xyz - eye;
	heart = (to_body * vec4(center, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

// 物のローカルの点 p から、いちばん近い表面まで。返すのは向き（長さつき）と、長さ。
// mixed＝2つの部品のちょうど真ん中（格子の点ごとに、別の部品を指している）。向きは当てにならず、長さだけが正しい
vec4 nearest(vec3 p, out bool mixed) {
	vec3 at = clamp(p, field_from, field_from + (field_count - 1.0) * field_cell);
	vec4 f = textureLod(field, ((at - field_from) / field_cell + 0.5) / field_count, 0.0);
	float straight = length(f.xyz);
	mixed = f.w > field_cell * 0.8 && straight < f.w * 0.88;
	vec3 v = f.xyz + (at - p);
	return vec4(v, mixed ? f.w + length(at - p) : length(v));
}

float wave3(float u, float seed) {
	float cell = floor(u);
	// 歯ごとに違うコマで長さを替える（全部が同時に替わると、点滅に見える）
	float beat = floor(frame * (0.5 + 0.5 * hash(vec2(cell, seed))) + hash(vec2(seed, cell)) * 4.0);
	float tall = hash(vec2(cell + seed * 13.0, beat));
	return pow(max(1.0 - abs(fract(u) * 2.0 - 1.0), 0.0), sharp) * (0.25 + 0.75 * tall * tall);
}

// 表面の点 s（少し外へ出した所）での、帯の太さ
float reach_of(vec3 s, vec2 n) {
	float k = teeth / grow;
	// 3つの向きの歯を重ねる：どの向きのふちにも、必ずどれかの歯が並ぶ
	float tooth = max(wave3(dot(s, vec3(0.81, 0.33, 0.48)) * k, 1.0), max(wave3(dot(s, vec3(-0.41, 0.88, 0.24)) * k, 2.0), wave3(dot(s, vec3(-0.35, -0.38, 0.86)) * k, 3.0)) * 0.85);
	vec2 sheet = vec2(s.x + s.z * 0.73, s.y - s.z * 0.41);
	float wob = texture(noise_tex, sheet * 0.55 + vec2(0.0, boil)).r * 0.75 + texture(noise_tex, sheet * 1.3 + vec2(0.4, boil * 1.7)).r * 0.45;
	float shape = mix(wob, tooth, jag);
	float lift = 1.0 + rise * max(n.y, 0.0) + 1.3 * max(dot(n, -trail), 0.0);
	return (band + amp * shape * lift) * grow;
}

void fragment() {
	vec3 way = normalize(ray);
	float mid = dot(heart - eye, way);
	float aside = length(heart - eye - way * mid);
	if (aside > radius + widest) {
		discard;
	}
	// 画面に写っている物が、つかんでいる物か
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	vec3 seen_at = eye + ray * (-seen.z / seen.w / away);
	float seen_y = (INV_VIEW_MATRIX * vec4(seen.xyz / seen.w, 1.0)).y;
	// 地図の誤差は、目の 0.5 倍まで（測った値）。置いてある床は、物のすぐ下でも物とは数えない
	bool mixed;
	bool on_body = nearest(seen_at, mixed).w < 0.004 + (seen_y < lowest + 0.012 ? 0.0 : field_cell * 0.55);

	// 視線に沿って地図を引き、物にいちばん近づく所を探す。近い表面の点が分かれば、視線との離れは、そのまま計算できる
	float t = max(mid - radius - 0.05, 0.02);
	float end = mid + radius + 0.05;
	float least = max(field_cell * 0.8, (end - t) / float(STEPS));
	float d = 1000.0;
	vec3 s = heart;
	if (on_body) {
		d = 0.0;             // 写っているのが物そのもの：どうせ物に隠れる。ふちの、なめらかにする所だけが見える
	}
	for (int i = 0; i < STEPS && !on_body; i++) {
		vec3 p = eye + way * t;
		vec4 near = nearest(p, mixed);
		vec3 c = mixed ? p : p + near.xyz;
		float gap = mixed ? near.w : length(c - eye - way * dot(c - eye, way));
		if (gap < d) {
			d = gap;
			s = c;
		}
		if (d < 0.002) {
			break;
		}
		t += max(near.w - d, least);
		if (t > end) {
			break;
		}
	}
	if (d > widest) {
		discard;
	}
	// 見つけた所の近くで、もう2回詰める（斜めに当たる面で、離れが大きめに出るのを直す）
	for (int i = 0; i < 2 && !on_body && d > 0.002; i++) {
		vec3 p = eye + way * dot(s - eye, way);
		vec4 near = nearest(p, mixed);
		if (mixed || near.w >= d) {
			break;
		}
		s = p + near.xyz;
		d = length(s - eye - way * dot(s - eye, way));
	}
	// 膜の奥行き。物の上に写る所は、物の後ろ（物を隠さない）。ほかは、いちばん近い表面の少し手前：
	// くっついている壁には隠れず、荷台に載せた物や、手前に立つ人には隠れる
	float at_depth = away + radius + 0.05;
	float shown = 1.0;
	float clear = max(d - field_cell * 0.3, 0.0);
	if (!on_body && clear <= 0.0) {
		// 物の中の、部品と部品の境目：なめらかにする所で奥行きが混ざり、物に見えないことがある。まわりが物なら、物とみなす
		int near_body = 0;
		for (int i = 0; i < 4; i++) {
			// 斜めにずらした4つ：(2,1) を 90 度ずつ回す（水平・垂直の境目に、並んで乗らない）
			vec2 o = i == 0 ? vec2(2.0, 1.0) : (i == 1 ? vec2(-1.0, 2.0) : (i == 2 ? vec2(-2.0, -1.0) : vec2(1.0, -2.0)));
			vec2 uv = SCREEN_UV + o / VIEWPORT_SIZE;
			vec4 v = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, texture(depth_tex, uv).r, 1.0);
			near_body += nearest((to_body * (INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0))).xyz, mixed).w < field_cell * 0.55 ? 1 : 0;
		}
		on_body = near_body >= 3;
	}
	if (!on_body) {
		// 輪郭の上（clear が 0）では、表面と同じ奥行き。手前の柱などを塗らない
		at_depth = -(VIEW_MATRIX * body * vec4(s, 1.0)).z - min(clear * 2.0, 0.04) - clear;
		// 床：浅い角度で見ると、ふちの下に写る床は、物よりずっと手前にある。物のいちばん下の高さで、近ければ、床とみなして上に描く
		float drop = (body * vec4(s, 1.0)).y - seen_y;
		if (seen_y < lowest + 0.05 && drop > -0.02 && drop < d + 0.03 && distance(seen_at, s) < 0.1 + d * 8.0) {
			at_depth = min(at_depth, -seen.z / seen.w - 0.08);
		}
		// 手前の物に隠れる所は、ぷつっと切らずに 6cm かけて薄くする（柱に押しつけた時などに、切れ端を散らさない）
		shown = smoothstep(0.0, 0.06, -seen.z / seen.w - at_depth);
		at_depth = min(at_depth, -seen.z / seen.w - 0.01);
	}
	vec4 clip = PROJECTION_MATRIX * vec4(0.0, 0.0, -max(at_depth, 0.06), 1.0);
	DEPTH = clip.z / clip.w;

	// 輪郭から外への向き（物のローカル → 画面）
	vec3 out3 = eye + way * dot(s - eye, way) - s;
	out3 = d > 0.0005 ? out3 / max(length(out3), 0.0001) : vec3(0.0, 1.0, 0.0);
	vec2 n = (VIEW_MATRIX * body * vec4(out3, 0.0)).xy;
	n = length(n) > 0.001 ? normalize(n) : vec2(0.0, 1.0);

	float around = atan(q.y, q.x) / 6.28318;
	float grain = texture(noise_tex, q * 1.3 + vec2(0.3, boil * 0.3)).r;
	// つかんだ点から包む・抜ける（ふちは不揃いに）
	float from_grip = length(q - grip_q) + (grain - 0.5) * 0.16;
	float gate = step(from_grip, reveal) * step(drain, from_grip) * shown;

	float top = reach_of(s + out3 * 0.07, n);
	// 地図の誤差の分は、輪郭の上とみなす（透ける物の面に、誤差のむらを出さない）
	float k_main = max(d - field_cell * 0.3, 0.0) / max(top, 0.0001);
	float main = step(k_main, 1.0) * gate;
	vec3 col = mix(color_core, color, smoothstep(0.1, 0.32, k_main));
	float a = main * opacity;
	if (split > 0.0 && main < 0.5) {
		float shift = dot(n, vec2(split, split * 0.4)) * grow;
		if (d - field_cell * 0.3 + shift < top) {
			col = color_a;
			a = opacity * 0.85 * gate;
		} else if (d - field_cell * 0.3 - shift < top) {
			col = color_b;
			a = opacity * 0.85 * gate;
		}
	}
	// もや：帯の外に、やわらかく流れる
	if (haze > 0.0 && a < 0.01) {
		float flow = texture(noise_tex, q * 0.9 + vec2(boil * 0.25, -boil * 0.6)).r * 0.7 + grain * 0.5;
		// 届く距離だけを流れに合わせて変える（途中に穴を開けない）
		float soft = smoothstep(haze_reach * (0.55 + 0.9 * flow), 0.0, d);
		col = color;
		a = soft * haze * gate;
	}
	// 波紋：輪郭と同じ形の線が外へ進む。進むほど細り、途中で弧に切れる
	float wave = 0.0;
	float bend = 0.0;
	float wob = (texture(noise_tex, vec2(around * 2.0, boil * 0.4)).r - 0.5) * 0.06;
	float torn = texture(noise_tex, vec2(around * 5.0 + 0.7, 0.21)).r;
	// 離れが急に変わる所（部品と部品の間で、地図がつながらない所）には線を引かない。細かい切れ端が散るのを防ぐ
	float metre = away * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float smooth_here = step(fwidth(d), metre * 1.9);
	for (int i = 0; i < 3; i++) {
		float f = rings[i];
		if (f >= 0.0 && f < 1.0) {
			float r = (band + ring_reach * (1.0 - (1.0 - f) * (1.0 - f))) * grow;
			float w = ring_width * grow * (1.0 - f) * (0.6 + 0.8 * torn);
			// 生まれた時から、ところどころ切れている（閉じた輪にしない）。進むほど切れ目が広がる
			float on = step(abs(d + wob - r), w) * step(0.36 + f * 0.5, torn) * smooth_here;
			wave = max(wave, on);
			bend += (1.0 - f) * smoothstep(0.09, 0.0, abs(d + wob - r)) * sign(d + wob - r);
		}
	}
	if (wave * ring_gain > a) {
		col = mix(color, color_core, 0.45);
		a = wave * ring_gain * opacity;
	}
	if (warp > 0.0) {
		// 後ろの景色をずらす：波紋の前後と、帯のすぐ外
		float near = smoothstep(0.3, 0.0, d);
		vec2 push = n * (bend * 0.02 + near * sin(d * 34.0 - boil * 9.0 + grain * 6.0) * 0.008) * warp;
		vec2 per_m = vec2(PROJECTION_MATRIX[0][0], -PROJECTION_MATRIX[1][1]) * 0.5 / away;
		vec3 behind = texture(screen_tex, SCREEN_UV + push * per_m).rgb;
		float lens = clamp(abs(bend) + near * 0.6, 0.0, 1.0) * gate;
		ALBEDO = mix(behind, col, a);
		ALPHA = max(a, lens);
	} else {
		ALBEDO = col;
		ALPHA = a;
	}
}
