shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// ハリウッドの姿の体に巻いた養生テープ（star_wrap.gd）。UV＝[長さ, 幅]、UV2＝[帯の番号, 始まり0→終わり1]
uniform vec3 tint = vec3(0.60, 0.40, 0.17);
uniform float shown[12];             // 帯ごとに、始まりからどこまで残っているか（0＝全部はがれた、1＝ぜんぶ巻いてある）
uniform float torn = 0.5;            // 切り口のぎざぎざ（長さの割合ではなく、素材の大きさで）
varying flat float cut;
varying float along;
varying float fold;

void vertex() {
	cut = shown[int(UV2.x)];
	along = UV2.y;
	fold = float(int(UV2.x)) * 1.7;
}

float tooth(float x) {
	return abs(fract(x) - 0.5) * 2.0;
}

void fragment() {
	// 手でちぎった切り口
	float jag = (tooth(UV.y * 5.0 + fold) * 0.6 + tooth(UV.y * 11.0 + fold * 3.0) * 0.4) * 0.022 * torn;
	if (along > cut - jag * step(cut, 0.999) || cut <= 0.0) {
		discard;
	}
	if (along < jag || along > 1.0 - jag) {
		discard;
	}
	// 布目（細い格子）と、引っぱられた長いしわ
	float weave = max(smoothstep(0.86, 1.0, tooth(UV.y * 9.0)), smoothstep(0.86, 1.0, tooth(UV.x * 78.0)));
	float crease = sin(UV.y * 17.0 + sin(UV.x * 9.0 + fold) * 2.2) * sin(UV.x * 5.0 + fold * 2.0);
	vec3 c = tint * (1.0 + 0.10 * crease) * mix(1.0, 0.80, weave);
	c *= mix(1.0, 0.72, smoothstep(0.40, 0.5, abs(UV.y - 0.5)));      // ふちの影
	ALBEDO = c;
	ROUGHNESS = 0.42 + 0.12 * weave;
	SPECULAR = 0.45;
}
