extends SceneTree
# スタントの台本「大怪獣・屋上の逃走」を、本物のキー入力と、本物の採点で通す。
#   依頼を受ける → 会社ではビルは出ていない → 現場に着くと3棟が軽トラの南に届いている → 並べる・怪獣を立てる・役に入る →
#   本番（カード1枚・止めない）：怪獣あらわる → 平らな所で跳んでも数えない → よじ登る → 落ちたら数えない → 跳ぶ →
#   何も無い所で滑っても数えない → 足の間を滑り抜ける → 怪獣が倒れる → 勝利
#   godot --headless --path godot --fixed-fps 60 --script res://tests/roof_stunt_test.gd
#   画面ありで -- --shots=<フォルダ> を付けると、撮影カメラの絵を、場面ごとに残す
var game: Node
var flow: Node
var beats: Node
var pk: Node
var me: CharacterBody3D
var failed := false
var shots := ""
var arch: RigidBody3D
var fridge: RigidBody3D
var toilet: RigidBody3D

# 並べ方の一例（撮影する所の真ん中から）：左の屋上（2棟をくっつける）→ すき間 → 右の屋上 → 怪獣
const ROOF_A := Vector3(-7.2, 0, 0)
const ROOF_B := Vector3(-5.39, 0, 0)
const ROOF_C := Vector3(-0.59, 0, 0)                    # すき間は 3m
const KAIJU := Vector3(5.4, 0, 0)
const START := Vector3(-9.4, 0.05, 0.1)
const CAM_A := Vector3(-3.4, 0, 7.4)
const CAM_B := Vector3(9.6, 0, 0.5)


func _initialize() -> void:
	create_timer(170).timeout.connect(func(): print("ROOF_STUNT_TIMEOUT"); quit(2))
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
	run.call_deferred()


