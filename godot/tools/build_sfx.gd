extends SceneTree
# 無料素材のSEを加工して、ゲーム用の音を書き出す。
#   godot --headless --path godot --script res://tools/build_sfx.gd
# 素材：tools/diagnostics/ の下に展開した配布物（リポジトリには入れない）。出どころと利用条件は
#       godot/assets/audio/README.md に音ごとに書く。
# 出力：res://assets/audio/sfx/<名前>_<番号>.res（Godot用）と、試聴用の .wav（tools/diagnostics/sfx_preview/）
# 同じ音でも毎回少し違って聞こえるよう、素材の別テイクから数種類ずつ作る。
const RATE := 44100
const OUT := "res://assets/audio/sfx/"
# 再配布できない素材から作った音はこちらへ（.gitignore で公開リポジトリから外す）
const OUT_LOCAL := "res://assets/audio/sfx_local/"
const IMPACT := "res://../tools/diagnostics/kenney_impact/Audio/"
const LAB := "res://../tools/diagnostics/soundeffect_lab/"
const INTERFACE := "res://../tools/diagnostics/kenney_interface-sounds/Audio/"
# UVI（Prisma の「Whooshes」）を鍵ごとに1音ずつ書き出した音。作り方は assets/audio/README.md。再配布できないので出力は sfx_local
const UVI_WHOOSH := "res://../tools/diagnostics/uvi_whoosh/all_wav/"
# UVI の robot を鍵60で2.5秒鳴らした音（作り方は assets/audio/README.md）
const UVI_ROBOT := "res://../tools/diagnostics/uvi_misc/out_robot/robot_hold60.wav"
# UVI のコントラバス（gipsy_double_bass）を鍵38で1.1秒鳴らした音
const UVI_BASS := "res://../tools/diagnostics/uvi_tape/bass.wav"
# UVI の PSP Hot Rod Kit を1打ずつ鳴らした音（kick・snare・crash。強さ127）。爆発の「ドン」「シャー」に使う
const UVI_KIT := "res://../tools/diagnostics/new_se/wav_x/"

var _report: Array[String] = []
var _out := OUT
var _only := ""          # 「-- --only=<名前>」で、その音だけを書き出す（ほかの音のファイルは触らない）


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://../tools/diagnostics/sfx_preview"))
	if " ".join(OS.get_cmdline_user_args()).contains("--probe"):
		_probe()
		quit()
		return
	for flag: String in OS.get_cmdline_user_args():
		if flag.begins_with("--only="):
			_only = flag.get_slice("=", 1)
	_out = OUT
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(INTERFACE)):
		_tape()
	if _only.begins_with("tape_"):       # 「-- --only=tape_」：テープの音だけ、すぐ終わる
		print("BUILD_SFX_OK ", _report)
		quit()
		return
	_impacts()
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(INTERFACE)):
		_interface()
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(LAB)):
		_out = OUT_LOCAL
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_LOCAL))
		_lab()
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(UVI_WHOOSH)):
		_out = OUT_LOCAL
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_LOCAL))
		_uvi_whooshes()
	if FileAccess.file_exists(ProjectSettings.globalize_path(UVI_ROBOT)) and DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(LAB)):
		_out = OUT_LOCAL
		_robot_roll()
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(UVI_KIT)) and DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(LAB)):
		_out = OUT_LOCAL
		_explosions()
	for line in _report:
		print(line)
	print("BUILD_SFX_OK ", _report.size())
	quit()


# ---- レシピ：衝突音（Kenney Impact Sounds, CC0） ----

func _impacts() -> void:
	for i in 5:
		var n := "%03d" % i
		# 掴む：軽い当たりを少し高く、短く
		var b := pitch(src(IMPACT + "impactGeneric_light_" + n + ".ogg"), 1.18)
		b = highpass(b, 180.0)
		fade_out(b, 0.05, 0.12)
		save("pickup", i, b, 0.5)
		# 置く：木の当たりに、柔らかい低い当たりを重ねる
		b = buf(0.5)
		mix(b, pitch(src(IMPACT + "impactWood_medium_" + n + ".ogg"), 0.95), 0.0, 0.9)
		mix(b, lowpass(pitch(src(IMPACT + "impactSoft_medium_" + n + ".ogg"), 0.8), 900.0), 0.006, 0.7)
		fade_out(b, 0.16, 0.25)
		save("drop", i, b, 0.6)
		# どすん：重い柔らかい当たり＋重い木。低く、こもらせる
		b = buf(0.8)
		mix(b, lowpass(pitch(src(IMPACT + "impactSoft_heavy_" + n + ".ogg"), 0.78), 1400.0), 0.0, 1.0)
		mix(b, lowpass(pitch(src(IMPACT + "impactWood_heavy_" + n + ".ogg"), 0.7), 2200.0), 0.012, 0.6)
		mix(b, lowpass(pitch(src(IMPACT + "impactPunch_heavy_" + n + ".ogg"), 0.6), 500.0), 0.0, 0.5)
		fade_out(b, 0.3, 0.45)
		save("thump", i, b, 0.75)
		# 荷台に積む：板の当たり＋薄い鉄板の響き
		b = buf(0.6)
		mix(b, pitch(src(IMPACT + "impactPlank_medium_" + n + ".ogg"), 0.9), 0.0, 0.9)
		mix(b, lowpass(pitch(src(IMPACT + "impactPlate_light_" + n + ".ogg"), 0.75), 3000.0), 0.01, 0.35)
		fade_out(b, 0.2, 0.35)
		save("load", i, b, 0.62)
		# 固定：金具を2回かける（カチ、カチッ）
		b = buf(0.4)
		mix(b, pitch(src(IMPACT + "impactMetal_light_" + n + ".ogg"), 1.5), 0.0, 0.6)
		mix(b, pitch(src(IMPACT + "impactMetal_light_" + "%03d" % ((i + 2) % 5) + ".ogg"), 1.85), 0.085, 0.9)
		b = highpass(b, 400.0)
		fade_out(b, 0.16, 0.2)
		save("fix", i, b, 0.5)
		# 固定を外す：ブリキを低く1回
		b = pitch(src(IMPACT + "impactTin_medium_" + n + ".ogg"), 1.1)
		b = highpass(b, 300.0)
		fade_out(b, 0.08, 0.18)
		save("unfix", i, b, 0.42)
	for i in 3:
		var n := "%03d" % i
		var m := "%03d" % (i + 2)
		# 門：重い鉄の当たりを低くして、金網の震えを後ろに付ける
		var b := buf(1.3)
		mix(b, lowpass(pitch(src(IMPACT + "impactMetal_heavy_" + n + ".ogg"), 0.62), 3800.0), 0.0, 1.0)
		mix(b, pitch(src(IMPACT + "impactPlate_heavy_" + m + ".ogg"), 0.7), 0.03, 0.45)
		mix(b, highpass(pitch(src(IMPACT + "impactTin_medium_" + n + ".ogg"), 0.9), 900.0), 0.11, 0.3)
		mix(b, highpass(pitch(src(IMPACT + "impactTin_medium_" + m + ".ogg"), 1.05), 900.0), 0.2, 0.18)
		fade_out(b, 0.6, 0.65)
		save("gate", i, b, 0.7)
		# 段差：車体の底を打つ低い音＋荷台のがたつき
		b = buf(1.0)
		mix(b, lowpass(pitch(src(IMPACT + "impactPunch_heavy_" + n + ".ogg"), 0.55), 420.0), 0.0, 1.0)
		mix(b, lowpass(pitch(src(IMPACT + "impactPlate_medium_" + n + ".ogg"), 0.66), 2600.0), 0.02, 0.55)
		mix(b, pitch(src(IMPACT + "impactPlank_medium_" + m + ".ogg"), 0.85), 0.09, 0.4)
		mix(b, pitch(src(IMPACT + "impactTin_medium_" + m + ".ogg"), 0.8), 0.15, 0.3)
		mix(b, pitch(src(IMPACT + "impactWood_light_" + n + ".ogg"), 1.0), 0.24, 0.25)
		fade_out(b, 0.45, 0.5)
		save("bump", i, b, 0.78)
	_glass()
	_moves()


