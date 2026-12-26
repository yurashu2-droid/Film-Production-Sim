extends RigidBody3D
# 持てる物の共通部分。
# 物理はホストだけが計算する。他の参加者は固めた状態で、受け取った位置へ寄せるだけ。

const L_WORLD := 1
const L_PROP := 2
const L_THIN := 4    # 手すりなど、当たるが撮影では透けて見える物
const L_CHAR := 8
const L_MARK := 16
# 持った物にぶら下がった物に引っぱられても動きを乱されないよう、その重さの何倍までの引っぱりを手が受け止めるか
const HANG_GRIP := 3.0
const HANG_DAMP := 1.1       # 手に持って垂れている物の、揺れの収まりやすさ（大きいほど早く止まる。小さいほど、ぶらんぶらん揺れる）
const HANG_FOLLOW := 0.85      # 手が加えた動きを、点で留めてぶら下がっている物へ渡す割合（1＝手とぴったり同じ動き・揺れない。小さいほど、遅れて付いてきて大きく揺れる）
const GROUP_GAIN := 60.0       # 固く留まった仲間を、手の動きに合わせる速さ（毎秒。60＝1コマで合わせる。1つだけ持った時と同じ）
const HANG_HEFT := 3.0         # 持っている物を、計算の上では、ぶら下がっている重さのこの倍だけ重くする（軽い物に重い物が連なると、留めた点が離れ、手の物が振り回されるため）
const LET_GO_SPEED := 5.0      # 重さを元に戻しているあいだ（手を離して0.3秒ほど）の、速さ（m/秒）と回る速さ（rad/秒）の上限
const LET_GO_SPIN := 10.0
const HEFT_FADE := 0.85        # 計算の上の重さを元に戻す時、1コマにこの割合までしか軽くしない
const HANG_REACH := 0.6        # ぶら下がっている物の先までの長さを、この割合だけ「持っている物の長さ」に数える（長く連なるほど、振り向きを少しゆっくりにする）
const HANG_SHAKE := 25.0     # 手の動きで揺れる強さの上限（手の加速度。m/秒²）

var game: Node
var pid := 0
var kind := ""
var label := ""
var tags: Array = []
var one_sided := false       # 塗った面（+Z）だけが「城」に見える
var fixed := false
var holder := 0              # 持っている参加者のID（0=誰も持っていない）
var hold_min := 1.2
var carry_yaw := 0.0          # 持ったときの向きの補正
var rolls := false           # 持ち上げずに床を転がして運ぶ（台車）
var rider_of := 0            # 載っている台車のID（0=載っていない）
var ride_local := Transform3D.IDENTITY
var deck_top := -1.0         # 物を載せられる荷台の高さ（-1=荷台なし）
var deck_half := Vector2.ZERO
var deck_c := Vector2.ZERO   # 荷台の中心（ローカルのx,z）
var immovable := false       # 軽トラなど、動かせない物
var absent := false          # 今回の依頼では借りていない物（現場に無い）
var stored_in := 0           # しまってある先。0＝外に出ている / 正＝箱（その箱の物のID）/ 負＝人の体（−参加者のID）
var grab_time := 0.0
var hold_reference_valid := false
var hold_transform := Transform3D.IDENTITY
var hold_view_transform := Transform3D.IDENTITY
var hold_grip_local := Vector3.ZERO
var hold_player_position := Vector3.ZERO
var hold_forward := Vector3.FORWARD
var hold_lifted := false
# 手持ち：小物を G で手に持った（視点から見て右下・少し前に、立てたまま。main.gd の hold_target）。
# 右ドラッグ・Q/E・ホイール・N・R・L で動かした途端に、いつもの持ち方（つかんだ時の位置関係のまま）へ戻る
var hand_held := false
const SMALL_SIZE := 0.35     # いちばん長い辺がこれ以下で、
const SMALL_MASS := 2.5      # 重さがこれ以下なら小物（G で手持ちになる。箱馬・段ボール箱などは入らない）
var _held_roll_friction := -1.0
var _held_slide_friction := -1.0     # 手で持っている間、滑りやすくしている物の、もとの摩擦（-1＝もとのまま）
var _hold_com_local := Vector3.ZERO
var _hold_inverse_inertia := Basis.IDENTITY
var _hold_gravity := Vector3(0, -9.8, 0)
var _hold_set_valid := false          # 前のコマで手が決めた速さを覚えているか（1つだけ持って動かしている間）
var _hold_set_velocity := Vector3.ZERO
var _hold_set_spin := Vector3.ZERO
var _riders: Array = []              # 持っている間、上に載っている物（いっしょに運ぶ）
var _hung: Array = []                 # 持っている間、点で留まってぶら下がっている物（_support_hanging が毎コマ入れ直す）
var _heft := 0.0                      # 運んでいる間だけの、計算の上の重さ（kg。0＝mass のまま。_set_heft）
var _heft_tick := 0
var _glue_heft := 0.0                 # 接着の相手に合わせた、計算の上の重さの下限（adhesive.gd の _even_out が入れる）
var _hang_reach := 0.0                # ぶら下がっている物の、いちばん先までの長さ
var _fellows: Array[Node] = []        # いっしょに動かしている、固く留まった仲間（自分は除く）
var _hold_brace := 0.0                # ぶら下がりを支えるために上げてある回りにくさ（0＝元のまま）
var _layers: Array = []
var _restore_pending := false
var _restore_transform := Transform3D.IDENTITY
var _launch: Array = []      # 置き直しの直後に与える速度 [並進, 回転]（撃ち出すとき）
var _teleport_ticks := 0
var center := Vector3.ZERO   # 見た目の中心（ローカル）
var half := Vector3.ONE * 0.2
var visual: Node3D
var playback := false        # 見返し中は記録どおりに動かす

