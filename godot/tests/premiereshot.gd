extends SceneTree
# 試写会の画面を撮る：流している間（依頼主の反応）と、ギャラの読み上げ。
#   godot --path godot --position -32000,-32000 --audio-driver Dummy --fixed-fps 60 --script res://tests/premiereshot.gd
const OUT := "res://tests/shots/premiere/"


func _initialize() -> void:
	root.unfocusable = true
	run.call_deferred()


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + name + ".png")
	print("PREMIERESHOT ", name)


func run() -> void:
	var game: Node = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game._headless = true
	while not game.startup_complete:
		await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	await frames(20)
	var flow: Node = game.production
	var premiere: Node = game.hooks.feature("premiere")
	game.h_accept_job(0)
	await frames(20)
	game.local_player().position = flow.HOME_TRUCK + Vector3(-3, 0.1, 0)
	await frames(3)
	game.h_depart()
	await frames(490)
	game.hooks.feature("stand_ins").h_cast_actor("player", int(game.local_player().peer_id), 0)      # 役の衣装で見る
	game.h_take()
	for i in 400:
		if game.state == game.S.TAKE:
			break
		await physics_frame
	await frames(240)
	game._cut()
	await frames(5)
	premiere._times[0] = [0.5, -1.0, -1.0]
	game.takes[0]["passed"][0] = true
	game.request_deliver(0)
	await frames(int(premiere.CARD_SEC * 60.0) + 90)
	await snap("screening")
	game.h_stop_replay()
	for i in 600:
		if premiere._tally_done:
			break
		await process_frame
	await frames(10)
	await snap("tally")
	# 行が長くて多い札（合計・ふきだしに重ならない高さか）
	for item: Array in premiere._items:
		if item[1] != null:
			item[1].modulate.a = 0.0
	var long_note: Control = premiere._note([["追加注文『スタッフ映り込み0.5秒以内』：達成！", 150, false], ["撮影技術：カメラを振って、一人ずつ寄りを止めずに撮った", 60, false], ["依頼主の好み〔おとぎ話〕〔光る〕を 1役で使った", 60, false], ["そう、こういうのが見たかった！", null, true], ["コメント欄『地方テレビ局のランプと申します』", null, false], ["浮かせた制作費（会社の儲け）", 300, false]])
	premiere._track.add_child(long_note)
	long_note.position = Vector2(float(premiere._items.back()[0]) - long_note.custom_minimum_size.x * 0.5, premiere.FRAME_SIZE.y * 0.5 + 44.0)
	long_note.reset_size.call_deferred()
	await frames(5)
	await snap("tally_long")
	quit()
