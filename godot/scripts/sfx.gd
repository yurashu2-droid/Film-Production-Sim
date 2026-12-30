extends Node
## フリーSE素材・加工音と、既存の仮の合成音を再生するシングルトン (autoload "Sfx")
const SAMPLED_SFX := {
	"clap": preload("res://assets/audio/clapper_wood.tres"),
	"site_gust_warning": preload("res://assets/audio/site_gust.res"),
}
# 無料素材を加工した音（tools/build_sfx.gd が書き出す）。同じ名前の別テイクから、鳴らすたびに1つ選ぶ。
# 先に sfx_local（再配布できない素材から作った音。公開リポジトリには無い）を探し、無ければ sfx、
# それも無ければコードで合成した仮の音を使う
const SAMPLE_DIRS := ["res://assets/audio/sfx_local/", "res://assets/audio/sfx/"]
const SAMPLE_NAMES := ["pickup", "drop", "thump", "load", "fix", "unfix", "gate", "bump", "engine", "explosion",
	"explosion_fizzle", "roar", "countdown", "countdown_go", "success_fanfare", "ui_ok", "ui_fail", "cue",
	"ui_select", "ui_open", "ui_back", "wind", "fuse", "applause", "phone_ring", "step", "land", "whoosh", "whoosh_soft",
	"ui_hover", "ui_press", "robot_tire", "robot_motor", "robot_land", "menu_open", "menu_close",
	"explosion_big", "explosion_huge",
	"rig_ding1", "rig_ding2", "rig_ding3", "rig_ding4", "rig_ding5", "rig_ding6", "rig_tick", "rig_wind", "rig_punch", "rig_lever", "rig_rewind", "rig_horn",
	"crowd_oh", "crowd_hm", "crowd_aww", "tape_rip", "tape_boing", "tape_burst", "glass_break", "bottle_break"]
const MAX_TAKES := 6
# UVI の音色で作った曲（tools/bgm/bgm.py → godot/tools/build_music.gd）。UVI の利用条件で、音そのものの再配布はできないので
# 公開リポジトリには無い（.gitignore 済み）。無い環境では、その曲は鳴らない（合成音の曲だけになる）
const LOCAL_MUSIC_DIR := "res://assets/audio/music_local/"
const LOCAL_MUSIC := ["title", "office", "prep"]       # music_<名前> として読む（事務所・準備の曲は features/place_music.gd が鳴らす）
# 曲ごとの音量の補正（dB）。UVI の曲は合成の曲より大きく作ってあるので、ここで下げる
const MUSIC_TRIM := {"music_title": -8.0, "music_office": -7.0, "music_prep": -7.0}      # 遊んでいる間の曲は、会話と物の音の下に敷く
const GameSettings := preload("res://scripts/game_settings.gd")
# 無ければ代わりに鳴らす音（爆発の段階：大・超大 → ふつう）
# 仕掛けの音（features/contraptions.gd・rig_run.gd）は UVI の音色で作ってあるので、公開リポジトリには無い
const ALIASES := {"explosion_big": "explosion", "explosion_huge": "explosion",
	"rig_ding1": "ui_select", "rig_ding2": "ui_select", "rig_ding3": "ui_select", "rig_ding4": "ui_select", "rig_ding5": "ui_select", "rig_ding6": "ui_select",
	"rig_tick": "ui_hover", "rig_wind": "unfix", "rig_punch": "whoosh", "rig_lever": "gate", "rig_rewind": "whoosh_soft", "rig_horn": "cue",
	"crowd_oh": "ui_select", "crowd_hm": "ui_hover", "crowd_aww": "ui_back"}      # 野次馬の声（features/onlookers.gd）。声の素材は CapCut の読み上げなので、公開リポジトリには無い
