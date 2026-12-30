extends Node
## 接着剤。物の表面に付けた点どうしを、物理の「点留め」でつなぐ（計算するのはホストだけ）。
## 留めた点は離れないが、その点のまわりには自由に回る（支点）。点以外の所は、くっついていないのと同じで、ふつうにぶつかる。
## 1点だけなら、ぶら下がる・倒れる・回る。離れた所をもう1点留めると、2点を結ぶ線を軸にした蝶番になる。
## 一直線でない3点を留めると、ほぼ固まる。接着した時の向きへ戻そうとする力は無い。
## 接着の点の印（丸）と、付ける前の下見は、制作班にだけ見える層に描く。撮影カメラ（film_camera.gd の CREW_LAYER と同じ番号）には映らない：
## モニター・見返し・試写会の映像に、丸が出ない（2026-11-14 ユーザー）
const CREW_LAYER := 1 << 11
const TOUCH := 0.12
const SEARCH := 0.18
## F で2つの印をつないだとき、片方を引き寄せる速さ（m/秒）・寄せ終わったとみる近さ（m）・あきらめるまでの秒数
const PULL_SPEED := 1.2
const PULL_DONE := 0.008
const PULL_TIME := 0.8
## 留めた2つの物が、互いに回る勢いの弱まる速さ（毎秒）。回り続けて止まらないのを防ぐだけの弱い抵抗
const SWING_DAMP := 1.5
## 3つ以上つながっている時は、この倍だけ早く弱める（連なった物は、互いに振り回し合って長く暴れるため）
const CROWD_DAMP := 2.5
## これより遅い回り方（rad/秒）には抵抗をかけない。止まりかけの物を起こし続けないため
const SWING_REST := 0.05
## 軽い物を、留めた相手に合わせて重くする時の、相手の重さの上限（kg。軽トラなどに留めても、とてつもなく重くしない）
const HEFT_LIMIT := 60.0
const HEFT_SHARE := 0.5    # 軽い方を、相手の重さのこの割合までは重くみる
## 3点目が、いちばん離れた2点を結ぶ線からこれ以上外れていれば「一直線でない」（固く留まっている）とみなす（m）
const RIGID_SPREAD := 0.05
## 留めた点がこれ以上離れたら、相手の裏側などに引っかかっているとみて、点が重なるまで互いに通り抜けさせる（m）
const JAM_GAP := 0.05
const JAM_CLEAR := 0.012
const JAM_TICKS := 12
## 引っかかりが続いたら周りの物も通り抜けさせるまでのコマ数・同じ組が何度も引っかかったら通り抜けさせたままにする回数
const JAM_WIDE := 15
const JAM_GIVE_UP := 3
## 引っかかりがほどける時の、軽い方の速さ（重い方から見て。m/秒）と回る速さ（rad/秒）の上限
const JAM_SPEED := 4.0
const JAM_SPIN := 12.0
const JOINED_TOAST := "接着した！ 留めた点を支点に回る。離れた所も留めると固まる"
var game: Node
var tool: RigidBody3D
var applying := false
var first := {} # peer -> [prop id, local surface point]
var pairs: Array = []
var joints := {}
var markers: Array[Node3D] = []
var _shown := {}
var _joint_specs := {}
var _preview := {}
var _preview_root: Node3D
var _preview_dots: Array[MeshInstance3D] = []
var _preview_line: ImmediateMesh
var _preview_time := 0.0
var _link_table := {}               # 物のID → {相手のID: {"points": [その物から見た、留めた点…], "rigid": 固く留まっているか}}（_links()）
var _link_key := 0
var _pass := {}                     # [参加者のID, 物のID] → true。持っている人の体を通り抜けさせている、ぶら下がった物（_let_pass）
var _fused := {}                    # [物のID, 物のID] → true。固く留まっていて、互いにぶつからなくしてある組（_even_out）
var _evened: Array[int] = []        # 計算の上の重さの下限を入れてある物（_even_out）
var _jammed := {}                   # [物のID, 物のID] → {"left": あと何コマ, "age": 何コマ続いたか, "near": いっしょに通り抜けさせる周りの組}（_unjam）
var _jam_count := {}                # [物のID, 物のID] → 引っかかった回数（接着の点が変わると数え直す）
var _apart := {}                    # [物のID, 物のID] → true。いま、互いにぶつからなくしてある組（_sort_out）
var _apart_time := 0
var _crowd := {}                    # 3つ以上つながった中にいる物のID → true（_even_out）
var hidden_among: Array[int] = []   # この物どうしの接着の点は見せない（金具に掛けた会社の看板の板。features/company_sign.gd）

func _ready() -> void:
	# 物を持つ処理が先に動いてから、接着した物どうしの回る勢いを弱める
	process_physics_priority = 10

func setup() -> void:
	Net.peer_left.connect(_peer_left)
	tool = game.stage.spawn("glue",Vector3(12.5,0.05,7.6))
	var label := Label3D.new()
	label.text = "接着剤"
	label.font = game.font
	label.font_size = 48
	# ボトルに印刷した文字：ボトルの幅に収める（はみ出すと、横に浮いた札に見える）
	label.pixel_size = minf(0.0015, tool.half.x * 2.0 * 0.85 / (48.0 * label.text.length()))
	label.position = tool.center + Vector3(0,0,tool.half.z+0.004)
	tool.add_child(label)

func handle_input(event: InputEvent) -> bool:
	var me: Node = game.local_player()
	if me == null or tool == null or game.ui_blocking() or me.held != tool.pid: return false
	# 接着剤を持っている間は、F を押すだけで塗る（塗るモードへの切り替えは無い）。
	# 左クリックは今までどおり「置く」。Shift+F は、付けた最初の点の取り消し
	if not event.is_action_pressed("operate"): return false
	if Input.is_key_pressed(KEY_SHIFT):
		h_cancel.rpc_id(1)
		_clear_preview()
		return true
	_update_preview(me)
	if _preview.get("ready",false):
		h_assisted_mark.rpc_id(1,me.cam.global_position,-me.cam.global_basis.z,_preview.a,_preview.b)
	else:
		h_mark.rpc_id(1,me.cam.global_position,-me.cam.global_basis.z)
	return true

