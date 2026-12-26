extends RefCounted
## テイク確認の部品（hud.gd の _build_result が使う）。
## 撮影カメラの本物の映像から撮ったコマを、フィルムに並べる。場面ごとに、コマの角へ赤いペンで小さく ○ か ×。
## 景色の上にじかに置く（枠・紙・台で包まない）。

const RED := Color("e8392d")


# 景色の上にじかに書く字：黒い縁取りで読めるように
static func outlined_theme() -> Theme:
	var th := Theme.new()
	th.set_constant("outline_size", "Label", 6)
	th.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.85))
	return th


# 撮影中に控えたコマから、場面ごとの1コマを選ぶ。
# 成立した場面は成立した瞬間のコマ、そうでない場面はテイクの尺を場面の数で割った真ん中あたりのコマ
static func pick_stills(frames: Array, passed_at: Dictionary, scenes: int, dur: float) -> Array:
	var out: Array = []
	for i in scenes:
		if passed_at.has(i):
			out.append(passed_at[i])
			continue
		var want := dur * (float(i) + 0.5) / float(maxi(scenes, 1))
		var best: Texture2D = null
		var gap := INF
		for f: Array in frames:
			var d: float = absf(float(f[0]) - want)
			if d < gap:
				gap = d
				best = f[1]
		out.append(best)
	return out