# 合図や画面の音は、高さを変えると違う音に聞こえるので変えない
const FIXED_PITCH := ["countdown", "countdown_go", "success_fanfare", "ui_ok", "ui_fail", "cue", "engine", "ui_select", "ui_open", "ui_back", "ui_hover", "ui_press", "menu_open", "menu_close",
	"rig_ding1", "rig_ding2", "rig_ding3", "rig_ding4", "rig_ding5", "rig_ding6"]
const PITCH_SPREAD := 0.06       # 鳴らすたびに高さを少しだけ変える（同じ音の繰り返しに聞こえないように）
# 画面のボタン：全部のボタンで、マウスを乗せると「カチ」（ui_hover）、押すと「カシャッ」（ui_press）。
# 自分で別の音を鳴らすボタンは、set_meta("own_sfx", true) を付けると鳴らさない
const HOVER_DB := -10.0
const PRESS_DB := -6.0

signal played(sound: String, position: Variant)
signal music_changed(track: String)

const RATE: int = 22050
const MAX_ONESHOTS: int = 40
const MUSIC_DB: float = 0.0
const SILENT_DB: float = -60.0

var muted: bool = false
# 場所ごとの音の高さ：呼ぶと、その場所で鳴る音の高さの倍率が返る関数（スロー光線の中は低く。features/slow_ray.gd が入れる）
var pitch_zone: Callable
var synth_ms: int = 0

var _streams: Dictionary = {}
var _takes: Dictionary = {}      # 名前 → [別テイクの音, ...]
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _warned: Dictionary = {}
var _oneshots: Array[Node] = []
var _music_players: Array[AudioStreamPlayer] = []
var _music_cur: int = 0
var _music_name: String = ""
var _music_tween: Tween = null
var _amb_players: Array[AudioStreamPlayer] = []
var _amb_cur := 0
var _amb_name := ""
var _amb_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameSettings.apply_saved()      # 音の流れ（Music・SFX）を作り、保存した音量と全画面を戻す
	for i in 2:
		var mp: AudioStreamPlayer = AudioStreamPlayer.new()
		mp.volume_db = SILENT_DB
		mp.bus = "Music"
		add_child(mp)
		_music_players.append(mp)
	for i in 2:
		var ap := AudioStreamPlayer.new()
		ap.volume_db = SILENT_DB
		ap.bus = "SFX"
		add_child(ap)
		_amb_players.append(ap)
	resynthesize()
	get_tree().node_added.connect(_watch_button)


func resynthesize() -> void:
	var t0: int = Time.get_ticks_msec()
	_rng.seed = 20240607
	_streams.clear()
	_synth_sfx()
	_streams.merge(SAMPLED_SFX, true)
	_streams["clapper"] = _led_in(SAMPLED_SFX["clap"], 0.03)
	_takes.clear()
	for sound: String in SAMPLE_NAMES:
		for dir: String in SAMPLE_DIRS:
			var list: Array = []
			for n in MAX_TAKES:
				var path := "%s%s_%d.res" % [dir, sound, n]
				if not ResourceLoader.exists(path):
					break
				list.append(load(path))
			if not list.is_empty():
				_takes[sound] = list
				_streams[sound] = list[0]
				break
	# 段階のある音は、上の段階の音が無い環境では、ふつうの音で鳴らす
	for alias: String in ALIASES:
		if not _streams.has(alias) and _streams.has(ALIASES[alias]):
			_streams[alias] = _streams[ALIASES[alias]]
			if _takes.has(ALIASES[alias]):
				_takes[alias] = _takes[ALIASES[alias]]
	_synth_music()
	_load_local_music()
	synth_ms = Time.get_ticks_msec() - t0


# 画面に出たボタンに、乗せる・押す音を付ける
func _watch_button(node: Node) -> void:
	if not node is BaseButton or node.has_meta("ui_sfx"):
		return
	node.set_meta("ui_sfx", true)
	var b := node as BaseButton
	b.mouse_entered.connect(func() -> void:
		if not b.disabled and not b.has_meta("own_sfx"):
			play("ui_hover", null, HOVER_DB))
	b.pressed.connect(func() -> void:
		if not b.has_meta("own_sfx"):
			play("ui_press", null, PRESS_DB))


