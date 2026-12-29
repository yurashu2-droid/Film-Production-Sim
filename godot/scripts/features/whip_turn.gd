extends Node
## 振って、次の場面へ（ミュージックビデオの依頼。台本の場面の "turn": "whip"）：
## 場面が撮れたあとに、カメラを速く振ると、振り終わった所から次の場面になる。真ん中のカメラのまわりにセットを並べて、
## 止めずに振り続ければ、1カットで場所が次々に変わって見える（2026-12-29 ユーザー「カメラ振るのを繰り返していろんな場面を撮る」）。
## 台本の 1 でも、いつもどおり次へ進める
const FAST := 1.7                     # 振っている、と見る速さ（ラジアン/秒。約97度。三脚はねばるので、60度を素早く振っても 2.4 ほどにしかならない）
const CALM := 1.1                     # 振り終わり、と見る速さ
const LEAST := 0.5                     # これだけ向きが変わったら、振った（ラジアン。約29度）
const SMOOTH := 0.08                  # 速さをならす秒数（ほかの人が動かすカメラは、とびとびに届く）
const JUMP := 0.6                     # 1コマでこれより変わったら、置き直した

var game: Node
var _cam: Node                        # いま撮っているカメラ。替わったら、切り替え
var _yaw := NAN
var _speed := 0.0
var _swept := 0.0
var _fast := false


func _physics_process(delta: float) -> void:
	if game == null or not Net.is_host():
		return
	var beats: Node = game.get("beats")
	if beats == null or not beats.active() or int(game.state) != int(game.S.TAKE):
		_yaw = NAN
		return
	if bool(game.program_camera().taped):
		_yaw = NAN                      # 物に貼ったカメラが回るのは、振ったのではない（台車で回り終わって、勝手に次の場面へ進んだ）
		_forget()
		return
	if game.program_camera() != _cam:
		_cam = game.program_camera()
		_yaw = NAN
		_forget()
	var dir: Vector3 = -game.program_camera().view_cam.global_basis.z
	var now := atan2(dir.x, dir.z)
	var step := 0.0 if is_nan(_yaw) else wrapf(now - _yaw, -PI, PI)
	_yaw = now
	if absf(step) > JUMP:
		_forget()
		return
	_speed = lerpf(_speed, step / maxf(delta, 0.0001), minf(delta / SMOOTH, 1.0))
	var i: int = beats.scene
	if not _ready_for(i):
		_forget()
		return
	if absf(_speed) > CALM:
		_swept += step
		_fast = _fast or absf(_speed) >= FAST
	elif _fast and absf(_swept) >= LEAST:
		_forget()
		beats.host_flow(i + 1)
	else:
		_swept = 0.0
		_fast = false


func _forget() -> void:
	_speed = 0.0
	_swept = 0.0
	_fast = false


# 撮れていて、次の場面が残っている
func _ready_for(i: int) -> bool:
	var beats: Node = game.beats
	var more: Node = game.hooks.feature("scene_more")
	if more != null and more.open():
		return false          # 場面のつづきの途中は、振っても進まない（1 で切り上げる）
	var l: Array = beats.list()
	return i >= 0 and i < l.size() - 1 and i < (beats.lit as Array).size() and bool(beats.lit[i]) and str((l[i] as Dictionary).get("turn", "")) == "whip"