var _net: Array = []
var _raise_seen := false        # 直前に見た、持っている人の「持ち上げている」の値（変わったときだけ切り替える）
var _hang_yaw := 0.0            # 直前のコマの、持っている人の視点の左右の向き（垂れている物を、視点と一緒に回すため）
var _hang_yaw_valid := false
var _hang_grip_at := Vector3.ZERO      # 前のコマの、手の場所（垂れている物を、手の動きで揺らすため）
var _hang_grip_speed := Vector3.ZERO
var _hang_grip_valid := false


func _ready() -> void:
	collision_layer = L_PROP
	collision_mask = L_WORLD | L_PROP | L_CHAR
	continuous_cd = true
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.9
	can_sleep = true
	_apply_freeze()


func is_host() -> bool:
	return multiplayer.is_server()


func center_global() -> Vector3:
	return global_transform * center


# 荷台から落ちたかを見る点。ふだんは center と同じ。
# 見た目の中心と当たり判定の中心がずれている物（爆炎の書割など）は、当たり判定の箱の中心を返す
func ride_point() -> Vector3:
	return center_global()


func _apply_freeze() -> void:
	if not is_host() or playback:
		freeze_mode = RigidBody3D.FREEZE_MODE_STATIC if _teleport_ticks > 0 else RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
	else:
		freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		freeze = fixed or absent
	if freeze:
		_restore_pending = false


func set_fixed(v: bool) -> void:
	fixed = v
	_apply_freeze()


func set_absent(v: bool) -> void:
	if v == absent:
		return
	absent = v
	visible = not v
	if v:
		_layers = [collision_layer, collision_mask]
		collision_layer = 0
		collision_mask = 0
	elif not _layers.is_empty():
		collision_layer = _layers[0]
		collision_mask = _layers[1]
	_apply_freeze()


# しまう・出す（全員の画面で呼ぶ）。keeper：0＝外に出す / 正＝箱の物のID / 負＝−参加者のID。
# しまってある間は、現場に無い物と同じ扱い（見えない・当たらない・判定に数えない）。
# ホストは、現場に無い物と同じ待機場所（y=−60）へ停める。出すときの置き場所は、呼ぶ側が決める
func set_stored(keeper: int) -> void:
	stored_in = keeper
	set_absent(keeper != 0)
	if keeper != 0 and is_host():
		rider_of = 0
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO
		global_position = Vector3(float(pid) * 3.0, -60.0, 0.0)


func set_playback(v: bool) -> void:
	playback = v
	_apply_freeze()
	if not v:
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO


# 小物か（G で手持ちになる物）。転がして運ぶ物は除く
func small_item() -> bool:
	return not rolls and mass <= SMALL_MASS and maxf(half.x, maxf(half.y, half.z)) * 2.0 <= SMALL_SIZE


func set_holder(id: int, local_grip: Variant = null) -> void:
	hand_held = false
	if id == 0 and holder != 0 and is_host():
		# 手を離すと勢いが弱まる。つながっている物も、同じだけ弱める（片方だけ止めると、接着の点で引っぱり合って跳ねる）
		for body: Variant in _hung + _fellows:
			if is_instance_valid(body) and not body.freeze and body.holder == 0:
				body.linear_velocity -= linear_velocity * 0.75
	_hung = []
	_fellows = []
	if id != 0 and (holder != id or not hold_reference_valid):
		# つかむだけでは置き方を変えない。運搬の補助は別の明示操作。
		hold_transform = global_transform
		hold_grip_local = local_grip if local_grip is Vector3 else center
		hold_reference_valid = true
		hold_lifted = false
		_raise_seen = false
		var crew: Variant = game.get("players") if game != null else null
		var player: Node3D = crew.get(id) if crew is Dictionary else null
		if player != null:
			hold_player_position = player.global_position
			hold_forward = player.aim_forward()
			hold_view_transform = game.hold_view_anchor(player) if game.has_method("hold_view_anchor") else Transform3D(Basis.IDENTITY, player.global_position)
	holder = id
	_riders = []
	if id != 0:
		# 上に載っている物を知るため、ふれている物を数える（_carry_riders）
		contact_monitor = true
		max_contacts_reported = maxi(max_contacts_reported, 16)
	if id != 0 and rolls and physics_material_override != null and _held_roll_friction < 0.0:
		# 箱型の接触形状にも、手で運搬中のキャスターの転がり抵抗を与える。
		# 重量と保持の加速度は維持する。解放後は元の接触抵抗へ戻す。
		_held_roll_friction = physics_material_override.friction
		physics_material_override.friction = minf(_held_roll_friction, 0.08)
	elif id == 0 and _held_roll_friction >= 0.0:
		if physics_material_override != null:
			physics_material_override.friction = _held_roll_friction
		_held_roll_friction = -1.0
	if id == 0:
		_slide_while_held(false)
	gravity_scale = 0.0 if id != 0 and not rolls else 1.0
	_hold_set_valid = false
	_hang_reach = 0.0
	if id == 0:
		_brace_for_hanging(0.0)
		hold_reference_valid = false
		hold_lifted = false
		linear_velocity *= 0.25
		angular_velocity *= 0.1
	sleeping = false


