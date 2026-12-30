extends Node
## 遠くの物を、1つにまとめて描く（軽くするだけの仕組み。見た目と遊びは変わらない）。
##   ・三脚つきカメラ・マイク・照明などは、1台が 200〜300 個の部品でできていて、部品の数だけ描く回数が増える
##   ・離れて見る時（FAR より遠い）だけ、同じ材質どうしを1つにまとめた写しに差し替える。近くでは、もとの部品を描く
##     差し替えは Godot の visibility_range に任せる（どのカメラから見ても、そのカメラからの距離で決まる）
##   ・部品が動いた・色が変わった・付いた・外れた時は、写しをしまって、止まってから作り直す（止まらない物は、ずっともとのまま）
##   ・写しは 0.1〜0.4 秒かかるので、画面が止まらないように3つに分ける：形を読む（1コマに READ_MS まで）→ 裏でつなぐ → 1コマに1枚ずつ渡す
##     裏の仕事は計算だけ。描画の係（RenderingServer）に触ると、表の返事を待って、やめる時に固まる
## 物のほうには何も足さない。写しは物の子（FarMesh）で、当たり判定は無い
const MIN_PARTS := 14          # これより部品の少ない物は、そのまま
const FAR := 9.0               # これより遠いと、写しを描く
const KEEP := 1.5              # 部品のほうは、もう少し遠くまで残す（部品ごとに中心がちがうので、すき間の出ないように重ねる）
const CHECK := 5.0             # カメラがこれより近い物は、調べない（もとの部品を描いている）
const HOLD := 40               # 覚えておく写しの数（同じ形なら、作り直さずに使う）
const READ_MS := 1.5           # 部品の形を読むのに、1コマで使う時間

var game: Node
var _made := {}                # 物 → {sign, seen, on, node, parts}
var _ready_made := {}          # 形の印 → [[メッシュ, 描く層, 影], …]
var _queue: Array = []
var _job := {}                 # いま作っている1つ {key, todo, groups, id, out, done, stop}


func setup() -> void:
	set_process(DisplayServer.get_name() != "headless")


func _exit_tree() -> void:
	if _job.has("id") and not _job.has("made"):      # 済んだ仕事は、もう待てない
		_job.stop = true
		WorkerThreadPool.wait_for_task_completion(_job.id)
	_job = {}


# 1コマに1つだけ調べる
func _process(_delta: float) -> void:
	if not _job.is_empty():
		_work()
	if _queue.is_empty():
		for key: Variant in _made.keys():
			if not is_instance_valid(key):
				_made.erase(key)
		_queue = game.props.values()
		return
	var prop: Variant = _queue.pop_back()
	if not is_instance_valid(prop) or prop.absent or not (prop as Node3D).is_visible_in_tree():
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null and cam.global_position.distance_to((prop as Node3D).global_position) > CHECK:
		_look(prop)


func _look(prop: Node3D) -> void:
	var at: Dictionary = _made.get(prop, {"sign": 0, "seen": 0, "on": false, "node": null, "parts": []})
	_made[prop] = at
	var parts := _parts(prop)
	if parts.size() < MIN_PARTS:
		_show(at, false)
		return
	var key := _key(parts)
	var sign := hash([key, parts.map(func(it: Array) -> int: return (it[0] as Object).get_instance_id())])
	if sign != at.sign:
		_show(at, false)
		if sign == at.seen:        # 2回続けて同じ＝止まっている
			if _ready_made.has(key):
				_put(prop, parts, at, _ready_made[key])
				at.sign = sign
				_show(at, true)
			elif _job.is_empty():
				_start(key, parts)
	at.seen = sign