func check(ok: bool, text: String) -> void:
	print("ROOF_STUNT_CHECK ", text, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func ticks(n: int) -> void:
	for i in n:
		await physics_frame


func kind(k: String) -> RigidBody3D:
	for p: Node in game.props.values():
		if p.kind == k:
			return p
	return null


func place(p: Node, at: Vector3, yaw: float = 0.0, fixed := false) -> void:
	p.set_absent(false)
	p.restore([flow.site_center() + at, Quaternion(Vector3.UP, yaw), fixed])


func aim(cam: Node, look: Vector3, fov: float) -> void:
	var d: Vector3 = cam.global_basis.inverse() * (flow.site_center() + look - (cam.global_position + Vector3(0, cam.head_y, 0)))
	cam.cam_yaw = atan2(-d.x, -d.z)
	cam.cam_pitch = atan2(d.y, Vector2(d.x, d.z).length())
	cam.fov = fov


func shot(name: String) -> void:
	if shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	game.program_camera().view.get_texture().get_image().save_png("%s/%s.png" % [shots, name])


# 主役を、その場所に立たせる（向きは +X）
func stand(at: Vector3) -> void:
	me.global_position = flow.site_center() + at
	me.velocity = Vector3.ZERO
	me.aim_yaw = -PI * 0.5
	me.aim_pitch = 0.0
	await ticks(20)


func keys(names: Array, on: bool) -> void:
	for n: String in names:
		if on:
			Input.action_press(n)
		else:
			Input.action_release(n)


# 撮れるまで（撮れなければ limit 秒まで）待つ
func wait_lit(i: int, limit: float) -> bool:
	for k in int(limit * 60.0):
		if beats.lit[i]:
			return true
		await physics_frame
	return bool(beats.lit[i])


func glue(p: Node, q: Node, pts: Array) -> void:
	var d: Dictionary = game.adhesive.snapshot()
	for w: Vector3 in pts:
		var at: Vector3 = flow.site_center() + KAIJU + w
		d["pairs"].append({"a": p.pid, "b": q.pid, "pa": p.to_local(at), "pb": q.to_local(at), "joined": false})
	game.adhesive.restore(d)


# 怪獣：アーチ（足）＋冷蔵庫（胴）＋トイレ（頭）を、3点ずつ留めて立てる
func build_monster() -> void:
	arch = kind("scrap_arch")
	fridge = kind("scrap_fridge")
	toilet = kind("scrap_toilet")
	var yaw := PI * 0.5
	place(arch, KAIJU, yaw, true)
	place(fridge, KAIJU + Vector3(0, 2.215, 0), yaw, true)
	place(toilet, KAIJU + Vector3(0, 3.62, 0), yaw, true)
	await ticks(5)
	glue(arch, fridge, [Vector3(-0.1, 2.21, -0.25), Vector3(-0.1, 2.21, 0.25), Vector3(0.1, 2.21, 0)])
	glue(fridge, toilet, [Vector3(-0.15, 3.617, -0.15), Vector3(-0.15, 3.617, 0.15), Vector3(0.15, 3.617, 0)])
	await ticks(20)
	for p: RigidBody3D in [arch, fridge, toilet]:
		p.freeze = false
		p.sleeping = false
	await ticks(60)


func run() -> void:
	game = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	await ticks(10)
	flow = game.production
	beats = game.beats
	pk = game.hooks.feature("parkour")
	me = game.local_player()
	var S: Dictionary = game.S
	var job := -1
	for i in flow.JOBS.size():
		if str(flow.JOBS[i]["title"]) == "大怪獣・屋上の逃走":
			job = i
	flow.day = 5
	flow.daily = true                               # 自動確認の中だけで付く、無料の役者は使わない
	game.h_accept_job(job)
	await ticks(20)
	var towers: Array = ["biru_a", "biru_b", "biru_c"].map(func(k: String) -> Node: return kind(k))
	check(towers.all(func(p: Node) -> bool: return p != null and p.absent), "会社では、ビルは出ていない")
	me.position = flow.HOME_TRUCK + Vector3(-3, 0.1, 0)
	await ticks(3)
	game.h_depart()
	await ticks(490)
	check(flow.phase == 4 and game.state == S.PREP, "現場で準備中")
	check(towers.all(func(p: Node) -> bool: return not p.absent and p.global_position.distance_to(flow.site_center()) < 24.0), "現場に、ビルが3棟届いている")
	check(towers.all(func(p: Node) -> bool: return p.global_basis.y.y > 0.99 and absf(p.global_position.y) < 0.06), "ビルは、まっすぐ立っている")
	# 並べる
	place(towers[0], ROOF_A)
	place(towers[1], ROOF_B)
	place(towers[2], ROOF_C)
	await build_monster()
	check(arch.global_basis.y.y > 0.98 and game.adhesive.joints.size() >= 2, "怪獣が、自分の足で立っている")
	me.global_position = flow.site_center() + KAIJU + Vector3(1.4, 0.1, 0)      # 顔は、役を付けた人のいる側（カメラB の側）に付く
	await ticks(3)
	game.h_cast(fridge.pid, "monster")
	game.hooks.feature("stand_ins").h_cast_actor("player", int(me.peer_id), 0)
	var cam_a: Node = game.camera_switcher.cameras[0]
	var cam_b: Node = game.camera_switcher.cameras[1]
	place(cam_a, CAM_A)
	place(cam_b, CAM_B)
	for i in 2:
		place(game.spots[i], [Vector3(-6.6, 0, 6.6), Vector3(9.0, 0, 2.2)][i], 0.0)
	await stand(START)
	await ticks(30)
	aim(cam_a, Vector3(-2.2, 2.6, 0), 70.0)
	aim(cam_b, Vector3(1.0, 3.2, 0), 66.0)
	game._aim_spot(game.spots[0], flow.site_center() + START + Vector3(0, 1.2, 0))
	game._aim_spot(game.spots[1], flow.site_center() + Vector3(KAIJU.x + 1.5, 1.2, 0))
	for i in 2:
		game.spots[i].level = 3
	game.host_ev("camera_program", [cam_a.pid])
	place(flow.script_prop, START + Vector3(-0.6, 0, 0.6))
	await ticks(20)
	check((game.players.values() as Array).size() == 1 and beats.missing_cast().is_empty(), "主役に、班の人が入っている（相棒は、いなくてもいい）")

	# ---- 本番 ----
	flow.day = 2                                    # 配達の人（3日目から、ときどき来て主役を追う）に、締めをふさがれない
	game.h_take()
	for i in 400:
		if game.state == S.TAKE:
			break
		await physics_frame
	game.h_beat(1)                                  # 台本の 1 で、最初の場面から回す
	await ticks(3)
	check(game.state == S.TAKE and beats.scene == 0, "本番が始まり、怪獣あらわるの場面が回っている")
	check(await wait_lit(0, 8.0), "怪獣あらわるが撮れる（%s）" % beats._top_reason(0))
	await shot("1")

	# 2：よじ登る。ただ跳んだだけでは、数えない
	game.h_beat(1)
	await ticks(10)
	Input.action_press("jump")
	await ticks(6)
	Input.action_release("jump")
	await ticks(50)
	check(not beats.lit[1], "その場で跳んだだけでは、数えない")
	keys(["move_forward", "run"], true)
	var hung := false
	for i in 200:
		await physics_frame
		if me.global_position.x - flow.site_center().x > ROOF_A.x - 0.9 - 1.0 and not Input.is_action_pressed("jump") and pk.mode == "":
			Input.action_press("jump")
		if pk.mode == "hang" and not hung:
			hung = true
			await shot("2")
		if pk.mode == "climb":
			break
	keys(["move_forward", "run", "jump"], false)
	await ticks(50)
	check(hung and me.global_position.y > 1.6, "屋上へ、よじ登った（高さ %.2f）" % me.global_position.y)
	check(await wait_lit(1, 3.0), "よじ登る場面が撮れる（%s）" % beats._top_reason(1))

	# 3：跳ぶ。まず、すき間に落ちる
	await ticks(5)
	check(beats.scene == 2, "登り切ったら、台本に触らなくても、次の場面へ流れる")
	keys(["move_forward"], true)              # 歩いて、縁から落ちるだけ（向こうの縁には、つかまらない）
	for i in 150:
		await physics_frame
		if me.global_position.x - flow.site_center().x > ROOF_B.x + 0.9 + 0.35:
			break
	keys(["move_forward"], false)
	await ticks(60)
	check(me.global_position.y < 1.0 and not beats.lit[2], "すき間に落ちたら、数えない（%s）" % beats._top_reason(2))
	await stand(ROOF_A + Vector3(-0.5, 1.8, 0.1))
	keys(["move_forward", "run"], true)
	var from := 0.0
	var top := 0.0
	var snapped := false
	for i in 200:
		await physics_frame
		var x: float = me.global_position.x - flow.site_center().x
		if from == 0.0 and x > ROOF_B.x + 0.9 - 0.28:
			from = x
			Input.action_press("jump")
		if from != 0.0:
			top = maxf(top, me.global_position.y)
			if top > 2.45 and not snapped:
				snapped = true
				await shot("3")
			if x > ROOF_C.x - 0.5 and me.is_on_floor():
				break
	keys(["move_forward", "run", "jump"], false)
	await ticks(20)
	check(towers.all(func(t: Node3D) -> bool: return t.global_basis.y.y > 0.99) and [ROOF_A, ROOF_B, ROOF_C].all(func(v: Vector3) -> bool: return towers.any(func(t: Node3D) -> bool: return (t.global_position - flow.site_center() - v).length() < 0.08 and absf(t.global_basis.z.x) < 0.05)), "人が登っても、跳んでも、落ちても、ビルは倒れない・ずれない（%s）" % str(towers.map(func(t: Node3D) -> Vector3: return (t.global_position - flow.site_center()).snapped(Vector3.ONE * 0.01))))
	check(me.global_position.y > 1.6, "となりの屋上に、着いた（x %.2f 高さ %.2f）" % [me.global_position.x - flow.site_center().x, me.global_position.y])
	check(await wait_lit(2, 3.0), "跳ぶ場面が撮れる（%s）" % beats._top_reason(2))

	# 4：滑り抜ける。まず、何も無い所で滑る
	game.host_ev("camera_program", [cam_b.pid])
	await ticks(5)
	await stand(Vector3(-0.2, 0.05, 2.6))
	await slide(1.6)
	check(not beats.lit[3], "何もくぐらなければ、数えない（%s）" % beats._top_reason(3))
	await stand(Vector3(0.4, 0.05, 0.0))
	slide(KAIJU.x - 1.25)
	var pushed := false
	var took := false
	for i in 240:
		await physics_frame
		var x: float = me.global_position.x - flow.site_center().x
		if x > KAIJU.x - 0.1 and not took:
			took = true
			await shot("4")
		if x > KAIJU.x + 0.9 and not pushed:
			pushed = true
			game.h_prop_action(arch.pid)            # 通り抜けたら、F で向こうへ倒す
	check(beats.lit[3], "足の間を滑り抜ける場面が撮れる（%s）" % beats._top_reason(3))
	check(float(me.down) <= 0.0 and me.global_position.x - flow.site_center().x > KAIJU.x + 0.7, "主役は、向こう側へ抜けて、無事")
	check(arch.global_basis.y.y < 0.5, "怪獣が、うしろへ倒れた")

	# 5：勝利（寄り）
	check(beats.scene == 4, "滑り抜けたら、最後の場面へ流れる")
	await stand(Vector3(KAIJU.x + 1.5, 0.05, 0.1))
	me.aim_yaw = -PI * 0.5
	aim(cam_b, Vector3(KAIJU.x + 1.5, 1.0, 0.1), 46.0)
	await ticks(30)
	check(await wait_lit(4, 8.0), "倒れた怪獣の前の勝利が撮れる（%s）" % beats._top_reason(4))
	await shot("5")
	check(not (false in beats.lit), "カード1枚で、5場面ぜんぶ撮れた")
	await ending(cam_b)
	print("ROOF_STUNT_TEST_FAIL" if failed else "ROOF_STUNT_TEST_OK")
	await ticks(2)
	quit(1 if failed else 0)


# つづき：倒した怪獣が起きる → 主役が、転がってかわす（この映画の締め。参加者が演じている時だけ出る）
func ending(cam: Node) -> void:
	var more: Node = game.hooks.feature("scene_more")
	for i in 120:
		if int(more.step) == 1 and not more.resting():
			break
		await physics_frame
	check(int(more.step) == 1, "最後の場面のつづきが、始まった")
	check(game.is_action_prop(arch), "倒れた怪獣を、F で起こせる（%s）" % game.prop_action_hint(arch))
	aim(cam, Vector3(KAIJU.x, 1.5, 0.3), 74.0)
	me.global_position = arch.global_position + Vector3(0.0, 0.1, -1.6)
	await ticks(2)
	game.h_prop_action(arch.pid)
	await ticks(10)
	await stand(Vector3(KAIJU.x + 0.6, 0.05, 1.7))          # 怪獣の横（起きるのを、隠さない）
	for i in 480:
		if (more.got as Array).size() >= 1:
			break
		await physics_frame
	check((more.got as Array).size() == 1, "怪獣が起きるつづきが撮れる（%s 冷蔵庫 %s 傾き %.2f）" % [beats._top_reason(4), fridge.global_position - flow.site_center(), fridge.global_basis.y.y])
	await shot("6")
	for i in 90:
		if int(more.step) == 2 and not more.resting():
			break
		await physics_frame
	check(int(more.step) == 2, "主役を参加者が演じていれば、転がる締めが出る")
	me.aim_yaw = PI * 0.5                           # 起きた怪獣の横を、奥へ走り抜ける（カメラの後ろへは出ない）
	keys(["move_forward", "run"], true)
	await ticks(12)
	Input.action_press("jump")
	await ticks(16)
	Input.action_press("crouch")
	var rolled := false
	for i in 90:
		await physics_frame
		if pk.mode == "roll" and not rolled:
			rolled = true
			await shot("7")
	keys(["move_forward", "run", "jump", "crouch"], false)
	check(rolled, "平らな所で跳んで、しゃがんで着地すると、転がる")
	for i in 120:
		if (more.got as Array).size() >= 2:
			break
		await physics_frame
	check((more.got as Array).size() == 2, "転がってかわす締めが撮れる（%s）" % beats._top_reason(4))


# 走って、x の所で滑り込む
func slide(at_x: float) -> void:
	keys(["move_forward", "run"], true)
	for i in 180:
		await physics_frame
		if me.global_position.x - flow.site_center().x > at_x:
			break
	Input.action_press("crouch")
	await ticks(70)
	keys(["crouch", "move_forward", "run"], false)
	await ticks(20)