# ---------------------------------------------------------------- public API

func has_sound(sound: String) -> bool:
	return _streams.has(sound)


func get_stream(sound: String) -> AudioStreamWAV:
	return _streams.get(sound) as AudioStreamWAV


func current_music() -> String:
	return _music_name


# 頭に短い無音を足した写し。再生の出だしの 0.01 秒は、エンジンが音量をなめらかに上げるので、
# そこに「カッ」が固まっている音は頭が削れて、こもって小さく聞こえる（カチンコで -2dB が -21dB になっていた）
func _led_in(from: AudioStreamWAV, sec: float) -> AudioStreamWAV:
	var out: AudioStreamWAV = from.duplicate()
	var quiet := PackedByteArray()
	quiet.resize(int(from.mix_rate * sec) * (4 if from.stereo else 2))      # 16 ビット
	out.data = quiet + from.data
	return out


func play(sound: String, position: Variant = null, volume_db: float = 0.0) -> void:
	if not _streams.has(sound):
		if not _warned.has(sound):
			_warned[sound] = true
			push_warning("Sfx: unknown sound '%s'" % sound)
		return
	played.emit(sound, position)
	if muted or not is_inside_tree():
		return
	if _oneshots.size() >= MAX_ONESHOTS:
		var oldest: Node = _oneshots.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	var stream: AudioStreamWAV = _streams[sound]
	var pitch := 1.0
	if _takes.has(sound):
		var list: Array = _takes[sound]
		stream = list[randi() % list.size()]
		if sound not in FIXED_PITCH:
			pitch = randf_range(1.0 - PITCH_SPREAD, 1.0 + PITCH_SPREAD)
	if position is Vector3 and pitch_zone.is_valid():
		pitch *= float(pitch_zone.call(position))
	if position is Vector3:
		var p3: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p3.stream = stream
		p3.pitch_scale = pitch
		p3.volume_db = volume_db
		p3.bus = "SFX"
		p3.unit_size = 8.0
		p3.max_distance = 60.0
		add_child(p3)
		p3.global_position = position as Vector3
		p3.finished.connect(_on_oneshot_finished.bind(p3))
		_oneshots.append(p3)
		p3.play()
	else:
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.stream = stream
		p.pitch_scale = pitch
		p.volume_db = volume_db
		p.bus = "SFX"
		add_child(p)
		p.finished.connect(_on_oneshot_finished.bind(p))
		_oneshots.append(p)
		p.play()


# 環境音（場所の音）。ずっと小さく鳴らし、場所が変わったらゆっくり入れ替える。"" で止める
func play_ambience(track: String, volume_db: float = -6.0, fade_sec: float = 1.5) -> void:
	if track == _amb_name:
		return
	_amb_name = track
	if muted or not is_inside_tree():
		return
	if _amb_tween != null and _amb_tween.is_valid():
		_amb_tween.kill()
	var old: AudioStreamPlayer = _amb_players[_amb_cur]
	_amb_cur = 1 - _amb_cur
	var nw: AudioStreamPlayer = _amb_players[_amb_cur]
	nw.stop()
	_amb_tween = create_tween()
	_amb_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_amb_tween.set_parallel(true)
	if track != "" and _streams.has(track):
		nw.stream = _streams[track]
		nw.volume_db = SILENT_DB
		nw.play()
		_amb_tween.tween_property(nw, "volume_db", volume_db, fade_sec)
	if old.playing:
		_amb_tween.tween_property(old, "volume_db", SILENT_DB, fade_sec)
		_amb_tween.chain().tween_callback(old.stop)