func hint() -> String:
	if _preview.has("b") and (not _eligible(game.props.get(_preview.a)) or not _eligible(game.props.get(_preview.b))): _clear_preview()
	if _preview.get("ready",false):
		return "接着剤：%s ↔ %s　F で引き寄せて接着 ／ Shift+F 最初の点を取消 ／ 左クリックで置く" % [game.props[_preview.a].label,game.props[_preview.b].label]
	if _preview.get("count",0)>1:
		return "接着剤：相手が複数。F で1点目、次に接着したい物を狙って F ／ Shift+F 取消 ／ 左クリックで置く"
	if _preview.has("b"):
		return "接着剤：%s へもう少し近づける（接着は12cm以内） ／ F で2点を指定 ／ 左クリックで置く" % game.props[_preview.b].label
	return "接着剤：F 表面に点を付ける（2点で1組。点同士を近づけると接着） ／ Shift+F 最初の点を取消 ／ 左クリックで置く"

func _physics_process(delta: float) -> void:
	var me: Node = game.local_player()
	# 持っている間は、いつでも塗れる（相手の候補を出し続ける）
	applying = me != null and tool != null and me.held == tool.pid and not game.ui_blocking()
	if applying:
		_preview_time -= delta
		if _preview_time<=0.0:
			_preview_time = 0.1
			_update_preview(me)
	else: _clear_preview()
	_let_pass()
	if not Net.is_host() or game.replaying: return
	_calm_swing(delta)
	_unjam()
	var changed := false
	for pair: Dictionary in pairs:
		if pair.joined: continue
		var a: Node3D = game.props.get(pair.a)
		var b: Node3D = game.props.get(pair.b)
		if a == null or b == null or a.absent or b.absent: continue
		var pa: Vector3 = a.to_global(pair.pa)
		var pb: Vector3 = b.to_global(pair.pb)
		var already := _joined_points(pair)
		if already >= 2 and pa.distance_to(pb) <= SEARCH:
			# 3点目からは、引き寄せずに、今の形のまま固める（軸のまわりに引き寄せると、せっかく合わせた物が大きく傾く）
			pair.erase("pull")
			pair.erase("left")
			pair.pb = b.to_local(pa)
		elif pair.get("pull",false):
			# F で選んだ2点：動かしやすい方を、点どうしが重なるまで引き寄せてから留める
			pair.left = float(pair.get("left",PULL_TIME)) - delta
			if pa.distance_to(pb)>PULL_DONE and pair.left>0.0 and _pull(a,b,pa,pb):
				continue
			pair.erase("pull")
			pair.erase("left")
			# 同じ相手に、もう別の点が付いている時：点の間隔が2つの物で少し違うと、点どうしは重なりきらない。
			# そのまま留めると無理な力がたまり、持ち上げたとたんに飛んで行く。残ったすき間は、接着剤の厚みで埋める
			if already > 0: pair.pb = b.to_local(pa)
		elif pa.distance_to(pb)>TOUCH: continue
		elif already > 0:
			pair["pull"] = true
			pair["left"] = PULL_TIME
			continue
		pair.joined = true
		changed = true
	if changed:
		rx_state.rpc(snapshot())
		game.host_ev("toast",[JOINED_TOAST,0])

# その2つの物が、もう何点で留まっているか
func _joined_points(pair: Dictionary) -> int:
	return (_links().get(pair.a,{}).get(pair.b,{}).get("points",[]) as Array).size()

# 片方を、もう片方の点へ向けて動かす。動かせる物が無ければ false（そのまま、離れた所で留める）。
# 手に持っている物・固定した物・動かせない物は動かさない。両方動かせるなら軽い方を動かす
func _pull(a: RigidBody3D, b: RigidBody3D, pa: Vector3, pb: Vector3) -> bool:
	var can_a: bool = not (a.freeze or a.get("fixed") == true or a.get("immovable") == true or int(a.get("holder")) != 0)
	var can_b: bool = not (b.freeze or b.get("fixed") == true or b.get("immovable") == true or int(b.get("holder")) != 0)
	var mover: RigidBody3D = (a if a.mass < b.mass else b) if can_a and can_b else (b if can_b else (a if can_a else null))
	if mover == null: return false
	var gap: Vector3 = (pa - pb) if mover == b else (pb - pa)
	mover.sleeping = false
	mover.linear_velocity = gap.normalized() * minf(gap.length() * 10.0, PULL_SPEED)
	mover.angular_velocity *= 0.5
	return true

func allowed(who: int) -> bool:
	return tool != null and tool.holder == who and not game.replaying and not game.input_locked and game.state in [game.S.PREP,game.S.COUNTDOWN,game.S.TAKE]

@rpc("any_peer","call_local","reliable")
func h_mark(origin: Vector3, direction: Vector3) -> void:
	var who := Net.sender()
	if not Net.is_host() or not allowed(who): return
	var hit := _surface_hit(who,origin,direction)
	if hit.is_empty(): return
	mark(who,hit.collider.pid,hit.collider.to_local(hit.position))

func _surface_hit(who: int, origin: Vector3, direction: Vector3) -> Dictionary:
	if not origin.is_finite() or not direction.is_finite() or direction.length()<0.5: return {}
	var player: Node3D = game.players.get(who)
	if player == null or origin.distance_to(player.global_position)>8: return {}
	var q := PhysicsRayQueryParameters3D.create(origin,origin+direction.normalized()*9,1|2|4|16)
	q.exclude = [tool.get_rid()]
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not _eligible(hit.collider): return {}
	var prop: Node3D = hit.collider
	if hit.position.distance_to(player.global_position+Vector3.UP)>player.REACH: return {}
	return hit

func _eligible(prop: Object) -> bool:
	return prop is RigidBody3D and "pid" in prop and prop != tool and not prop.absent and prop.kind != "mark" and (not "operator" in prop or prop.operator == 0)

