shader_type spatial;
// 恐竜の着ぐるみの布（scripts/kyo_look.gd）。骨で曲げる。裏から見える所（裾の中・顔を出す穴の中）は、暗い裏地
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : filter_linear_mipmap;
uniform bool inner = false;          // 後ろの人の自分の画面：布の内側を描かない
uniform vec3 lining : source_color = vec3(0.16, 0.15, 0.10);

void fragment() {
	if (inner && !FRONT_FACING) {
		discard;
	}
	vec3 orm = texture(orm_tex, UV).rgb;
	ALBEDO = FRONT_FACING ? texture(albedo_tex, UV).rgb : lining * 0.5;
	if (FRONT_FACING) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
	ROUGHNESS = orm.g;
	SPECULAR = 0.35;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.25;
}
