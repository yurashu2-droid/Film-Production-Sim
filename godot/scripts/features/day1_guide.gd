extends Node
## 1日目の講師の案内（docs/production/tutorial-cm.md の「講師は、一度に1つだけ教える」）。
## 宅配の箱（features/delivery_box.gd）を開けて、講師のあいさつが済んだあと、紹介動画を納品するまで：
##   ・筋は一本：お金が無い → 段ボールや板で足りる → カメラに映る所だけ、本物に見えればいい。せりふは、全部この筋の上で言う
##   ・掲示板も打ち合わせも通らない（自分が買った教材の講師から、自分の会社の依頼を受ける、は分かりにくい）。
##     あいさつが済むと、そのまま撮影の準備に入る。掲示板は、2日目に電話の相手が教える（features/debut_calls.gd）
##   ・覚える事は、1カットに1つか2つ。最初の本番までは、台・カメラ・役・カチンコの4つだけ。
##     残りは、カットのあとフィルムが止まっている間に、次のカットで使う物だけを教える（城 → 爆発とライト → 看板）
##   ・小型のドローン（scripts/holo_drone.gd）が、次に使う物・行く場所のそばへ先に飛んで行く。
##     講師（青いホログラム）は、ドローンが真下に映す像（少し遅れてついて来る）。目当ての物・場所は、ドローンのライトが照らす
##   ・同じ事を2か所に出さない：せりふ（画面の下の帯）が出ている間は、やる事の札を出さない。せりふが消えたら、短い札に替わる
##   ・順番を飛ばしても進む（先に済ませた事は、済みとして数える）
##   ・本番中は、場面が変わるたびにひとこと。撮れないままなら、何が足りないか（採点の理由そのまま）を言う
##   ・教えている間は、撮影時間が減らない（production_flow.gd の learning）。撮り直しても、置いた物は片づかない（_keep_set）
## 講師の口ぶりは「〜です・〜します」（教材のDVDの、落ち着いた講師。命令しない・叫ばない）。箱・道具の案内（first_use_guide.gd）も同じ。
## 教えるのは、操作と流れだけ。何を城に見立てるか・どこに置けばよく映るか、は言わない。
## 何の番か（step）は、全員が自分の画面で、そろって届いている状態（依頼の段階・物の場所・役・場面）から決める。
## 撮れない理由だけは、ホストが決めて全員に送る（理由を数えているのはホストだけ）。
## 講師・輪・矢印は、映画には映らない（制作班にだけ見える層）。ふつうに遊ぶときの1日目だけ（確認では force を立てる）
const TeacherVisual := preload("res://scripts/buzzyama_visual.gd")
const HOLO := preload("res://shaders/hologram.gdshader")
const Drone := preload("res://scripts/holo_drone.gd")
const Speech := preload("res://scripts/guide_speech.gd")
const CREW_LAYER := 1 << 11          # 映画には映らない層（film_camera.gd と同じ番号）
const BLUE := Color(0.3, 0.7, 1.0)
const TEACHER := "BZ"                # 講師の見た目（サングラスのモアイ。宅配の箱の講師と同じ）
const TEACHER_SCALE := 0.62
const LINE_SEC := 5.5                # 1つのせりふを見せる秒数
const AGAIN_SEC := 30.0              # 進まないまま、これだけたったら、同じ事をもう一度言う
const HINT_SEC := 9.0                # 本番中、撮れないままこれだけたったら、足りない事を言う（ホスト）
const BESIDE := Vector3(1.1, 0.0, 0.5)       # 講師が立つ所（目当ての物・場所から）
const CLEAR := 1.9                   # 自分の体から、講師がこれだけ離れて立つ（手元をふさがない）
const GHOST := Vector2(0.9, 1.9)     # 自分と像の距離：これより近ければ見えない・これより遠ければ、ふつうの濃さ
# 講師のせりふ（何の番か → 言う事）。1つ目の文で「なぜ」か「次に何」、2つ目の文で「どうする」
const SAY := {
	"boxes": "三脚は高いので、段ボールを使います。\nひとつ、青い影に置きます",
	"camera": "その上に、カメラを載せます。\n映れば、それが三脚です",
	"camera_aim": "カメラが、よそを向いています。\nカメラを見て F で、マウスで向きを直します",
	"role": "社長の役は、あなたです。\n何も持たずに Y で、役に入ります",
	"take": "カチンコを持って、F で本番です。\n鳴ったら、カメラの前へ行きます",
	"scene0": "カメラに近づきます。\n胸から上が大きく映れば、それで十分です",
	"hold0": "カットです。フィルムは止まっています。\nカメラを次の人へ向けて、台本のそばで 1",
	"castle": "次は、お城を建てます。この板で十分です。\nカメラに映る所だけ、お城ならいいのです",
	"castle_turn": "裏が映っています。持ったまま\n右ドラッグで、絵の面をカメラへ回します",
	"face": "お城の前に立つ、社長の顔を決めます。\nF3 を長押しして、選んで、離します",
	"roll1": "台本のそばで 1 を押すと、また回ります。\nお城が後ろに映る所まで、下がります",
	"scene1": "お城の前で、カメラを向きます。\nお城も、一緒に映します",
	"blast": "次は、爆発します。これも板です。\nお城のとなりの、青い影に立てます",
	"light": "日が暮れました。顔が映りません。\nライトを、カメラの後ろの青い影に置きます",
	"roll2": "台本のそばで 1 を押すと、爆発します。\n社長は、動じません",
	"scene2": "お城の前で、カメラを向きます。\nうしろは、見ません",
	"sign_paint": "最後は、看板です。スプレー缶で、\n段ボール板に会社の名前を書きます",
	"sign_stand": "お城のとなりの、青い影に立てます。\n手描きで十分です。読めれば、看板です",
	"act": "最後のポーズを決めます。\nF3 を押したまま、下の段で選んで、離します",
	"roll3": "台本のそばで 1 です。\n看板の前で、いまのポーズを Z でやります",
	"scene3": "看板の前で、カメラを向きます。\n看板も、一緒に映します",
	"deliver": "撮れました。『このテイクを納品』を選ぶと、\nネットに上がります",
	"retake": "まだ、撮れていないカットがあります。\nSpace で撮り直します。置いた物は、そのままです",
	"bye": "以上です。あとは、バズるのを待つだけです。\n……たぶん",
}
const NOT_YET := "まだ、撮れていません。"
# 撮れない理由（採点の文に入っている言葉 → 講師の言い方。%s は役の名前）。何が起きているか、と、いま何をするか
const ADVICE := [
	["画面に入っていない", "%sが、画面に入っていません。\nカメラの前に立ちます"],
	["物に隠れている", "%sが、物に隠れています。\nカメラから見える所へ動きます"],
	["小さすぎる", "%sが、小さく映っています。\nカメラへ近づきます"],
	["顔が暗い", "%sの顔が、暗いです。\nライトの光の中に立ちます"],
	["寄りが足りない", "もっと、近づきます。\n胸から上を、大きく映します"],
	["スタッフが映っていた", "役の無い人が、映っています。\nカメラの後ろへ回ります"],
	["城の裏側", "お城の裏が、映っています。\n持って、右ドラッグで回します"],
	["城役の物", "お城が、映っていません。\n少し横へよけて、お城を見せます"],
	["爆発が画面に", "爆発が、映っていません。\n板を、お城のとなりに立て直します"],
	["二人より手前", "爆発が、手前すぎます。\n板を、社長より後ろに立てます"],
	["手描きの看板", "看板が、映っていません。\n字を、カメラへ向けて立てます"],
]
const WRITE_REST := 2.0              # 看板に書く手が止まってから、この秒数で「書けた」
const AWAY_DOT := 0.72               # カメラの向きと、撮る場所の向きが、これより離れていれば「よそを向いている」
# やる事の札（画面の下の案内の先頭）。せりふが消えてから出す。本番中は出さない（場面の知らせが出る）
const TASK := {
	"boxes": "段ボールを、青い影に置く",
	"camera": "カメラを、段ボールの上に載せる",
	"camera_aim": "カメラを見て F → マウスで向きを直す → F で離れる",
	"role": "何も持たず、何も見ずに Y",
	"take": "カチンコを持って F",
	"hold0": "カメラを次の人へ向けて、台本のそばで 1",
	"castle": "城の板を、青い影に立てる",
	"castle_turn": "城の板を持って、右ドラッグで回す",
	"face": "F3 を長押し → マウスで顔を選ぶ → 離す",
	"roll1": "台本のそばで 1",
	"blast": "爆発の板を、青い影に立てる",
	"light": "ライトを、青い影に置く（見ているほうへ光が向く）",
	"roll2": "台本のそばで 1",
	"sign_paint": "スプレー缶を持って、段ボール板に F で書く",
	"sign_stand": "書いた板を、青い影に立てる",
	"act": "F3 を長押し → 下の段でポーズを選ぶ → 離す",
	"roll3": "台本のそばで 1",
	"retake": "Space で撮り直す",
}
# 最初の本番の前に、この順で教える（済んでいない最初の物が、いまの番）。これだけで、1カット目が撮れる
# （"camera_aim" は、載せたカメラがよそを向いている時だけ。向いていれば、言わずに飛ばす）
const PREP := ["boxes", "camera", "camera_aim", "role"]
# カットのあと、フィルムが止まっている間に教える事（次に撮る場面の番号 → この順）。全部済むと "roll<番号>"（台本のそばで 1）
const CUTS := {
	1: ["castle", "castle_turn", "face"],
	2: ["blast"],
	3: ["sign_paint", "sign_stand", "act"],
}
# ライトの番は、上の順には入れない：3カット目の用意の間に日が暮れて（features/night_sky.gd）、暗くなった時に割り込む。
# 物を持っている間は、置くまで待つ。暮れる前に用意が済んだら、急いで暮れさせて、ライトの番にする
const Holo := preload("res://scripts/features/holo_guides.gd")
const Setup := preload("res://scripts/features/tutorial_day.gd")
const LIGHT_AT := Holo.LIGHT_AT              # ライトを立てる所（撮る場所の中心から。青い影と同じ所）
const LIGHT_CHECK := Vector3(0.0, 1.6, 1.5)  # ここ（役者の顔の高さ）が照らされていれば、ライトを立てたと数える
const FACING := 0.5                          # 城の板の表が、カメラのほうを向いていると数える内積
const SIGN_AT := Holo.SIGN_AT                # 看板を立てかける所（青い影と同じ所）
const SIGN_PAINTED := 0.02                   # 描いたと数える、塗った所の割合（features/signboard.gd の PAINTED と同じ）
# もとの案内のうち、教えている間は出さない札（これを含む札は外す）：いまやる事と重なる文と、まだ教えていない操作
const REPLACED := ["今日の依頼を選ぼう", "青い影に合わせて置こう", "軽トラへ運ぼう", "カチンコを持って F で本番開始", "リハーサル", "通し稽古",
	"2 もう一度", "カット（場転へ）", "カチンコでテイク終了", "カチンコでカット", "回す（アクション）", "役をやめる",
	"Y 役を決める", "箱を開く", "箱を閉じる", "箱に入れる", "F 発注する", "バミリ", "モニター", "映像を確認"]

