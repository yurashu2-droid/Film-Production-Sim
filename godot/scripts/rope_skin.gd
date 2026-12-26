extends MeshInstance3D
## ロープの見た目（会社のロープ全部が使う：結んだロープ・荷台のロープ・導火線・切れ端・結び目・束）。
##   ・3本の子なわを、より合わせた形。影も落ちる。形はシェーダーで作るので、毎コマ渡すのは節の場所だけ
##   ・節は show_line() で渡す（この節から見た場所。top_level で原点に置けば、世界の場所）
##   ・子なわの1本に、赤い目印の糸が入っている。段ボールの上でも線が見える。引いて動いた分も、よりの流れで分かる
##   ・燃えている所は、黒くこげて細る（burn）。焼けた端は黒い（char_a / char_b）

const RADIUS := 0.024                       # 太さ（半径。子なわの山の所）
const SIDES := 12                           # 1周の分け方（子なわ1本に4つ）
const RINGS := 7                            # 節と節の間の、輪の数
const HEMP := Color(0.93, 0.80, 0.56)       # 会社のロープの色
const TRACER := Color(0.80, 0.16, 0.13)     # 目印の糸

const CODE := """
shader_type spatial;
uniform sampler2D nodes : filter_nearest, repeat_disable;
uniform int count = 2;
uniform float radius = 0.024;
uniform vec3 hemp : source_color = vec3(0.93, 0.80, 0.56);
uniform vec3 tracer : source_color = vec3(0.80, 0.16, 0.13);
uniform float burn_at = -10.0;
uniform float burn = 0.0;          // 0〜1（1で焼き切れる）
uniform float char_a = 0.0;        // 端のこげ（長さ m）
uniform float char_b = 0.0;
uniform float whole = 1.0;
uniform float buzz = 0.0;          // 張った瞬間の震え（m）
uniform float buzz_t = 0.0;
varying float along;
varying float across;              // 子なわの山 0 〜 谷 1（符号つき）
varying float strand;
const float LAY = 6.2831853 / 0.155;      // よりの細かさ（1回り 15.5cm）

vec4 row(int i, int y) { return texelFetch(nodes, ivec2(clamp(i, 0, count - 1), y), 0); }

void vertex() {
	float u = min(VERTEX.y, float(count - 1));
	int i = min(int(u), count - 2);
	float f = u - float(i);
	vec4 a = row(i - 1, 0); vec4 b = row(i, 0); vec4 c = row(i + 1, 0); vec4 d = row(i + 2, 0);
	float lbc = max(distance(b.xyz, c.xyz), 1e-5);
	vec3 mb = (i == 0) ? c.xyz - b.xyz : normalize(c.xyz - a.xyz + vec3(1e-6)) * lbc;
	vec3 mc = (i >= count - 2) ? c.xyz - b.xyz : normalize(d.xyz - b.xyz + vec3(1e-6)) * lbc;
	float f2 = f * f; float f3 = f2 * f;
	vec3 pos = (2.0 * f3 - 3.0 * f2 + 1.0) * b.xyz + (f3 - 2.0 * f2 + f) * mb + (3.0 * f2 - 2.0 * f3) * c.xyz + (f3 - f2) * mc;
	vec3 tan = (6.0 * f2 - 6.0 * f) * b.xyz + (3.0 * f2 - 4.0 * f + 1.0) * mb + (6.0 * f - 6.0 * f2) * c.xyz + (3.0 * f2 - 2.0 * f) * mc;
	tan = normalize(tan + vec3(1e-6));
	vec3 n = mix(row(i, 1).xyz, row(i + 1, 1).xyz, f);
	n = normalize(n - tan * dot(n, tan) + vec3(1e-6));
	vec3 bi = cross(tan, n);
	along = mix(b.w, c.w, f);
	float thick = radius * mix(row(i, 1).w, row(i + 1, 1).w, f);
	// 端は丸く閉じる
	float edge = min(u, float(count - 1) - u) * lbc;
	thick *= sqrt(clamp(edge / (radius * 0.8), 0.0, 1.0));
	if (VERTEX.y > float(count - 1) + 0.0001) thick = 0.0;
	// 燃えている所は細る
	float near = exp(-pow((along - burn_at) / (0.022 + 0.03 * burn), 2.0)) * burn;
	thick *= 1.0 - 0.62 * near;
	// 3本の子なわ
	float part = floor(UV.x * 3.0);
	strand = part;
	across = UV.x * 3.0 - part;            // 0〜1（子なわの中）
	float al = (across - 0.5) * 2.0944;    // −60°〜60°
	float dd = 0.52; float rr = 0.50;
	float r = dd * cos(al) + sqrt(max(rr * rr - dd * dd * sin(al) * sin(al), 0.0));
	float th = (part + across) * 2.0944 + along * LAY;
	vec3 er = n * cos(th) + bi * sin(th);
	float tc = (part + 0.5) * 2.0944 + along * LAY;
	vec3 ec = n * cos(tc) + bi * sin(tc);
	vec3 off = er * r * thick;
	vec3 et = -n * sin(th) + bi * cos(th);
	vec3 way = normalize(tan + et * r * thick * LAY);     // 子なわの向き
	vec3 nor = off - ec * dd * thick;
	nor = nor - way * dot(nor, way);
	NORMAL = normalize(nor + er * thick * 0.25 + vec3(1e-6));
	float shiver = buzz * sin(3.14159 * clamp(along / max(whole, 0.01), 0.0, 1.0) * 2.0) * sin(buzz_t);
	VERTEX = pos + off + n * shiver;
	across = across * 2.0 - 1.0;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	float k = abs(across);
	// 糸の筋：子なわに沿って細く走る
	float lane = across * 7.0 + along * 46.0;
	float yarn = hash(vec2(floor(lane), strand));
	float line = abs(fract(lane) - 0.5) * 2.0;
	vec3 col = hemp * (0.90 + 0.16 * yarn) * (1.0 - 0.10 * smoothstep(0.7, 1.0, line));
	col *= 1.0 + 0.05 * (strand - 1.0);
	// 目印の糸
	float mark = (strand < 0.5) ? smoothstep(0.46, 0.38, abs(across + 0.05)) : 0.0;
	col = mix(col, tracer * (0.86 + 0.2 * yarn), mark);
	// 谷は暗い
	float deep = smoothstep(0.45, 1.0, k);
	col *= mix(vec3(1.0), vec3(0.50, 0.38, 0.30), deep);
	// こげ
	float near = exp(-pow((along - burn_at) / (0.03 + 0.085 * burn), 2.0));
	float ch = clamp(near * burn * 2.4, 0.0, 1.0);
	ch = max(ch, char_a > 0.0 ? smoothstep(char_a, char_a * 0.35, along + 0.015 * yarn) : 0.0);
	ch = max(ch, char_b > 0.0 ? smoothstep(char_b, char_b * 0.35, whole - along + 0.015 * yarn) : 0.0);
	col = mix(col, vec3(0.045, 0.032, 0.028), ch);
	ALBEDO = col;
	ROUGHNESS = 0.94;
	SPECULAR = 0.2;
	float ring = smoothstep(0.35, 0.8, ch) * smoothstep(1.0, 0.8, ch);
	float core = burn > 0.0 ? near * step(0.001, burn) : 0.0;
	EMISSION = vec3(3.2, 0.85, 0.12) * (ring * step(0.001, burn) * 0.9 + pow(core, 6.0) * (0.6 + 0.5 * yarn) * burn) + hemp * 0.045 * (1.0 - ch);
	AO = 1.0 - 0.6 * deep;
	AO_LIGHT_AFFECT = 0.5;
}
"""