func _physics_process(delta: float) -> void:
	if _teleport_ticks > 0:
		_teleport_ticks -= 1
		if _teleport_ticks == 0:
			_apply_freeze()
	if playback:
		return
	if not is_host():
		_follow_net(delta)
		return
	if rider_of != 0:
		# 積載は位置の記録だけ。重力・摩擦・衝突が荷物を支える。
		var d: Node3D = game.props.get(rider_of)
		if d == null or d.absent:
			rider_of = 0
		else:
			ride_local = d.global_transform.affine_inverse() * global_transform
			var c: Vector3 = d.to_local(ride_point())
			if absf(c.x-d.deck_c.x)>d.deck_half.x+0.25 or absf(c.z-d.deck_c.y)>d.deck_half.y+0.25 or c.y < d.deck_top-0.2:
				rider_of = 0
	# だれの荷物でもなくなったら（手を離した・接着をはがした）、重さを元に戻す
	if _heft != _glue_heft and Engine.get_physics_frames() - _heft_tick > 2:
		_set_heft(0.0, false)
		# 手を離した直後、つながった物どうしの張りがほどける勢いで、はじけ飛ばないように
		if not freeze:
			linear_velocity = linear_velocity.limit_length(LET_GO_SPEED)
			angular_velocity = angular_velocity.limit_length(LET_GO_SPIN)
	if holder != 0 and not fixed:
		_drive_hold(delta)
	_host_tick(delta)


# 描画完了時の置き直しは、次の物理同期で古い位置に上書きされる。
# 物理状態にも移動先を渡し、荷台の移動速度を引き継がずに再開する。
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	_hold_com_local = state.center_of_mass_local
	_hold_inverse_inertia = state.inverse_inertia_tensor
	_hold_gravity = state.total_gravity
	if holder != 0 and is_host():
		_riders = _find_riders(state)
	if not _restore_pending:
		return
	state.transform = _restore_transform
	state.linear_velocity = Vector3.ZERO if _launch.is_empty() else _launch[0]
	state.angular_velocity = Vector3.ZERO if _launch.is_empty() else _launch[1]
	_launch = []
	_restore_pending = false


func _host_tick(_delta: float) -> void:
	pass


