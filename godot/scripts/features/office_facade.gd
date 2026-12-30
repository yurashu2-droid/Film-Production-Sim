extends Node
## 事務所の正面の壁の、入口より上（production_office.gd の _facade）の切り欠き：自分の視点のカメラが外、体が中にあって、
## この壁で自分が隠れてしまうときだけ、自分の視点から映さない（入ってすぐと、2階の窓ぎわで起きる）。
## ほかの壁と屋根はカメラがぶつかって止まるので、消す必要がない。撮影カメラ・ほかの人の画面には、いつでも映る。
## もう1つ、低い天井（階段の上・梁の下など。どこでも）の下では、三人称のカメラの付け根を天井より下げる。
## 付け根は頭より 0.5 m 上なので、そのままだと天井の外から始まって、屋根の上へ抜けてしまう。
const Office := preload("res://scripts/production_office.gd")
const PLANE_Z := 4.0                       # 正面の壁の面
const SPAN_X := Vector2(64.6, 79.4)        # 壁の左右の端
const SPAN_Y := Vector2(2.6, 9.0)          # 入口の上の端から、てっぺんの飾りまで

var game: Node
var hidden := false           # いま、自分の視点から消しているか（確認用）
var excluded_arm: SpringArm3D
var rise := -1.0              # カメラの付け根の、ふだんの高さ（キャラごとに player.gd が決める）
var given := -1.0             # ここで最後に渡した高さ（player.gd が決め直したら、違う値になっている）
var sink := 0.0               # 視点を下げる量（m）。滑り込みの間だけ、features/parkour.gd が入れる
var _sunk := false            # 滑り込みで下げた分を、まだ戻しきっていない（低い天井の時より、すばやく戻す）
var solid_rid := RID()        # 正面の壁の当たり判定（Solid）。見つけるまでは空


# 自分の照準の線（机の物・小道具を狙う線）から外す正面の壁の当たり判定。
# 壁を自分の視点から消しているとき（事務所の中にいて、三人称のカメラが外にある）だけ返し、
# それ以外（外から社屋を狙うとき）は空の RID を返す
func aim_skip() -> RID:
	return solid_rid if hidden else RID()


func _physics_process(delta: float) -> void:
	var me: Node3D = game.local_player() if game != null else null
	if me == null or me.get("cam") == null:
		return
	# 壁には体・小道具が当たるが、切り欠き用の三人称カメラは通す。
	# ここで縮めるとカメラが壁を越せず、入口で切り欠きが働かなくなる。
	if me.get("arm") != null and me.arm != excluded_arm:
		var facade := game.find_child("OfficeFacade", true, false)
		var solid := facade.get_node_or_null("Solid") as StaticBody3D if facade != null else null
		if solid != null:
			solid_rid = solid.get_rid()
			excluded_arm = me.arm
			excluded_arm.add_excluded_object(solid.get_rid())
	_duck(me, delta)
	var cam: Camera3D = me.cam
	# 体と、頭の少し上（体のまわりの部屋の様子）のどちらかが隠れるなら、消す
	var hide := blocks(cam.global_position, me.global_position + Vector3(0, 1.0, 0)) or blocks(cam.global_position, me.global_position + Vector3(0, 2.6, 0))
	if hide == hidden:
		return
	hidden = hide
	cam.cull_mask = (cam.cull_mask & ~Office.FACADE_LAYER) if hide else (cam.cull_mask | Office.FACADE_LAYER)


# 天井が低い所では、カメラの付け根を天井の CEIL_GAP 下まで下げる（下げるのは速く、戻すのはゆっくり）
const CEIL_GAP := 0.28
const CHEST := 1.2
func _duck(me: Node3D, delta: float) -> void:
	if me.get("arm") == null or me.first_person:
		return
	if not is_equal_approx(me._view_rise, given):
		rise = me._view_rise          # キャラを替えた：ふだんの高さを覚え直す
	var from := me.global_position + Vector3(0, CHEST, 0)
	var reach: float = me.HEAD_Y + rise + CEIL_GAP
	var ray := PhysicsRayQueryParameters3D.create(from, me.global_position + Vector3(0, reach, 0), 1, [me.get_rid()])
	var hit := me.get_world_3d().direct_space_state.intersect_ray(ray)
	var want := rise
	if not hit.is_empty():
		want = minf(rise, hit.position.y - me.global_position.y - CEIL_GAP - me.HEAD_Y)
	want = minf(want, rise - sink)
	_sunk = sink > 0.0 or (_sunk and me._view_rise < want - 0.02)
	if _sunk:
		given = lerpf(me._view_rise, want, 1.0 - exp(-delta * (13.0 if want < me._view_rise else 7.0)))
	else:
		given = move_toward(me._view_rise, want, delta * (8.0 if want < me._view_rise else 1.5))
	if given != me._view_rise:
		me._view_rise = given
		me.arm.position = Vector3(0, given, 0)


# カメラから体までの線が、正面の壁を通るか
static func blocks(from: Vector3, to: Vector3) -> bool:
	if (from.z - PLANE_Z) * (to.z - PLANE_Z) >= 0.0:
		return false          # 同じ側にいる
	var t := (PLANE_Z - from.z) / (to.z - from.z)
	var hit := from.lerp(to, t)
	return hit.x >= SPAN_X.x and hit.x <= SPAN_X.y and hit.y >= SPAN_Y.x and hit.y <= SPAN_Y.y