static var _shader: Shader
static var _tubes := {}                      # 節の数の段 → 使い回すメッシュ

var points := PackedVector3Array()          # いま描いている節
var length := 0.0                           # 描いている線の長さ
var _mat: ShaderMaterial
var _img_n := 0
var _tex: ImageTexture


func _init() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	material_override = _mat
	visible = false


func tint(color: Color, mark: Color = TRACER) -> void:
	_mat.set_shader_parameter("hemp", color)
	_mat.set_shader_parameter("tracer", mark)


func thick(radius: float) -> void:
	_mat.set_shader_parameter("radius", radius)


func fire(at: float, k: float) -> void:
	_mat.set_shader_parameter("burn_at", at)
	_mat.set_shader_parameter("burn", clampf(k, 0.0, 1.0))


func scorch(a: float, b: float) -> void:
	_mat.set_shader_parameter("char_a", a)
	_mat.set_shader_parameter("char_b", b)


func shiver(amount: float, phase: float) -> void:
	_mat.set_shader_parameter("buzz", amount)
	_mat.set_shader_parameter("buzz_t", phase)


# 節をつないで描く。from_s＝最初の節の、ロープの上の道のり（より目の流れを、引いた分だけ動かす）
func show_line(pts: PackedVector3Array, from_s: float = 0.0) -> void:
	var n := pts.size()
	if n < 2:
		visible = false
		points = pts
		return
	points = pts
	visible = true
	var data := PackedFloat32Array()
	data.resize(n * 8)
	var s := 0.0
	var lo := pts[0]
	var hi := pts[0]
	var t0 := (pts[1] - pts[0]).normalized()
	var side := t0.cross(Vector3.UP if absf(t0.y) < 0.9 else Vector3.RIGHT).normalized()
	if side == Vector3.ZERO:
		side = Vector3.RIGHT
	for i in n:
		var p := pts[i]
		if i > 0:
			s += p.distance_to(pts[i - 1])
		var dir := pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		var l := dir.length()
		if l > 0.00001:
			dir /= l
			var next := side - dir * side.dot(dir)
			if next.length_squared() > 0.0001:
				side = next.normalized()
		var j := i * 4
		data[j] = p.x
		data[j + 1] = p.y
		data[j + 2] = p.z
		data[j + 3] = s + from_s
		j = (n + i) * 4
		data[j] = side.x
		data[j + 1] = side.y
		data[j + 2] = side.z
		data[j + 3] = 1.0
		lo = lo.min(p)
		hi = hi.max(p)
	length = s
	var img := Image.create_from_data(n, 2, false, Image.FORMAT_RGBAF, data.to_byte_array())
	if _tex == null or _img_n != n:
		_tex = ImageTexture.create_from_image(img)
		_img_n = n
		_mat.set_shader_parameter("nodes", _tex)
		_mat.set_shader_parameter("count", n)
		mesh = _tube(n)
	else:
		_tex.update(img)
	_mat.set_shader_parameter("whole", s + from_s)
	custom_aabb = AABB(lo - Vector3.ONE * 0.1, hi - lo + Vector3.ONE * 0.2)


