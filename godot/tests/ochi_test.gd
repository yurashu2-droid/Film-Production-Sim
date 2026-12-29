extends SceneTree
# 場面のつづき（production_script.gd の "more"）が、台本どうしで同じオチになっていないか。台本の表だけを読む（すぐ終わる）
#   2026-12-29 ユーザー「同じ落ちはやめよう」。数えるのは、名前ではなく、画面で起きる事（rule）
const Scripts := preload("res://scripts/production_script.gd")
const FINALE := 29          # 最後の一本だけは、それまでに覚えた撮り方の総まとめなので、数に入れない
const MOST := 5             # 同じ事が起きるのは、全部の台本を合わせて、この数まで
const KNOWN := ["fall", "raise", "dodge", "dash", "push", "approach", "pull", "depart", "away", "exit", "tilt", "shake", "gone", "dark", "loom", "stir", "thud", "crew",
	"hit", "drop", "chase", "pass", "ring", "orbit", "cross", "blast", "stunt", "punch", "blown"]
var failed := false


func check(ok: bool, text: String) -> void:
	print("OCHI_CHECK ", text, " ", "OK" if ok else "FAIL")
	failed = failed or not ok


func _initialize() -> void:
	var names := {}
	var last := {}
	var count := {}
	var total := 0
	var bad: Array = []
	for n in Scripts.SCRIPTS.size():
		var beats: Array = (Scripts.SCRIPTS[n] as Dictionary).get("beats", [])
		var down := {}          # つづきで倒れたままの役
		var tail := ""
		for i in beats.size():
			var b: Dictionary = beats[i]
			if down.has(str(b.get("role", ""))) and str(b.get("role", "")) != "monster":
				bad.append("%d の場面%d：倒れたままの「%s」を、見せようとする" % [n, i + 1, b["role"]])
			for m: Dictionary in b.get("more", []):
				total += 1
				var rule := str(m.get("rule", ""))
				var role := str(m.get("role", ""))
				if rule not in KNOWN:
					bad.append("%d の場面%d：知らない決まり「%s」" % [n, i + 1, rule])
				for key: String in ["name", "say", "dir", "lines", "face"]:
					if not m.has(key):
						bad.append("%d の場面%d：「%s」に %s が無い" % [n, i + 1, m.get("name", rule), key])
				if names.has(m.get("name", "")):
					bad.append("「%s」が、%s と %d にある" % [m["name"], str(names[m["name"]]), n])
				names[m.get("name", "")] = n
				if n != FINALE:
					count[rule] = int(count.get(rule, 0)) + 1
				if rule == "fall":
					down[role] = true
				elif rule == "raise":
					down.erase(role)
				elif down.has(role) and role != "":
					bad.append("%d の場面%d：倒れたままの「%s」を使う" % [n, i + 1, role])
				tail = rule
		if tail != "":
			if last.has(tail):
				bad.append("%d と %d の締めが、同じ（%s）" % [int(last[tail]), n, tail])
			last[tail] = n
	for line: String in bad:
		print("OCHI_BAD ", line)
	check(bad.is_empty(), "同じ名前・同じ締め・倒れたままの物を使う所が、無い")
	check(last.size() >= 26, "つづきのある台本は %d 本。締めは、どれも違う" % last.size())
	var over: Array = count.keys().filter(func(r: String) -> bool: return int(count[r]) > MOST)
	check(over.is_empty(), "同じ事は、%d 回まで（%d 個。多すぎる %s）" % [MOST, total, str(over)])
	print("OCHI_TEST_FAIL" if failed else "OCHI_TEST_OK")
	quit(1 if failed else 0)