# 体に巻いたテープ（features/star_tape.gd）。Kenney の Interface Sounds・Impact Sounds（CC0）だけで作る。
#   tape_rip＝ビリッとはがれる／tape_boing＝引きしめていた体が、ぼよんと戻る／tape_burst＝ばちん、と全部はじける
func _tape() -> void:
	for i in 4:
		var b := buf(0.5)
		_scratch(b, i, 0.0, 1.0)
		mix(b, highpass(pitch(src(IMPACT + "impactPlank_medium_%03d.ogg" % i), 1.7), 900.0), 0.17, 0.5)
		fade_out(b, 0.24, 0.16)
		save("tape_rip", i, b, 0.55)
	for i in 3:
		var b := buf(1.0)
		mix(b, _wobble(src(INTERFACE + "bong_001.ogg"), 0.50 + 0.05 * i, 0.30, 8.5), 0.0, 1.0)
		mix(b, _wobble(src(INTERFACE + "pluck_00%d.ogg" % (1 + i % 2)), 0.42 + 0.04 * i, 0.30, 8.5), 0.0, 0.6)
		mix(b, lowpass(pitch(src(IMPACT + "impactSoft_medium_%03d.ogg" % i), 0.75), 900.0), 0.0, 0.5)
		fade_out(b, 0.45, 0.4)
		save("tape_boing", i, b, 0.6)
	for i in 2:
		var b := buf(1.1)
		mix(b, pitch(src(IMPACT + "impactPunch_heavy_%03d.ogg" % i), 0.85), 0.0, 1.0)
		mix(b, highpass(pitch(src(IMPACT + "impactPlank_medium_%03d.ogg" % (i + 1)), 1.45), 500.0), 0.0, 1.0)
		mix(b, lowpass(pitch(src(IMPACT + "impactSoft_heavy_%03d.ogg" % i), 0.6), 500.0), 0.0, 0.8)
		_scratch(b, i, 0.03, 0.7)
		_scratch(b, i + 2, 0.13, 0.5)
		mix(b, _wobble(src(INTERFACE + "bong_001.ogg"), 0.72, 0.35, 10.0), 0.10, 0.5)
		fade_out(b, 0.6, 0.4)
		save("tape_burst", i, b, 0.85)
	# UVI のコントラバス（gipsy_double_bass、鍵38）があれば、「ぼよよん」はそちらで（再配布できないので sfx_local）
	var bass := src(UVI_BASS) if FileAccess.file_exists(ProjectSettings.globalize_path(UVI_BASS)) else PackedFloat32Array()
	if bass.is_empty():
		return
	bass = trim_head(bass)
	_out = OUT_LOCAL
	for i in 3:
		var b := buf(1.0)
		mix(b, _wobble(bass, 1.35 + 0.14 * i, 0.42, 7.5 + 0.6 * i), 0.0, 1.0)
		mix(b, lowpass(pitch(src(IMPACT + "impactSoft_medium_%03d.ogg" % i), 0.8), 900.0), 0.0, 0.25)
		fade_out(b, 0.45, 0.45)
		save("tape_boing", i, b, 0.6)
	_out = OUT


# ビリビリビリ：引っかく音を低くして、だんだん高く、だんだん速く並べる
func _scratch(b: PackedFloat32Array, i: int, at: float, gain: float) -> void:
	var t := at
	for j in 6:
		mix(b, highpass(pitch(src(INTERFACE + "scratch_00%d.ogg" % (1 + (i + j) % 5)), 0.62 + 0.09 * j), 420.0), t, gain * (0.55 + 0.09 * j))
		t += 0.042 - 0.004 * j


