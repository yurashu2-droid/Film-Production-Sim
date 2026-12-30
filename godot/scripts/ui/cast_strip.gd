extends RefCounted
## キャラのモデルから「生身」（肌・顔・髪）の部品だけを抜いた絵を作る（キャラ選びのタンス用。2026-11-23 ユーザー：服と持ち物だけを吊るす）。
## モデルは1枚の絵だが、中は、つながっていない部品（島）の集まり（帽子・頭・目・服・靴…）。部品ごとに、
##   ・テクスチャの平均の色が、そのキャラの肌の色に近い　　・顔の骨（目・まぶた・瞳・口）に付いている
## のどちらかなら、その部品の三角を抜く。下調べの道具は tools/cast_parts.py（部品の表を出す）。
## 段ボール頭（箱が頭）とロボットは、抜く所が無い。
const SKIN := {
	"01": ["c58b2c", "9b6521", "3e241b"],      # 黄色い手・顔と靴・髪
	"02": ["9aa359", "c18e7a"],                # 緑の頭・口
	"03": ["cab9cf"],                          # 薄紫の頭
	"04": ["cec8c0"],                          # 白い頭
	"06": ["d2b169"],                          # からし色の腕と手
	"M02": ["733311", "5b4034"],               # おなかの電球と、その留め輪
}
# 肌と似た色の服がある時は、付いている骨でも絞る（04：頭と靴・えり巻きが同じ白 / 06：手と王冠が同じ黄）
const ONLY_ON := {
	"03": ["FACE", "JAW"],
	"04": ["FACE", "JAW"],
	"06": ["UPPER_ARM", "FOREARM", "HAND", "FINGERS", "THUMB"],
}
# 段ボール頭とロボット（2026-11-23 ユーザー）。1回目は、箱そのもの・ロボットの殻を消して「必須の部分だけ消えてる」と言われた。
# 見て誰か分かる物（箱・殻）は残して、ほかの5人の「頭と顔」に当たる所を抜く：
#   段ボール頭：箱は残り、箱に付いた目・まぶた・口が無くなる（ただの段ボール箱になる）
#   ロボット：殻は残り、画面の顔・おなかの窓・ランプが無くなる（穴の開いた空の殻になる）
const DROP_BONES := {
	"09": ["EYE", "LID", "PUPIL"],
}
# 段ボール頭の口は、箱にあいた本物の切れ目なので、抜くと穴が残る。口のあった所を、紙テープで1周ぶん巻いてふさぐ（ふつうの箱に見える）
#   右の横の面 → 前の角 → 前の面。下・まん中・上の3点ずつ（箱の面から 1.7cm 外）。TAPE_FROM：後ろの面のテープの四すみ（絵をここから借りる）
const TAPE := [
	Vector3(-0.866, 2.240, 0.270), Vector3(-0.870, 2.375, 0.272), Vector3(-0.874, 2.510, 0.274),
	Vector3(-0.868, 2.240, 0.417), Vector3(-0.872, 2.375, 0.419), Vector3(-0.876, 2.510, 0.420),
	Vector3(-0.869, 2.240, 0.519), Vector3(-0.873, 2.375, 0.520), Vector3(-0.877, 2.510, 0.522),
	Vector3(-0.864, 2.240, 0.554), Vector3(-0.868, 2.375, 0.555), Vector3(-0.872, 2.510, 0.557),
	Vector3(-0.853, 2.240, 0.571), Vector3(-0.857, 2.375, 0.572), Vector3(-0.861, 2.510, 0.574),
	Vector3(-0.835, 2.239, 0.582), Vector3(-0.840, 2.374, 0.584), Vector3(-0.844, 2.509, 0.585),
	Vector3(-0.793, 2.238, 0.588), Vector3(-0.798, 2.373, 0.589), Vector3(-0.802, 2.508, 0.591),
	Vector3(-0.515, 2.231, 0.591), Vector3(-0.519, 2.366, 0.593), Vector3(-0.524, 2.501, 0.594),
	Vector3(-0.178, 2.222, 0.595), Vector3(-0.182, 2.357, 0.597), Vector3(-0.187, 2.492, 0.598),
	Vector3(0.159, 2.213, 0.600), Vector3(0.155, 2.348, 0.601), Vector3(0.150, 2.483, 0.602),
	Vector3(0.598, 2.201, 0.606), Vector3(0.593, 2.336, 0.607), Vector3(0.589, 2.471, 0.608),
]
const TAPE_FROM := [Vector3(0.033, 3.157, -0.713), Vector3(0.286, 3.157, -0.716), Vector3(0.031, 2.672, -0.712), Vector3(0.271, 2.660, -0.713)]
const KEEP := {}
const HIDE_MESH := {"M02": ["screen", "glass"]}      # 別の絵になっている部品は、絵ごと隠す
const KEEP_FACE := ["09", "M02"]               # 目・口の骨の決まりを使わないキャラ（ロボットの手は JAW_ という名前の骨）
const FACE_PARTS := ["EYE", "LID", "PUPIL", "MOUTH", "JAW"]
const NEAR := 0.085                            # 色の近さ（RGB の差の長さ。0〜1）
static var _cache: Dictionary = {}


