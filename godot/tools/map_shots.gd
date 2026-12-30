extends SceneTree
# 地図の全部の場所を、歩く人の目の高さで撮る（拠点・倉庫・室内スタジオ・野外）。前と後を同じ場所から比べる用
# python tools/godot_quiet.py --path godot --fixed-fps 60 --windowed --resolution 1280x720 --audio-driver Dummy --script res://tools/map_shots.gd -- <出す先のフォルダ> [base,site0,site1,site2] [絵の名前,… か near] [yoru]
const EYE := 1.55
const BASE := {
	"spawn": [Vector3(72, EYE, 12), Vector3(72, 1.6, -4)],
	"office_out": [Vector3(72, EYE, 1.5), Vector3(74, 1.4, 20)],
	"plaza_w": [Vector3(76, EYE, 10), Vector3(60, 1.4, 12)],
	"plaza_e": [Vector3(68, EYE, 9), Vector3(90, 1.6, 6)],
	"plaza_s": [Vector3(76, EYE, 14), Vector3(80, 1.4, 36)],
	"truck": [Vector3(74, EYE, 22), Vector3(86, 1.2, 12)],
	"yard_in": [Vector3(60, EYE, 16), Vector3(40, 1.2, 14)],
	"yard_n": [Vector3(47, EYE, 22), Vector3(47, 1.2, 2)],
	"yard_s": [Vector3(47, EYE, 6), Vector3(47, 1.2, 30)],
	"ward": [Vector3(66, EYE, 33), Vector3(44, 1.4, 33)],
	"ward_road": [Vector3(70, EYE, 41), Vector3(34, 1.6, 41)],
	"road": [Vector3(80, EYE, 30), Vector3(80, 1.6, 70)],
	"back": [Vector3(88, EYE, -8), Vector3(60, 2.0, -10)],
	"top": [Vector3(62, 70, 12), Vector3(62, 0, 11.9)],
}
const SITE := {
	"arrive": [Vector3(13, EYE, 7), Vector3(-4, 1.4, -3)],
	"north": [Vector3(0, EYE, 7), Vector3(0, 1.8, -12)],
	"west": [Vector3(5, EYE, 0), Vector3(-16, 1.8, -2)],
	"south": [Vector3(0, EYE, -6), Vector3(0, 1.8, 14)],
	"east": [Vector3(-6, EYE, -2), Vector3(17, 1.8, 4)],
	"corner": [Vector3(-13, EYE, 9), Vector3(8, 1.4, -8)],
	"top": [Vector3(0, 34, 0.5), Vector3(0, 0, 0)],
}
# 建物ごとの寄り（名前に「建物」を渡した時だけ撮る：near）
const NEAR := {
	"base": {
		"eigakan_a": [Vector3(80, EYE, 7), Vector3(99, 6.2, 7.2)],
		"eigakan_b": [Vector3(88, EYE, 15), Vector3(98, 6.4, 6)],
		"gate": [Vector3(80, EYE, 58), Vector3(80, 7.0, 84)],
		"sha_naname": [Vector3(80.5, EYE, 11.5), Vector3(71, 2.8, 1)],
		"sha_nishi": [Vector3(62.0, EYE, 9.5), Vector3(70, 2.8, 1)],
		"sha_yori": [Vector3(75.6, EYE, 7.6), Vector3(72.6, 2.4, 3)],
		"sha_naka": [Vector3(72, EYE, 3.2), Vector3(72, 1.3, -4)],
		"sha_naka_w": [Vector3(75.6, EYE, 2.0), Vector3(65, 1.4, -1.5)],
		"sha_naka_e": [Vector3(68.4, EYE, 2.0), Vector3(79, 1.4, -1.5)],
		"sha_oku": [Vector3(72, EYE, -6.4), Vector3(72, 3.0, 4)],
		"sha_kaidan": [Vector3(68.6, EYE, -3.4), Vector3(78.5, 2.0, -1.5)],
		"sha_nikai": [Vector3(73.3, 3.2 + EYE, 1.2), Vector3(71.6, 2.0, -8)],
		"sha_ue": [Vector3(72, 1.0, -2.0), Vector3(72, 7.0, -3.4)],
		"sha_yane": [Vector3(79, 13.0, 6.0), Vector3(72, 6.5, -3.4)],
		"sha_shisha": [Vector3(72, 2.6, -1.15), Vector3(72, 2.5, -7.45)],      # 試写会の固定カメラ（premiere.gd の VIEW_AT）
		"sha_hinata": [Vector3(76.6, 3.4, -1.0), Vector3(69.4, 0.6, -6.6)],
		"sha_nikai_w": [Vector3(76.8, 3.2 + EYE, 2.0), Vector3(66, 4.2, 1.6)],
		"sha_nikai_e": [Vector3(67.2, 3.2 + EYE, 2.0), Vector3(78, 4.2, 1.6)],
		"sha_ura": [Vector3(72, EYE, -11.5), Vector3(72, 2.8, -4)],
		"sha_higashi": [Vector3(87.5, EYE, -1.5), Vector3(79, 2.8, 0)],
		"kizai": [Vector3(80.5, EYE, 13.5), Vector3(85, 1.0, 13.6)],
		"keiji": [Vector3(70.4, EYE, 11.4), Vector3(66, 1.6, 8)],
		"kita": [Vector3(56, EYE, -9), Vector3(40, 1.4, -8)],
		"kita_e": [Vector3(48, EYE, -10), Vector3(62, 1.6, -8)],
		"minami": [Vector3(66, EYE, 20), Vector3(62, 1.2, 32)],
		"mon": [Vector3(80, EYE, 24), Vector3(80, 2.0, 36.4)],
		"ana": [Vector3(66.5, EYE, 14), Vector3(60, 1.2, 14)],
		"gomi": [Vector3(66.8, EYE, -9.6), Vector3(69.8, 1.0, -13.0)],        # 事務所の裏のごみ置き場
		"ura_shizai": [Vector3(80.6, EYE, -8.4), Vector3(83.0, 0.6, -12.6)],
		"shushusha": [Vector3(54.6, EYE, 34.4), Vector3(47.9, 1.3, 33.4)],    # 区のゴミ収集車（後ろ）
		"shushusha_mae": [Vector3(40.4, EYE, 34.6), Vector3(47.0, 1.3, 33.4)],
		"fork": [Vector3(53.8, EYE, -1.4), Vector3(50.4, 1.0, -4.6)],
		"shako": [Vector3(47.0, EYE, -3.6), Vector3(46.0, 1.4, -12.0)],
		"shako_e": [Vector3(52.0, EYE, -6.0), Vector3(58.0, 1.4, -12.0)],
		"yama": [Vector3(57.0, EYE, 22.0), Vector3(46.0, 1.6, 12.0)],         # 粗大ごみの山
		"yama_nishi": [Vector3(40.6, EYE, 13.0), Vector3(50.0, 1.4, 9.0)],
		"yane_e": [Vector3(59.0, EYE, 9.0), Vector3(53.5, 1.5, 6.2)],           # 廃材置き場の部品
		"yane_n": [Vector3(44.6, EYE, 15.6), Vector3(38.8, 1.4, 15.2)],
		"tana_ki": [Vector3(59.0, EYE, 24.0), Vector3(54.0, 1.4, 26.2)],
		"tana_kan": [Vector3(47.0, EYE, 24.6), Vector3(41.4, 1.3, 26.0)],
		"nuno": [Vector3(54.6, EYE, 20.4), Vector3(48.8, 1.5, 21.6)],
		"okiba_soto": [Vector3(65.6, EYE, 9.4), Vector3(60.8, 0.8, 5.0)],
		"okiba_soto_s": [Vector3(62.2, EYE, 22.0), Vector3(60.9, 0.7, 27.6)],
		"rentaru": [Vector3(86.0, EYE, 17.2), Vector3(91.0, 1.7, 16.0)],
		"yukidomari": [Vector3(41.6, EYE, 41.4), Vector3(32.7, 1.0, 41.0)],
		"furo": [Vector3(82.6, EYE, -8.6), Vector3(84.4, 0.9, -12.3)],
		"keitora": [Vector3(83.0, EYE, 23.4), Vector3(80.0, 1.0, 17.0)],
		"kaimono": [Vector3(83.4, EYE, -0.2), Vector3(79.6, 1.2, -2.2)],
		"higashi_haji": [Vector3(86.0, EYE, 18.0), Vector3(90.6, 0.8, 14.0)],
		"higashi_minami": [Vector3(85.0, EYE, 25.0), Vector3(90.4, 1.0, 27.6)],
		"kakiwari": [Vector3(86.6, EYE, 1.0), Vector3(91.2, 1.4, 1.6)],
		"minami_nishi": [Vector3(39.4, EYE, 34.0), Vector3(33.6, 0.9, 32.2)],
		"minami_naka": [Vector3(60.8, EYE, 33.4), Vector3(52.0, 0.7, 34.0)],
		"shuseki": [Vector3(38.4, EYE, 40.6), Vector3(35.4, 0.6, 37.4)],      # 通りのゴミ集積所
		"mon_soto": [Vector3(80.0, EYE, 44.0), Vector3(80.0, 2.0, 34.0)],
		"ki_hiroba": [Vector3(84.0, EYE, 1.0), Vector3(89.9, 2.8, -1.6)],      # 木・茂み・草
		"ki_minami": [Vector3(74.0, EYE, 27.0), Vector3(68.4, 3.0, 31.8)],
		"ue_yori": [Vector3(69.0, 1.35, 7.6), Vector3(67.4, 0.7, 5.15)],
		"ue_minami": [Vector3(42.0, EYE, 31.6), Vector3(47.3, 0.7, 35.2)],
		"hachi": [Vector3(67.4, 1.35, 1.6), Vector3(65.75, 0.7, 3.3)],
		"kusa_yori": [Vector3(56.0, 1.1, 34.6), Vector3(58.6, 0.3, 37.6)],
	},
	"site0": {
		"kabe_n": [Vector3(0, EYE, -1), Vector3(0, 3.2, -12)],
		"kabe_e": [Vector3(5, EYE, 4), Vector3(17, 2.8, 6)],
		"kabe_ana": [Vector3(-2, EYE, 0), Vector3(-8.5, 6.6, -6)],
		"kabe_s": [Vector3(-1, EYE, 1), Vector3(-2, 3.6, 12)],
		"nikai": [Vector3(-6, EYE, 1), Vector3(-15, 3.2, -2)],
		"nikai_ue": [Vector3(-13.4, 2.8 + EYE, -1.6), Vector3(0, 0.6, -2)],
		"lift": [Vector3(9.5, EYE, -4.5), Vector3(14.6, 1.0, -8.6)],
	},
	"site1": {
		"shoten_a": [Vector3(-1.2, EYE, 5.6), Vector3(-1.2, 2.6, 14)],
		"shoten_b": [Vector3(5.4, EYE, 10.0), Vector3(-3, 2.2, 13.8)],
		"shoten_c": [Vector3(-7.6, EYE, 10.0), Vector3(1, 2.2, 13.8)],
		"shoten_ura": [Vector3(4.6, EYE, 17.2), Vector3(-3, 2.4, 14.4)],
		"seiyou_a": [Vector3(-7.0, EYE, -2.2), Vector3(-15.6, 3.0, -2.2)],
		"seiyou_b": [Vector3(-11.4, EYE, 4.4), Vector3(-15.4, 2.4, -3)],
		"seiyou_ura": [Vector3(-19.6, EYE, 4.0), Vector3(-15.8, 2.6, -4)],
		"soto_a": [Vector3(11, EYE, 10), Vector3(0, 2.6, -1)],
		"soto_b": [Vector3(-10.5, EYE, 6), Vector3(0, 2.6, -3)],
		"soto_c": [Vector3(8, EYE, -14), Vector3(0, 2.6, -4)],
		"soto_d": [Vector3(0, EYE, 12.5), Vector3(0, 2.8, 0)],
		"ki_e": [Vector3(14, EYE, 6), Vector3(25.4, 3.4, 12.0)],
		"ki_s": [Vector3(3, EYE, 12.0), Vector3(3.0, 3.6, 21.6)],
	},
	"site2": {
		"kasha_a": [Vector3(8.4, EYE, -2.6), Vector3(10.6, 1.6, -8.6)],
		"kasha_b": [Vector3(3.4, EYE, -6.0), Vector3(10.6, 1.6, -8.6)],
		"kasha_c": [Vector3(18.0, EYE, -4.2), Vector3(12.6, 1.6, -8.6)],
		"kasha_naka": [Vector3(11.2, 0.35 + EYE, -8.0), Vector3(7.4, 1.3, -9.0)],
		"ki_a": [Vector3(-3.6, EYE, 4.4), Vector3(-6.8, 3.6, 12.6)],
		"ki_b": [Vector3(-14.0, EYE, 9.2), Vector3(-6.8, 2.8, 12.4)],
		"ki_ue": [Vector3(-6.2, 2.3 + EYE, 10.4), Vector3(0, 0.6, -2)],
		"dote": [Vector3(-9.0, EYE, 2.0), Vector3(-19.5, 2.2, 6.0)],
		"dote_ue": [Vector3(-20.2, 2.2 + EYE, 14.0), Vector3(-4, 0.8, -4)],
		"ki_kado": [Vector3(4.0, EYE, 9.0), Vector3(-8.0, 2.6, 17.5)],
		"ki_n": [Vector3(-2.0, EYE, -9.0), Vector3(4.0, 2.4, -19.0)],
		"shigemi": [Vector3(6.0, EYE, 11.0), Vector3(12.0, 0.8, 16.5)],
		"kusa_dote": [Vector3(-12.0, 1.2, 1.0), Vector3(-17.5, 0.9, 3.0)],
	},
}
var out := ""


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else "user://map"
	var which: Array = Array((a[1] if a.size() > 1 else "base,site0,site1,site2").split(","))
	var only: Array = Array(a[2].split(",")) if a.size() > 2 else []
	DirAccess.make_dir_recursive_absolute(out)
	var game: Node = load("res://production_game.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	while not game.startup_complete:
		await process_frame
	for i in 60:
		await physics_frame
	game.hud.visible = false
	game.production_hud.visible = false
	for l: Node in root.find_children("*", "CanvasLayer", true, false):
		l.visible = false
	if a.size() > 3 and a[3] == "yoru":
		var sky: Node = game.hooks.feature("night_sky")
		sky.set_process(false)
		sky._remember()
		sky._apply(1.0)
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.far = 400.0
	game.add_child(cam)
	cam.make_current()
	for w: String in which:
		var near := only.has("near")
		var views: Dictionary = NEAR[w] if near else (BASE if w == "base" else SITE)
		if not near and not only.is_empty():          # 名前で選ぶ時は、近くの絵からも選べる
			views = views.merged(NEAR[w])
		if w != "base":
			var flow: Node = game.production
			for i in flow.JOBS.size():
				if int(flow.JOBS[i]["site"]) == int(w.trim_prefix("site")):
					flow.chosen_job = i
					break
			flow._configure_site()
			for i in 20:
				await physics_frame
		for k: String in views:
			if not near and not only.is_empty() and k not in only:
				continue
			cam.global_position = views[k][0]
			cam.look_at(views[k][1], Vector3.FORWARD if k == "top" else Vector3.UP)
			cam.make_current()
			for i in 10:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, w, k])
			print("MAP %s_%s fps=%d draws=%d prims=%d" % [w, k, Engine.get_frames_per_second(),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	quit()