var game: Node
var force := false                   # 自動確認でも出す
var on := false                      # いま案内している
var step := ""                       # 何の番か（SAY の名前。"" なら、いまは言う事が無い）
var said := ""                       # いま出しているせりふ
var teacher: Node3D
var marker: Node3D                   # 目当ての場所（照らすのは、ドローンのライト）
var drone: Node3D                    # 講師を映すドローン（scripts/holo_drone.gd）
var _speech: Control                 # せりふの吹き出し（scripts/guide_speech.gd）
var _fade_v := 1.0                   # 出てくる・消えるときの、像の濃さ
var _vis: Node3D
var _mats: Array[ShaderMaterial] = []
var _subs: CanvasLayer
var _label: Label
var _done := {}                      # 済んだ番（一度済んだら、戻さない）
var _line_t := 0.0
var _same_t := 0.0                   # 同じ番のまま、たった秒数
var _hint_t := 0.0
var _ended := false                  # 最後のあいさつまで済んだ
var _was_holding := false            # ひとつ前のコマで、フィルムが止まっていたか（ホスト）
var _ink := -1                       # 看板の板の、書いた回数（増えている間は、まだ書いている）
var _ink_at := 0
var _stand := Vector3.INF            # 講師が向かっている所
var _side := 0                       # 目当ての四方のうち、いま立っている側（_beside）
var _t := 0.0
var _field_words := ""
var _field_focus := Vector3.INF
var _field_stand := Vector3.INF
var _departure: Tween