# フィルムの1コマ分（上下の送り穴つき）。隣どうしを並べると、1本のフィルムになる
class Cell extends Control:
	const RED := Color("e8392d")
	static var clock := 0.0     # 印を描く動きの時計（秒。hud.gd が毎コマ進める。中身を作り直しても、続きから描ける）
	var still: Texture2D
	var ok := false
	var number := 1
	var pen := 1.0              # 赤ペンの印を、どこまで描いたか（0〜1）
	var big := false            # 丸を大きくして、中に「OK」（撮れた瞬間に飛び出すコマ。features/scene_ok.gd）
	var word := 1.0             # 「OK」の字が入る具合（0〜1）
	var flash := 0.0            # シャッターの光
	var since := -1.0           # 印を描き始める時刻（clock の秒）。-1＝はじめから描いてある
	var _heard := false

	# テイク確認が開いた時：この時刻から、赤ペンで印を付ける
	func ink_from(at: float) -> Control:
		since = at
		pen = 0.0
		return self

	func _process(_delta: float) -> void:
		if since < 0.0:
			return
		var t := clock - since
		pen = clampf(t / 0.2, 0.0, 1.0)
		if t >= 0.0 and not _heard:
			_heard = true
			if t < 0.2 and is_visible_in_tree():
				Sfx.play("ui_select" if ok else "ui_back", null, -7.0)
		if t > 0.7:
			since = -1.0
		queue_redraw()

	func setup(tex: Texture2D, is_ok: bool, n: int, w: float) -> Control:
		still = tex
		ok = is_ok
		number = n
		custom_minimum_size = Vector2(w, w * 9.0 / 16.0 + 34.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		return self

	func _draw() -> void:
		# 印が付く時：ペンに押されて、少し沈んでから戻る
		if since >= 0.0:
			var t := clock - since
			var q := exp(-9.0 * t) * sin(26.0 * t) if t > 0.0 else 0.0
			draw_set_transform(size * 0.5 * Vector2(-0.05 * q, 0.09 * q), 0.0, Vector2(1.0 + 0.05 * q, 1.0 - 0.09 * q))
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color("231a12"))
		var hole := Vector2(10, 7)
		var x := 6.0
		while x < size.x - hole.x:
			for y: float in [5.0, size.y - 5.0 - hole.y]:
				draw_rect(Rect2(Vector2(x, y), hole), Color(0.92, 0.88, 0.8, 0.9))
			x += 20.0
		var pic := Rect2(Vector2(6, 17), Vector2(size.x - 12, size.y - 34))
		if still != null:
			draw_texture_rect(still, pic, false)
		else:
			draw_rect(pic, Color("3a3d42"))
			var f := FilmSet.font("mono")
			draw_string(f, pic.position + Vector2(0, pic.size.y * 0.5 + 8), "S%d" % number, HORIZONTAL_ALIGNMENT_CENTER, pic.size.x, 22, Color(1, 1, 1, 0.35))
		if flash > 0.0:
			draw_rect(pic, Color(1, 1, 1, flash))
		if pen <= 0.0:
			return
		# 赤いペンの印（右下に小さく。少し揺れた手描きの線。pen の所まで描く）
		var c := pic.end - (Vector2(46, 40) if big else Vector2(27, 27))
		var wide := 2.3 if big else 1.4
		if ok:
			var pts := PackedVector2Array()
			var last := 29.0 * pen
			for k in 30:
				var at := minf(float(k), last)
				var a := -1.1 + TAU * 1.1 * at / 29.0
				var rad := (13.0 + sin(at * 0.42 + float(number)) * 1.0) * wide + (at / 29.0) * (2.0 if big else 0.0)
				pts.append(c + Vector2(cos(a) * (1.18 if big else 1.0), sin(a)) * rad)
				if float(k) >= last:
					break
			if pts.size() >= 2:
				draw_polyline(pts, Color(1, 1, 1, 0.6), 10.0 if big else 7.5, true)
				draw_polyline(pts, RED, 5.5 if big else 4.5, true)
			if big and word > 0.0:
				# 「OK」：大きい字が落ちてきて、丸の中に収まる
				var f := FilmSet.font("marker")
				var px := int(lerpf(60.0, 33.0, word))
				var w := f.get_string_size("OK", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
				var base := c + Vector2(-w * 0.5, f.get_ascent(px) * 0.5 - f.get_descent(px) * 0.5)
				draw_string_outline(f, base, "OK", HORIZONTAL_ALIGNMENT_LEFT, -1, px, 9, Color(1, 1, 1, 0.75 * word))
				draw_string_outline(f, base, "OK", HORIZONTAL_ALIGNMENT_LEFT, -1, px, 2, Color(RED, word))
				draw_string(f, base, "OK", HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(RED, word))
		else:
			var strokes: Array = [[Vector2(-15, -14), Vector2(14, 15)], [Vector2(14, -15), Vector2(-14, 14)]]
			for i in 2:
				var k := clampf(pen * 2.0 - float(i), 0.0, 1.0)
				if k <= 0.0:
					continue
				var end: Vector2 = (strokes[i][0] as Vector2).lerp(strokes[i][1], k)
				draw_line(c + strokes[i][0], c + end, Color(1, 1, 1, 0.6), 7.5, true)
				draw_line(c + strokes[i][0], c + end, RED, 4.5, true)


# 全部の場面が撮れた時の、赤ペンのひとこと（「一発OK！」）。最後の丸のあとに、1字ずつ書き込まれる
class Shout extends Control:
	const PX := 40
	var words := ""
	var since := 0.0
	var _heard := false

	func setup(text: String, at: float) -> Control:
		words = text
		since = at
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(FilmSet.font("marker").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x + 24.0, 34)
		return self

	func _process(_delta: float) -> void:
		var t := Cell.clock - since
		if t >= 0.0 and not _heard:
			_heard = true
			if t < 0.2 and is_visible_in_tree():
				Sfx.play("applause", null, -9.0)
		if t < 1.5:
			queue_redraw()

	func _draw() -> void:
		var f := FilmSet.font("marker")
		var x := 12.0
		for i in words.length():
			var t := Cell.clock - since - 0.07 * float(i)
			var wide := f.get_string_size(words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, PX).x
			if t > 0.0:
				# 1字ずつ、大きく入って、つぶれて、収まる
				var grow := 1.0 + 0.9 * maxf(0.0, 1.0 - t / 0.08) + 0.16 * exp(-9.0 * t) * sin(28.0 * t)
				var lift := 3.0 * sin(float(i) * 2.1)
				draw_set_transform(Vector2(x + wide * 0.5, size.y * 0.5 + lift - 0.06 * x), deg_to_rad(-4.0 + 3.0 * sin(float(i) * 1.7)), Vector2(grow, 2.0 - grow if t > 0.08 else grow))
				var at := Vector2(-wide * 0.5, f.get_ascent(PX) * 0.5 - f.get_descent(PX) * 0.5)
				draw_string_outline(f, at, words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, PX, 10, Color(1, 1, 1, 0.92))
				draw_string(f, at, words[i], HORIZONTAL_ALIGNMENT_LEFT, -1, PX, Cell.RED)
			x += wide