## local_point belongs to the explicitly selected source; no centre-distance guesses.
func nearby_candidates(pid: int, local_point: Vector3, only_pid := 0) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var source: Node3D = game.props.get(pid)
	if source == null or not _eligible(source) or not local_point.is_finite(): return result
	var point := source.to_global(local_point)
	var sphere := SphereShape3D.new()
	sphere.radius = SEARCH
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY,point)
	query.collision_mask = 1|2|4|16
	query.exclude = [source.get_rid()]
	if tool != null: query.exclude = [source.get_rid(),tool.get_rid()]
	var space := source.get_world_3d().direct_space_state
	var hits := space.intersect_shape(query,64)
	# A capped crowded query must not masquerade as a unique candidate.
	if hits.size()==64: return result
	var candidates := {}
	for hit: Dictionary in hits:
		if not _eligible(hit.collider): continue
		if only_pid!=0 and hit.collider.pid!=only_pid: continue
		candidates[hit.collider.pid] = hit.collider
	for id: int in candidates:
		var target: Node3D = candidates[id]
		var exclusions: Array[RID] = [source.get_rid()]
		if tool != null: exclusions.append(tool.get_rid())
		for hit: Dictionary in hits:
			if hit.rid != target.get_rid(): exclusions.append(hit.rid)
		query.exclude = exclusions
		var info := space.get_rest_info(query)
		if info.is_empty() or info.rid!=target.get_rid(): continue
		var distance := point.distance_to(info.point)
		if distance>SEARCH: continue
		if distance>0.003:
			var direction: Vector3 = (info.point-point).normalized()
			var ray := PhysicsRayQueryParameters3D.create(point+direction*0.001,info.point+direction*0.003,1|2|4|16)
			ray.exclude = [source.get_rid()]
			if tool != null: ray.exclude = [source.get_rid(),tool.get_rid()]
			var obstruction := space.intersect_ray(ray)
			if not obstruction.is_empty() and obstruction.collider!=target: continue
		result.append({"a":pid,"b":id,"pa":local_point,"pb":target.to_local(info.point),"gap":distance})
	result.sort_custom(func(a,b): return a.b<b.b)
	return result

@rpc("any_peer","call_local","reliable")
func h_assisted_mark(origin: Vector3, direction: Vector3, expected_a: int, expected_b: int) -> void:
	var who := Net.sender()
	if not Net.is_host() or not allowed(who): return
	var hit := _surface_hit(who,origin,direction)
	if hit.is_empty(): return
	var choices: Array[Dictionary]
	if first.has(who):
		var old: Array = first[who]
		if old[0]!=expected_a or hit.collider.pid!=expected_b: return
		choices = nearby_candidates(old[0],old[1],expected_b)
	else:
		if hit.collider.pid!=expected_a: return
		choices = nearby_candidates(expected_a,hit.collider.to_local(hit.position))
	if choices.size()!=1 or choices[0].b!=expected_b or choices[0].gap>SEARCH:
		game.ev.rpc_id(who,"toast",["接着する相手が動いた。もう一度狙ってクリック",0])
		return
	var choice: Dictionary = choices[0]
	if _duplicate_contact(choice): return
	# 2つの印が重なるまで引き寄せてから留める（_physics_process）。重なったら「接着した！」
	pairs.append({"a":choice.a,"b":choice.b,"pa":choice.pa,"pb":choice.pb,"joined":false,"pull":true,"left":PULL_TIME})
	first.erase(who)
	rx_state.rpc(snapshot())

func _duplicate_contact(choice: Dictionary) -> bool:
	for pair: Dictionary in pairs:
		if pair.a==choice.a and pair.b==choice.b and pair.pa.distance_to(choice.pa)<0.04 and pair.pb.distance_to(choice.pb)<0.04: return true
		if pair.a==choice.b and pair.b==choice.a and pair.pa.distance_to(choice.pb)<0.04 and pair.pb.distance_to(choice.pa)<0.04: return true
	return false

func _update_preview(me: Node) -> void:
	_preview.clear()
	var hit := _surface_hit(me.peer_id,me.cam.global_position,-me.cam.global_basis.z)
	if hit.is_empty():
		_clear_preview()
		return
	var choices: Array[Dictionary]
	if first.has(me.peer_id):
		var old: Array = first[me.peer_id]
		choices = nearby_candidates(old[0],old[1],hit.collider.pid)
	else:
		choices = nearby_candidates(hit.collider.pid,hit.collider.to_local(hit.position))
	_preview["count"] = choices.size()
	if choices.size()==1:
		_preview.merge(choices[0])
		_preview["ready"] = choices[0].gap<=SEARCH
		_show_preview(_preview)
	elif choices.size()>1:
		_show_preview(choices[0],false)
	else:
		if _preview_root != null: _preview_root.hide()

func _clear_preview() -> void:
	_preview.clear()
	_preview_time = 0.0
	if _preview_root != null: _preview_root.hide()

func _show_preview(choice: Dictionary, unambiguous := true) -> void:
	if _preview_root == null:
		_preview_root = Node3D.new()
		add_child(_preview_root)
		for i in 2:
			var dot := MeshInstance3D.new()
			var mesh := SphereMesh.new()
			mesh.radius = 0.035
			mesh.height = 0.07
			mesh.radial_segments = 12
			mesh.rings = 6
			dot.mesh = mesh
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			dot.material_override = mat
			dot.layers = CREW_LAYER
			_preview_root.add_child(dot)
			_preview_dots.append(dot)
		_preview_line = ImmediateMesh.new()
		var line := MeshInstance3D.new()
		line.mesh = _preview_line
		line.layers = CREW_LAYER
		_preview_root.add_child(line)
	var color := Color(0.2,0.9,1.0) if unambiguous and choice.gap<=SEARCH else Color(1.0,0.65,0.15)
	var pa: Vector3 = game.props[choice.a].to_global(choice.pa)
	var pb: Vector3 = game.props[choice.b].to_global(choice.pb)
	_preview_dots[0].global_position = pa
	_preview_dots[1].global_position = pb
	for dot: MeshInstance3D in _preview_dots: dot.material_override.albedo_color = color
	_preview_line.clear_surfaces()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	_preview_dots[1].visible = unambiguous
	if unambiguous:
		_preview_line.surface_begin(Mesh.PRIMITIVE_LINES,mat)
		_preview_line.surface_add_vertex(_preview_root.to_local(pa))
		_preview_line.surface_add_vertex(_preview_root.to_local(pb))
		_preview_line.surface_end()
	_preview_root.show()

