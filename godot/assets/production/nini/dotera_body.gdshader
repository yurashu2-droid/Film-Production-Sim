shader_type spatial;
// 特大どてらの胴（scripts/nini_look.gd）。前の人は原点、後ろの人は −Z。1枚の布が、2人の体に遅れてついて来る
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : filter_linear_mipmap;
uniform vec3 lining : source_color = vec3(0.45, 0.30, 0.10);
uniform vec3 fit = vec3(1.0);        // 前の人の体つきに合わせた大きさ
uniform vec3 back_off = vec3(0.0);   // 後ろの人が、遅れている分（m）
uniform vec3 neck_off = vec3(0.0);   // 首が、背骨の傾きよりも動いた分（m）。襟は首に付いて行く
uniform vec3 hem_off = vec3(0.0);    // 裾が、遅れている分（m）
uniform vec3 hump_off = vec3(0.0);   // こぶ（後ろの人の頭）の動き（m）
uniform float wide_back = 1.0;        // 後ろの人が太い時は、後ろ半分だけ広げる
uniform float fill = 1.0;            // 後ろに人が入っているか（0＝しぼんでいる）
uniform float squash = 0.0;          // つぶれ（＋）と伸び（−）

void vertex() {
	vec3 p = VERTEX * fit;
	float behind = smoothstep(-0.02, -0.52, VERTEX.z);
	float top = smoothstep(0.75, 1.40, VERTEX.y);
	float low = 1.0 - smoothstep(0.24, 1.0, VERTEX.y);
	p.x *= mix(1.0, wide_back, behind * low);
	p.z += mix(0.0, (1.0 - wide_back) * 0.35, behind * low);
	// 後ろがからっぽの間：背中の布が落ちて、垂れ下がる
	float empty = behind * (1.0 - fill);
	p.y = mix(p.y, 0.24 + (p.y - 0.24) * 0.62, empty);
	p.z = mix(p.z, p.z * 0.56, empty);
	p.x *= 1.0 - 0.16 * empty * top;
	p += back_off * behind;
	p += neck_off * smoothstep(0.45, 1.10, VERTEX.y) * (1.0 - 0.55 * behind * clamp(fill, 0.0, 1.0));
	p += hump_off * behind * top * clamp(fill, 0.0, 1.0);
	p += hem_off * low * low;
	p.y *= 1.0 - squash;
	p.xz *= 1.0 + squash * 0.6;
	VERTEX = p;
	NORMAL = normalize(NORMAL / fit);
}

void fragment() {
	vec3 orm = texture(orm_tex, UV).rgb;
	ALBEDO = FRONT_FACING ? texture(albedo_tex, UV).rgb : lining * 0.45;
	if (FRONT_FACING) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
	ROUGHNESS = orm.g;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.25;
}