func _drive_hold(delta: float) -> void:
	var tgt: Variant = game.hold_target(holder, self)
	if tgt == null:
		game.host_release(self)
		return
	# 転がして運ぶ物：持っている人が N を押すと、床に張り付くのをやめる（ほかの物と同じに動かせる）。もう一度 N で床を転がす
	if rolls:
		var raiser: Node = game.players.get(holder)
		var raise: bool = raiser != null and raiser.hold_raise
		if raise != _raise_seen:
			_raise_seen = raise
			hold_lifted = raise
			gravity_scale = 0.0 if raise else 1.0
			if raise:
				# 床に張り付くのをやめるだけ。その場から動かさない（今の場所と向きを、持ち方の基準にする）。
				# そのあと視点を上げ下げすれば、ほかの物と同じように上下に動かせる
				hold_transform = global_transform
				hold_view_transform = game.hold_view_anchor(raiser)
	var want: Vector3 = tgt[0]
	var want_yaw: float = tgt[1]
	var want_basis: Basis = tgt[4] if tgt.size() > 4 else Basis.from_euler(Vector3(float(tgt[3]), want_yaw, 0.0))
	var steady := _hold_set_valid
	_hold_set_valid = false
	var group := _hold_connected_bodies()
	_fellows = group.slice(1)
	if group.size() > 1:
		_brace_for_hanging(0.0)
		_drive_hold_group(tgt, want_basis, group, steady, delta)
		return
	# 人が乗っている物は「重くて持ち上がらない」。床の上をゆっくり引きずれるだけにする
	# （乗っている人を、足場ごと放り投げないため）
	var loaded: bool = game.has_method("crew_on") and game.crew_on(self)
	if loaded:
		_brace_for_hanging(0.0)
		gravity_scale = 1.0
		var drag := Vector3.ZERO
		if tgt.size() > 5:
			drag = (tgt[5] - global_transform * hold_grip_local) * 4.0
		drag.y = 0.0
		drag = drag.limit_length(0.6)
		linear_velocity = Vector3(move_toward(linear_velocity.x, drag.x, 6.0 * delta), linear_velocity.y, move_toward(linear_velocity.z, drag.z, 6.0 * delta))
		angular_velocity = angular_velocity.move_toward(Vector3.ZERO, 20.0 * delta)
		return
	if gravity_scale != 0.0 and not rolls:
		gravity_scale = 0.0
	# 点で留めてぶら下がっている物があれば、その重さを支え、振り回されないよう回りにくくする
	var hanging := Vector2.ZERO
	if not rolls or hold_lifted:
		hanging = _support_hanging(group)
	_brace_for_hanging(hanging.y)
	_slide_while_held(not rolls and _riders.is_empty())
	var from_velocity := linear_velocity
	if steady and hanging.x > 0.0:
		# ぶら下がった物に引かれて変わった速さは、その重さの HANG_GRIP 倍で説明できる大きさまで、
		# 手が受け止めたものとして取り除く。衝突や爆発で受けた、それより大きな勢いは残る
		from_velocity -= (linear_velocity - _hold_set_velocity).limit_length(HANG_GRIP * maxf(9.8, hanging.x / solver_mass()) * delta)
	var origin_goal: Vector3 = want - want_basis * center
	# 古い4要素の機材用目標にも対応するが、通常保持に足元への自動持ち上げはない。
	var max_speed := clampf(16.0 / (1.0 + mass * 0.07), 2.2, 11.0)
	var dq := (Quaternion(want_basis) * Quaternion(global_basis.orthonormalized()).inverse()).normalized()
	if dq.w < 0.0:
		dq = -dq
	var ang := dq.get_angle()
	var axis := dq.get_axis() if ang > 0.001 else Vector3.UP
	var lever := maxf(_hold_surface_lever(axis), _hang_reach * HANG_REACH)
	var max_spin := minf(7.0 / (1.0 + mass * 0.004), 6.0 / maxf(lever, 0.25))
	var angular_accel := minf(60.0 / (1.0 + mass * 0.008), 60.0 / maxf(lever, 0.25))
	var spin := axis * minf(ang * 9.0, minf(max_spin, sqrt(2.0 * angular_accel * ang))) if ang > 0.001 else Vector3.ZERO
	var from_spin := angular_velocity
	if steady and hanging.x > 0.0:
		# 回る勢いも同じ：ぶら下がった物にひねられた分は、手が受け止める
		from_spin -= (angular_velocity - _hold_set_spin).limit_length(HANG_GRIP * 9.8 / maxf(lever, 0.25) * delta)
	var next_spin := from_spin.move_toward(spin, angular_accel * delta)
	# 回していない間は、向きを保たない：掴んだ点を支点に、重さで垂れる・揺れる（振り子）。
	# 真ん中を掴めば垂れず、端を掴むほど大きく垂れる。倒れないようにしてある物・転がす物は、今までどおり
	var holder_node: Node = game.players.get(holder)
	# 垂れるかどうかは、持っている人が決める（N で力を抜く。player.gd の hold_limp）。重さでは変えない
	var droop := 1.0
	var hanging_now := false
	if droop > 0.0 and holder_node != null and not holder_node.hold_turning and tgt.size() > 5 and hold_reference_valid and not rolls and not axis_lock_angular_x:
		var arm: Vector3 = global_basis * (_hold_com_local - hold_grip_local)
		# 手（掴んだ点）が動くと、その勢いで物が揺れる（振り子の支点を揺らすのと同じ）。
		# 物の向きを視点に合わせて回すことはしない（それをすると、くるくる回る）
		var grip_at: Vector3 = tgt[5]
		var shake := Vector3.ZERO
		if _hang_grip_valid:
			var grip_speed: Vector3 = (grip_at - _hang_grip_at) / maxf(delta, 0.001)
			shake = ((grip_speed - _hang_grip_speed) / maxf(delta, 0.001)).limit_length(HANG_SHAKE)
			_hang_grip_speed = grip_speed
		_hang_grip_at = grip_at
		_hang_grip_valid = true
		var pull: Vector3 = arm.cross(Vector3.DOWN * 9.8 - shake) / (arm.length_squared() + half.length_squared() / 3.0 + 0.0004)
		var swing: Vector3 = (angular_velocity + pull * delta) * maxf(0.0, 1.0 - HANG_DAMP * delta)
		hanging_now = true
		if droop >= 1.0:
			next_spin = swing
			game.hold_rebase(holder_node, self)
		else:
			# 中くらいの重さ：向きを保つ力と、垂れる力のあいだ
			next_spin = next_spin.lerp(swing, droop)
	if not hanging_now:
		_hang_grip_valid = false
		_hang_grip_speed = Vector3.ZERO
	_hang_yaw_valid = holder_node != null
	if holder_node != null:
		_hang_yaw = holder_node.aim_yaw
	var v := (origin_goal - global_position) * 10.0
	var grip_radius := Vector3.ZERO
	if tgt.size() > 5:
		var grip_now: Vector3 = global_transform * hold_grip_local
		grip_radius = global_basis * (hold_grip_local - _hold_com_local)
		v = (tgt[5] - grip_now) * 10.0
	if rolls and not hold_lifted:
		v.y = 0.0
	if v.length() > max_speed:
		v = v.normalized() * max_speed
	# 回転する物の中心の移動も補償し、選んだ表面点を回転の支点にする。
	v -= next_spin.cross(grip_radius)
	if rolls and not hold_lifted:
		v.y = linear_velocity.y
	# 制限するのは手が加える速度変化だけ。衝突・爆発の速度を切り詰めない。
	var acceleration := clampf(48.0 / (1.0 + mass * 0.012), 22.0, 46.0)
	acceleration = minf(96.0, acceleration + (angular_accel + spin.length_squared()) * grip_radius.length())
	# 上に載った物へ渡すのは、前のコマに手が決めた速さからの変化（減衰や摩擦で落ちた分を補う分は渡さない）
	var was_v := _hold_set_velocity if steady else linear_velocity
	var was_w := _hold_set_spin if steady else angular_velocity
	# ぶら下がった物へ渡すのは、手が加えた分だけ（相手に突かれて変わった分を渡すと、押し返し合って勢いが足され続ける）
	var hand_w := next_spin - (angular_velocity if hanging_now else from_spin)
	linear_velocity = from_velocity.move_toward(v, acceleration * delta)
	angular_velocity = next_spin
	_hold_set_velocity = linear_velocity
	_hold_set_spin = angular_velocity
	_hold_set_valid = true
	_carry_riders(was_v, was_w, group)
	_carry_hanging(linear_velocity - from_velocity, hand_w, angular_velocity, delta)


