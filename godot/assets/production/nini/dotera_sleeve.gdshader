shader_type spatial;
// 特大どてらの袖（scripts/nini_look.gd）。まっすぐな袖を、肩 p0 → 手首 p2 の曲線に沿わせる
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : filter_linear_mipmap;
uniform vec3 lining : source_color = vec3(0.45, 0.30, 0.10);
uniform vec3 p0 = vec3(0.0);
uniform vec3 p1 = vec3(0.0, -0.3, 0.0);
uniform vec3 p2 = vec3(0.0, -0.6, 0.0);
uniform vec3 up_ref = vec3(0.0, 1.0, 0.0);
uniform vec3 droop = vec3(0.0);       // 垂れた所（たもと）が、遅れている分（m）
uniform float thick = 1.0;
uniform float flat_out = 0.0;         // 腕が入っていない袖は、平たくしぼむ

void vertex() {
	float t = VERTEX.y;
	float k = clamp(t, 0.0, 1.0);
	vec3 a = mix(p0, p1, k);
	vec3 b = mix(p1, p2, k);
	vec3 dir = normalize(b - a + vec3(0.0, 1e-5, 0.0));
	vec3 at = mix(a, b, k) + dir * (t - k) * 0.7;
	vec3 side = normalize(cross(up_ref, dir));
	vec3 up = cross(dir, side);
	float x = VERTEX.x * thick * (1.0 - 0.55 * flat_out);
	float y = -VERTEX.z * thick;
	vec3 p = at + side * x + up * y;
	p += droop * smoothstep(0.02, -0.25, y) * smoothstep(0.2, 1.0, k);
	mat3 turn = mat3(side, dir, -up);
	NORMAL = normalize(turn * NORMAL);
	TANGENT = normalize(turn * TANGENT);
	BINORMAL = normalize(turn * BINORMAL);
	VERTEX = p;
}

void fragment() {
	vec3 orm = texture(orm_tex, UV).rgb;
	ALBEDO = FRONT_FACING ? texture(albedo_tex, UV).rgb : lining * 0.25;
	if (FRONT_FACING) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
	ROUGHNESS = orm.g;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.25;
}
