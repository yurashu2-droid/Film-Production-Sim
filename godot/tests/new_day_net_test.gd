extends "res://tests/pair_net_base.gd"
# 次の日へ移る時の見せ方（features/new_day.gd）の二人通信：
#   ホストが「事務所へ戻る」を押すと、参加者の画面にも「2日目」の切り替えが出て、終わると自分で片付く
#   （画面なしの実行では、絵は作らない。日付と場面がそろう事だけを見る）
#   godot --headless --path godot res://tests/new_day_net_test.tscn -- --new-day-net-test-host      （参加者は -client）


func configure() -> void:
	prefix = "NEW_DAY_NET"
	port = 24893
	flag = "new-day-net-test"
	budget = 60.0


func view() -> Dictionary:
	return {"phase": int(game.production.phase), "day": int(game.production.day)}


func host_action(action: String, _arg: Variant, _who: int) -> Dictionary:
	if action == "settle":
		# 精算の画面まで、とばして進める
		game.production.phase = 5
		game.production_sync.rpc(game.production.snapshot())
	elif action == "home":
		game.h_return_office()
	await wait(0.1)
	return {}


func client_run() -> void:
	var fx: Node = game.hooks.feature("new_day")
	check(fx != null, "the new-day transition is registered")
	var day: int = int(game.production.day)
	var there: Dictionary = await request("settle")
	await sees(there["view"], ["phase", "day"], "both screens reach the settlement")
	await wait(0.5)
	check(fx.t < 0.0, "nothing covers the settlement screen")
	ask.rpc_id(1, 900, "home", null)
	var shown: bool = DisplayServer.get_name() != "headless"
	if shown:
		check(await until(func() -> bool: return fx.t >= 0.0, 5.0), "the participant sees the transition")
		var out: String = OS.get_environment("NEW_DAY_SHOTS")
		var n := 0
		while fx.t >= 0.0 and n < 400:
			await RenderingServer.frame_post_draw
			if out != "" and n % 4 == 0:
				get_tree().root.get_texture().get_image().save_jpg("%s/n%03d_%.2f.jpg" % [out, n, fx.t], 0.85)
			n += 1
		check(fx.t < 0.0 and fx.get_node_or_null("NewDay") == null, "the transition cleans itself up")
	check(await until(func() -> bool: return int(game.production.phase) == 0 and int(game.production.day) == day + 1, 5.0), "the next day starts on both screens")