func mark(who: int, pid: int, point: Vector3) -> void:
	if first.has(who):
		var old: Array = first[who]
		if old[0] == pid:
			game.ev.rpc_id(who,"toast",["2つ目の点は別の物に付けよう",0])
			return
		pairs.append({"a":old[0],"b":pid,"pa":old[1],"pb":point,"joined":false})
		first.erase(who)
		game.ev.rpc_id(who,"toast",["2点を付けた。接着剤を置いて物を動かし、黄色の点同士を合わせよう",0])
	else:
		first[who] = [pid,point]
		game.ev.rpc_id(who,"toast",["1点目を付けた。別の物の表面に2点目を付けよう",0])
	rx_state.rpc(snapshot())

@rpc("any_peer","call_local","reliable")
func h_cancel() -> void:
	if not Net.is_host() or not allowed(Net.sender()): return
	first.erase(Net.sender())
	rx_state.rpc(snapshot())

func snapshot() -> Dictionary:
	return {"first":first.duplicate(true),"pairs":pairs.duplicate(true)}

@rpc("authority","call_local","reliable")
func rx_state(data: Dictionary) -> void:
	restore(data,false)

@rpc("authority","call_remote","reliable")
func rx_snapshot(data: Dictionary) -> void:
	restore(data,false)

@rpc("authority","call_remote","reliable")
func rx_recorded(data: Dictionary) -> void:
	show_recorded(data)

func restore(data: Dictionary, broadcast := true) -> void:
	first = data.get("first",{}).duplicate(true)
	pairs = data.get("pairs",[]).duplicate(true)
	if broadcast: rebuild()
	else: _sync_joints()
	show_recorded(snapshot())
	if broadcast and Net.is_host() and Net.has_peers(): rx_snapshot.rpc(snapshot())

func drop_joints() -> void:
	for joint: Node in joints.values():
		remove_child(joint)
		joint.queue_free()
	joints.clear()
	_joint_specs.clear()

func rebuild() -> void:
	drop_joints()
	_sync_joints()

# 留め具が変わるたびに、つないだ物どうしの釣り合いを整える（ホスト）。
# 固く留まった組は、点だけで支えて、面どうしではぶつからないようにする（点と面が押し合うと、細かく震える）。
# 3つ以上つながった中では、計算の上でだけ、軽い物を相手に合わせて重くする（挟まれた軽い物が、はじき飛ばされるため）
func _even_out() -> void:
	var links := _links() if Net.is_host() and not game.replaying else {}
	var fused := {}
	var floors := {}
	for id: int in links:
		var prop: Node = game.props.get(id)
		if prop == null or not prop.has_method("solver_mass"): continue
		for other: int in links[id]:
			var mate: Node = game.props.get(other)
			if mate == null: continue
			floors[id] = maxf(floors.get(id,0.0),minf(mate.mass,HEFT_LIMIT)*HEFT_SHARE)
			if links[id][other].rigid and id < other and not prop.absent and not mate.absent: fused[[id,other]] = true
	_crowd.clear()
	for id: int in links:
		if _crowd.has(id): continue
		var all := connected_ids(id)
		if all.size() >= 3:
			for member: int in all: _crowd[member] = true
	_fused = fused
	_jammed.clear()
	_jam_count.clear()
	_sort_out(true)
	for id: int in _evened:
		if not floors.has(id) and game.props.has(id): game.props[id]._glue_heft = 0.0
	_evened.clear()
	for id: int in floors:
		var prop: Node = game.props[id]
		prop._glue_heft = floors[id] if _crowd.has(id) and floors[id] > prop.mass else 0.0
		_evened.append(id)

# ぶつからなくする組（固く留まった組・引っかかっている組）を、物理へ伝える。
# 留め具を作る・手を離す時に、エンジンや持つ処理がこの設定を消すことがあるので、check の時は付け直す
func _sort_out(check := false) -> void:
	var want := {}
	for key: Array in _fused: want[key] = true
	for key: Array in _jam_count:
		if _jam_count[key] >= JAM_GIVE_UP: want[key] = true
	for key: Array in _jammed:
		want[key] = true
		for near: Array in _jammed[key].near: want[near] = true
	for key: Array in _apart.keys():
		if want.has(key): continue
		var a: Node = game.props.get(key[0])
		var b: Node = game.props.get(key[1])
		# めり込んだまま戻すと、押し合って一気にはじける。離れるまで待つ（10コマに1回だけ確かめる）
		if a != null and b != null and _links().has(key[0]) and (not check or _overlap(a,b)): continue
		_apart.erase(key)
		if a == null or b == null: continue
		a.remove_collision_exception_with(b)
		b.remove_collision_exception_with(a)
	for key: Array in want:
		if _apart.has(key) and not check: continue
		_apart[key] = true
		var a: Node = game.props.get(key[0])
		var b: Node = game.props.get(key[1])
		if a == null or b == null: continue
		if not b in a.get_collision_exceptions(): a.add_collision_exception_with(b)
		if not a in b.get_collision_exceptions(): b.add_collision_exception_with(a)