# vis（cast_visual.gd）の体の絵を、生身を抜いた絵に替える。抜く所の無いキャラは、そのまま
static func strip(vis: Node3D, tag: String) -> void:
	if not SKIN.has(tag) and not DROP_BONES.has(tag):
		return
	for mi: MeshInstance3D in vis.find_children("*", "MeshInstance3D", true, false):
		for part: String in HIDE_MESH.get(tag, []):
			if str(mi.name).ends_with(part):
				mi.visible = false
	var skel: Skeleton3D = vis.skel
	for mi: MeshInstance3D in vis.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.mesh.get_surface_count() != 1 or mi.skin == null:
			continue
		var key := tag + ":" + str(mi.name)
		if not _cache.has(key):
			_cache[key] = _build(mi, skel, tag)
		if _cache[key] != null:
			mi.mesh = _cache[key]


static func _build(mi: MeshInstance3D, skel: Skeleton3D, tag: String) -> Mesh:
	var mesh := mi.mesh
	var arrays := mesh.surface_get_arrays(0)
	# テクスチャを貼っていない絵（ロボットの画面・ガラス）は、UV や骨が無い。そのまま残す
	for need: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_INDEX, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
		if arrays[need] == null:
			return null
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var mat := mesh.surface_get_material(0) as BaseMaterial3D
	if verts.is_empty() or index.is_empty() or bones.is_empty() or mat == null or mat.albedo_texture == null:
		return null
	var image := mat.albedo_texture.get_image()
	if image.is_compressed():
		image.decompress()
	# 骨の番号（絵の中の番号＝skin の並び）→ 顔の骨か
	var is_face := PackedByteArray()
	is_face.resize(mi.skin.get_bind_count())
	var is_zone := PackedByteArray()          # 肌の色で抜いてよい骨か（ONLY_ON が無ければ、どこでも）
	is_zone.resize(mi.skin.get_bind_count())
	for b in mi.skin.get_bind_count():
		var bone_name := str(mi.skin.get_bind_name(b))
		if bone_name == "" and mi.skin.get_bind_bone(b) >= 0:
			bone_name = skel.get_bone_name(mi.skin.get_bind_bone(b))
		for part: String in FACE_PARTS:
			if bone_name.begins_with(part):
				is_face[b] = 1
		if tag in KEEP_FACE:
			is_face[b] = 0
		for part: String in DROP_BONES.get(tag, []):
			if bone_name.begins_with(part):
				is_face[b] = 1               # 丸ごと抜く骨は、顔の骨と同じ扱いで数える
		is_zone[b] = 0 if ONLY_ON.has(tag) else 1
		for part: String in ONLY_ON.get(tag, []):
			if bone_name.begins_with(part):
				is_zone[b] = 1
	var n := verts.size()
	# 同じ場所の頂点を1つにまとめる（縫い目で頂点が分かれているため）
	var weld := PackedInt32Array()
	weld.resize(n)
	var seen: Dictionary = {}
	for i in n:
		var k := Vector3i((verts[i] * 20000.0).round())
		if not seen.has(k):
			seen[k] = seen.size()
		weld[i] = seen[k]
	var parent := PackedInt32Array()
	parent.resize(seen.size())
	for i in parent.size():
		parent[i] = i
	for t in range(0, index.size(), 3):
		var a := _find(parent, weld[index[t]])
		for j: int in [1, 2]:
			var b := _find(parent, weld[index[t + j]])
			if a != b:
				parent[b] = a
	# 部品ごとに、色と、顔の骨の重みを集める
	var per := bones.size() / n
	var groups := parent.size()
	var sum := PackedVector3Array()
	sum.resize(groups)
	var count := PackedInt32Array()
	count.resize(groups)
	var face := PackedFloat32Array()
	face.resize(groups)
	var total := PackedFloat32Array()
	total.resize(groups)
	var zone := PackedFloat32Array()
	zone.resize(groups)
	var size := Vector2(image.get_size() - Vector2i.ONE)
	var comp := PackedInt32Array()
	comp.resize(n)
	for i in n:
		var c := _find(parent, weld[i])
		comp[i] = c
		var uv := uvs[i].posmod(1.0) * size
		var px := image.get_pixel(int(uv.x), int(uv.y))
		sum[c] += Vector3(px.r, px.g, px.b)
		count[c] += 1
		for j in per:
			var w := weights[i * per + j]
			total[c] += w
			if bones[i * per + j] < is_face.size() and is_face[bones[i * per + j]] == 1:
				face[c] += w
			if bones[i * per + j] < is_zone.size() and is_zone[bones[i * per + j]] == 1:
				zone[c] += w
	var skins: Array[Vector3] = []
	var keeps: Array[Vector3] = []
	for hex: String in KEEP.get(tag, []):
		var kc := Color(hex)
		keeps.append(Vector3(kc.r, kc.g, kc.b))
	for hex: String in SKIN.get(tag, []):
		var col := Color(hex)
		skins.append(Vector3(col.r, col.g, col.b))
	var drop := PackedByteArray()
	drop.resize(groups)
	for c in groups:
		if count[c] == 0:
			continue
		var mean0 := sum[c] / float(count[c])
		var kept_color := false
		for kc: Vector3 in keeps:
			if mean0.distance_to(kc) < NEAR:
				kept_color = true
		if kept_color:
			continue
		if total[c] > 0.0 and face[c] / total[c] > 0.5:
			drop[c] = 1
			continue
		# テクスチャは sRGB のまま読んでいるので、色の表（sRGB の 16 進）と、そのまま比べる
		if total[c] <= 0.0 or zone[c] / total[c] < 0.5:
			continue
		var mean := sum[c] / float(count[c])
		for s: Vector3 in skins:
			if mean.distance_to(s) < NEAR:
				drop[c] = 1
	var kept := PackedInt32Array()
	for t in range(0, index.size(), 3):
		if drop[comp[index[t]]] == 0:
			kept.append(index[t])
			kept.append(index[t + 1])
			kept.append(index[t + 2])
	arrays[Mesh.ARRAY_INDEX] = kept
	if tag == "09":
		_tape(arrays, mi, skel, per)
	var out := ArrayMesh.new()
	var flags := 0
	if per == 8:
		flags = Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	if mat.emission_enabled:                    # ロボット：中に人がいないので、灯りも消えている
		mat = mat.duplicate() as BaseMaterial3D
		mat.emission_enabled = false
	out.surface_set_material(0, mat)
	return out