func play_music(track: String, fade_sec: float = 0.4) -> void:
	if not _streams.has(track):
		if not _warned.has(track):
			_warned[track] = true
			push_warning("Sfx: unknown music '%s'" % track)
		return
	var same: bool = track == _music_name
	_music_name = track
	music_changed.emit(track)
	if muted or not is_inside_tree():
		return
	if same and _music_players[_music_cur].playing:
		return
	_kill_music_tween()
	var old: AudioStreamPlayer = _music_players[_music_cur]
	_music_cur = 1 - _music_cur
	var nw: AudioStreamPlayer = _music_players[_music_cur]
	nw.stop()
	nw.stream = _streams[track]
	var target_db: float = MUSIC_DB + float(MUSIC_TRIM.get(track, 0.0))
	nw.volume_db = SILENT_DB if fade_sec > 0.0 else target_db
	nw.play()
	if fade_sec <= 0.0:
		old.stop()
		return
	_music_tween = create_tween()
	_music_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_music_tween.set_parallel(true)
	_music_tween.tween_property(nw, "volume_db", target_db, fade_sec)
	if old.playing:
		_music_tween.tween_property(old, "volume_db", SILENT_DB, fade_sec)
		_music_tween.chain().tween_callback(old.stop)


func stop_music(fade_sec: float = 0.6) -> void:
	_music_name = ""
	music_changed.emit("")
	_kill_music_tween()
	if not is_inside_tree():
		return
	var cur: AudioStreamPlayer = _music_players[_music_cur]
	var other: AudioStreamPlayer = _music_players[1 - _music_cur]
	other.stop()
	if fade_sec <= 0.0 or not cur.playing:
		cur.stop()
		return
	_music_tween = create_tween()
	_music_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_music_tween.tween_property(cur, "volume_db", SILENT_DB, fade_sec)
	_music_tween.tween_callback(cur.stop)


func silence_all() -> void:
	_kill_music_tween()
	_music_name = ""
	for mp in _music_players:
		mp.stop()
	_amb_name = ""
	for ap in _amb_players:
		ap.stop()
	for n in _oneshots:
		if is_instance_valid(n):
			n.call("stop")
			n.queue_free()
	_oneshots.clear()


# ゲームを閉じるとき：鳴っている音を全部止めて、音の処理（別の流れで動いている）が手放すまで、ほんの少し待つ。
# 鳴らしたまま閉じると、再生中の音が使い終わっていない資源として残り、終了時のエラーになる
func _exit_tree() -> void:
	silence_all()
	for mp in _music_players:
		mp.stream = null
	for ap in _amb_players:
		ap.stream = null
	OS.delay_msec(200)      # 機械が混んでいても、音の処理が一巡するまで


# ---------------------------------------------------------------- internals

func _kill_music_tween() -> void:
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = null


func _on_oneshot_finished(p: Node) -> void:
	_oneshots.erase(p)
	if is_instance_valid(p):
		p.queue_free()


func _buf(sec: float) -> PackedFloat32Array:
	var b: PackedFloat32Array = PackedFloat32Array()
	b.resize(int(sec * RATE))
	return b


func _midi(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)


## 正弦+倍音。tau>0で指数減衰、f1<0で周波数固定、wrapでループ末尾を先頭へ回り込ませる
func _tone(buf: PackedFloat32Array, t0: float, dur: float, f0: float, amp: float,
		atk: float = 0.01, rel: float = 0.05, tau: float = 0.0, f1: float = -1.0,
		h2: float = 0.0, h3: float = 0.0, wrap: bool = false) -> void:
	var n: int = buf.size()
	var i0: int = int(t0 * RATE)
	var cnt: int = int(dur * RATE)
	var ph: float = 0.0
	var fe: float = f0 if f1 < 0.0 else f1
	var inv_sr: float = 1.0 / RATE
	for i in cnt:
		var t: float = i * inv_sr
		var f: float = f0 + (fe - f0) * (float(i) / cnt)
		ph += TAU * f * inv_sr
		var env: float = 1.0
		if atk > 0.0 and t < atk:
			env = t / atk
		if rel > 0.0 and dur - t < rel:
			env *= maxf(0.0, (dur - t) / rel)
		if tau > 0.0:
			env *= exp(-t / tau)
		var v: float = sin(ph)
		if h2 != 0.0:
			v += h2 * sin(2.0 * ph)
		if h3 != 0.0:
			v += h3 * sin(3.0 * ph)
		var idx: int = i0 + i
		if wrap:
			idx = idx % n
		elif idx >= n:
			break
		buf[idx] += v * env * amp


