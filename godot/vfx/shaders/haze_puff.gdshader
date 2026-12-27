shader_type spatial;
// 発煙筒の煙の、かたまり1つ（vfx/vfx_haze.gd が、何十枚も重ねて流す）。形の変化は連番の絵（assets/vfx/haze/puff_8x8.png）
// 照明は頂点で受ける（何十枚も重なるので、画素ごとには受けない）。スポットライトを当てると、当たった所の煙が明るくなる
render_mode skip_vertex_transform, blend_mix, depth_draw_never, cull_disabled, vertex_lighting, diffuse_lambert_wrap, specular_disabled, shadows_disabled, fog_disabled;

uniform sampler2D sheet : filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 lit_color = vec3(0.93, 0.92, 0.89);
uniform vec3 shade_color = vec3(0.60, 0.65, 0.74);
uniform vec2 near = vec2(0.5, 2.4);       // これより手前は描かない・これより先は、そのままの濃さ（m）
uniform float thick = 0.62;              // 1枚の、いちばん濃い所の濃さ（vfx_haze.gd の RHO と組）
varying float v_age;
varying float v_thin;
varying float v_size;
varying vec2 v_turn;
varying float v_near;

void vertex() {
	// custom：x＝一生のどこか（0〜1）、y＝板の回し（ラジアン。負なら左右も裏返す）、z＝濃さ、w＝予備
	v_age = clamp(INSTANCE_CUSTOM.x, 0.0, 0.9999);
	v_thin = INSTANCE_CUSTOM.z;
	v_size = length(MODEL_MATRIX[0].xyz);
	float a = abs(INSTANCE_CUSTOM.y);
	v_turn = vec2(cos(a), sin(a));
	vec2 q = VERTEX.xy;
	if (INSTANCE_CUSTOM.y < 0.0) {
		UV.x = 1.0 - UV.x;
	}
	q = vec2(q.x * v_turn.x - q.y * v_turn.y, q.x * v_turn.y + q.y * v_turn.x);
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec3 at = mid + (INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y) * v_size;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	// 板はカメラへ向いているので、近さは板ごとに1つ。見えない近さの板は、点にして描かない
	v_near = smoothstep(near.x, near.y, -VERTEX.z);
	if (v_near <= 0.0) {
		VERTEX = vec3(0.0, 0.0, 1.0);
	}
	// 丸いかたまりとして、光を受ける。上からの光を少し多めに
	vec3 round_n = INV_VIEW_MATRIX[0].xyz * q.x * 0.7 + INV_VIEW_MATRIX[1].xyz * q.y * 0.7 + INV_VIEW_MATRIX[2].xyz * 0.6 + vec3(0.0, 0.45, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(round_n, 0.0)).xyz);
}

vec3 cell(vec2 uv, float n) {
	vec2 at = vec2(mod(n, 8.0), floor(n / 8.0));
	return textureLod(sheet, (at + clamp(uv, 0.01, 0.99)) / 8.0, 0.0).rgb;
}

void fragment() {
	float f = v_age * 63.0;
	float n = floor(f);
	vec3 s = mix(cell(UV, n), cell(UV, min(n + 1.0, 63.0)), f - n);
	// 終わり：薄い所から先に見えなくなり、太い筋だけが細く残る
	float gone = smoothstep(0.62, 1.0, v_age);
	float d = smoothstep(gone * 0.42, 0.72 + gone * 0.1, s.r);
	// 物・床に刺さる所は、境目を見せない。カメラのすぐ前では薄くする
	float depth = textureLod(depth_map, SCREEN_UV, 0.0).r;
	vec4 back = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float gap = VERTEX.z - back.z / back.w;
	float soft = clamp(gap / (v_size * 0.9) + 0.02, 0.0, 1.0);
	ALBEDO = mix(shade_color, lit_color, smoothstep(0.12, 0.95, s.g * 0.85 + s.b * 0.25));
	ALPHA = d * thick * v_thin * soft * v_near;
	ROUGHNESS = 1.0;
}
