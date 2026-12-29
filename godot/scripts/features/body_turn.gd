extends Node
## その場で大きく振り向いたら、体も向き直る。
## player.gd の体は、歩いた向きのまま止まる。立ち位置でカメラの方を見ても、映像では背中のまま演じていた（2026-12-29、MV の録画で気づいた）。
## 見回すくらいでは動かさない（顔だけ動かしたつもりの時に、体が揺れて見えないように）。ポーズの間は、体を保つ。
## 足の踏みかえは、leg_stride.gd が体の向きを見て付ける。体の向きは、もともと全員へ送っている（player.gd）
const START := 1.15                   # これより大きく振り向いたら、向き直る（ラジアン。約66度）
const DONE := 0.06                    # ここまで来たら、向き直り終わり
const RATE := 9.0                     # 向き直る速さ（歩きながらは 12）
const STILL := 0.4                    # これより速く動いている間は、player.gd に任せる

var game: Node
var turning := false


func _physics_process(delta: float) -> void:
	var me: Node3D = game.local_player() if game != null else null
	if me == null or not _free(me):
		turning = false
		return
	var ahead: Vector3 = me.flat_forward()
	var goal := atan2(ahead.x, ahead.z)
	var off := absf(angle_difference(me.vis.rotation.y, goal))
	if off <= DONE:
		turning = false
	elif off >= START and not me.performance_active():
		turning = true
	if turning:
		me.vis.rotation.y = lerp_angle(me.vis.rotation.y, goal, minf(delta * RATE, 1.0))


# 立って、手ぶらで、何もしていない時だけ（持つ・操る・ロープをつかむ間は、player.gd が視線の向きにしている）
func _free(me: Node3D) -> bool:
	if not (game.state in [game.S.PREP, game.S.COUNTDOWN, game.S.TAKE]) or game.replaying or game.ui_blocking():
		return false
	if int(me.held) != 0 or int(me.operating) != 0 or float(me.down) > 0.0 or me.vehicle_riding() or not me.is_on_floor():
		return false
	var run: Object = game.hooks.feature("parkour")
	if run != null and str(run.mode) != "":
		return false
	return Vector2(me.velocity.x, me.velocity.z).length() < STILL