# まとめてよい部品：いま見えていて、骨で動かない物
func _parts(prop: Node3D) -> Array:
	var out: Array = []
	var stack: Array = [[prop, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		for child: Node in (it[0] as Node).get_children():
			var n := child as Node3D
			if n == null or not n.visible or n.top_level or n.has_meta("far_mesh"):
				continue
			var xf: Transform3D = it[1] * n.transform
			var mi := n as MeshInstance3D
			if mi != null and mi.mesh != null and mi.skin == null and mi.transparency == 0.0 and mi.visibility_range_begin == 0.0 \
					and mi.get_blend_shape_count() == 0:
				out.append([mi, xf])
			stack.append([n, xf])
	return out


# 形の印：部品の形・位置・材質が同じなら、同じ数（同じカメラが3台あっても、写しは1つで済む）
func _key(parts: Array) -> int:
	var seen: Array = []
	for it: Array in parts:
		var mi: MeshInstance3D = it[0]
		seen.append(_round(it[1]))
		seen.append(mi.mesh.get_instance_id())
		seen.append(mi.layers)
		seen.append(mi.cast_shadow)
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			seen.append(mat.get_instance_id() if mat != null else 0)
	return hash(seen)


# 物理の揺れで、動いていないのに変わったと見ないように、0.5 mm で丸める
func _round(xf: Transform3D) -> Array:
	return [(xf.origin * 2000.0).round(), (xf.basis.x * 500.0).round(), (xf.basis.y * 500.0).round(), (xf.basis.z * 500.0).round()]


# 作り始める。まず、つなぐ部品を書き出す
func _start(key: int, parts: Array) -> void:
	var groups := {}           # [描く層, 影, 材質] → [[形の配列, 位置], …]
	var todo: Array = []
	for it: Array in parts:
		var mi: MeshInstance3D = it[0]
		for s in mi.mesh.get_surface_count():
			if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			todo.append([mi.mesh, s, it[1], [mi.layers, mi.cast_shadow, mi.get_active_material(s)]])
	_job = {"key": key, "todo": todo, "groups": groups, "out": [], "done": [], "stop": false}


func _work() -> void:
	var until := Time.get_ticks_usec() + int(READ_MS * 1000.0)
	while not _job.todo.is_empty():
		var it: Array = _job.todo.pop_back()
		if not _job.groups.has(it[3]):
			_job.groups[it[3]] = []
		_job.groups[it[3]].append([(it[0] as Mesh).surface_get_arrays(it[1]), it[2]])
		if Time.get_ticks_usec() > until:
			return
	if not _job.has("id"):
		_job.id = WorkerThreadPool.add_task(_join.bind(_job), false, "far_merge")
	elif not _job.has("made"):
		if WorkerThreadPool.is_task_completed(_job.id):
			WorkerThreadPool.wait_for_task_completion(_job.id)
			_job.made = true
	elif not _job.out.is_empty():
		var one: Array = _job.out.pop_back()
		_job.done.append([(one[1] as ImporterMesh).get_mesh(), one[0][0], one[0][1]])
	else:
		if _ready_made.size() >= HOLD:
			_ready_made.clear()
		_ready_made[_job.key] = _job.done
		_job = {}


# 裏の仕事：同じ材質の部品を、1つの形につなぐ。遠いほど角の少ない形も作る
static func _join(job: Dictionary) -> void:
	for kind: Array in job.groups:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var t := PackedFloat32Array()
		var uv := PackedVector2Array()
		var col := PackedColorArray()
		var idx := PackedInt32Array()
		var list: Array = job.groups[kind]
		var use := func(slot: int) -> bool: return list.any(func(it: Array) -> bool: return it[0][slot] != null)
		var use_t: bool = use.call(Mesh.ARRAY_TANGENT)
		var use_uv: bool = use.call(Mesh.ARRAY_TEX_UV)
		var use_col: bool = use.call(Mesh.ARRAY_COLOR)
		for it: Array in list:
			if job.stop:
				return
			var a: Array = it[0]
			var xf: Transform3D = it[1]
			var from := v.size()
			var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var more := pts.size()
			v.append_array(xf * pts)
			var turn := Transform3D(xf.basis.inverse().transposed(), Vector3.ZERO)
			if a[Mesh.ARRAY_NORMAL] != null:
				var nn: PackedVector3Array = turn * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)
				for k in nn.size():
					nn[k] = nn[k].normalized()
				n.append_array(nn)
			else:
				n.resize(from + more)
			if use_t:
				var tt := PackedFloat32Array()
				if a[Mesh.ARRAY_TANGENT] != null:
					tt = a[Mesh.ARRAY_TANGENT]
					for k in more:
						var d := (xf.basis * Vector3(tt[k * 4], tt[k * 4 + 1], tt[k * 4 + 2])).normalized()
						tt[k * 4] = d.x
						tt[k * 4 + 1] = d.y
						tt[k * 4 + 2] = d.z
				else:
					for k in more:
						tt.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 1.0]))
				t.append_array(tt)
			if use_uv:
				if a[Mesh.ARRAY_TEX_UV] != null:
					uv.append_array(a[Mesh.ARRAY_TEX_UV])
				else:
					uv.resize(from + more)
			if use_col:
				if a[Mesh.ARRAY_COLOR] != null:
					col.append_array(a[Mesh.ARRAY_COLOR])
				else:
					var white := PackedColorArray()
					white.resize(more)
					white.fill(Color.WHITE)
					col.append_array(white)
			var ii := PackedInt32Array(range(more)) if a[Mesh.ARRAY_INDEX] == null else (a[Mesh.ARRAY_INDEX] as PackedInt32Array)
			for k in ii.size():
				ii[k] += from
			if xf.basis.determinant() < 0.0:      # 裏返しに置いた部品は、面の向きを戻す
				for k in range(0, ii.size() - 2, 3):
					var was := ii[k]
					ii[k] = ii[k + 1]
					ii[k + 1] = was
			idx.append_array(ii)
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		if use_t:
			arrays[Mesh.ARRAY_TANGENT] = t
		if use_uv:
			arrays[Mesh.ARRAY_TEX_UV] = uv
		if use_col:
			arrays[Mesh.ARRAY_COLOR] = col
		arrays[Mesh.ARRAY_INDEX] = idx
		var made := ImporterMesh.new()
		made.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, kind[2])
		made.generate_lods(25.0, 60.0, [])
		job.out.append([kind, made])


func _put(prop: Node3D, parts: Array, at: Dictionary, meshes: Array) -> void:
	if at.node != null and is_instance_valid(at.node):
		(at.node as Node).queue_free()
	var root := Node3D.new()
	root.name = "FarMesh"
	root.set_meta("far_mesh", true)
	for it: Array in meshes:
		var one := MeshInstance3D.new()
		one.mesh = it[0]
		one.layers = it[1]
		one.cast_shadow = it[2]
		one.visibility_range_begin = FAR
		one.set_meta("far_mesh", true)
		root.add_child(one)
	prop.add_child(root)
	at.node = root
	at.parts = parts.map(func(it: Array) -> Node: return it[0])


func _show(at: Dictionary, on: bool) -> void:
	if at.on == on:
		return
	at.on = on
	if at.node != null and is_instance_valid(at.node):
		(at.node as Node3D).visible = on
	for mi: Variant in at.parts:
		if is_instance_valid(mi):
			(mi as MeshInstance3D).visibility_range_end = FAR + KEEP if on else 0.0
