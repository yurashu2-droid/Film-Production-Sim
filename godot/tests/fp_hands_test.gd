extends SceneTree
# 自分の画面の手（scripts/first_person_rig.gd）：手ぶらで歩く・走る・跳ぶ・着地・見回す間、手が画面の下に収まって、速く動きすぎないか
# 手首が画面を横切る速さ（1秒に画面の高さ何枚分か）と、いちばん上がった所を、7キャラで測る
#   godot --headless --path godot --fixed-fps 60 --script res://tests/fp_hands_test.gd
const FAST := 4.0                  # これより速いと、ちらついて見える（直す前は 14〜34）
const HIGH := -0.12                # 手首は、画面のまん中よりこれだけ下まで（画面の高さの半分を1とする）
const EDGE := 0.9                  # 立っている時の手首は、画面の左右の角のそば（半分の幅を1として）。真ん中に寄せない
const PARTS := [["idle", 0.4], ["walk", 0.9], ["run", 1.2], ["jump", 0.9], ["look", 0.7]]

# 全部の仕組みが、そのコマの分を動かし終えて、骨の形も決まった後（描く直前）に、測るための合図
class After extends Node:
	signal done
	func _ready() -> void:
		process_priority = 100000
	func _process(_delta: float) -> void:
		_later.call_deferred()
	func _later() -> void:
		(func() -> void: done.emit()).call_deferred()

var after := After.new()
var game: Node
var me: CharacterBody3D
var failed := false


func _initialize() -> void:
	create_timer(110).timeout.connect(func(): quit(2))
	run.call_deferred()


func check(ok: bool, text: String) -> void:
	print("FP_HANDS_CHECK ", text, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


# 手首の、画面での場所（まん中が0。縦は、上の端が1）
func seen(side: String) -> Vector2:
	var at: Vector3 = me.cam.global_transform.affine_inverse() * (me.arms.drawn(side)[1] as Vector3)
	var half := tan(deg_to_rad(me.cam.fov) * 0.5)
	return Vector2(at.x, at.y) / (maxf(-at.z, 0.05) * half)


func press(on: Array) -> void:
	for k: String in ["move_forward", "run", "jump"]:
		if k in on:
			Input.action_press(k)
		else:
			Input.action_release(k)


# ハリウッドの姿で、背より高い台によじ登る。腕の付け根（切り口）が、画面に入らないこと
func climb() -> void:
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var form := CollisionShape3D.new()
	form.shape = BoxShape3D.new()
	form.shape.size = Vector3(2, 2.3, 4)
	wall.add_child(form)
	game.add_child(wall)
	wall.global_position = Vector3(64.4, 1.15, 16.6)
	game.host_ev("stars", [{1: ["01", "02", "06", "09", "M02"]}])
	for tag: String in ["01", "02", "09", "M02"]:
		game.h_select_cast.rpc_id(1, game.PLAYER_CASTS.find(tag))
		for i in 6:
			await physics_frame
		me.set_first_person(true)
		me.global_position = Vector3(62.0, 0.05, 16.6)
		me.velocity = Vector3.ZERO
		me.aim_yaw = -PI * 0.5
		me.aim_pitch = -0.05
		press([])
		for i in 20:
			await after.done
		var pair := [seen("L"), seen("R")]
		check(pair[0].x < -0.5 and pair[1].x > 0.5 and absf(pair[0].x + pair[1].x) < 0.5, "%s のハリウッドの姿も、立っている時は左右の角に手がある %s" % [tag, pair])
		var bare := 0
		var held := 0
		var top := 0.0
		var t := 0.0
		while t < 2.2:
			press((["move_forward"] if t < 0.55 or t > 1.4 else []) + (["jump"] if t > 0.1 and t < 0.25 else []))
			await after.done
			t += root.get_process_delta_time()
			top = maxf(top, me.global_position.y)
			var doing: String = game.hooks.feature("parkour").doing(1)
			if not doing in ["hang", "climb"]:
				continue
			held += 1
			for side: String in ["L", "R"]:
				var at: Vector3 = me.cam.global_transform.affine_inverse() * (me.arms.drawn(side)[0] as Vector3)
				if at.z < -0.05 and absf(at.y) < -at.z * tan(deg_to_rad(me.cam.fov) * 0.5):
					bare += 1
		press([])
		check(held > 10 and top > 2.0 and bare == 0, "%s：よじ登る間、腕の付け根は画面に入らない（%d コマ中 %d）" % [me.vis.tag, held, bare])
	wall.queue_free()


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	me = game.local_player()
	game.add_child(after)
	for p: Node in game.props.values():
		if p is RigidBody3D and absf(p.global_position.z - 16.6) < 4.0 and p.global_position.x > 58.0 and p.global_position.x < 90.0:
			p.set_absent(true)
	for c in game.PLAYER_CASTS.size():
		game.h_select_cast.rpc_id(1, c)
		for i in 6:
			await physics_frame
		me.set_first_person(true)
		me.global_position = Vector3(62.0, 0.05, 16.6)
		me.velocity = Vector3.ZERO
		me.aim_yaw = -PI * 0.5
		me.aim_pitch = -0.05
		press([])
		for i in 40:
			await after.done
		var high := -9.0
		var fast := 0.0
		var worst := ""
		var ran := 0.0
		var last := {"L": seen("L"), "R": seen("R")}
		var size := me.get_viewport().get_visible_rect().size
		var edge: float = minf(-(last["L"] as Vector2).x, (last["R"] as Vector2).x) / (size.x / size.y)
		check(edge > EDGE, "%s：手は、画面の左右の角から出る（%.2f）" % [me.vis.tag, edge])
		for part: Array in PARTS:
			var t := 0.0
			while t < float(part[1]):
				match str(part[0]):
					"walk": press(["move_forward"])
					"run": press(["move_forward", "run"])
					"jump": press(["move_forward", "run"] + (["jump"] if t < 0.1 else []))
					_: press([])
				if str(part[0]) == "look":
					me.aim_yaw += sin(t * TAU * 1.25) * 0.09
				await after.done
				var dt := root.get_process_delta_time()
				t += dt
				ran = maxf(ran, Vector2(me.velocity.x, me.velocity.z).length())
				for side: String in ["L", "R"]:
					var at := seen(side)
					high = maxf(high, at.y)
					var speed: float = at.distance_to(last[side]) * 0.5 / maxf(dt, 0.001)
					if speed > fast:
						fast = speed
						worst = "%s %.2f秒" % [part[0], t]
					last[side] = at
		press([])
		check(ran > 5.0 and high < HIGH and fast < FAST, "%s：走って跳んでも、手は画面の下で、ゆっくり動く（いちばん上 %.2f・速さ %.1f：%s）" % [me.vis.tag, high, fast, worst])
	await climb()
	print("FP_HANDS_TEST_FAIL" if failed else "FP_HANDS_TEST_OK")
	quit(1 if failed else 0)