# 手で持っている間は、床や壁に当たっても滑る（2026-12-24）。床に立てた板を持って右ドラッグで回すと、床との摩擦で
# ほとんど回らなかった（1秒で半回転ぶんの操作をして、15度）。上に物を載せて運んでいる間は、載せた物が滑り落ちないよう、もとのまま
const HELD_SLIDE := 0.05


func _slide_while_held(on: bool) -> void:
	if on == (_held_slide_friction >= 0.0) or physics_material_override == null:
		return
	if on:
		_held_slide_friction = physics_material_override.friction
		physics_material_override.friction = minf(_held_slide_friction, HELD_SLIDE)
	else:
		physics_material_override.friction = _held_slide_friction
		_held_slide_friction = -1.0


# 持っている物の上に載っている物（さらにその上に載っている物も、3段まで）。
# 手で持っている物・固定した物・接着で一体になった仲間は除く
func _find_riders(state: PhysicsDirectBodyState3D) -> Array:
	var found: Array = []
	for i in state.get_contact_count():
		# ふれた所より上に中心があり、ふれた面がほぼ水平な物（台車の荷台のように、下の物の中心より低くてもよい）
		var other: Object = state.get_contact_collider_object(i)
		var touch_y: float = state.get_contact_local_position(i).y      # 世界の座標
		if _can_ride(other, touch_y) and absf(state.get_contact_local_normal(i).y) > 0.6 and not found.has(other):
			found.append(other)
	var level := 0
	var from := 0
	while level < 2 and from < found.size():
		var upto := found.size()
		for j in range(from, upto):
			var below: RigidBody3D = found[j]
			below.contact_monitor = true
			below.max_contacts_reported = maxi(below.max_contacts_reported, 8)
			for other: Node in below.get_colliding_bodies():
				if _can_ride(other, below.center_global().y) and not found.has(other):
					found.append(other)
		from = upto
		level += 1
	return found


func _can_ride(other: Object, below_y: float) -> bool:
	if not (other is RigidBody3D) or other == self or not ("holder" in other):
		return false
	var body: RigidBody3D = other
	if body.freeze or body.holder != 0 or body.fixed or body.immovable or body.absent:
		return false
	return body.center_global().y > below_y + 0.03


