extends Node
## 役に入る（兼任）：台本の役者 A・B を、班の誰か（プレイヤー）か等身大パネルが演じる。
##   ・役に入るのは Y（見立てと同じキー。準備中だけ）。何も狙っていない・持っていないときの Y で、自分が A → B → やめる。
##     等身大パネルを狙って（持って）Y：A → B → 物の役の見立てへ戻る（城・怪獣など）
##   ・役に入った人には、その台本の役の衣装（台所用品や紙で作った手作り。scripts/role_wear.gd）が、ぽんと付く（映画にも映る）。
##     何を着るかは、台本の番号と役で決める（role_wear.gd の COSTUMES）。雇った役者も、同じ衣装を着る
##     試写会の映画の中でも、撮った時の役の衣装を着る（"film_wear"。撮影中の動きを再現する人形に着せる）
##   ・役に入っている間、NPC の役者は姿を消して、その人に付いていく（actor.gd の stand_in）。
##     判定・場面の進め方・試写会は、その人の位置と動きで数える。役に入った人は「映り込み」に数えない（production_notes.gd）
##   ・誰も入っていない役は、発注（電話）で雇った役者が演じる。ベテラン（高い・確実）か、劇団の新人（安い・出遅れる・通り過ぎる・
##     転ぶ・せりふで固まる。actor.gd）。雇わなければ、その役は誰も演じない（NPC の役者は姿を消す）。
##     自動確認の中だけは、ベテランが無料で付く（今までの確認が、NPC の役者の動きを前提にしているため。flow.daily が false のとき）
## 決めるのはホスト（h_cast_actor）。誰が何の役かは、"stand_in" の合図で全員へ配る
const CREW_LAYER := 1 << 11
const ROLE_NAMES := ["A", "B", "C", "D"]          # 役者は台本ごとに最大4人。何人かは台本の "cast"（production_beats.gd の cast_count）
const RoleWear := preload("res://scripts/role_wear.gd")
const Scripts := preload("res://scripts/production_script.gd")
const SASH := [Color("e8768f"), Color("4f8fd1"), Color("6fca7f"), Color("f2a64a")]     # 役の印の色（A＝桃・B＝青・C＝緑・D＝橙）とそろえる
const REACH := 3.8 + 2.0                            # 等身大パネルに役を付けられる距離（見立てと同じ。player.gd の REACH ＋ 2m）

var game: Node
var holders: Array = [["", 0], ["", 0], ["", 0], ["", 0]]     # 役ごとに [種類（"player"・"prop"・""）, 番号（プレイヤーの番号・物のID）]
var _marks := {}                            # 役に入っている人・物・雇った役者 → [衣装（role_wear.gd）, 役, 着ている物の名前]
var _dressed_job := -1                      # いまの衣装は、どの台本の物か
var _film: Array = []                       # 流れている映画の中の、役の表（holders と同じ形。録画に残した分）
var _film_marks := {}                       # 映画の中の人形 → [衣装, 役, 着ている見た目]
var plan: Array = ["pro", "pro", "none", "none"]     # 役ごとに、誰が演じるか（"stand"・"pro"・"rookie"・"none"。全員の画面）


# 役を決め直せる時：準備中と、カット割りの本番の場転（フィルムを止めている間。着替えて、次の役になる）
func _may_cast() -> bool:
	if game.state == game.S.PREP:
		return true
	return game.state == game.S.TAKE and game.get("beats") != null and bool(game.beats.holding)


# この台本の役者の人数（役は A から順に、この数まで）
func _cast_n() -> int:
	return int(game.beats.cast_count()) if game.get("beats") != null else 2


# ---- 役を決める（ホスト） ----

@rpc("any_peer", "call_local", "reliable")
func h_cast_actor(kind: String, ref: int, role: int) -> void:
	if not Net.is_host() or game.production == null or int(game.production.phase) not in [2, 4] or not _may_cast():
		return
	var who: int = Net.sender()
	if kind == "player" and ref != who:
		return                        # 自分の役だけを決められる
	if kind == "prop":
		var me: Node = game.players.get(who)
		var panel: Node = game.props.get(ref)
		if me == null or panel == null or panel.kind != "standin" or panel.absent:
			return
		if panel.holder != who and me.reach_base().distance_to(panel.center_global()) > REACH:
			return
	var table: Array = holders.duplicate(true)
	for i in table.size():
		if str(table[i][0]) == kind and int(table[i][1]) == ref:
			table[i] = ["", 0]        # 前の役から抜ける
	if role >= 0 and role < mini(table.size(), _cast_n()):
		table[role] = [kind, ref]     # その役にいた人は、役から外れる
	game.host_ev("stand_in", [table])


# 役に入っているか（-1＝入っていない / 0＝A / 1＝B）
func role_of(kind: String, ref: int) -> int:
	for i in holders.size():
		if str(holders[i][0]) == kind and int(holders[i][1]) == ref:
			return i
	return -1


# ---- 全員の画面：役に入った人に、役者を付ける ----

func hook_events() -> Array:
	return ["stand_in", "actor_plan", "film_wear"]