# 2つの物の当たりの形が、はっきり重なっているか（ふれているだけなら false）
func _overlap(a: RigidBody3D, b: RigidBody3D) -> bool:
	if a.absent or b.absent: return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = b.collision_layer
	query.exclude = [a.get_rid()]
	var space := a.get_world_3d().direct_space_state
	for owner: int in a.get_shape_owners():
		if a.is_shape_owner_disabled(owner): continue
		for i in a.shape_owner_get_shape_count(owner):
			query.shape = a.shape_owner_get_shape(owner,i)
			query.transform = a.global_transform * a.shape_owner_get_transform(owner) * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*0.9),Vector3.ZERO)
			for hit: Dictionary in space.intersect_shape(query,16):
				if hit.collider == b: return true
	return false

func _key(one: int, other: int) -> Array:
	return [mini(one,other),maxi(one,other)]

# 留めた点が離れたままの組（振り回した拍子に、相手の裏側へ回って引っかかった）を、点が重なるまで通り抜けさせる。
# それでも戻らなければ、間に挟まっている周りの物も。何度も引っかかる組は、接着が変わるまで通り抜けさせたままにする
func _unjam() -> void:
	var changed := false
	for index: int in joints:
		if index >= pairs.size(): continue
		var pair: Dictionary = pairs[index]
		var a: RigidBody3D = game.props.get(pair.a)
		var b: RigidBody3D = game.props.get(pair.b)
		if a == null or b == null or (a.sleeping and b.sleeping): continue
		# 車に留めた荷物は数えない。走り出しで点が少し遅れるのは引っかかりではなく、通り抜けさせると荷台の床を抜けて落ちる
		if a.get("immovable") == true or b.get("immovable") == true: continue
		var key := _key(pair.a,pair.b)
		var gap: float = a.to_global(pair.pa).distance_to(b.to_global(pair.pb))
		# 固く留めた組は、面のでこぼこの分だけ点が合いきらないことがある。それは引っかかりに数えない
		var slack := JAM_GAP if _fused.has(key) else 0.0
		if gap <= (JAM_CLEAR if _jammed.has(key) else JAM_GAP) + slack: continue
		if not _jammed.has(key):
			_jammed[key] = {"left":0,"age":0,"near":[]}
			_jam_count[key] = int(_jam_count.get(key,0)) + 1
			changed = true
		_jammed[key].left = JAM_TICKS
		# 戻る勢いで、軽い方がはじけ飛ばないように
		var light := a if a.mass < b.mass else b
		var heavy := b if light == a else a
		if not light.freeze:
			light.linear_velocity = heavy.linear_velocity + (light.linear_velocity-heavy.linear_velocity).limit_length(JAM_SPEED)
			light.angular_velocity = light.angular_velocity.limit_length(JAM_SPIN)
	for key: Array in _jammed.keys():
		var jam: Dictionary = _jammed[key]
		jam.left -= 1
		jam.age += 1
		if jam.left <= 0:
			_jammed.erase(key)
			changed = true
		elif jam.age == JAM_WIDE:
			var around := {key[0]:true,key[1]:true}
			for id: int in key:
				for other: int in _links().get(id,{}): around[other] = true
			for one: int in around:
				for other: int in around:
					if one < other: jam.near.append([one,other])
			changed = true
	_apart_time += 1
	if changed or _apart_time % 10 == 0: _sort_out(_apart_time % 10 == 0)

func _joint_spec(pair: Dictionary) -> Dictionary:
	return {"a":pair.a,"b":pair.b,"pa":pair.pa,"pb":pair.pb,"body_a":game.props[pair.a].get_rid(),"body_b":game.props[pair.b].get_rid()}

func _sync_joints() -> void:
	if not Net.is_host() or game.replaying:
		drop_joints()
		_even_out()
		return
	var live := {}
	for i in pairs.size():
		var pair: Dictionary = pairs[i]
		var a: Node3D = game.props.get(pair.a)
		var b: Node3D = game.props.get(pair.b)
		if not pair.joined or a == null or b == null or a.absent or b.absent: continue
		live[i] = _joint_spec(pair)
	for i: int in joints.keys():
		if live.has(i) and _joint_specs.get(i) == live[i]: continue
		var joint: Node = joints[i]
		remove_child(joint)
		joint.queue_free()
		joints.erase(i)
		_joint_specs.erase(i)
	for i in pairs.size():
		if not live.has(i) or joints.has(i): continue
		var pair: Dictionary = pairs[i]
		var a: Node3D = game.props.get(pair.a)
		var b: Node3D = game.props.get(pair.b)
		# 点で留めるだけ。向きは縛らない。留めた2つの物も、点以外の所ではふつうにぶつかる
		var joint := PinJoint3D.new()
		joint.exclude_nodes_from_collision = false
		add_child(joint)
		joint.global_position = a.to_global(pair.pa)
		joint.node_a = joint.get_path_to(a)
		joint.node_b = joint.get_path_to(b)
		# 選んだ2点を、それぞれの物の上の位置のまま留める。表面が少し離れていても物を置き直さず、物理が点どうしを寄せる
		PhysicsServer3D.joint_make_pin(joint.get_rid(),a.get_rid(),pair.pa,b.get_rid(),pair.pb)
		joints[i] = joint
		_joint_specs[i] = live[i]
		a.sleeping = false
		b.sleeping = false
	_even_out()

# 留めた2つの物が互いに回る勢いを、少しずつ弱める（回り続けて止まらないのを防ぐ）。
# 同じ大きさで逆向きの回す力を両方へ加えるだけ。点のまわりに回る自由も、重力でぶら下がる動きも残る
func _calm_swing(delta: float) -> void:
	if delta <= 0.0: return
	var lone := 1.0 - exp(-SWING_DAMP * delta)
	var crowd := 1.0 - exp(-SWING_DAMP * CROWD_DAMP * delta)
	for index: int in joints:
		if index >= pairs.size(): continue
		var pair: Dictionary = pairs[index]
		var a: RigidBody3D = game.props.get(pair.a)
		var b: RigidBody3D = game.props.get(pair.b)
		if a == null or b == null or a.absent or b.absent: continue
		if (a.freeze or a.sleeping) and (b.freeze or b.sleeping): continue
		var state_a := PhysicsServer3D.body_get_direct_state(a.get_rid())
		var state_b := PhysicsServer3D.body_get_direct_state(b.get_rid())
		if state_a == null or state_b == null: continue
		var spin := state_b.angular_velocity - state_a.angular_velocity
		var speed := spin.length()
		if speed < SWING_REST: continue
		var axis := spin / speed
		var give := _turn_give(a,state_a,a.to_global(pair.pa),axis) + _turn_give(b,state_b,b.to_global(pair.pb),axis)
		if give < 0.000001: continue
		var impulse := axis * ((crowd if _crowd.has(pair.a) else lone) * speed / give)
		if not a.freeze: a.apply_torque_impulse(impulse)
		if not b.freeze: b.apply_torque_impulse(-impulse)