# 上に載っている物を、いっしょに運ぶ（トレーの上の物のように）。手が下の物に加えた速さの変化を、そのまま上の物にも渡す。
# 摩擦だけに任せると、動き出し・止まりの勢いに負けて滑り落ちる（台車は、持っている間は転がりやすく摩擦を下げてあるので、特に）。
# 衝突や重力で起きる動きには手を出さない（渡すのは、手が加えた分だけ）。下の物が大きく傾いたら、載っている物は滑り落ちてよい
func _carry_riders(was_v: Vector3, was_w: Vector3, group: Array[Node]) -> void:
	if _riders.is_empty():
		return
	if global_basis.orthonormalized().y.dot(Vector3.UP) < cos(deg_to_rad(35.0)):
		return
	var com: Vector3 = global_transform * _hold_com_local
	var turn := angular_velocity - was_w
	for rider: Variant in _riders:
		if not is_instance_valid(rider) or group.has(rider) or _hung.has(rider):
			continue          # 点で留めてある物には、_carry_hanging が渡す（両方で渡すと2倍になる）
		var body: RigidBody3D = rider
		if body.freeze or body.holder != 0:
			continue
		var r: Vector3 = body.global_transform * body._hold_com_local - com
		var push: Vector3 = (linear_velocity + angular_velocity.cross(r)) - (was_v + was_w.cross(r))
		body.linear_velocity += push.limit_length(4.0)
		body.angular_velocity += Vector3(0.0, turn.y, 0.0).limit_length(6.0)
		body.sleeping = false


# 点で留めてぶら下がっている物にも、手が加えた動きの変化（並進 dv・回転 dw。turn は今の回る速さ）を渡す。
# 渡さないと、動き出し・止まり・振り向きのたびに、相手の重さを点だけで引っぱることになり、手に持った物まで遅れて付いてくる。
# 渡すのは手が加えた分だけなので、重力で垂れる動きも、ぶつかって止まる動きも、そのまま残る
func _carry_hanging(dv: Vector3, dw: Vector3, turn: Vector3, delta: float) -> void:
	if _hung.is_empty():
		return
	var com: Vector3 = global_transform * _hold_com_local
	for body: RigidBody3D in _hung:
		if body.freeze or body.holder != 0:
			continue
		var r: Vector3 = body.global_transform * body._hold_com_local - com
		var push: Vector3 = dv + dw.cross(r) + turn.cross(turn.cross(r)) * delta
		body.linear_velocity += push.limit_length(4.0) * HANG_FOLLOW
		body.angular_velocity += dw.limit_length(6.0) * HANG_FOLLOW
		body.sleeping = false


func _hold_surface_lever(axis: Vector3) -> float:
	var longest := 0.25
	for x in [-1.0, 1.0]:
		for y in [-1.0, 1.0]:
			for z in [-1.0, 1.0]:
				var corner := center + half * Vector3(x, y, z) - _hold_com_local
				longest = maxf(longest, axis.cross(global_basis * corner).length())
	return longest


# 手でいっしょに動かす仲間：自分と、接着で固く留まっている物（一直線でない3点以上で留めた相手）。
# 点で留めただけの相手は入れない。その相手は重力を受けたまま、留めた点からぶら下がってついてくる
func _hold_connected_bodies() -> Array[Node]:
	var result: Array[Node] = [self]
	var glue: Variant = game.get("adhesive") if game != null else null
	if glue == null or not glue.has_method("rigid_ids"):
		return result
	for id: int in glue.rigid_ids(pid):
		if id == pid:
			continue
		var member: Node = game.props.get(id)
		if member != null and not member.absent:
			result.append(member)
	return result


# 計算の上の重さ。ふだんは mass と同じ
func solver_mass() -> float:
	return _heft if _heft > 0.0 else mass


# 運んでいる間だけ、物理の計算で使う重さを変える（mass そのものは変えない。毎コマ言い続けないと、すぐ元に戻る）。
# 軽い物の先に重い物が連なると、点で留める計算が追いつかない。手に近い物ほど重くしておくと、離れず、震えない
func _set_heft(want: float, carried := true) -> void:
	if carried:
		_heft_tick = Engine.get_physics_frames()
	# 軽くする時は少しずつ。一気に戻すと、重かった時に点を支えていた力が残っていて、軽くなった物が蹴とばされる
	want = maxf(maxf(want, _glue_heft), _heft * HEFT_FADE)
	if want <= mass:
		want = 0.0
	if want != _glue_heft and want != 0.0 and absf(want - _heft) <= 0.02 * maxf(want, _heft):
		return
	if want == _heft:
		return
	_heft = want
	PhysicsServer3D.body_set_param(get_rid(), PhysicsServer3D.BODY_PARAM_MASS, solver_mass())


# ぶら下がった物に振り回されないよう、持っている間だけ、この物を回りにくくする。
# need＝ぶら下がった重さが留めた点に付いたとみた回りにくさ。0 で元に戻す。
# 回す速さは手が直接決めているので、手の操作への反応は変わらない
func _brace_for_hanging(need: float) -> void:
	var want := 0.0
	if need > 0.0:
		want = need + mass * half.length_squared() / 3.0
	if absf(want - _hold_brace) <= 0.02 * maxf(want, _hold_brace):
		return
	_hold_brace = want
	inertia = Vector3.ONE * want      # 0 にすると、形から決まる元の値に戻る