## ローパスノイズ。lp: 0..1 (小さいほど低域)
func _noise(buf: PackedFloat32Array, t0: float, dur: float, amp: float, lp: float,
		atk: float = 0.002, tau: float = 0.1) -> void:
	var n: int = buf.size()
	var i0: int = int(t0 * RATE)
	var cnt: int = int(dur * RATE)
	var y: float = 0.0
	var inv_sr: float = 1.0 / RATE
	var tail: float = minf(0.01, dur * 0.5)
	for i in cnt:
		var idx: int = i0 + i
		if idx >= n:
			break
		var t: float = i * inv_sr
		y += lp * (_rng.randf_range(-1.0, 1.0) - y)
		var env: float = exp(-t / tau)
		if atk > 0.0 and t < atk:
			env *= t / atk
		if dur - t < tail:
			env *= (dur - t) / tail
		buf[idx] += y * env * amp


func _finish(buf: PackedFloat32Array, peak: float, loop: bool = false) -> AudioStreamWAV:
	var n: int = buf.size()
	var mx: float = 0.0001
	for i in n:
		var a: float = absf(buf[i])
		if a > mx:
			mx = a
	var k: float = peak / mx
	var fade: int = 0 if loop else mini(110, n / 4)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		var v: float = buf[i] * k
		if i >= n - fade:
			v *= float(n - 1 - i) / fade
		bytes.encode_s16(i * 2, clampi(int(v * 32767.0), -32767, 32767))
	var s: AudioStreamWAV = AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = bytes
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = n
	return s