# いま描いている形の、あらい筒 [頂点, 三角形の番号]（この節から見た場所）。
# メッシュそのものは節の番号しか持っていない（形はシェーダーが作る）ので、形を知りたい所（念力のオーラなど）はこれを使う
func rough_shape() -> Array:
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in points.size():
		var way := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var a := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized() * RADIUS
		var b := way.cross(a)
		for k in 4:
			verts.append(points[i] + a * cos(k * PI * 0.5) + b * sin(k * PI * 0.5))
			if i > 0:
				var n := i * 4 + k
				var m := i * 4 + (k + 1) % 4
				idx.append_array([n - 4, n, m, n - 4, m, m - 4])
	return [verts, idx]


# 筒：y＝節の番号。x＝0、UV.x＝1周のどこか。形はシェーダーが作る
static func _tube(n: int) -> ArrayMesh:
	var step := 8
	while step < n:
		step = step * 3 / 2 if step % 2 == 0 and step >= 16 else step * 2
	if _tubes.has(step):
		return _tubes[step]
	var rows := (step - 1) * RINGS + 1
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	# 子なわの境目は、頂点を分ける（谷をはっきり折る）
	var cols: Array[float] = []
	for part in 3:
		for k in SIDES / 3 + 1:
			cols.append((float(part) + clampf(float(k) / float(SIDES / 3), 0.0005, 0.9995)) / 3.0)
	var w := cols.size()
	for r in rows:
		for c: float in cols:
			verts.append(Vector3(0, float(r) / float(RINGS), 0))
			uvs.append(Vector2(c, 0))
	for r in rows - 1:
		for c in w - 1:
			if c % (SIDES / 3 + 1) == SIDES / 3:
				continue
			var a := r * w + c
			idx.append_array(PackedInt32Array([a, a + w, a + 1, a + 1, a + w, a + w + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_tubes[step] = out
	return out