# 手で動かしている物（group）に、点で留まってぶら下がっている物の重さを、留めた点で支える。
# ぶら下がった物そのものには触らないので、重力を受けて、留めた点のまわりに垂れる・揺れる。
# 返すのは、この物にかかる (支えた重さの合計 N, ぶら下がった物の重さが留めた点に付いたとみた回りにくさ kg·m²)
func _support_hanging(group: Array[Node]) -> Vector2:
	var burden := Vector2.ZERO
	_hung = []
	_hang_reach = 0.0
	var com: Vector3 = global_transform * _hold_com_local
	var glue: Variant = game.get("adhesive") if game != null else null
	if glue == null or not glue.has_method("hanging_groups"):
		return burden
	var ids: Array[int] = []
	for member: Node in group:
		ids.append(member.pid)
	var all_heft := 0.0
	for hang: Dictionary in glue.hanging_groups(ids):
		var weight := Vector3.ZERO
		var heft := 0.0       # 重力を受けてぶら下がっている重さ（kg）。ほかの人が持っている物は数えない
		var reach := 0.0      # ぶら下がった物の大きさ
		for id: int in hang.bodies:
			var body: Node = game.props.get(id)
			if body != null:
				_hung.append(body)
				if body.holder == 0:
					body._set_heft(hang.load[id])
				all_heft += body.solver_mass()
				_hang_reach = maxf(_hang_reach, com.distance_to(body.center_global()) + (body.half as Vector3).length() * 0.5)
			if body != null and (body._hold_gravity as Vector3).length_squared() > 0.01:
				weight += body._hold_gravity * body.solver_mass()
				heft += body.solver_mass()
				reach = maxf(reach, (body.half as Vector3).length())
		var share: Vector3 = -weight / float((hang.points as Array).size())
		for point: Array in hang.points:
			var member: RigidBody3D = game.props.get(point[0])
			if member == null or member.freeze:
				continue
			var arm: Vector3 = member.global_basis * (point[1] as Vector3)
			member.apply_force(share, arm)
			member.sleeping = false
			if member == self:
				# 腕の長さ：留めた点までの距離に、ぶら下がった物の大きさを足す（寄りかかって押してくる分）
				var lever: float = (arm - global_basis * _hold_com_local).length() + reach
				burden.x += share.length()
				burden.y += heft / float((hang.points as Array).size()) * lever * lever
	# 2つだけなら、重くしなくても計算は追いつく（重くすると、ぶら下がる物が留めた縁に引っかかりやすい）
	if not _hung.is_empty() and _hung.size() + group.size() >= 3:
		for member: Node in group:
			member._set_heft(member.mass + all_heft * HANG_HEFT)
	return burden