func _synth_sfx() -> void:
	var b: PackedFloat32Array

	# explosion
	b = _buf(2.2)
	_tone(b, 0.0, 2.2, 90.0, 1.0, 0.004, 0.4, 0.6, 35.0, 0.3, 0.0)
	_tone(b, 0.0, 1.2, 55.0, 0.5, 0.01, 0.3, 0.3, 30.0)
	_noise(b, 0.0, 2.2, 1.4, 0.07, 0.006, 0.55)
	_noise(b, 0.0, 0.8, 0.5, 0.25, 0.003, 0.15)
	_noise(b, 0.0, 0.07, 0.6, 0.9, 0.0, 0.015)
	_streams["explosion"] = _finish(b, 0.85)

	# roar：怪獣の鳴き声。低いうなりが揺れながら下がる
	b = _buf(1.7)
	var ph1 := 0.0
	var ph2 := 0.0
	for i in b.size():
		var tr: float = float(i) / RATE
		var u: float = tr / 1.7
		var f0: float = lerpf(150.0, 62.0, u * u) * (1.0 + 0.06 * sin(tr * 31.0))
		ph1 = fmod(ph1 + f0 / RATE, 1.0)
		ph2 = fmod(ph2 + f0 * 1.51 / RATE, 1.0)
		var growl: float = (ph1 * 2.0 - 1.0) * 0.6 + (ph2 * 2.0 - 1.0) * 0.3
		var rasp: float = 0.55 + 0.45 * sin(tr * TAU * 27.0)
		var envr: float = minf(tr / 0.12, 1.0) * minf((1.7 - tr) / 0.5, 1.0)
		b[i] += growl * rasp * envr
	_noise(b, 0.0, 1.5, 0.35, 0.12, 0.08, 0.6)
	_streams["roar"] = _finish(b, 0.8)

	# explosion_fizzle
	b = _buf(0.6)
	_noise(b, 0.0, 0.55, 0.8, 0.45, 0.02, 0.2)
	_tone(b, 0.0, 0.5, 1400.0, 0.25, 0.02, 0.15, 0.25, 350.0)
	_streams["explosion_fizzle"] = _finish(b, 0.5)

	# phone_ring（仮の合成音）：黒電話のベル。2つの高い音を速く打ち分けて、ジリリリと鳴らす
	b = _buf(0.9)
	for k in 36:
		_tone(b, k * 0.022, 0.03, 1300.0 if k % 2 == 0 else 1650.0, 0.7, 0.001, 0.02, 0.018, -1.0, 0.25, 0.1)
	_streams["phone_ring"] = _finish(b, 0.5)

	# applause（仮の合成音。素材の拍手が見つかるまで。sfx_local / sfx に applause_0 を置けば、そちらが鳴る）
	# 数十人の手拍子：短い破裂音を、始めは密に・だんだんまばらに散らし、弱いざわめきを重ねる
	b = _buf(2.6)
	for k in 340:
		var at: float = 2.4 * pow(_rng.randf(), 1.6)
		_noise(b, at, 0.022, _rng.randf_range(0.35, 1.0), _rng.randf_range(0.55, 0.95), 0.0, _rng.randf_range(0.004, 0.009))
	_noise(b, 0.0, 2.6, 0.12, 0.25, 0.08, 1.2)
	_streams["applause"] = _finish(b, 0.55)

	# clap
	b = _buf(0.12)
	_noise(b, 0.0, 0.03, 1.0, 0.85, 0.0, 0.006)
	_noise(b, 0.045, 0.06, 0.9, 0.6, 0.0, 0.015)
	_tone(b, 0.045, 0.05, 900.0, 0.2, 0.0, 0.02, 0.015)
	_streams["clap"] = _finish(b, 0.8)

	# pickup
	b = _buf(0.08)
	_tone(b, 0.0, 0.08, 600.0, 1.0, 0.008, 0.03, 0.0, 900.0, 0.1)
	_streams["pickup"] = _finish(b, 0.5)

	# drop
	b = _buf(0.12)
	_tone(b, 0.0, 0.12, 140.0, 1.0, 0.003, 0.02, 0.035, 70.0)
	_noise(b, 0.0, 0.03, 0.2, 0.2, 0.0, 0.01)
	_streams["drop"] = _finish(b, 0.6)

	# fix / unfix
	b = _buf(0.25)
	for j in 4:
		var t: float = j * 0.065
		_noise(b, t, 0.03, 0.9, 0.55, 0.0, 0.006)
		_tone(b, t, 0.03, 1800.0 + j * 120.0, 0.25, 0.0, 0.01, 0.008)
	_streams["fix"] = _finish(b, 0.6)
	b = _buf(0.25)
	for j in 4:
		var t: float = j * 0.065
		_noise(b, t, 0.035, 0.9, 0.25, 0.0, 0.008)
		_tone(b, t, 0.035, 900.0 - j * 80.0, 0.3, 0.0, 0.012, 0.01)
	_streams["unfix"] = _finish(b, 0.6)

	# ui_ok
	b = _buf(0.35)
	_tone(b, 0.0, 0.2, _midi(76.0), 0.8, 0.005, 0.08, 0.1, -1.0, 0.2, 0.05)
	_tone(b, 0.1, 0.25, _midi(83.0), 0.8, 0.005, 0.1, 0.12, -1.0, 0.2, 0.05)
	_streams["ui_ok"] = _finish(b, 0.5)

	# ui_fail
	b = _buf(0.4)
	_tone(b, 0.0, 0.2, _midi(62.0), 0.8, 0.01, 0.06, 0.0, -1.0, 0.4, 0.25)
	_tone(b, 0.18, 0.22, _midi(55.0), 0.8, 0.01, 0.1, 0.0, -1.0, 0.4, 0.25)
	_streams["ui_fail"] = _finish(b, 0.45)

	# cue
	b = _buf(0.3)
	_tone(b, 0.0, 0.3, 1320.0, 0.8, 0.003, 0.05, 0.07, -1.0, 0.25, 0.0)
	_tone(b, 0.0, 0.3, 1320.0 * 2.76, 0.2, 0.003, 0.05, 0.03)
	_streams["cue"] = _finish(b, 0.5)

	# countdown
	b = _buf(0.12)
	_tone(b, 0.0, 0.12, 880.0, 1.0, 0.004, 0.02)
	_streams["countdown"] = _finish(b, 0.5)
	b = _buf(0.4)
	_tone(b, 0.0, 0.4, 1320.0, 1.0, 0.004, 0.06)
	_streams["countdown_go"] = _finish(b, 0.55)

	# success_fanfare
	b = _buf(1.8)
	var melody: Array = [[0.0, 0.2, 72.0], [0.2, 0.2, 76.0], [0.4, 0.2, 79.0], [0.6, 0.2, 76.0], [0.85, 0.95, 84.0]]
	for nt in melody:
		var ts: float = nt[0]
		var d: float = nt[1]
		var m: float = nt[2]
		_tone(b, ts, d + 0.05, _midi(m), 0.7, 0.01, 0.05, 0.0, -1.0, 0.3, 0.12)
		_tone(b, ts, d + 0.05, _midi(m - 4.0), 0.35, 0.01, 0.05, 0.0, -1.0, 0.2, 0.0)
	_tone(b, 0.85, 0.95, _midi(79.0), 0.4, 0.01, 0.5, 0.0, -1.0, 0.2, 0.0)
	_tone(b, 0.85, 0.95, _midi(60.0), 0.4, 0.01, 0.5, 0.0, -1.0, 0.3, 0.0)
	_streams["success_fanfare"] = _finish(b, 0.7)

	# thump
	b = _buf(0.2)
	_tone(b, 0.0, 0.2, 100.0, 0.7, 0.002, 0.03, 0.05, 55.0)
	_noise(b, 0.0, 0.2, 1.0, 0.12, 0.002, 0.05)
	_streams["thump"] = _finish(b, 0.7)

	# coin_drain（仮の合成音。お金が一気に出ていく「チャリーン……」：高い鈴が2つ鳴って、低く落ちていく）
	b = _buf(1.6)
	_tone(b, 0.0, 0.5, _midi(93.0), 0.6, 0.002, 0.1, 0.12, -1.0, 0.0, 0.3)
	_tone(b, 0.09, 0.6, _midi(98.0), 0.55, 0.002, 0.1, 0.15, -1.0, 0.0, 0.3)
	for k in 7:
		_tone(b, 0.25 + k * 0.13, 0.25, _midi(88.0 - k * 3.0), 0.3, 0.002, 0.08, 0.06, -1.0, 0.0, 0.4)
	_tone(b, 0.45, 1.1, _midi(62.0), 0.45, 0.02, 0.3, 0.0, _midi(46.0), 0.3, 0.0)
	_streams["coin_drain"] = _finish(b, 0.55)

	# spray_hiss（仮の合成音。スプレー缶の「シューッ」：高い音だけを残した雑音。吹いている間、繰り返し鳴らす）
	b = _buf(0.3)
	_noise(b, 0.0, 0.3, 0.8, 0.92, 0.02, 2.0)
	_streams["spray_hiss"] = _finish(b, 0.35)


