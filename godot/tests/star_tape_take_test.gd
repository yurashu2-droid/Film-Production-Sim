extends "res://tests/parody_base.gd"
# ハリウッドの姿のテープを、撮影の流れの中で：現場の準備中は、はじけない → 本番はきっちり巻いた所から → 本番中に張り裂ける →
#   試写会で依頼主が驚く → 見返しでも、同じ時刻に張り裂ける → 撮り直しでは、もう一度ハリウッドの姿から
#   godot --headless --path godot --fixed-fps 60 --script res://tests/star_tape_take_test.gd
var look: Node
var tape: Node


func title() -> String:
	return "取調室から屋上へ（刑事ドラマ）"


func label() -> String:
	return "STAR_TAPE_TAKE"


func targets() -> Array:
	return [0]


func tag() -> String:
	return str(me.vis.tag)


func accept(job: int) -> void:
	look = game.hooks.feature("star_look")
	tape = game.hooks.feature("star_tape")
	game.h_select_cast.rpc_id(1, 5)
	await super.accept(job)
	game.host_ev("stars", [{1: ["02"]}])
	await frames(10)
	check(tag() == "02H", "拠点で着替えた")


func prepare() -> void:
	tape.pace = 40.0
	await frames(240)
	check(tag() == "02H" and tape.level_of(1) == 1, "準備中は、左腕がはじけるまで（%d）" % tape.level_of(1))
	tape.pace = 0.0


func during(_t: int) -> void:
	check(tape.level_of(1) == 0, "本番は、きっちり巻いた所から")
	tape.pace = 12.0
	for i in 900:
		if tag() == "02":
			break
		await physics_frame
	tape.pace = 0.0
	check(tag() == "02" and (tape.filmed as Array).size() == 1, "本番中に、張り裂けた")
	var pop_t: float = tape.filmed[0] if not (tape.filmed as Array).is_empty() else 0.0
	await frames(50)
	var cut_t: float = game.take_t
	game._cut()
	await frames(20)
	var index: int = game.takes.size() - 1
	check((tape.hook_premiere_cues(index) as Array).size() == 1, "試写会で、依頼主が驚く")
	if not game.replaying:
		game.h_replay(index)
	await frames(6)
	check(game.replaying and tag() == "02H" and tape.level_of(1) == 0, "見返しの始めは、きっちり巻いてある")
	var levels: Array = []
	var at := -1.0
	for i in int(cut_t * 60.0) + 60:
		await physics_frame
		if not game.replaying:
			break
		# 見えている体の段（控えではなく、体に付いた仕組みから読む）
		var wrap: Node = me.vis.skel.get_node_or_null("StarWrap")
		if tag() == "02H" and wrap != null and (levels.is_empty() or levels[-1] != int(wrap.level)):
			levels.append(int(wrap.level))
		if tag() == "02" and at < 0.0:
			at = game.replay_t
	check(levels == [0, 1, 2, 3, 4], "見返しでも、順番にはじける %s" % str(levels))
	check(at > 0.0 and absf(at - pop_t) < 0.2, "見返しでも、同じ時刻に張り裂ける（本番 %.2f・見返し %.2f）" % [pop_t, at])
	if game.replaying:
		game.h_stop_replay()
	await frames(10)
	check(tag() == "02" and not look.starred(1), "見返しが終わると、いまの姿")
	game.h_retake()
	await frames(30)
	check(tag() == "02H" and tape.level_of(1) == 0, "撮り直しは、もう一度ハリウッドの姿から")
	print(label(), "_TEST_FAIL" if failed else "_TEST_OK")
	await frames(2)
	quit(1 if failed else 0)
	await create_timer(9.0).timeout