func hook_event(n: String, a: Array) -> void:
	if n == "stand_in":
		_apply(a[0], a.size() > 1 and bool(a[1]))
	elif n == "film_wear":
		_film = (a[0] as Array).duplicate(true)
	elif n == "actor_plan":
		plan = (a[0] as Array).duplicate()
		for i in mini(plan.size(), (game.actors as Array).size()):
			game.actors[i].set_grade(str(plan[i]))
		_refresh_marks()


func hook_sync(who: int) -> void:
	if multiplayer.is_server() and who != multiplayer.get_unique_id():
		game.ev.rpc_id(who, "stand_in", [holders])
		game.ev.rpc_id(who, "actor_plan", [plan])
		if not _film.is_empty():
			game.ev.rpc_id(who, "film_wear", [_film])


# 誰が演じるかを、役に入った人と、決めた発注（雇った役者）から決める（ホスト）
func _physics_process(_delta: float) -> void:
	if not Net.is_host() or game.production == null or (game.actors as Array).size() < 2:
		return
	var want := plan_now()
	if want != plan:
		game.host_ev("actor_plan", [want])


func plan_now() -> Array:
	var flow: Node = game.production
	var pros := int(flow.ordered.get("actor_pro", 0))
	var rookies := int(flow.ordered.get("actor_new", 0))
	if not bool(flow.daily):
		pros = _cast_n()                # 自動確認の中：ベテランが無料で付く
	var out: Array = []
	for i in holders.size():
		if i >= _cast_n():
			out.append("none")          # この台本に無い役
		elif str(holders[i][0]) != "":
			out.append("stand")
		elif pros > 0:
			out.append("pro")
			pros -= 1
		elif rookies > 0:
			out.append("rookie")
			rookies -= 1
		else:
			out.append("none")
	return out


# 録画に、誰が何の役だったかを残す（ホスト）。撮り始めと、場転で役を替えた時
func _record_roles(at: float) -> void:
	game._rec_events.append([at, "film_wear", [holders.duplicate(true)]])


func hook_take_start() -> void:
	_record_roles(0.0)


# 映画の中の人形（features/premiere.gd）にも、撮った時の役の衣装を着せる
func _dress_film() -> void:
	var premiere: Object = game.hooks.feature("premiere")
	var doubles: Dictionary = premiere._doubles if premiere != null else {}
	if doubles.is_empty():
		_film_marks.clear()                 # 映画が終わった（衣装は、人形と一緒に消える）
		_film = []
		return
	for id: int in doubles:
		var vis: Node3D = doubles[id].vis
		var role := -1
		for i in _film.size():
			if str(_film[i][0]) == "player" and int(_film[i][1]) == id:
				role = i
		var mark: Array = _film_marks.get(id, [null, -1, null])
		if int(mark[1]) == role and (role < 0 or mark[2] == vis):
			continue
		if is_instance_valid(mark[0]) and mark[2] == vis:
			mark[0].take_off()
		_film_marks[id] = [null, role, vis]
		if role >= 0:
			var costume: Node3D = RoleWear.dress(vis, _costume(role), SASH[role])
			costume.settle()
			_film_marks[id][0] = costume


# 帰社したら、みんな役から抜ける（次の依頼で、また決める）
func hook_return_office() -> void:
	if Net.is_host():
		game.host_ev("stand_in", [[["", 0], ["", 0], ["", 0], ["", 0]], true])      # 一日の終わり：「役から抜けた」は言わない


func _apply(table: Array, quiet: bool = false) -> void:
	var me: Node = game.local_player()
	var mine_before: int = role_of("player", int(me.peer_id)) if me != null else -1
	holders = table.duplicate(true)
	if Net.is_host() and game.state == game.S.TAKE:
		_record_roles(float(game.take_t))
	for i in mini(holders.size(), (game.actors as Array).size()):
		var body: Node3D = _resolve(str(holders[i][0]), int(holders[i][1]))
		var actor: Node = game.actors[i]
		if actor.stand_in != body:
			actor.set_stand_in(body)
	_refresh_marks()
	var mine: int = role_of("player", int(me.peer_id)) if me != null else -1
	if mine != mine_before and game.get("hud") != null and not quiet:
		if mine >= 0:
			game.hud.show_toast("%sの役に入った（もう一度 Y で、ほかの役・やめる）" % _title(mine), game.hud.GREEN, 3.4)
		else:
			game.hud.show_toast("役から抜けた（裏方にもどる）", game.hud.YELLOW)


func _resolve(kind: String, ref: int) -> Node3D:
	match kind:
		"player":
			return game.players.get(ref)
		"prop":
			var p: Node = game.props.get(ref)
			return p if p != null and not p.absent else null
	return null