func setup() -> void:
	_build()


func _build() -> void:
	teacher = Node3D.new()
	teacher.name = "GuideTeacher"
	teacher.visible = false
	game.add_child(teacher)
	_vis = TeacherVisual.new()
	_vis.name = "Look"
	teacher.add_child(_vis)
	_vis.setup(TEACHER)
	_vis.scale = Vector3.ONE * TEACHER_SCALE
	for mesh: GeometryInstance3D in _vis.find_children("*", "GeometryInstance3D", true, false):
		var mat := ShaderMaterial.new()
		mat.shader = HOLO
		_vis.holo_dress(mesh, mat)
		mesh.material_override = mat
		mesh.layers = CREW_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mats.append(mat)
	# 目当ての場所（見た目は無い。ここを、ドローンのライトが照らす：光の筒と、床の光の輪）
	marker = Node3D.new()
	marker.name = "GuideMarker"
	marker.visible = false
	game.add_child(marker)
	drone = Drone.new()
	drone.name = "GuideDrone"
	drone.visible = false
	game.add_child(drone)
	# せりふは、ドローンへ寄る吹き出し（宅配の箱の講師と同じ見た目）
	_subs = CanvasLayer.new()
	_subs.name = "GuideSubtitles"
	_subs.layer = 20
	add_child(_subs)
	_speech = Speech.new()
	_subs.add_child(_speech)
	_speech.setup(game.font, "講師 バズ山")
	_speech.set_portrait("buzzyama")
	_speech.anchor = drone
	_label = _speech.label


# いま案内する回か：1日目の紹介動画で、箱を開けて、講師のあいさつが済んだあと
func wanted() -> bool:
	var flow: Node = game.production
	if flow == null or _ended or not (bool(flow.daily) or force) or int(flow.day) > 1:
		return false
	var box: Node = game.hooks.feature("delivery_box")
	if box == null or not bool(box.opened) or bool(box.talking()):
		return false
	return int(flow.phase) == 0 or bool(flow.job().get("debut", false))