# その物を、留めた点のまわりで axis の向きに回すときの回りやすさ（慣性の逆数）。固めてある物は回らないので 0。
# これで割ると、軽い物も重い物も、同じ速さで落ち着く
func _turn_give(body: RigidBody3D, state: PhysicsDirectBodyState3D, point: Vector3, axis: Vector3) -> float:
	if body.freeze: return 0.0
	var give := axis.dot(state.inverse_inertia_tensor * axis)
	if give < 0.000001: return 0.0
	var arm := point - state.transform.origin - state.center_of_mass
	return 1.0 / (1.0/give + (arm - axis*arm.dot(axis)).length_squared() / maxf(state.inverse_mass,0.000001))

# 持っている物に留めてぶら下がっている物は、持っている人の体を通り抜ける（全員の画面で。体を動かすのは、その人の画面なので）。
# ぶつかると、歩くたびに自分の荷物へ引っかかって止まる。手に持った物そのものと、固く留まった仲間は、main.gd の _hold_exception が受け持つ。
# 手を離しても、体と重なっている間は、離れるまで通り抜けたままにする（重なったまま戻すと、弾き飛ばされる）
func _let_pass() -> void:
	var want := {}
	if not pairs.is_empty() and not game.replaying:
		for who: int in game.players:
			var held: Node = game.props.get(int(game.players[who].get("held")))
			if held == null or not _links().has(held.pid): continue
			# 自分の荷物の上に立っている間は、足場なので、ぶつかるまま
			if game.has_method("holding_support") and game.holding_support(game.players[who],held): continue
			var handled: Array = held.get_meta("_held_members",[])
			for id: int in connected_ids(held.pid):
				var prop: Node = game.props[id]
				if id != held.pid and not prop.get("immovable") and not prop in handled: want[[who,id]] = true
	for key: Array in _pass.keys():
		if want.has(key): continue
		var player: Node = game.players.get(key[0])
		var prop: Node = game.props.get(key[1])
		if player == null or prop == null:
			_pass.erase(key)
			continue
		if not prop.absent and _inside(player,prop): continue
		_pass.erase(key)
		# 持ち直して main.gd の受け持ちになった物は、そのままにする
		var held: Node = game.props.get(int(player.get("held")))
		if held != null and (held == prop or prop in held.get_meta("_held_members",[])): continue
		prop.remove_collision_exception_with(player)
		player.remove_collision_exception_with(prop)
	for key: Array in want:
		if _pass.has(key): continue
		_pass[key] = true
		game.props[key[1]].add_collision_exception_with(game.players[key[0]])
		game.players[key[0]].add_collision_exception_with(game.props[key[1]])

# その人の体が、その物の箱に重なっているか
func _inside(player: Node3D, prop: Node3D) -> bool:
	var box := AABB(prop.center-prop.half,prop.half*2.0).grow(0.4)
	for up: float in [0.1,0.9,1.6]:
		if box.has_point(prop.to_local(player.global_position+Vector3(0,up,0))): return true
	return false

# 留めてある組を、物ごとに引ける形にしたもの。組が変わった時だけ作り直す。
# 持っている間は毎コマ何度も聞かれるので、そのたびに全部の組を見て回らない
func _links() -> Dictionary:
	var key := pairs.hash()
	if key == _link_key: return _link_table
	_link_key = key
	_link_table = {}
	for pair: Dictionary in pairs:
		if not pair.joined: continue
		for side: Array in [[pair.a,pair.b,pair.get("pa")],[pair.b,pair.a,pair.get("pb")]]:
			if not _link_table.has(side[0]): _link_table[side[0]] = {}
			var spots: Dictionary = _link_table[side[0]]
			if not spots.has(side[1]): spots[side[1]] = {"points":[],"rigid":false}
			if side[2] != null: spots[side[1]].points.append(side[2])
	for id: int in _link_table:
		for other: int in _link_table[id]:
			var link: Dictionary = _link_table[id][other]
			link.rigid = _spread(link.points) >= RIGID_SPREAD
	return _link_table

## その物と、接着でつながっている物ぜんぶのID（その物も含む。同じIDは1回だけ。現場に無い物は数えない）。
## 1点だけの接着でも「つながっている」。固まっているかどうかは見ない
func connected_ids(pid: int) -> Array[int]:
	return _reach(pid,false)

## 接着で留まっている物のID
func glued() -> Array:
	return _links().keys()

## つながっている物を、ok(物) が真の物だけ通ってたどる（その物も含む）。組んだ怪獣など、ひとまとまりを決めるのに使う。
## 車や撮影の道具も通すと、荷台に留めた別々の物まで1つになってしまうので、そこで切る
func cluster_ids(pid: int, ok: Callable) -> Array[int]:
	return _reach(pid,false,ok)

func _reach(pid: int, rigid_only: bool, ok := Callable()) -> Array[int]:
	var result: Array[int] = []
	var links := _links()
	var seen := {}
	var todo: Array[int] = [pid]
	while not todo.is_empty():
		var id: int = todo.pop_back()
		if seen.has(id): continue
		seen[id] = true
		var prop: Node = game.props.get(id)
		if prop == null or prop.absent or (ok.is_valid() and id != pid and not ok.call(prop)): continue
		result.append(id)
		var spots: Dictionary = links.get(id,{})
		for other: int in spots:
			if not seen.has(other) and (spots[other].rigid or not rigid_only): todo.append(other)
	return result