static func _find(parent: PackedInt32Array, x: int) -> int:
	while parent[x] != x:
		parent[x] = parent[parent[x]]
		x = parent[x]
	return x


# 口の上に、紙テープの三角を足す（FACE の骨に付ける）
static func _tape(arrays: Array, mi: MeshInstance3D, skel: Skeleton3D, per: int) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var face_bone := 0
	for b in mi.skin.get_bind_count():
		var bone_name := str(mi.skin.get_bind_name(b))
		if bone_name == "" and mi.skin.get_bind_bone(b) >= 0:
			bone_name = skel.get_bone_name(mi.skin.get_bind_bone(b))
		if bone_name == "FACE":
			face_bone = b
	var from: Array[Vector2] = []                 # 後ろのテープの四すみの、絵の中の場所
	for want: Vector3 in TAPE_FROM:
		var best := 0
		for i in verts.size():
			if verts[i].distance_squared_to(want) < verts[best].distance_squared_to(want) and normals[i].z < -0.7:
				best = i
		from.append(uvs[best])
	var rows := TAPE.size() / 3
	var run := 0.0
	var base := verts.size()
	for r in rows:
		var ahead: Vector3 = TAPE[mini(r + 1, rows - 1) * 3 + 1] - TAPE[maxi(r - 1, 0) * 3 + 1]
		if r > 0:
			run += (TAPE[r * 3 + 1] as Vector3).distance_to(TAPE[r * 3 - 2])
		for c in 3:
			var at: Vector3 = TAPE[r * 3 + c]
			if c != 1:                            # ふちは、手でちぎって貼ったように、少しだけ波打つ
				at.y += 0.007 * sin(run * 9.0 + c * 2.0)
			if r == 0 or r == rows - 1:           # 端は、ななめに切れている
				at += ahead.normalized() * (0.025 * float(c - 1))
			verts.append(at)
			normals.append(ahead.cross(Vector3.UP).normalized())
			var k := pingpong(run / 0.40, 1.0)     # 絵は、折り返しながら借りる
			var a := from[0].lerp(from[1], c * 0.5)
			uvs.append(a.lerp(from[2].lerp(from[3], c * 0.5), k))
			for j in per:
				bones.append(face_bone if j == 0 else 0)
				weights.append(1.0 if j == 0 else 0.0)
	for r in rows - 1:
		for c in 2:
			var i := base + r * 3 + c
			for k: int in [i, i + 1, i + 3, i + 3, i + 1, i + 4]:
				index.append(k)
	if arrays[Mesh.ARRAY_TANGENT] != null:
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		for r in rows:
			var ahead: Vector3 = (TAPE[mini(r + 1, rows - 1) * 3 + 1] - TAPE[maxi(r - 1, 0) * 3 + 1]).normalized()
			for c in 3:
				tangents.append_array(PackedFloat32Array([ahead.x, ahead.y, ahead.z, 1.0]))
		arrays[Mesh.ARRAY_TANGENT] = tangents
	for extra: int in [Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV2]:
		arrays[extra] = null
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = index