func _load_local_music() -> void:
	for name: String in LOCAL_MUSIC:
		var path := LOCAL_MUSIC_DIR + name + ".res"
		if ResourceLoader.exists(path):
			_streams["music_" + name] = load(path)


func _synth_music() -> void:
	var b: PackedFloat32Array

	# --- confession: 3/4 waltz arpeggio, 4 bars of 2 s
	b = _buf(8.0)
	var beat: float = 2.0 / 3.0
	var chords: Array = [[48, 52, 55, 60], [45, 52, 57, 60], [41, 48, 53, 57], [43, 50, 55, 59]]
	var pat: Array = [0, 1, 2, 3, 2, 1]
	for bar in 4:
		var ch: Array = chords[bar]
		for j in 6:
			var m: float = ch[pat[j]]
			_tone(b, bar * 2.0 + j * beat * 0.5, 0.55, _midi(m), 0.5, 0.02, 0.3, 0.0, -1.0, 0.25, 0.08, true)
		_tone(b, bar * 2.0, 2.0, _midi(float(ch[0]) - 12.0), 0.3, 0.05, 0.5, 0.0, -1.0, 0.15, 0.0, true)
	var mel: Array = [[0, 2, 76], [2, 1, 74], [3, 2, 72], [5, 1, 69], [6, 2, 72], [8, 1, 69], [9, 2, 71], [11, 1, 74]]
	for nt in mel:
		var ts: float = float(nt[0]) * beat
		var d: float = float(nt[1]) * beat
		_tone(b, ts, d, _midi(float(nt[2])), 0.6, 0.06, 0.25, 0.0, -1.0, 0.2, 0.05, true)
	_streams["music_confession"] = _finish(b, 0.25, true)

	# --- reunion: 4/4, 0.5 s beat
	b = _buf(8.0)
	var pads: Array = [[53, 57, 60], [55, 59, 62], [52, 55, 59], [57, 60, 64]]
	for bar in 4:
		var ch: Array = pads[bar]
		for m in ch:
			_tone(b, bar * 2.0, 2.3, _midi(float(m)), 0.35, 0.35, 0.5, 0.0, -1.0, 0.25, 0.1, true)
		_tone(b, bar * 2.0, 2.0, _midi(float(ch[0]) - 24.0), 0.5, 0.05, 0.4, 0.0, -1.0, 0.2, 0.0, true)
		for j in 8:
			var m2: float = ch[j % 3] + 12.0
			_tone(b, bar * 2.0 + j * 0.25, 0.3, _midi(m2), 0.18, 0.01, 0.15, 0.0, -1.0, 0.2, 0.0, true)
	var mel2: Array = [[0, 1, 69], [1, 1, 72], [2, 1, 74], [3, 1, 77], [4, 1, 71], [5, 1, 74], [6, 1, 76], [7, 1, 79],
		[8, 1, 76], [9, 1, 79], [10, 1, 83], [11, 1, 79], [12, 1, 72], [13, 1, 76], [14, 2, 81]]
	for nt in mel2:
		_tone(b, float(nt[0]) * 0.5, float(nt[1]) * 0.5 + 0.1, _midi(float(nt[2])), 0.55, 0.03, 0.2, 0.0, -1.0, 0.25, 0.08, true)
	for bt in [0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0]:
		var tt: float = bt  # 1秒間隔のティンパニ
		_tone(b, tt, 0.6, 110.0, 0.7, 0.003, 0.1, 0.18, 65.0, 0.0, 0.0, true)
	_streams["music_reunion"] = _finish(b, 0.25, true)

	# --- tension: 周期が8秒に収まる周波数のドローン + 遅いトレモロ
	b = _buf(8.0)
	_tone(b, 0.0, 8.0, 55.0, 0.8, 0.0, 0.0, 0.0, -1.0, 0.4, 0.2, true)
	_tone(b, 0.0, 8.0, 55.125, 0.6, 0.0, 0.0, 0.0, -1.0, 0.3, 0.0, true)
	_tone(b, 0.0, 8.0, 82.5, 0.3, 0.0, 0.0, 0.0, -1.0, 0.2, 0.0, true)
	_tone(b, 0.0, 8.0, 116.5, 0.12, 0.0, 0.0, 0.0, -1.0, 0.0, 0.0, true)
	var nb: int = b.size()
	for i in nb:
		b[i] *= 0.7 + 0.3 * sin(TAU * 4.0 * i / nb)
	_streams["music_tension"] = _finish(b, 0.22, true)