# 高さが、ゆれながら落ち着く
func _wobble(b: PackedFloat32Array, base: float, depth: float, rate: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var at := 0.0
	while at < b.size() - 1:
		var t := out.size() / float(RATE)
		var k := int(at)
		out.append(lerpf(b[k], b[k + 1], at - k))
		at += base * (1.0 + depth * sin(TAU * rate * t) * exp(-4.5 * t))
	return out


# 飴ガラスが割れる：最初の「バン」＋大きな破片の「ガシャーン」＋遅れて床に落ちる、細かい「チャリチャリ」（板）。
# びんは、板より高く、短く。本物のガラスより軽い、乾いた音にする（低い所を抜く）
func _glass() -> void:
	var rng := RandomNumberGenerator.new()
	for i in 4:
		rng.seed = 400 + i
		var b := buf(1.9)
		mix(b, lowpass(pitch(src(IMPACT + "impactPunch_medium_%03d.ogg" % i), 0.9), 1200.0), 0.0, 0.55)
		mix(b, pitch(src(IMPACT + "impactGlass_heavy_%03d.ogg" % i), 0.92), 0.0, 1.0)
		mix(b, pitch(src(IMPACT + "impactGlass_heavy_%03d.ogg" % ((i + 2) % 5)), 1.12), 0.035, 0.9)
		mix(b, pitch(src(IMPACT + "impactGlass_medium_%03d.ogg" % i), 1.0), 0.07, 0.8)
		mix(b, pitch(src(IMPACT + "impactGlass_medium_%03d.ogg" % ((i + 1) % 5)), 1.25), 0.13, 0.6)
		# 床に落ちる破片：0.3〜1.2秒のあいだに、だんだんまばらに・小さく
		for k in 16:
			var at := 0.26 + 0.95 * pow(rng.randf(), 1.5)
			mix(b, pitch(src(IMPACT + "impactGlass_light_%03d.ogg" % rng.randi_range(0, 4)), rng.randf_range(1.05, 1.9)), at, rng.randf_range(0.18, 0.5) * (1.35 - at))
		b = highpass(b, 160.0)
		fade_out(b, 1.35, 0.5)
		save("glass_break", i, b, 0.85)
		b = buf(1.0)
		mix(b, pitch(src(IMPACT + "impactGlass_medium_%03d.ogg" % i), 1.35), 0.0, 1.0)
		mix(b, pitch(src(IMPACT + "impactGlass_heavy_%03d.ogg" % ((i + 1) % 5)), 1.5), 0.012, 0.6)
		mix(b, lowpass(src(IMPACT + "impactWood_light_%03d.ogg" % i), 1500.0), 0.0, 0.5)
		for k in 7:
			var at := 0.16 + 0.42 * rng.randf()
			mix(b, pitch(src(IMPACT + "impactGlass_light_%03d.ogg" % rng.randi_range(0, 4)), rng.randf_range(1.4, 2.1)), at, rng.randf_range(0.12, 0.34))
		b = highpass(b, 260.0)
		fade_out(b, 0.6, 0.35)
		save("bottle_break", i, b, 0.7)


# ---- レシピ：体と物の動きの音（足音・着地・風切り）。素材が無い環境で鳴らす代わりの音 ----
# 本命は _lab の足音・風切り（参考にしたゲーム映像に、長さ・明るさを合わせた物）

func _moves() -> void:
	# 足音：靴でコンクリートを踏む（5種）。こもらせて、足の裏の柔らかい当たりにする
	for i in 5:
		var b := trim_head(lowpass(src(IMPACT + "footstep_concrete_%03d.ogg" % i), 5000.0))
		fade_out(b, 0.06, 0.06)
		save("step", i, b, 0.5)
	# 着地：両足の足音を0.03秒ずらして重ね、柔らかい重い当たりを低く足す（3種）
	for i in 3:
		var b := buf(0.4)
		mix(b, pitch(trim_head(src(IMPACT + "footstep_concrete_%03d.ogg" % i)), 0.85), 0.0, 1.0)
		mix(b, pitch(trim_head(src(IMPACT + "footstep_concrete_%03d.ogg" % (i + 2))), 0.9), 0.03, 0.8)
		mix(b, lowpass(pitch(trim_head(src(IMPACT + "impactSoft_medium_%03d.ogg" % i)), 0.7), 600.0), 0.0, 0.6)
		fade_out(b, 0.15, 0.15)
		save("land", i, b, 0.6)
	# 風切り：Kenney に無いので、雑音を帯域で絞って作る（素材が無い環境だけで鳴る）
	for i in 3:
		save("whoosh", i, noise_whoosh(0.15, 0.04, 300.0, 1000.0, 11 + i), 0.7)
		save("whoosh_soft", i, noise_whoosh(0.3, 0.09, 150.0, 900.0, 21 + i), 0.5)


# 雑音の風切り：peak 秒かけて強まり、length 秒で消える。lo〜hi Hz の帯域に絞る
func noise_whoosh(length: float, peak: float, lo: float, hi: float, seed_n: int) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var b := buf(length)
	for i in b.size():
		b[i] = rng.randf_range(-1.0, 1.0)
	b = highpass(lowpass(b, hi), lo)
	for i in b.size():
		var t := i / float(RATE)
		b[i] *= pow(t / peak, 2.0) if t < peak else exp(-(t - peak) / ((length - peak) * 0.3))
	return b



# いちばん大きい所が1になるようにする（重ねる部品の大きさをそろえる）
func normalized(b: PackedFloat32Array) -> PackedFloat32Array:
	var top := 0.0001
	for v in b:
		top = maxf(top, absf(v))
	var out := b.duplicate()
	for i in out.size():
		out[i] /= top
	return out


# 音を詰めて厚くする（大きい所を丸める）。振れ幅を変えずに、聞こえを大きくする。drive が大きいほど詰まる
func saturate(b: PackedFloat32Array, drive: float) -> PackedFloat32Array:
	var out := b.duplicate()
	var norm := tanh(drive)
	for i in out.size():
		out[i] = tanh(drive * out[i]) / norm
	return out

# 頭の、鳴っていない所を詰める（いちばん大きい所の level 倍に届くまで）
func trim_head(b: PackedFloat32Array, level: float = 0.04) -> PackedFloat32Array:
	var top := 0.0001
	for v in b:
		top = maxf(top, absf(v))
	var first := 0
	while first < b.size() - 1 and absf(b[first]) < top * level:
		first += 1
	return b.slice(maxi(first - 16, 0))


# ---- レシピ：画面の音（Kenney Interface Sounds, CC0） ----
# 画面の音は「短い・角が立たない・同じ楽器の仲間」でそろえる。選ぶ＜開く＜決定 の順に長く、
# 戻る・失敗は低めにする。物音より小さく鳴らす

func _interface() -> void:
	# ボタンに乗せる・押す（全部のボタンで鳴る。scripts/sfx.gd）。効果音ラボの音が無い環境の代わり
	var b0 := src(INTERFACE + "tick_002.ogg")
	save("ui_hover", 0, b0, 0.4)
	b0 = trim_head(src(INTERFACE + "toggle_001.ogg"))
	fade_out(b0, 0.05, 0.04)
	save("ui_press", 0, b0, 0.45)
	# メニューを開く・閉じる（効果音ラボの紙の音が無い環境の代わり）
	b0 = src(INTERFACE + "select_005.ogg")
	fade_out(b0, 0.1, 0.12)
	save("menu_open", 0, b0, 0.34)
	b0 = pitch(src(INTERFACE + "back_003.ogg"), 0.9)
	fade_out(b0, 0.05, 0.05)
	save("menu_close", 0, b0, 0.3)
	# 選ぶ：ごく短い中くらいの高さの音（2種）
	for i in 2:
		var b := lowpass(src(INTERFACE + ["select_002.ogg", "select_007.ogg"][i]), 7000.0)
		fade_out(b, 0.03, 0.03)
		save("ui_select", i, b, 0.32)
	# 開く：少し低く、余韻のある音
	var b := src(INTERFACE + "select_005.ogg")
	fade_out(b, 0.1, 0.12)
	save("ui_open", 0, b, 0.34)
	# 戻る・閉じる：短く低い音
	b = pitch(src(INTERFACE + "back_003.ogg"), 0.9)
	fade_out(b, 0.05, 0.05)
	save("ui_back", 0, b, 0.3)
	# 決定：2音の上がる音
	b = src(INTERFACE + "confirmation_001.ogg")
	fade_out(b, 0.2, 0.12)
	save("ui_ok", 0, b, 0.4)
	# 失敗・足りない：下がる音
	b = pitch(src(INTERFACE + "error_003.ogg"), 0.85)
	fade_out(b, 0.24, 0.12)
	save("ui_fail", 0, b, 0.38)


# ---- レシピ：効果音ラボの素材（再配布不可。出力は公開リポジトリに入れない） ----
# もともと完成された音なので、加工は「切る・重ねる・高さを少し変える・余韻を整える」にとどめる

func _lab() -> void:
	# 爆発：ドカーンを主音に、長い大爆発の低い余韻を足す
	var tail := lowpass(cut(src(LAB + "big-explosion1.mp3"), 0.0, 4.0), 900.0)
	for i in 2:
		var b := buf(4.2)
		mix(b, src(LAB + ["bomb4.mp3", "bomb3.mp3"][i]), 0.0, 1.0)
		mix(b, tail, 0.03, 0.45)
		fade_out(b, 2.2, 1.6)
		save("explosion", i, b, 0.9)
	# 不発：しけったマッチ＋気の抜けたラッパ
	var b := buf(0.8)
	mix(b, src(LAB + "matchstick-failure1.mp3"), 0.0, 1.0)
	mix(b, pitch(src(LAB + "pafu1.mp3"), 0.84), 0.12, 0.7)
	fade_out(b, 0.4, 0.3)
	save("explosion_fizzle", 0, b, 0.6)
	# 導火線：しけったマッチの「シュッ」を高さ違いで3つ。燃えている間、細かく鳴らしてパチパチに聞かせる
	for i in 3:
		var hiss := pitch(cut(src(LAB + "matchstick-failure1.mp3"), 0.0, 0.16), [1.0, 1.22, 0.86][i])
		fade_out(hiss, 0.07, 0.06)
		save("fuse", i, hiss, 0.5)
	# 怪獣の鳴き声：2種類。足元の地響きをうっすら足す
	var rumble := lowpass(src(LAB + "monster-footstep1.mp3"), 300.0)
	b = buf(3.2)
	mix(b, src(LAB + "dragon-cry1.mp3"), 0.0, 1.0)
	mix(b, rumble, 0.05, 0.35)
	fade_out(b, 2.4, 0.75)
	save("roar", 0, b, 0.85)
	b = buf(1.9)
	mix(b, pitch(src(LAB + "dragon-cry2.mp3"), 0.92), 0.0, 1.0)
	mix(b, rumble, 0.03, 0.35)
	fade_out(b, 1.2, 0.6)
	save("roar", 1, b, 0.85)
	# どすん（倒れる・落ちる）
	b = cut(src(LAB + "real-down1.mp3"), 0.0, 0.7)
	fade_out(b, 0.4, 0.3)
	save("thump", 0, b, 0.75)
	b = buf(0.8)
	mix(b, pitch(src(LAB + "real-down1.mp3"), 0.88), 0.0, 1.0)
	mix(b, src(LAB + "stick-fall1.mp3"), 0.05, 0.4)
	fade_out(b, 0.45, 0.3)
	save("thump", 1, b, 0.75)
	b = pitch(src(LAB + "firewood-put1.mp3"), 0.8)
	fade_out(b, 0.45, 0.3)
	save("thump", 2, b, 0.75)
	# 置く
	var puts := ["brick1.mp3", "bucket-put1.mp3", "firewood-put2.mp3"]
	for i in 3:
		b = src(LAB + puts[i])
		fade_out(b, 0.3, 0.25)
		save("drop", i, b, 0.6)
	# 掴む：布ごと掴む音を、高さ違いで3つ
	var grab := src(LAB + "grap1.mp3")
	for i in 3:
		b = pitch(grab, [1.0, 1.12, 0.92][i])
		fade_out(b, 0.22, 0.14)
		save("pickup", i, b, 0.5)
	# 荷台に積む：薪を置く音＋薄い鉄板の響き
	var plate := lowpass(cut(src(LAB + "iron-plate2.mp3"), 0.0, 0.7), 2600.0)
	for i in 2:
		b = buf(0.9)
		mix(b, src(LAB + ["firewood-put1.mp3", "firewood-put2.mp3"][i]), 0.0, 1.0)
		mix(b, pitch(plate, 0.8), 0.01, 0.22)
		fade_out(b, 0.4, 0.4)
		save("load", i, b, 0.65)
	# 固定・固定を外す：カチッ／カコッ／コカッ
	for i in 2:
		b = cut(src(LAB + ["decision31.mp3", "decision50.mp3"][i]), 0.0, 0.3)
		fade_out(b, 0.12, 0.15)
		save("fix", i, b, 0.5)
	b = cut(src(LAB + "decision44.mp3"), 0.0, 0.3)
	fade_out(b, 0.1, 0.15)
	save("unfix", 0, b, 0.45)
	# 門：ギギギ…と開いて、ガシャンと止まる
	b = buf(2.9)
	mix(b, src(LAB + "gate-open1.mp3"), 0.0, 1.0)
	mix(b, src(LAB + "iron-door-close1.mp3"), 1.5, 0.7)
	fade_out(b, 2.2, 0.6)
	save("gate", 0, b, 0.7)
	# 段差：荷台の扉の「ドン」＋工具ががちゃつく音
	var tools := src(LAB + "tool-box1.mp3")
	for i in 2:
		b = buf(1.4)
		mix(b, pitch(src(LAB + "truck-carrier-door1.mp3"), 0.85), 0.0, 1.0)
		mix(b, cut(tools, [0.03, 2.02][i], [0.82, 2.81][i]), 0.07, 0.5)
		fade_out(b, 0.8, 0.5)
		save("bump", i, b, 0.8)
	# 出発：エンジンをかける
	b = cut(src(LAB + "car-engine1.mp3"), 0.0, 3.4)
	fade_out(b, 2.4, 1.0)
	save("engine", 0, b, 0.6)
	# カウントダウン：プッ（1回ぶん）と、最後のピー
	var count := src(LAB + "electronic-countdown1.mp3")
	b = cut(count, 0.0, 0.62)
	fade_out(b, 0.5, 0.1)
	save("countdown", 0, b, 0.5)
	b = cut(count, 2.97, 4.6)
	fade_out(b, 1.3, 0.3)
	save("countdown_go", 0, b, 0.55)
	# 成功：ラッパのファンファーレ＋歓声と拍手
	b = buf(4.6)
	mix(b, src(LAB + "trumpet1.mp3"), 0.0, 1.0)
	mix(b, src(LAB + "people-performance-cheer1.mp3"), 0.55, 0.5)
	fade_out(b, 3.4, 1.1)
	save("success_fanfare", 0, b, 0.75)
	# 画面の音：撮影所にある物の音でそろえる（スイッチ・木の小さな当たり）。ごく短く、小さく
	for i in 2:
		b = cut(src(LAB + ["decision44.mp3", "decision50.mp3"][i]), 0.0, 0.12)
		b = lowpass(b, 6000.0)
		fade_out(b, 0.05, 0.06)
		save("ui_select", i, b, 0.26)
	b = cut(src(LAB + "switch1.mp3"), 0.0, 0.17)
	fade_out(b, 0.09, 0.08)
	save("ui_open", 0, b, 0.3)
	b = pitch(cut(src(LAB + "decision44.mp3"), 0.0, 0.12), 0.72)
	fade_out(b, 0.06, 0.08)
	save("ui_back", 0, b, 0.26)
	b = buf(0.4)
	mix(b, cut(src(LAB + "electricity-switch1.mp3"), 0.0, 0.1), 0.0, 0.8)
	mix(b, cut(src(LAB + "decision7.mp3"), 0.0, 0.2), 0.035, 1.0)
	fade_out(b, 0.16, 0.14)
	save("ui_ok", 0, b, 0.36)
	b = cut(src(LAB + "cancel9.mp3"), 0.0, 0.3)
	fade_out(b, 0.16, 0.12)
	save("ui_fail", 0, b, 0.36)
	# 突風：野外の空き地で、ときどき吹く
	b = cut(src(LAB + "wind1.mp3"), 0.3, 4.3)
	for i in int(0.5 * RATE):
		b[i] *= float(i) / (0.5 * RATE)
	fade_out(b, 2.6, 1.3)
	save("wind", 0, b, 0.6)
	# 合図
	b = cut(src(LAB + "decision38.mp3"), 0.0, 0.3)
	fade_out(b, 0.12, 0.15)
	save("cue", 0, b, 0.55)
	_lab_moves()
	_lab_buttons()


# 足音・着地・風切り。参考にしたゲーム映像（一人称で棒を持って走り回る）の音を測って合わせた：
#   足音＝0.03〜0.04秒の柔らかい低い当たり（明るさの重心 120〜160Hz、250Hz以下が9割）。走ると0.29秒おき
#   振り＝0.1秒の「ブンッ」。0.08秒かけて強まり、すぐ切れる。重心 600〜760Hz、低音は2割
#   振り向き（持った物が視点と一緒に動く）＝0.26〜0.3秒の弱い低い風。重心 640Hz、低音7割。振りより20dB小さい
func _lab_moves() -> void:
	# 足音：見た目（明るい・角ばった・おもちゃっぽい町）に合わせて、やわらかい「トッ」にする（2026-10-15、聞き比べで決定）。
	# 畳を走る音の低い当たりに、上履きで走る音の軽い当たり（400Hz より上だけ）をうっすら重ねる（6種）
	var tatami := src(LAB + "dash-tatami1.mp3")
	var school := src(LAB + "dash-school1.mp3")
	var soft_at := [0.672, 0.910, 1.759, 1.968, 2.159, 2.788]
	var tap_at := [0.244, 0.967, 1.678, 1.917, 2.411, 2.660]
	for i in soft_at.size():
		var b := buf(0.24)
		mix(b, _step_hit(tatami, soft_at[i], 3000.0), 0.0, 1.0)
		mix(b, highpass(_step_hit(school, tap_at[i], 6000.0), 400.0), 0.0, 0.3)
		fade_out(b, 0.07, 0.07)
		save("step", i, b, 0.5)
	# 着地：畳の重い2歩を0.03秒ずらして重ね、下に重い「ドスッ」、上に土を踏む「ザッ」を足す（3種）。
	# 部品ごとに大きさをそろえて混ぜ、最後に音を詰めて厚くする（振れ幅は同じまま、聞こえが5〜6dB大きくなる）。
	# 前の、畳と上履きだけの着地は小さく軽かった（2026-10-17、4通りの聞き比べで決定）
	var heavy := [2.159, 3.945, 1.968, 0.672]
	var soil := src(LAB + "walk-soil1.mp3")
	var scuff_at := [0.61, 1.21, 2.4]
	for i in 3:
		var b := buf(0.45)
		mix(b, normalized(lowpass(pitch(_step_hit(tatami, heavy[i], 3000.0), 0.9), 3000.0)), 0.0, 1.0)
		mix(b, normalized(_step_hit(tatami, heavy[i + 1], 3000.0)), 0.03, 0.75)
		mix(b, normalized(lowpass(pitch(trim_head(src(IMPACT + "impactSoft_heavy_%03d.ogg" % i)), 0.9), 800.0)), 0.0, 0.8)
		var scuff := lowpass(trim_head(cut(soil, scuff_at[i] - 0.03, scuff_at[i] + 0.25), 0.1), 4000.0)
		fade_out(scuff, 0.18, 0.08)
		mix(b, normalized(scuff), 0.006, 1.0)
		fade_out(b, 0.22, 0.15)
		save("land", i, saturate(normalized(b), 2.5), 0.62)
	# 振る：剣・鞭・パンチの素振りを低くし、中音（300Hz〜1kHz あたり）に絞って、参考の「ブンッ」に寄せる（4種）
	# [素材, 高さ, これより低い音を削る Hz, これより高い音を削る Hz]
	var swings := [["sword-gesture2.mp3", 0.7, 300.0, 900.0], ["sword-gesture2.mp3", 0.8, 300.0, 1200.0],
		["whip-gesture1.mp3", 0.7, 200.0, 1200.0], ["punch-real-swing1.mp3", 0.8, 300.0, 2500.0]]
	for i in swings.size():
		var b := lowpass(highpass(pitch(trim_head(src(LAB + swings[i][0])), swings[i][1]), swings[i][2]), swings[i][3])
		fade_out(b, 0.08, 0.07)
		save("whoosh", i, b, 0.75)
	# 振り向く・大きく動かす：パンチ・キックの素振りを、低い風として長めに残す（3種）
	var soft := [["punch-real-swing1.mp3", 0.8], ["punch-real-swing1.mp3", 1.15], ["kick-real-swing3.mp3", 0.7]]
	for i in soft.size():
		var b := lowpass(highpass(pitch(trim_head(src(LAB + soft[i][0])), soft[i][1]), 300.0), 4000.0)
		fade_out(b, 0.22, 0.12)
		save("whoosh_soft", i, b, 0.5)



# 足音の素材から、at 秒の1歩を切り出す（頭の鳴っていない所を詰め、cutoff Hz より高い音を削る）。
# 素材は0.19秒おきに次の1歩が来るので、0.14秒までになめらかに消す（ぶつ切りや次の1歩の出だしが、重ねた音の終わりでノイズになった）
func _step_hit(from: PackedFloat32Array, at: float, cutoff: float) -> PackedFloat32Array:
	var b := trim_head(lowpass(cut(from, at - 0.04, at + 0.18), cutoff), 0.15)
	fade_out(b, 0.06, 0.08)
	return b

# ボタンに乗せる「カチ」（パソコンのマウス）と、押す「カシャッ」（カメラのシャッター。撮影所らしく）。
# 8通りの聞き比べで決めた（2026-10-17）。全部のボタンで鳴る（scripts/sfx.gd の _watch_button）
func _lab_buttons() -> void:
	var b := trim_head(lowpass(src(LAB + "click1.mp3"), 6000.0))
	fade_out(b, 0.04, 0.04)
	save("ui_hover", 0, b, 0.4)
	b = trim_head(lowpass(src(LAB + "camera-shutter2.mp3"), 9000.0))
	fade_out(b, 0.08, 0.06)
	save("ui_press", 0, b, 0.45)
	# メニュー（Escape の一時メニュー・各メニュー・台本）を開く＝ページをめくる、閉じる＝本を閉じる。
	# 前のスイッチ・決定音は浮いて聞こえた（2026-10-17、4通りの聞き比べで決定）
	var page := src(LAB + "page1.mp3")
	var peak := peak_time(page)
	b = lowpass(cut(page, peak - 0.18, peak + 0.2), 8000.0)
	for i in mini(int(0.03 * RATE), b.size()):
		b[i] *= float(i) / (0.03 * RATE)
	fade_out(b, 0.3, 0.08)
	save("menu_open", 0, b, 0.6)
	b = trim_head(lowpass(src(LAB + "book-close1.mp3"), 6000.0))
	fade_out(b, 0.09, 0.08)
	save("menu_close", 0, b, 0.6)


# 車輪のロボット（M02）が走る音：小さな車輪の転がる音＋モーターの「ウイーン」。2つを同じ大きさで重ねて鳴らす
# （聞き比べで、モーターを大きくした版に決めた。2026-10-17）。走っている間くり返し、速さで音量と高さを変える（features/motion_sounds.gd）
func _robot_roll() -> void:
	# 車輪：モノレールの走行音（タイヤの音）を1.6倍に上げて小さな車輪にし、150Hz以下と3.5kHz以上を削る
	var tire := cut(src(LAB + "monorail-driving1.mp3"), 10.0, 14.0)
	tire = lowpass(highpass(pitch(tire, 1.6), 150.0), 3500.0)
	save_loop("robot_tire", tire, 0.1, 0.4)
	# モーター：UVI の robot（Digital Motion Robot Slide）を鍵60で鳴らし、0.3〜1.3秒の所を使う
	var motor := cut(src(UVI_ROBOT), 0.3, 1.3)
	motor = lowpass(highpass(motor, 300.0), 5000.0)
	save_loop("robot_motor", motor, 0.1, 0.3)
	# 着地：重めの「ガサッ」。重い当たり（ドッ）に、土を踏む「ザッ」と、工具箱のがちゃつきを少し重ねる（3種）。
	# 部品ごとに大きさをそろえてから混ぜる。前の「ガタッ」は軽すぎた（2026-10-17、4通りの聞き比べで決定）。
	# 鳴らす時は、モーターの音が一瞬止まる（features/motion_sounds.gd）
	var tools := src(LAB + "tool-box1.mp3")
	var soil := src(LAB + "walk-soil1.mp3")
	var thud := normalized(lowpass(pitch(trim_head(src(IMPACT + "impactPunch_heavy_000.ogg")), 0.85), 1500.0))
	var scuff_at := [0.61, 1.21, 2.4]
	var rattle_at := [0.15, 0.55, 2.2]
	for i in 3:
		var b := buf(0.45)
		mix(b, thud, 0.0, 1.0)
		mix(b, normalized(lowpass(trim_head(cut(soil, scuff_at[i] - 0.03, scuff_at[i] + 0.25), 0.1), 5000.0)), 0.008, 1.0)
		mix(b, normalized(lowpass(highpass(trim_head(cut(tools, rattle_at[i], rattle_at[i] + 0.25), 0.1), 300.0), 2500.0)), 0.02, 0.12)
		fade_out(b, 0.25, 0.15)
		save("robot_land", i, b, 0.62)


# 爆発（火薬の量で3段階。空・本番以外は explosion_fizzle の「ぱふ」）。2026-10-17、聞き比べで決定。
# 前の爆発（爆発4＋大爆発の余韻）は、8割が150Hz以下の「ゴー」で、いちばん大きいのが0.6〜1秒後。一撃が無く、
# 低音の出ないスピーカーでは「ぱふっ」としか聞こえなかった。層を重ねて、鳴った瞬間がいちばん大きい音にする：
#   パン（爆発2の頭の高い所）＋ドン（キックを低く）＋胴鳴り（爆発3を早く減らす）＋ゴー（大爆発の低い余韻）
#   大から上は、撮影所の木片がカラカラ降る音（Kenney の木・板・軽い当たり＋崖の小石）、超大はシャー（シンバル）も
# 聞こえ（耳の重み・頭の1秒）は、ぱふ −19.5 → ふつう −17.5 → 大 −14 → 超大 −10.5dB くらいで、段階ごとに約3.5dB大きくする
func _explosions() -> void:
	var crack := normalized(highpass(_faded(trim_head(src(LAB + "bomb2.mp3")), 0.12, 0.08), 250.0))
	var punch := normalized(lowpass(pitch(trim_head(src(UVI_KIT + "kick.wav")), 0.6), 300.0))
	var body := normalized(_decayed(_faded(trim_head(src(LAB + "bomb3.mp3")), 0.9, 0.3), 0.35))
	var rumble := lowpass(_faded(cut(src(LAB + "big-explosion1.mp3"), 0.2, 2.4), 1.4, 0.8), 700.0)
	for i in mini(int(0.15 * RATE), rumble.size()):
		rumble[i] *= float(i) / (0.15 * RATE)
	rumble = normalized(rumble)
	var sizzle := normalized(highpass(_decayed(trim_head(src(UVI_KIT + "crash.wav")), 0.6), 2000.0))
	var snap := normalized(pitch(trim_head(src(UVI_KIT + "snare.wav")), 0.8))
	var pebbles := normalized(lowpass(cut(src(LAB + "cliff-stone-falls1.mp3"), 0.4, 2.4), 5000.0))
	for i in pebbles.size():
		pebbles[i] *= pow(1.0 - float(i) / pebbles.size(), 2.0)
	# ふつう：ドカンと短く
	var b := buf(2.2)
	mix(b, crack, 0.0, 0.9)
	mix(b, punch, 0.0, 1.0)
	mix(b, body, 0.005, 0.8)
	mix(b, rumble, 0.05, 0.35)
	save("explosion", 0, _boom_end(b, 1.3), 0.85)
	_drop_takes("explosion", 1)
	# 大：ドカン＋木片が降る（2種）
	for i in 2:
		b = buf(2.6)
		mix(b, crack, 0.0, 0.9)
		mix(b, punch, 0.0, 1.0)
		mix(b, body, 0.005, 0.8)
		mix(b, rumble, 0.05, 0.35)
		mix(b, _debris(7 + i, pebbles), 0.0, 1.0)
		save("explosion_big", i, _boom_end(b, 2.2), 0.85)
	# 超大：大きく長め＋木片＋シャー（2種）
	for i in 2:
		b = buf(3.2)
		mix(b, crack, 0.0, 0.9)
		mix(b, snap, 0.0, 0.4)
		mix(b, punch, 0.0, 1.0)
		mix(b, body, 0.005, 0.9)
		mix(b, rumble, 0.05, 0.6)
		mix(b, sizzle, 0.02, 0.25)
		mix(b, _debris(17 + i, pebbles), 0.0, 1.0)
		save("explosion_huge", i, _boom_end(b, 3.0), 0.9)


# 撮影所の木片が0.35〜1.8秒にばらばらと降る音（14個。後ほど小さく）と、小石のパラパラ
func _debris(seed_n: int, pebbles: PackedFloat32Array) -> PackedFloat32Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n
	var out := buf(3.2)
	var kinds := ["impactWood_light", "impactPlank_medium", "impactGeneric_light"]
	var times: Array[float] = []
	for k in 14:
		times.append(rng.randf_range(0.35, 1.8))
	times.sort()
	for t: float in times:
		var x := pitch(src(IMPACT + "%s_%03d.ogg" % [kinds[rng.randi_range(0, 2)], rng.randi_range(0, 4)]), rng.randf_range(0.85, 1.25))
		mix(out, normalized(x), t, 0.35 * rng.randf_range(0.35, 1.0) * (1.0 - 0.5 * (t - 0.35) / 1.45))
	mix(out, pebbles, 0.35, 0.35 * 0.5)
	return out


# 終わりの0.3秒を消し、音を詰めて厚くする（drive が大きいほど、振れ幅は同じまま聞こえが大きい）
func _boom_end(b: PackedFloat32Array, drive: float) -> PackedFloat32Array:
	var f := int(0.3 * RATE)
	for i in f:
		var u := float(i) / f
		b[b.size() - f + i] *= (1.0 - u) * (1.0 - u)
	return saturate(normalized(b), drive)


# fade_out の写し（元の波形を変えずに返す）
func _faded(b: PackedFloat32Array, start: float, dur: float) -> PackedFloat32Array:
	var out := b.duplicate()
	fade_out(out, start, dur)
	return out


# 指数で減らす（tau 秒で 1/e）
func _decayed(b: PackedFloat32Array, tau: float) -> PackedFloat32Array:
	var out := b.duplicate()
	for i in out.size():
		out[i] *= exp(-float(i) / (tau * RATE))
	return out


# 風切り：UVI の「Whooshes」から、音程の無い（風らしい）鍵だけを選び、高さを少し上げて短くする。
# 効果音ラボの素材から作った風切りより好まれた（2026-10-17、聞き比べ。「Whooshes らしさを残した」版）。
# 61鍵のうち、音程のある成分が強い鍵（電子音に聞こえる）は外した。振り向きの1種（鍵66）も、聞いて変だったので外した
func _uvi_whooshes() -> void:
	# [鍵, 高さ, これより低い音を削る Hz, これより高い音を削る Hz]
	var swings := [[38, 2.5, 300.0, 2500.0], [48, 2.5, 300.0, 8000.0], [54, 2.5, 300.0, 2500.0], [53, 3.0, 200.0, 1600.0]]
	for i in swings.size():
		save("whoosh", i, _uvi_whoosh(swings[i], 0.08, 0.1), 0.75)
	var soft := [[64, 1.0, 300.0, 8000.0], [57, 2.0, 200.0, 8000.0]]
	for i in soft.size():
		save("whoosh_soft", i, _uvi_whoosh(soft[i], 0.2, 0.2), 0.5)
	_drop_takes("whoosh", swings.size())
	_drop_takes("whoosh_soft", soft.size())


# 鍵の音を高さ r にし、帯域を絞り、いちばん大きい所から hold 秒のあと fade 秒で消す
func _uvi_whoosh(recipe: Array, hold: float, fade: float) -> PackedFloat32Array:
	var b := trim_head(pitch(src(UVI_WHOOSH + "k%d.wav" % recipe[0]), recipe[1]))
	var peak := peak_time(b)
	b = lowpass(highpass(b, recipe[2]), recipe[3])
	fade_out(b, peak + hold, fade)
	return b


# いちばん大きい所（0.01秒ごとの平均の強さ）の秒
func peak_time(b: PackedFloat32Array) -> float:
	var win := int(0.01 * RATE)
	var best := 0.0
	var at := 0
	var i := 0
	while i + win <= b.size():
		var power := 0.0
		for k in range(i, i + win):
			power += b[k] * b[k]
		if power > best:
			best = power
			at = i + win / 2
		i += win / 4
	return at / float(RATE)


# 同じ名前の、count 番目より後の古いテイクを消す（種類を減らした時に、前の音が残って鳴らないように）
func _drop_takes(name: String, count: int) -> void:
	if _only != "" and name != _only:
		return
	for n in range(count, 8):
		var path := ProjectSettings.globalize_path("%s%s_%d.res" % [_out, name, n])
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
			_report.append("SFX %s_%d を消した" % [name, n])


# 素材の長さと、音が鳴っている区間を表示する（耳で聞けない代わりの下調べ）
func _probe() -> void:
	# 「-- --probe=<フォルダ>」で、別の素材フォルダも調べられる
	var from := LAB
	for flag: String in OS.get_cmdline_user_args():
		if flag.begins_with("--probe="):
			from = flag.get_slice("=", 1)
	var dir := ProjectSettings.globalize_path(from)
	for name in DirAccess.get_files_at(dir):
		if not (name.ends_with(".mp3") or name.ends_with(".ogg")):
			continue
		var b := src(from + name)
		var parts: Array[String] = []
		for r: Vector2 in regions(b, 0.02, 0.06):
			parts.append("%.2f-%.2f" % [r.x, r.y])
		var loud := 0.0
		var cross := 0
		for i in range(1, b.size()):
			loud += b[i] * b[i]
			if (b[i] >= 0.0) != (b[i - 1] >= 0.0):
				cross += 1
		# 高さの目安＝ゼロをまたぐ回数から出した周波数
		print("PROBE %-34s %.2f秒  高さ%5dHz  %s" % [name, b.size() / float(RATE), int(cross * 0.5 / maxf(b.size() / float(RATE), 0.01)), " ".join(parts)])


# 音が鳴っている区間（秒）を返す。level より大きい所を、gap 秒以内の切れ目はつないで1区間にする
func regions(b: PackedFloat32Array, level: float, gap: float) -> Array:
	var out: Array = []
	var win := int(0.005 * RATE)
	var start := -1.0
	var last := -1.0
	var i := 0
	while i < b.size():
		var top := 0.0
		for k in range(i, mini(i + win, b.size())):
			top = maxf(top, absf(b[k]))
		var t := i / float(RATE)
		if top > level:
			if start < 0.0:
				start = t
			last = t + 0.005
		elif start >= 0.0 and t - last > gap:
			out.append(Vector2(start, last))
			start = -1.0
		i += win
	if start >= 0.0:
		out.append(Vector2(start, last))
	return out


# from 秒から to 秒までを切り出す
func cut(b: PackedFloat32Array, from: float, to: float) -> PackedFloat32Array:
	return b.slice(clampi(int(from * RATE), 0, b.size()), clampi(int(to * RATE), 0, b.size()))


# ---- 部品 ----

func buf(sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(sec * RATE))
	return b


# 素材を読み、モノラルの波形にする
func src(path: String) -> PackedFloat32Array:
	var full := ProjectSettings.globalize_path(path)
	var stream: AudioStream
	if full.ends_with(".mp3"):
		stream = AudioStreamMP3.load_from_file(full)
	elif full.ends_with(".wav"):
		stream = AudioStreamWAV.load_from_file(full)
	else:
		stream = AudioStreamOggVorbis.load_from_file(full)
	if stream == null:
		push_error("素材が読めない：" + full)
		return buf(0.1)
	var pb := stream.instantiate_playback()
	pb.start(0.0)
	var want := int(stream.get_length() * AudioServer.get_mix_rate())
	var out := PackedFloat32Array()
	while out.size() < want:
		var frames := pb.mix_audio(1.0, mini(4096, want - out.size()))
		if frames.is_empty():
			break
		for v: Vector2 in frames:
			out.append((v.x + v.y) * 0.5)
	if not is_equal_approx(AudioServer.get_mix_rate(), float(RATE)):
		out = pitch(out, AudioServer.get_mix_rate() / float(RATE))
	return out


# 高さを変える（1より大きいと高く短く）
func pitch(b: PackedFloat32Array, ratio: float) -> PackedFloat32Array:
	var n := int(b.size() / ratio)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var p := i * ratio
		var k := int(p)
		var f := p - k
		var a: float = b[k]
		var c: float = b[mini(k + 1, b.size() - 1)]
		out[i] = lerpf(a, c, f)
	return out


func lowpass(b: PackedFloat32Array, cutoff: float) -> PackedFloat32Array:
	var out := b.duplicate()
	var a := 1.0 - exp(-TAU * cutoff / RATE)
	# 2回かけて、切れ味を上げる
	for pass_n in 2:
		var y := 0.0
		for i in out.size():
			y += a * (out[i] - y)
			out[i] = y
	return out


func highpass(b: PackedFloat32Array, cutoff: float) -> PackedFloat32Array:
	var low := lowpass(b, cutoff)
	var out := b.duplicate()
	for i in out.size():
		out[i] -= low[i]
	return out


func mix(dst: PackedFloat32Array, s: PackedFloat32Array, at_sec: float, gain: float) -> void:
	var o := int(at_sec * RATE)
	for i in s.size():
		if o + i >= dst.size():
			break
		dst[o + i] += s[i] * gain


# start 秒から dur 秒かけて消し、その先は切る
func fade_out(b: PackedFloat32Array, start: float, dur: float) -> void:
	var s := int(start * RATE)
	var e := mini(int((start + dur) * RATE), b.size())
	for i in range(s, e):
		var u := float(i - s) / float(maxi(e - s, 1))
		b[i] *= (1.0 - u) * (1.0 - u)
	b.resize(e)


# つなぎ目が分からないよう、終わりの blend_sec 秒を頭へ重ねてから、くり返し再生の音として書き出す
func save_loop(name: String, b: PackedFloat32Array, level: float, blend_sec: float = 1.0) -> void:
	if _only != "" and name != _only:
		return
	var blend := int(blend_sec * RATE)
	var n := b.size() - blend
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = b[i]
	for i in blend:
		var u := float(i) / float(blend)
		out[i] = b[i] * u + b[n + i] * (1.0 - u)
	var power := 0.0
	for v in out:
		power += v * v
	var gain := level / maxf(sqrt(power / float(n)), 0.00001)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(out[i] * gain, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	ResourceSaver.save(wav, "%s%s_0.res" % [_out, name])
	wav.save_to_wav(ProjectSettings.globalize_path("res://../tools/diagnostics/sfx_preview/%s%s_0.wav" % ["local_" if _out == OUT_LOCAL else "", name]))
	_report.append("SFX %s_0  %.2f秒（くり返し）" % [name, n / float(RATE)])


func save(name: String, index: int, b: PackedFloat32Array, peak: float) -> void:
	if _only != "" and name != _only and not (_only == "tape_" and name.begins_with("tape_")):
		return
	# 頭の無音を詰め、音量をそろえ、出だしのプチ音を消す
	var first := 0
	while first < b.size() - 1 and absf(b[first]) < 0.004:
		first += 1
	b = b.slice(maxi(first - 8, 0))
	var top := 0.0001
	for v in b:
		top = maxf(top, absf(v))
	var bytes := PackedByteArray()
	bytes.resize(b.size() * 2)
	for i in b.size():
		var v: float = b[i] / top * peak * minf(i / 24.0, 1.0)
		bytes.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	ResourceSaver.save(wav, "%s%s_%d.res" % [_out, name, index])
	var tag := "local_" if _out == OUT_LOCAL else ""
	wav.save_to_wav(ProjectSettings.globalize_path("res://../tools/diagnostics/sfx_preview/%s%s_%d.wav" % [tag, name, index]))
	_report.append("SFX %s_%d  %.2f秒" % [name, index, b.size() / float(RATE)])