# 衣装を着せ直す（役から抜けた人・物からは脱がせる）
func _refresh_marks() -> void:
	var want := {}
	for i in holders.size():
		var body: Node3D = _resolve(str(holders[i][0]), int(holders[i][1]))
		if body != null:
			want[body] = i
	# 雇った役者も、その役の衣装を着る
	for i in mini(plan.size(), (game.actors as Array).size()):
		var actor: Node3D = game.actors[i]
		if str(plan[i]) in ["pro", "rookie"] and actor.stand_in == null and RoleWear.FIT.has(str(actor.vis.tag)):
			want[actor] = i
	for body: Variant in _marks.keys():
		var mark: Array = _marks[body]
		if is_instance_valid(body) and is_instance_valid(mark[0]) and int(mark[1]) == int(want.get(body, -1)) and mark[2] == _costume(int(mark[1])):
			continue
		if is_instance_valid(mark[0]):
			mark[0].take_off()
		_marks.erase(body)
		if is_instance_valid(body):
			_fit_view(body, 0.0)
	for body: Node3D in want:
		if not _marks.has(body):
			_marks[body] = _wear(body, int(want[body]))


# この役の衣装（物の名前の列）
func _costume(role: int) -> Array:
	return RoleWear.costume(int(game.production.chosen_job) if game.production != null else -1, role)


func _wear(body: Node3D, role: int) -> Array:
	var holder: Node3D = body.get("vis") if body.get("vis") is Node3D else body
	var wear: Array = _costume(role)
	var costume: Node3D = RoleWear.dress(holder, wear, SASH[role])
	_fit_view(body, costume.top)
	return [costume, role, wear]


# 自分の視点：背の高い帽子が照準にかからない高さまで上げる。一人称の間は、衣装も自分の体と同じく、自分には見せない
func _fit_view(body: Node3D, top: float) -> void:
	if not body.has_method("_apply_view") or not bool(body.get("is_local")):
		return
	body._apply_view()
	if top > 0.0:
		body._view_rise = clampf(maxf(float(body._view_rise), top + 0.15 - float(body.HEAD_Y)), 0.0, 1.3)
		body._place_view()


func _process(_delta: float) -> void:
	_dress_film()
	# 台本が替わったら、その台本の衣装に着替える
	var job: int = int(game.production.chosen_job) if game.production != null else -1
	if job != _dressed_job:
		_dressed_job = job
		_refresh_marks()
	for body: Variant in _marks.keys():
		if not is_instance_valid(body):
			_marks.erase(body)          # 役に入ったまま、抜けた人（型を Object にしておくと、毎コマ エラーになった）
			continue
		if not is_instance_valid(_marks[body][0]):
			# キャラを替えた（C）：見た目ごと作り直されて、衣装も一緒に消えた。新しい見た目に着せ直す
			_marks[body] = _wear(body as Node3D, int(_marks[body][1]))


# ---- 自分の操作：Y ----

# Y で次に入る役。ほかの人が入っている役は、とばす：先に入った人を、あとから押した人が追い出さない
# （自分とパネルは、入れ替えてよい）。先が無ければ -1（やめる）。全部、人でうまっている時だけ、A と代わる
func _next_role(now: int, who: int) -> int:
	for i in range(now + 1, mini(holders.size(), _cast_n())):
		if str(holders[i][0]) != "player" or int(holders[i][1]) == who:
			return i
	return -1 if now >= 0 else 0


func hook_key(event: InputEvent, me: Node) -> bool:
	if not Keybinds.pressed(event, "cast_role"):
		return false
	if game.production == null or int(game.production.phase) not in [2, 4] or not _may_cast():
		return false
	var subject: Node = game.props.get(me.held) if me.held != 0 else me.target
	if subject == null:
		# 自分：入っていない → 空いている役（A → B）→ やめる
		h_cast_actor.rpc_id(1, "player", int(me.peer_id), _next_role(role_of("player", int(me.peer_id)), int(me.peer_id)))
		return true
	if subject.kind == "standin":
		var now: int = role_of("prop", int(subject.pid))
		if now >= 0 and _next_role(now, int(me.peer_id)) < 0:
			# B のあとは、役者の役をやめて、物の役の見立て（城・怪獣など）へ。この Y は見立てにも回す
			h_cast_actor.rpc_id(1, "prop", int(subject.pid), -1)
			return false
		if now >= 0 or str(game.production.role_of(subject)) == "":
			h_cast_actor.rpc_id(1, "prop", int(subject.pid), _next_role(now, int(me.peer_id)))
			return true
	return false


# 役の呼び名（台本に名前があれば、その名前。無ければ「役者A」）
func _title(role: int) -> String:
	return str(game.beats.role_name(role)) if game.get("beats") != null else "役者%s" % ROLE_NAMES[role]


func hook_hud(me: Node, _label: String, _keys: String) -> Dictionary:
	if game.production == null or int(game.production.phase) not in [2, 4] or not _may_cast():
		return {}
	if me.held == 0 and me.target == null:
		var now: int = role_of("player", int(me.peer_id))
		var to := _next_role(now, int(me.peer_id))
		return {"keys": "Y %s" % ("役をやめる" if to < 0 else "%sの役に入る" % _title(to))}
	var subject: Node = game.props.get(me.held) if me.held != 0 else me.target
	if subject != null and subject.kind == "standin":
		var now: int = role_of("prop", int(subject.pid))
		if now >= 0:
			return {"tail": "　（%s役）" % _title(now)}
	return {}
