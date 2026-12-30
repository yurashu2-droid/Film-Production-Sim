shader_type spatial;
render_mode cull_back;
#include "res://shaders/star_gem_light.gdshaderinc"
// 砕けた紫水晶のかけら（star_scrap.gd）。小さくて飛んでいるので、光が中で1回跳ね返る分だけを、面の向きから出す
uniform vec3 soak = vec3(3.6, 5.6, 2.9);
varying vec3 at;
varying vec3 face;
void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	float far = distance(at, CAMERA_POSITION_WORLD);
	// カメラのすぐ前に来たかけらは透かす（自分の画面で、目の前をふさがないように）
	if (far < 1.0 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) > smoothstep(0.45, 1.0, far)) discard;
	vec3 v = normalize(at - CAMERA_POSITION_WORLD), n = normalize(face);
	vec3 r = refract(v, n, 0.645);
	vec3 back = normalize(-n + 0.55 * vec3(sin(n.y * 7.0 + 1.0), sin(n.z * 5.0 + 2.0), sin(n.x * 6.0)));
	vec3 q = reflect(r, back);
	vec3 got = (around(r) * 0.45 + around(q) * 0.75) * exp(-soak * 0.17);
	got = got / (1.0 + 0.45 * got);
	ALBEDO = clamp(got, 0.0, 1.0);
	BACKLIGHT = ALBEDO * 0.45;
	ROUGHNESS = 0.08; SPECULAR = 0.6;
}