func _drive_hold_group(tgt: Array, basis: Basis, group: Array[Node], steady: bool, delta: float) -> void:
	var total_mass := 0.0
	var centre_of_group := Vector3.ZERO
	for member: Node in group:
		if member.fixed or member.immovable:
			# 固定車体等につながった物を、保持で無理に剥がさない。
			return
		var member_com: Vector3 = member.global_transform * member._hold_com_local
		total_mass += member.mass
		centre_of_group += member_com * member.mass
	centre_of_group /= maxf(total_mass, 0.1)
	var hanging := false
	if not rolls or hold_lifted:
		_support_hanging(group)
		hanging = not _hung.is_empty()
	var difference := (Quaternion(basis) * Quaternion(global_basis.orthonormalized()).inverse()).normalized()
	if difference.w < 0.0:
		difference = -difference
	var angle := difference.get_angle()
	var axis := difference.get_axis() if angle > 0.001 else Vector3.UP
	var lever := 0.25
	for member: Node in group:
		for x in [-1.0, 1.0]:
			for y in [-1.0, 1.0]:
				for z in [-1.0, 1.0]:
					var corner: Vector3 = member.to_global(member.center + member.half * Vector3(x, y, z))
					lever = maxf(lever, axis.cross(corner - centre_of_group).length())
	lever = maxf(lever, _hang_reach * HANG_REACH)
	var angular_accel := minf(60.0 / (1.0 + total_mass * 0.008), 60.0 / lever)
	var max_spin := minf(7.0 / (1.0 + total_mass * 0.004), 6.0 / lever)
	var spin := axis * minf(angle * 9.0, minf(max_spin, sqrt(2.0 * angular_accel * angle))) if angle > 0.001 else Vector3.ZERO
	var grip_now: Vector3 = global_transform * hold_grip_local
	var point: Vector3 = tgt[5] if tgt.size() > 5 else tgt[0]
	var velocity: Vector3 = (point - grip_now) * 10.0
	if rolls and not hold_lifted:
		velocity.y = 0.0
	velocity = velocity.limit_length(clampf(16.0 / (1.0 + mass * 0.07), 2.2, 11.0))
	var acceleration := clampf(48.0 / (1.0 + total_mass * 0.012), 22.0, 46.0)
	# 手が決める動き（つかんだ点の速さと、全体の回る速さ）を、今の動きから少しずつ目標へ寄せる。
	# ぶら下がった物に引かれて変わった分は、手が受け止めたものとして取り除く（1つだけ持った時と同じ）
	var com: Vector3 = global_transform * _hold_com_local
	var from_v := linear_velocity
	var from_w := angular_velocity
	if steady and hanging:
		from_v -= (linear_velocity - _hold_set_velocity).limit_length(HANG_GRIP * 9.8 * delta)
		from_w -= (angular_velocity - _hold_set_spin).limit_length(HANG_GRIP * 9.8 / lever * delta)
	var turn: Vector3 = from_w.move_toward(spin, angular_accel * delta)
	var from_pull: Vector3 = from_v + from_w.cross(grip_now - com)
	var pull: Vector3 = from_pull.move_toward(velocity, acceleration * delta)
	var set_v: Vector3 = pull + turn.cross(com - grip_now)
	if steady:
		# 渡すのは、手が加えた動きの変化だけ。ぶれを打ち消す力や、ぶら下がった物に突かれて変わった分まで渡すと、
		# 突いた側がまた押し返され、勢いが足され続けて振り回される
		_carry_hanging(pull - from_pull + (turn - from_w).cross(com - grip_now), turn - from_w, turn, delta)
	_hold_set_velocity = set_v
	_hold_set_spin = turn
	_hold_set_valid = true
	# 一部品だけへ速度を押し付けず、同じ剛体運動の速度場を、固く留まった仲間へ配る。
	# 軽い部品をつかんでも、重い接着先の重力や慣性に操作が負けない。
	for member: Node in group:
		if member.freeze:
			continue
		var member_com: Vector3 = member.global_transform * member._hold_com_local
		var wanted_velocity := pull + turn.cross(member_com - grip_now)
		var change: Vector3 = (wanted_velocity - member.linear_velocity) * GROUP_GAIN
		change = change.limit_length(minf(96.0, acceleration + angular_accel * (member_com - grip_now).length()))
		if rolls and not hold_lifted:
			change.y = 0.0
		elif member.gravity_scale != 0.0:
			change -= member._hold_gravity
		member.apply_central_force(change * member.solver_mass())
		var twist: Vector3 = ((turn - member.angular_velocity) * GROUP_GAIN).limit_length(angular_accel)
		if twist.length_squared() > 0.000001:
			var direction := twist.normalized()
			var inverse: float = direction.dot(member._hold_inverse_inertia * direction)
			if inverse > 0.000001:
				member.apply_torque(twist / inverse)
		member.sleeping = false


# ---- 同期と記録 ----

func get_state() -> Array:
	return [global_position, Quaternion(global_basis.orthonormalized()), fixed]


func apply_state(s: Array, immediate: bool = false) -> void:
	if immediate:
		global_transform = Transform3D(Basis(s[1] as Quaternion), s[0] as Vector3)
		fixed = s[2]
		_apply_extra(s)
	else:
		_net = s


func _apply_extra(_s: Array) -> void:
	pass


func _follow_net(delta: float) -> void:
	if _net.is_empty():
		return
	# 現場へのワープは補間せず、移動する足場の速度として扱わせない。
	var distant := global_position.distance_to(_net[0] as Vector3) > 8.0
	if distant:
		_begin_teleport()
	var w := 1.0 if distant else clampf(delta * 14.0, 0.0, 1.0)
	var p: Vector3 = global_position.lerp(_net[0] as Vector3, w)
	var q: Quaternion = Quaternion(global_basis.orthonormalized()).slerp(_net[1] as Quaternion, w)
	global_transform = Transform3D(Basis(q), p)
	fixed = _net[2]
	_apply_extra(_net)
	if distant:
		reset_physics_interpolation()


func _begin_teleport() -> void:
	# KINEMATIC の瞬間移動は経路上の物を押し、足場速度も発生する。
	# 二度の物理同期だけ STATIC にしてから、通常の台車追従へ戻す。
	_teleport_ticks = 2
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC


# ホスト側で、その場所へ置き直してから速度を与える（怪獣の技を撃ち出す）
func launch(at: Vector3, velocity: Vector3, spin: Vector3) -> void:
	restore([at, global_transform.basis.get_rotation_quaternion(), false])
	_launch = [velocity, spin]
	sleeping = false


# ホスト側で、置き直し用に元の状態へ戻す
func restore(s: Array) -> void:
	if global_position.distance_to(s[0] as Vector3) > 8.0:
		_begin_teleport()
	rider_of = 0
	set_holder(0)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = Transform3D(Basis(s[1] as Quaternion), s[0] as Vector3)
	set_fixed(s[2])
	_apply_extra(s)
	_restore_transform = global_transform
	_restore_pending = not freeze
	reset_physics_interpolation()
