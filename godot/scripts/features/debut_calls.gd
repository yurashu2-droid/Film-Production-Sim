extends Node
## 最初の一本（会社の紹介動画）をネットに上げて事務所へ戻ると、机の黒電話が鳴る：動画を見た、地方テレビ局のランプ部長から。
## 1日目の筋（映る所だけ本物に見えればいい）の答え合わせ：板のお城を、本物だと思っている。だから、大きな依頼が、少ない予算で来る。
##   ・出るまで鳴り続ける（鳴って震える電話を見て、近づいて F）。出ると、受話器を耳に当てて話を聞く。F で次のせりふへ
##   ・掲示板は、この電話が教える（1日目は、掲示板を通らずに撮り始める。features/day1_guide.gd）
##   ・出ないまま依頼を受けたら、鳴りやむ（出なくても先へ進める）
## 決めるのはホスト（鳴らす・誰が出たか・せりふを進める）。鳴らす・震わせる・せりふを出すのは、全員の画面。
const Office := preload("res://scripts/production_office.gd")
const Speech := preload("res://scripts/guide_speech.gd")
const FACE := "res://assets/ui/clients/M02.png"      # ランプ部長（production_briefs.gd の依頼主と同じ絵）
const RING_GAP := 2.6         # 鳴る間（秒）
const REACH := 2.2            # この距離まで近づくと、F で出られる
const LINE_SEC := 5.0         # 1つのせりふを見せる秒数
const LINES := [
	"もしもし。ネットの動画、見ましたよ。\nあのお城、どこで借りたんですか？",
	"うちの番組も、お願いします。\n予算は、ほとんどありませんけど",
	"依頼書は、掲示板に届いていますよ。\nほかの人からも、来ているみたいです",
]
const NO_CASTLE := "もしもし。ネットの動画、見ましたよ。\nあれ、いくらで撮ったんですか？"     # お城のカットが撮れていない時の、1つ目

var game: Node
var rang := 0                 # この画面で鳴った回数（確認用）
var ringing := false
var talker := 0               # 電話に出ている人（参加者のID。0＝誰も。受話器と姿勢は production_director.gd）
var line := -1                # いま聞いているせりふ（-1＝話していない）
var _castle := true           # お城のカットが撮れた
var _pending := false         # ホスト：CMを納品して、帰社の途中
var _quiet := false           # ホスト：CMに1場面も映らず、電話が来ない（翌日もう一度、紹介動画。production_flow.gd の debut_redo）
var _ring_t := 0.0
var _line_t := 0.0
var _subs: CanvasLayer
var _speech: Control


## 1場面も映っていない紹介動画には、電話が来ない（コメント欄も空。production_flow.gd の settle）
func hook_return_office() -> void:
	var flow: Node = game.production
	var debut: bool = flow != null and bool(flow.job().get("debut", false)) and int(flow.phase) == 5
	_quiet = debut and bool(flow.debut_redo)
	_pending = debut and not _quiet
	if _pending and not (game.takes as Array).is_empty():
		var passed: Array = game.takes[clampi(int(game.selected), 0, game.takes.size() - 1)]["passed"]
		_castle = passed.size() > 1 and bool(passed[1])


func hook_office_ready() -> void:
	if _quiet:
		_quiet = false
		game.host_ev("toast", ["電話は鳴らない。何も映っていない動画では、誰も見てくれなかった。もう一度、紹介動画を撮ろう（事務所の掲示板へ）", 1])
		return
	if not _pending:
		return
	_pending = false
	game.host_ev("debut_ring", [_castle])


func hook_events() -> Array:
	return ["debut_ring", "debut_line"]


func hook_event(n: String, a: Array) -> void:
	if n == "debut_ring":
		_castle = bool(a[0])
		ringing = true
		talker = 0
		line = -1
		_ring_t = 0.0
		return
	# "debut_line"：[せりふの番号, 出ている人]。番号が最後を過ぎたら、電話を切る
	ringing = false
	line = int(a[0])
	talker = int(a[1])
	_line_t = 0.0
	if line >= LINES.size():
		line = -1
		talker = 0
	Sfx.play("pickup" if line == 0 else "ui_select", _phone_at(), -8.0)


func hook_sync(who: int) -> void:
	if Net.is_host() and ringing:
		game.ev.rpc_id(who, "debut_ring", [_castle])


# F：電話に出る・次のせりふへ
@rpc("any_peer", "call_local", "reliable")
func h_phone() -> void:
	if not Net.is_host():
		return
	if ringing:
		game.host_ev("debut_line", [0, Net.sender()])
	elif line >= 0 and Net.sender() == talker:
		game.host_ev("debut_line", [line + 1, talker])


func hook_f(me: Node) -> bool:
	if not (ringing and _near(me)) and not (line >= 0 and me != null and int(me.peer_id) == talker):
		return false
	h_phone.rpc_id(1)
	return true


func hook_hud(me: Node, _label: String, keys: String) -> Dictionary:
	if not ringing and line < 0:
		return {}
	var words := ""
	if ringing:
		words = "F 電話に出る" if _near(me) else "電話が鳴っている。事務所の机へ"
	elif me != null and int(me.peer_id) == talker:
		words = "F 次へ"
	return {"keys_all": words + ("\nTab あそびかた" if keys.contains("Tab あそびかた") else "")}


func _near(me: Node) -> bool:
	if me == null or int(me.held) != 0:
		return false
	var at := _phone_at()
	var d: Vector3 = (me as Node3D).global_position - at
	return Vector2(d.x, d.z).length() < REACH


func _phone_at() -> Vector3:
	var phone: Node3D = game.find_child("OrderPhone", true, false) as Node3D
	return phone.global_position if phone != null else Office.ORDER_PHONE


func _process(delta: float) -> void:
	if game == null or game.get("production") == null:
		return
	if int(game.production.phase) != 0:
		ringing = false          # 出ないまま、依頼を受けた
		line = -1
		talker = 0
	if ringing:
		_ring_t -= delta
		if _ring_t <= 0.0:
			_ring_t = RING_GAP
			_ring()
	if line >= 0:
		_line_t += delta
		if Net.is_host() and _line_t >= LINE_SEC:
			game.host_ev("debut_line", [line + 1, talker])
	if line >= 0 and _speech == null:
		_build()
	if _speech != null:
		var label: Label = _speech.label
		label.text = "" if line < 0 else (NO_CASTLE if line == 0 and not _castle else str(LINES[line]))
		label.visible = line >= 0 and not game.ui_blocking()


func _build() -> void:
	_subs = CanvasLayer.new()
	_subs.name = "PhoneSubtitles"
	_subs.layer = 20
	add_child(_subs)
	_speech = Speech.new()
	_subs.add_child(_speech)
	_speech.setup(game.font, "地方テレビ局 ランプ部長")
	if ResourceLoader.exists(FACE):
		_speech._faces = {"normal": load(FACE)}


# ジリリリ：鳴らして、電話を小刻みに震わせる
func _ring() -> void:
	rang += 1
	var phone: Node3D = game.find_child("OrderPhone", true, false) as Node3D
	Sfx.play("phone_ring", _phone_at())
	if phone == null:
		return
	var shake := create_tween()
	for i in 8:
		shake.tween_property(phone, "rotation:z", 0.06 if i % 2 == 0 else -0.06, 0.05)
	shake.tween_property(phone, "rotation:z", 0.0, 0.05)