func _process(delta: float) -> void:
	_t += delta
	var want := wanted()
	if want != on:
		on = want
		if on:
			_appear()
		elif _field_words.is_empty():
			_leave()
	if not _field_words.is_empty():
		_label.text = _field_words
		_label.visible = not game.ui_blocking()
		_place(delta, _field_focus)
		return
	if not on:
		return
	if Net.is_host():
		_host_start()
		_keep_set()
	var now := _now()
	if now != step:
		if now == "scene0" and Net.is_host():
			_put_clapper_down()
		step = now
		_same_t = 0.0
		_hint_t = 0.0
		_say(_step_words())
	else:
		_same_t += delta
		if _same_t >= AGAIN_SEC and TASK.has(step):
			_same_t = 0.0
			_say(_step_words())
	_host_hint(delta)
	# せりふは、決まった秒数で消す。メニューを開いている間は隠す
	if said != "":
		_line_t += delta
		if _line_t >= LINE_SEC:
			said = ""
			_vis.play("idle", 0.2)
			if step == "bye":
				_ended = true      # 最後のひとことを言い終えたら、消える
	_label.text = said
	# 投稿・見返しの間は、言いかけの札を画面にかぶせない（もう選んだ事を、言い続けていた）
	var screening: bool = int(game.production.phase) == 4 and int(game.state) in [int(game.S.REPLAY), int(game.S.DELIVERED)]
	_label.visible = said != "" and not game.ui_blocking() and not screening
	_place(delta)


# ---- 何の番か ----

# 「Z 演技」の小さな案内は、ポーズを教えるまで隠しておく（production_performance.gd）
func hides_pose_key() -> bool:
	return on and step not in ["act", "roll3", "scene3"]


# あいさつが済んだら、掲示板へ行かせずに、そのまま紹介動画の準備に入る（ホスト）
func _host_start() -> void:
	var flow: Node = game.production
	if int(flow.phase) == 0 and int(flow.debut_job()) in flow.offered():
		game.h_accept_job(flow.debut_job())


# 本番が回ったら、役者の手からカチンコを放して、元の所へ戻す（ホスト）。持ったままカメラへ寄ると、
# カチンコが顔を隠し、カメラにぶつかって向きが変わった（2026-12-24、通しで動かして見つけた）
func _put_clapper_down() -> void:
	var clap: Node3D = game.clapper
	var stand: Node = game.hooks.feature("stand_ins")
	if clap == null or int(clap.holder) == 0 or stand == null or int(stand.role_of("player", int(clap.holder))) < 0:
		return
	game.host_release(clap)
	for row: Array in Setup.GEAR:
		if str(row[0]) == "clapper":
			clap.restore([row[1], Quaternion(Vector3.UP, float(row[2])), false])


# フィルムが止まっている間に置いた物は、撮り直しても片づけない（ホスト）。
# 撮り直しは、テイクを始めた時の並びへ戻す（main.gd の _back_to_prep）。1日目は、途中で置いた城や看板まで
# 元の山へ戻ってしまうので、回し始めるたびに、戻す先の並びを覚え直す
func _keep_set() -> void:
	var beats: Node = game.get("beats")
	var holding: bool = beats != null and bool(beats.holding)
	if _was_holding and not holding and int(game.state) == int(game.S.TAKE):
		game._layout = game.capture()["p"]
		game._layout_glue = game.adhesive.snapshot()
	_was_holding = holding


func _now() -> String:
	var flow: Node = game.production
	var st: int = int(game.state)
	var S: Dictionary = game.S
	match int(flow.phase):
		0, 1, 2, 3:
			return ""          # 会社の前で撮る依頼は、受けるとすぐ撮影の準備に入る（ここは通り過ぎるだけ）
		5:
			return "bye"
	var beats: Node = game.get("beats")
	if st == int(S.RESULT):
		# 全部の場面が撮れていないテイク（途中でカットした・フィルムが切れた）：納品ではなく、撮り直しを案内する
		var takes: Array = game.takes
		var got: Array = takes[clampi(int(game.selected), 0, takes.size() - 1)]["passed"] if not takes.is_empty() else []
		if (got.is_empty() or false in got) and takes.size() < int(game.MAX_TAKES):
			return "retake"
		return "deliver"
	if st in [int(S.REPLAY), int(S.DELIVERED), int(S.ORDER)]:
		return ""
	# 済んだかは、全部の番を毎回見る（先に済ませた事は、その時に済みにする。あとで物を動かしても戻らない）
	var first := _first(PREP)
	var cut := 0
	if beats != null and bool(beats.active()) and bool(beats.holding):
		cut = int(beats.next_scene)
	for n: int in CUTS:
		var left := _first(CUTS[n])
		if n == cut:
			first = left
	if st in [int(S.COUNTDOWN), int(S.TAKE)]:
		if beats == null or not bool(beats.holding):
			return "scene%d" % (int(beats.scene) if beats != null else 0)
		if cut <= 0:
			return "hold0"
	if not _is_done("light"):
		var sky: Node = game.hooks.feature("night_sky")
		var dark: bool = sky == null or bool(sky.dark())
		var me: Node = game.local_player()
		var free: bool = me == null or int(me.held) == 0 or _holding(["spot"])
		if dark and (free or first == "" or step == "light"):
			return "light"
		if first == "" and cut >= 2:
			sky.hurry = true       # 用意が先に済んだ：すぐ暮れる
			return "wait_dark"
	if first != "":
		return first
	return "roll%d" % cut if cut > 0 else "take"


# その並びのうち、まだ済んでいない最初の番（全部済んでいれば ""）。途中で止めずに、全部を見る
func _first(ids: Array) -> String:
	var first := ""
	for id: String in ids:
		if not _is_done(id) and first == "":
			first = id
	return first