## その物と、固く留まっている物のID（その物も含む。同じIDは1回だけ。現場に無い物は数えない）。
## 固く＝同じ2つの物を、一直線でない3点以上で留めてある。持つ処理が、手でいっしょに動かす仲間を決めるのに使う。
## 1点・2点・一直線に並んだ点で留めただけの相手は入らない（留めた点からぶら下がる側）
func rigid_ids(pid: int) -> Array[int]:
	return _reach(pid,true)

## 手で動かしている仲間（held）に、点で留まってぶら下がっている物のまとまり。
## 1つのまとまりは {"bodies":[ぶら下がっている物のID…], "points":[[仲間のID, 留めた点（その仲間から見た位置）]…],
## "load":{物のID: その物より先にぶら下がっている物の重さの合計。自分の方が重ければ、自分の重さ}}。
## 固めてある物（車体など）につながっているまとまりは、ぶら下がっていないので返さない
func hanging_groups(held: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var links := _links()
	if links.is_empty(): return result
	var taken := {}
	for id: int in held: taken[id] = true
	for member: int in held:
		for first: int in links.get(member,{}):
			if taken.has(first): continue
			# first から、手で動かしている仲間を通らずにつながる物をぜんぶ集める
			var bodies: Array[int] = []
			var anchored := false
			var load := {}
			var above := {}                # 物のID → 1つ手前（手に近い側）の物のID
			var todo: Array[int] = [first]
			while not todo.is_empty():
				var id: int = todo.pop_front()
				if taken.has(id): continue
				taken[id] = true
				var prop: Node = game.props.get(id)
				if prop == null or prop.absent: continue
				bodies.append(id)
				anchored = anchored or prop.freeze
				for next: int in links.get(id,{}):
					if not taken.has(next) and not above.has(next): above[next] = id
					todo.append(next)
			if anchored or bodies.is_empty(): continue
			# 先の方から順に、手前の物へ重さを足していく
			for i in range(bodies.size()-1,-1,-1):
				var id: int = bodies[i]
				var own: float = game.props[id].mass
				var beyond: float = load.get(id,0.0)
				load[id] = maxf(own,beyond)
				if above.has(id): load[above[id]] = load.get(above[id],0.0) + own + beyond
			var points: Array = []
			for holder_id: int in held:
				var spots: Dictionary = links.get(holder_id,{})
				for other: int in spots:
					if not other in bodies: continue
					for spot: Vector3 in spots[other].points: points.append([holder_id,spot])
			if not points.is_empty(): result.append({"bodies":bodies,"points":points,"load":load})
	return result

# 点の広がり：いちばん離れた2点を結ぶ線から、ほかの点がどれだけ外れているか（2点以下や一直線なら 0）
func _spread(list: Array) -> float:
	if list.size() < 3: return 0.0
	var a: Vector3 = list[0]
	var b: Vector3 = list[1]
	var far := 0.0
	for i in list.size():
		for j in range(i+1,list.size()):
			var d: float = (list[i] as Vector3).distance_to(list[j])
			if d > far:
				far = d
				a = list[i]
				b = list[j]
	if far < 0.001: return 0.0
	var axis := (b-a)/far
	var off := 0.0
	for point: Vector3 in list:
		var r := point-a
		off = maxf(off,(r-axis*r.dot(axis)).length())
	return off

## 留めてある組ごとの、2つの点の離れぐあい（gap、m）。物理が点を寄せきれているかを確かめるのに使う。
## 接着した時の向きは覚えていないので、どれだけ回ったかは返さない
func bond_metrics() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for pair: Dictionary in pairs:
		if not pair.joined: continue
		var a: Node3D = game.props.get(pair.a)
		var b: Node3D = game.props.get(pair.b)
		if a == null or b == null or a.absent or b.absent: continue
		result.append({"a":pair.a,"b":pair.b,"gap":a.to_global(pair.pa).distance_to(b.to_global(pair.pb))})
	return result

func show_recorded(data: Dictionary) -> void:
	if data == _shown: return
	_shown = data.duplicate(true)
	if Net.is_host() and game.replaying and Net.has_peers(): rx_recorded.rpc(data)
	# 今ある印を使い回す。1点付けるたびに全部作り直すと、点が多いほど、付けた瞬間に画面が止まる
	var spare := markers
	markers = []
	for dot: Array in data.get("first",{}).values(): _dot(dot[0],dot[1],false,spare)
	for pair: Dictionary in data.get("pairs",[]):
		if _hidden_pair(pair): continue
		_dot(pair.a,pair.pa,pair.joined,spare)
		_dot(pair.b,pair.pb,pair.joined,spare)
	for marker: Node3D in spare:
		marker.get_parent().remove_child(marker)
		marker.queue_free()

# 見せない組か（両方の物が hidden_among に入っている）
func _hidden_pair(pair: Dictionary) -> bool:
	return int(pair.a) in hidden_among and int(pair.b) in hidden_among

## この物どうしの接着の点を見せない（空の一覧で、もとに戻す）。各自の画面の見た目だけで、接着そのものは変えない
func hide_among(pids: Array) -> void:
	hidden_among.assign(pids.map(func(id: Variant) -> int: return int(id)))
	var data := _shown
	_shown = {}
	show_recorded(data)

func _dot(pid: int, point: Vector3, joined: bool, spare: Array[Node3D]) -> void:
	var prop: Node3D = game.props.get(pid)
	if prop == null: return
	var dot: MeshInstance3D = null
	for i in spare.size():
		if spare[i].get_parent() == prop:
			dot = spare[i]
			spare.remove_at(i)
			break
	if dot == null:
		dot = MeshInstance3D.new()
		dot.mesh = _dot_mesh()
		dot.layers = CREW_LAYER
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		prop.add_child(dot)
	dot.material_override = _dot_material(joined)
	dot.position = point
	markers.append(dot)

# 印の形と色は、全部の点で同じ物を使う（点ごとに作ると、描く手間が点の数だけ増える）
var _shared_dot: SphereMesh
var _shared_colors := {}

func _dot_mesh() -> SphereMesh:
	if _shared_dot == null:
		_shared_dot = SphereMesh.new()
		_shared_dot.radius = 0.045
		_shared_dot.height = 0.09
		_shared_dot.radial_segments = 12
		_shared_dot.rings = 6
	return _shared_dot

func _dot_material(joined: bool) -> StandardMaterial3D:
	if not _shared_colors.has(joined):
		var color := Color(0.3,1.0,0.45) if joined else Color.YELLOW
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 0.7
		_shared_colors[joined] = mat
	return _shared_colors[joined]

# 片づけた物（借りるのをやめた物）に付いていた接着だけを外す（ホスト）。ほかの接着は、そのまま残す
func forget(pids: Array) -> void:
	if not Net.is_host() or pids.is_empty(): return
	var kept: Array = pairs.filter(func(pair: Dictionary) -> bool: return pair.a not in pids and pair.b not in pids)
	var marks: Dictionary = first.duplicate(true)
	for who: int in first:
		if first[who][0] in pids: marks.erase(who)
	if kept.size() == pairs.size() and marks.size() == first.size(): return
	restore({"first":marks,"pairs":kept})

func clear() -> void:
	applying = false
	_clear_preview()
	if Net.is_host(): rx_state.rpc({})

func sync_to(who: int) -> void:
	if Net.is_host() and who != Net.my_id(): rx_state.rpc_id(who,snapshot())

func connected_to(pid: int, carrier: int) -> bool:
	if pid == carrier: return false
	return carrier in connected_ids(pid)

func _peer_left(who: int) -> void:
	if Net.is_host() and first.has(who):
		first.erase(who)
		rx_state.rpc(snapshot())


# ---- はがす：素手で接着剤の点（黄＝付けただけ・緑＝くっついている）を狙って F。組の点なら、組ごと消えて離れる ----
const PEEL_REACH := 3.0           # 体からこの距離までの点をはがせる（m。視点は後ろからなので、目からではなく体から測る）
const PEEL_AIM := 0.09            # 視線から点までがこれ以内なら、狙っている（点の半径 4.5cm に少し足す）

# 視線の先の接着剤の点。{"first": 付けた人} か {"pair": 組の番号}。無ければ空
func dot_on_ray(origin: Vector3, direction: Vector3, body := Vector3.INF) -> Dictionary:
	var dir := direction.normalized()
	var best := {}
	var best_t := INF
	var spots: Array = []
	for who: int in first:
		spots.append([{"first": who}, first[who][0], first[who][1]])
	for i in pairs.size():
		if _hidden_pair(pairs[i]):
			continue          # 見せていない点は、狙えない（はがせない）
		spots.append([{"pair": i}, pairs[i].a, pairs[i].pa])
		spots.append([{"pair": i}, pairs[i].b, pairs[i].pb])
	for s: Array in spots:
		var prop: Node3D = game.props.get(s[1])
		if prop == null or prop.absent:
			continue
		var at: Vector3 = prop.global_transform * (s[2] as Vector3)
		var t := (at - origin).dot(dir)
		if t < 0.0 or t > 12.0 or t >= best_t:
			continue
		if body != Vector3.INF and at.distance_to(body) > PEEL_REACH:
			continue
		if (origin + dir * t).distance_to(at) <= PEEL_AIM:
			best = s[0]
			best_t = t
	return best


func _peelable(me: Node) -> bool:
	return me != null and me.held == 0 and me.operating == 0 and not game.replaying and game.state in [game.S.PREP, game.S.COUNTDOWN, game.S.TAKE]


@rpc("any_peer", "call_local", "reliable")
func h_peel(origin: Vector3, direction: Vector3) -> void:
	if not Net.is_host():
		return
	var who := Net.sender()
	var me: Node3D = game.players.get(who)
	if not _peelable(me) or origin.distance_to(me.global_position) > 8.0:
		return
	var dot := dot_on_ray(origin, direction, me.global_position + Vector3.UP)
	if dot.is_empty():
		return
	var marks: Dictionary = first.duplicate(true)
	var kept: Array = pairs.duplicate(true)
	var was_joined := false
	if dot.has("first"):
		marks.erase(dot["first"])
	else:
		was_joined = bool(kept[dot["pair"]].joined)
		kept.remove_at(dot["pair"])
	restore({"first": marks, "pairs": kept})
	game.ev.rpc_id(who, "toast", ["接着をはがした。くっついていた物は離れる" if was_joined else "接着剤の点をはがした", 0])
	game.host_ev("sfx", ["unfix", me.global_position])


# ---- 登録（feature_hooks.gd）。決まった名前の関数を持っていると、中心の側が呼ぶ ----

# F（素手）：接着剤の点を狙っていれば、はがす
func hook_f(me: Node) -> bool:
	if not _peelable(me):
		return false
	var origin: Vector3 = me.cam.global_position
	var direction: Vector3 = -me.cam.global_basis.z
	if dot_on_ray(origin, direction, me.global_position + Vector3.UP).is_empty():
		return false
	h_peel.rpc_id(1, origin, direction)
	return true


# 狙った物の名前の欄：接着剤の点を狙っている間は「接着剤の点　F はがす」
func hook_hud(me: Node, _label: String, _keys: String) -> Dictionary:
	if not _peelable(me):
		return {}
	var dot := dot_on_ray(me.cam.global_position, -me.cam.global_basis.z, me.global_position + Vector3.UP)
	if dot.is_empty():
		return {}
	var joined: bool = dot.has("pair") and bool(pairs[dot["pair"]].joined)
	return {"label": "接着剤の点（%s）　[F] はがす" % ("くっついている" if joined else "まだ付けただけ"), "keys_all": "F 接着をはがす"}

# 接着剤を塗っている間のキー
func hook_input(event: InputEvent) -> bool:
	return event is InputEventKey and handle_input(event)