# その番が済んだか（一度済んだら、あとで物を動かしても、戻さない）
func _is_done(id: String) -> bool:
	if _done.has(id) or (id == "boxes" and _done.has("camera")):
		return true
	var ok := false
	var flow: Node = game.production
	var guides: Node = game.hooks.feature("holo_guides")
	match id:
		"boxes":
			# カメラを載せるまでは、崩れたら、もう一度この番に戻る（済みにしない）。三脚があれば、段ボールの台は要らない（青い影も出ない）
			ok = guides != null and not (guides.guides as Array).is_empty() and (not _has_guide(guides, "box0") or bool(guides.done("box0")))
		"camera", "castle", "blast":
			ok = guides != null and bool(guides.done(id))
		"camera_aim":
			ok = _camera_faces_set() and int(game.film.holder) == 0
		"role":
			var stand: Node = game.hooks.feature("stand_ins")
			ok = stand != null and str((stand.holders as Array)[0][0]) != ""
		"face", "act":
			var me: Node = game.local_player()
			var stand: Node = game.hooks.feature("stand_ins")
			# 別の人が役に入った場合は、その人の練習を待つ案内を自分には出さない。
			if me == null or stand == null or stand.role_of("player", int(me.peer_id)) < 0:
				return true
			if id == "face":
				ok = me.has_performed_expression or me.vis.face_anim == null
			else:
				ok = me.has_performed_pose
		"light":
			# 夜の撮影：役者の立つあたりの顔の高さが、ライトで照らされている（採点と同じ明るさの数え方）
			var judge: Variant = game.get("judge")
			ok = judge != null and float(judge.brightness(teacher.get_world_3d().direct_space_state, flow.HOME_SET + LIGHT_CHECK)) >= float(judge.MIN_LIGHT)
		"castle_turn":
			# 城の板の表（+z）が、カメラのほうを向いている。板でない物を城にした時は、向きを問わない
			var castle := _castle_at()
			if castle != null:
				ok = str(castle.get("kind")) != "flat" or _facing_camera(castle)
		"sign_paint":
			# 書いている途中で、次の話を始めない：手が止まって、少ししてから
			var sheet := _sign_board(false)
			if sheet != null:
				var ink := int(sheet.get("revision")) if sheet.get("revision") != null else 0
				if ink != _ink:
					_ink = ink
					_ink_at = Engine.get_physics_frames()
				ok = float(Engine.get_physics_frames() - _ink_at) / float(Engine.physics_ticks_per_second) >= WRITE_REST
		"sign_stand":
			ok = _sign_board(true) != null
	if ok and (id != "boxes" or _done.has("camera")):
		_done[id] = true
	return ok


# 何か描いてある板（段ボール板・カンペ・等身大パネル）。standing なら、誰も持っていなくて、撮る場所のそばで立っている物だけ
func _sign_board(standing: bool) -> Node3D:
	var cards: Node = game.get("cue_cards")
	if cards == null:
		return null
	var flow: Node = game.production
	for b: Variant in (cards.boards as Dictionary).values():
		var board := b as Node3D
		if board == null or bool(board.get("absent")) or not board.has_method("painted") or float(board.painted()) < SIGN_PAINTED:
			continue
		if standing:
			var c: Vector3 = flow.site_center()
			if int(board.get("holder")) != 0 or board.global_basis.y.normalized().y < 0.6 or Vector2(board.global_position.x - c.x, board.global_position.z - c.z).length() > 9.0:
				continue
		return board
	return null


# 城の影の所に立っている城（誰も持っていない物）
func _castle_at() -> Node3D:
	var flow: Node = game.production
	var guides: Node = game.hooks.feature("holo_guides")
	if guides == null:
		return null
	var at: Vector3 = flow.HOME_SET + guides.CASTLE_AT
	for p: Variant in game.props.values():
		var prop := p as Node3D
		if prop == null or bool(prop.get("absent")) or int(prop.get("holder")) != 0:
			continue
		if (str(prop.get("kind")) == "flat" or flow.role_of(prop) == "castle") and Vector2(prop.global_position.x - at.x, prop.global_position.z - at.z).length() < 1.2:
			return prop
	return null


func _facing_camera(prop: Node3D) -> bool:
	var flow: Node = game.production
	var guides: Node = game.hooks.feature("holo_guides")
	var to: Vector3 = flow.HOME_SET + guides.CAM_AT - prop.global_position
	var front: Vector3 = prop.global_basis.z
	return Vector2(front.x, front.z).normalized().dot(Vector2(to.x, to.z).normalized()) > FACING


func _has_guide(guides: Node, gname: String) -> bool:
	for g: Dictionary in guides.guides:
		if str(g["name"]) == gname:
			return true
	return false


# ---- 目当て（講師が立つ所・輪と矢印を出す所） ----

# その種類の物のうち、いちばん近い物（誰も持っていない・しまっていない物）
func _nearest(kind: String, from: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for p: Variant in game.props.values():
		var prop := p as Node3D
		if prop == null or str(prop.get("kind")) != kind or bool(prop.get("absent")) or int(prop.get("holder")) != 0:
			continue
		var d := prop.global_position.distance_to(from)
		if d < best_d:
			best_d = d
			best = prop
	return best


# 自分が、その種類の物を持っているか
func _holding(kinds: Array) -> bool:
	var me: Node = game.local_player()
	if me == null or int(me.held) == 0 or not game.props.has(me.held):
		return false
	return str(game.props[me.held].kind) in kinds


# いまの番の目当ての場所（無ければ Vector3.INF）。持っていく物は、手に持つまでは物、持ったら置く所
func target() -> Vector3:
	var flow: Node = game.production
	var guides: Node = game.hooks.feature("holo_guides")
	var o: Vector3 = flow.HOME_SET
	match step:
		"boxes":
			var spot: Vector3 = o + guides.CAM_AT
			if _holding(["carton"]):
				return spot
			# 影の所にまだ無い段ボール箱（ふたを閉じてある物。開いた箱は、上に物が載らないので、指さない）
			var far: Node3D = null
			var far_d := INF
			for p: Variant in game.props.values():
				var prop := p as Node3D
				if prop == null or str(prop.get("kind")) != "carton" or bool(prop.get("absent")) or int(prop.get("holder")) != 0 or bool(prop.get("opened")):
					continue
				if Vector2(prop.global_position.x - spot.x, prop.global_position.z - spot.z).length() < 0.9:
					continue
				var me: Node3D = game.local_player() as Node3D
				var d := prop.global_position.distance_to(me.global_position if me != null else spot)
				if d < far_d:
					far_d = d
					far = prop
			return far.global_position if far != null else spot
		"camera", "camera_aim":
			var film: Node3D = game.film
			return o + guides.CAM_AT if film == null or int(film.holder) != 0 else film.global_position
		"castle":
			var flat := _nearest("flat", o)
			return o + guides.CASTLE_AT if flat == null or _holding(["flat"]) else flat.global_position
		"light":
			if _holding(["spot"]):
				return o + LIGHT_AT
			var lamp := _nearest("spot", o)
			return lamp.global_position if lamp != null else o + LIGHT_AT
		"castle_turn":
			var castle := _castle_at()
			return castle.global_position if castle != null else o + guides.CASTLE_AT
		"blast":
			var boom := _nearest("boomflat", o)
			return o + guides.FLAT_AT if boom == null or _holding(["boomflat"]) else boom.global_position
		"roll1", "roll2", "roll3", "hold0":
			var book: Node3D = flow.script_prop
			return Vector3.INF if book == null or int(book.holder) != 0 else book.global_position
		"sign_paint":
			# スプレー缶を持つまでは缶、持ったら段ボール板
			if _holding(["spray_paint"]):
				var sheet := _nearest("cardboard", o)
				return sheet.global_position if sheet != null else Vector3.INF
			var can := _nearest("spray_paint", o)
			return can.global_position if can != null else Vector3.INF
		"sign_stand":
			var board := _sign_board(false)
			var me: Node = game.local_player()
			if board == null:
				return Vector3.INF
			return o + SIGN_AT if me != null and int(me.held) == int(board.get("pid")) else board.global_position
		"take":
			var clap: Node3D = game.clapper
			return clap.global_position if clap != null and int(clap.holder) == 0 else Vector3.INF
	return Vector3.INF


# 講師と、輪・矢印を、いまの番の目当てへ
func _place(delta: float, focus: Vector3 = Vector3.INF) -> void:
	var flow: Node = game.production
	var at := target() if focus == Vector3.INF else focus
	marker.visible = at != Vector3.INF and not game.ui_blocking()
	if at != Vector3.INF:
		marker.global_position = Vector3(at.x, 0.0, at.z)
	drone.aim(marker.global_position if marker.visible else Vector3.INF)
	# 目当てが無い番（役に入る・本番中など）は、カメラの影のわきに立つ
	var guides: Node = game.hooks.feature("holo_guides")
	var base: Vector3 = at if at != Vector3.INF else flow.HOME_SET + (guides.CAM_AT if guides != null else Vector3(0, 0, 5)) + Vector3(0.9, 0.0, 0.6)
	var me: Node3D = game.local_player() as Node3D
	var stand := _beside(Vector3(base.x, 0.0, base.z), at if at != Vector3.INF else flow.HOME_SET, me)
	if _field_stand != Vector3.INF:
		stand = _field_stand
	if _stand == Vector3.INF or stand.distance_to(_stand) > 1.4:
		_go(stand)
	# 講師の像は、ドローンの真下。少し遅れてついて来て、飛んでいる間は乱れる
	var under: Vector3 = drone.under()
	var lag := teacher.global_position.distance_to(under)
	teacher.global_position = under if lag > 9.0 or not is_inside_tree() else teacher.global_position.lerp(under, 1.0 - exp(-7.0 * delta))
	var moving := clampf(float(drone.moving) + lag * 0.5, 0.0, 1.0)
	_vis.set("moving", clampf(lag * 2.5, 0.0, 1.0))      # 像が動いている間は、小石に縄を引かれて揺れながら歩く
	# 自分が像や目当てのすぐそばにいる間は、像と光を薄くする（書いている字・撮っている所が、青い光で見えなくなっていた）
	var near := smoothstep(GHOST.x, GHOST.y, _flat(me.global_position, teacher.global_position)) if me != null else 1.0
	drone.ghost = near
	drone.soft = smoothstep(0.7, 2.2, _flat(me.global_position, marker.global_position)) if me != null and marker.visible else 1.0
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("strength", _fade_v * near * (1.0 - 0.55 * moving))
		m.set_shader_parameter("flicker", 0.35 + 0.6 * moving)
	# いつも、自分のほうを向く
	if me != null:
		var d: Vector3 = me.global_position - teacher.global_position
		if Vector2(d.x, d.z).length() > 0.3:
			teacher.rotation.y = lerp_angle(teacher.rotation.y, atan2(d.x, d.z), 0.15)


# 講師が立つ所：目当ての四方のうち、自分の手元と、目当てへの目線をふさがない側。
# いまの側で困らない間は、動かない（遊ぶ人ごとに、自分の画面の中だけで決める）
func _beside(base: Vector3, watch: Vector3, me: Node3D) -> Vector3:
	if me == null:
		return base + BESIDE
	var best := _side
	var far := -INF
	for k in 4:
		var i := (_side + k) % 4
		var spot := base + BESIDE.rotated(Vector3.UP, PI * 0.5 * i)
		if _open(spot, watch, me, CLEAR - (0.5 if k == 0 else 0.0)):
			_side = i
			return spot
		if _flat(spot, me.global_position) > far:
			far = _flat(spot, me.global_position)
			best = i
	_side = best
	return base + BESIDE.rotated(Vector3.UP, PI * 0.5 * best)


func _open(spot: Vector3, watch: Vector3, me: Node3D, reach: float) -> bool:
	var from: Vector3 = me.global_position
	if _flat(spot, from) < reach:
		return false
	var a := Vector2(spot.x - from.x, spot.z - from.z)
	var b := Vector2(watch.x - from.x, watch.z - from.z)
	return a.length() > b.length() or b.length() < 0.3 or absf(a.angle_to(b)) > 0.4


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# ドローンが、その場所へ先に飛んで行く（講師の像は、あとからついて来る）
func _go(stand: Vector3) -> void:
	var first := _stand == Vector3.INF
	_stand = stand
	drone.fly_to(stand, first)
	if first:
		teacher.global_position = stand


# ---- 出る・言う・消える ----

func _appear() -> void:
	if _departure != null:
		_departure.kill()
	step = ""
	_stand = Vector3.INF
	teacher.visible = true
	drone.visible = true
	# 箱の中から、ドローンが飛び立つ
	var box: Node = game.hooks.feature("delivery_box")
	if box != null and box.box != null and bool(box.box.visible):
		var from: Vector3 = box.box.global_position
		teacher.global_position = Vector3(from.x, 0.0, from.z)
		drone.global_position = from + Vector3(0.0, 0.6, 0.0)
		# 箱の講師を映していたドローンが残っていれば、それを引き継ぐ（同じ場所から、同じ 1 台に見えるように）
		var prev: Node3D = box.get("drone") as Node3D
		if prev != null and prev.visible:
			drone.global_position = prev.global_position
			prev.visible = false
			var under: Vector3 = prev.under()
			teacher.global_position = Vector3(under.x, 0.0, under.z)
		# 引き継いだ時は、講師が映っていた所（箱の前）から始める。箱の上へ戻らない
		_stand = teacher.global_position
		drone.fly_to(_stand)
	_fade(0.0)
	if is_inside_tree():
		create_tween().tween_method(_fade, 0.0, 1.0, 0.5)
	else:
		_fade(1.0)
	_vis.set_face("happy")


func _leave() -> void:
	step = ""
	said = ""
	_label.visible = false
	marker.visible = false
	drone.aim(Vector3.INF)
	if not teacher.visible:
		drone.visible = false
		return
	if not is_inside_tree():
		teacher.visible = false
		drone.visible = false
		return
	# 像が消えてから、ドローンは空へ飛び去る
	if _departure != null:
		_departure.kill()
	var out := create_tween()
	_departure = out
	out.tween_method(_fade, 1.0, 0.0, 0.6)
	out.tween_callback(teacher.hide)
	out.tween_callback(func() -> void: drone.fly_to(drone.under() + Vector3(0.0, 14.0, -6.0)))
	out.tween_interval(2.2)
	out.tween_callback(drone.hide)


func _fade(v: float) -> void:
	_fade_v = v
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("strength", v)


# 初めて使う道具の案内も、初日の案内と同じ講師・ドローンを使う。
func show_field_tip(words: String, focus: Vector3, stand: Vector3 = Vector3.INF) -> void:
	if _departure != null:
		_departure.kill()
	if not on and _field_words.is_empty():
		_stand = Vector3.INF
		teacher.show()
		drone.show()
		_fade(1.0)
	_field_words = words
	_field_focus = focus
	_field_stand = stand
	_speech.face = "normal"
	_vis.play("ORDER", 0.15, true)
	Sfx.play("ui_select", null, -12.0)


func close_field_tip() -> void:
	if _field_words.is_empty():
		return
	_field_words = ""
	_field_focus = Vector3.INF
	_field_stand = Vector3.INF
	_vis.play("idle", 0.2)
	if not on:
		_leave()


func _pose_picker_available() -> bool:
	var me: Node = game.local_player()
	return me != null and me.face_picker != null and "acts" in me.face_picker


func _step_words() -> String:
	if step == "act" and not _pose_picker_available():
		return "最後のポーズを決めます。\nH で選んで、Z でやってみます"
	return str(SAY.get(step, ""))


func _say(words: String) -> void:
	if words == "":
		return
	said = words
	_line_t = 0.0
	# 顔の絵の表情：困る（撮れていない・裏が映っている）／うれしい（本番・納品）／驚く（爆発）／ふだん
	var look := "normal"
	if words.begins_with(NOT_YET) or (step.begins_with("scene") and words != str(SAY.get(step, ""))) or step in ["camera_aim", "castle_turn", "retake", "light"]:
		look = "troubled"
	elif step in ["take", "deliver", "bye", "roll3"]:
		look = "happy"
	elif step == "scene2":
		look = "surprised"
	_speech.face = look
	_vis.play("ORDER", 0.15, true)
	Sfx.play("ui_select", teacher.global_position, -8.0)


# 本番中、いまの場面が撮れないままなら、何が足りないかを全員に言う（ホスト。理由は、採点が数えている物そのまま）
func _host_hint(delta: float) -> void:
	if not Net.is_host() or not step.begins_with("scene"):
		return
	var beats: Node = game.get("beats")
	if beats == null or int(game.state) != int(game.S.TAKE):
		return
	var i := int(beats.scene)
	if i < 0 or i >= (beats.lit as Array).size() or bool(beats.lit[i]) or i >= (beats.why as Array).size():
		return
	_hint_t += delta
	if _hint_t < HINT_SEC:
		return
	_hint_t = 0.0
	var reason := str(beats._top_reason(i))
	if reason != "":
		game.host_ev("guide_say", [reason])


func hook_events() -> Array:
	return ["guide_say"]


func hook_event(n: String, a: Array) -> void:
	if n == "guide_say" and on:
		# "raw" が付いていれば、そのまま言う（本番の途中でカットしかけた時。production_main.gd の _take_or_cut）
		_say(str(a[0]) if a.size() > 1 and str(a[1]) == "raw" else _advice(str(a[0])))


# カメラが、撮る場所のほうを向いているか（左右の向きだけを見る）
func _camera_faces_set() -> bool:
	var film: Node3D = game.film
	var to: Vector3 = game.production.HOME_SET - film.global_position
	var front: Vector3 = film.shoot_dir()
	return Vector2(front.x, front.z).normalized().dot(Vector2(to.x, to.z).normalized()) >= AWAY_DOT


# 採点の理由を、講師の言い方に直す。カメラがよそを向いている時は、まずそれを言う（人が動いても映らない）
func _advice(reason: String) -> String:
	if not _camera_faces_set():
		return str(SAY["camera_aim"])
	for row: Array in ADVICE:
		if reason.contains(str(row[0])):
			var line := str(row[1])
			if not line.contains("%s"):
				return line
			var who := "社長"
			for k: int in 4:
				if reason.begins_with("役者" + "ABCD"[k]):
					who = str(game.beats.role_name(k))
			return line % who
	return NOT_YET + "\n" + reason


# 1日目の、講師のあいさつが済むまでか
func _before() -> bool:
	var flow: Node = game.production
	if on or flow == null or _ended or not (bool(flow.daily) or force) or int(flow.day) > 1 or int(flow.phase) != 0:
		return false
	var box: Node = game.hooks.feature("delivery_box")
	return box != null and bool(box.on)


# F：あいさつが済む前に掲示板を開こうとした → 先に箱（受けられる依頼は1つだけで、このあと自動で始まる）
func hook_f(me: Node) -> bool:
	if not _before() or str(game.station()) != "board" or bool(game.hooks.feature("delivery_box").near(me)):
		return false
	game.hud.show_toast("先に、届いた箱を開けます", game.hud.YELLOW)
	return true


# 画面の下の案内：せりふが消えたら、いまやる事を先頭に1枚出す。もとの案内のうち、重なる札・まだ教えていない操作は外す
func hook_hud(_me: Node, _label_text: String, keys: String) -> Dictionary:
	if _before():
		# 箱を開けて、あいさつが済むまで：掲示板の札は出さない（1日目は、掲示板を通らない）
		return {"keys_all": keys.replace("F 依頼を見る ／ ", "").replace("F 依頼を見る", "")} if keys.contains("F 依頼を見る") else {}
	if not on:
		return {}
	var lines: Array = []
	for line: String in keys.split("\n"):
		var kept: Array = []
		for part: String in line.split(" ／ "):
			var dup := false
			for old: String in REPLACED:
				dup = dup or part.contains(old)
			if not dup and part.strip_edges() != "":
				kept.append(part)
		if not kept.is_empty():
			lines.append(" ／ ".join(kept))
	var rest := "\n".join(lines)
	var task := ""
	if said == "" and _field_words.is_empty():
		task = "H でポーズを選ぶ → Z でやる" if step == "act" and not _pose_picker_available() else str(TASK.get(step, ""))
	var out := task + (" ／ " if task != "" and rest != "" else "") + rest
	return {} if out == keys else {"keys_all": out}
