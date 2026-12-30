extends RefCounted
## 役者の「ハリウッドの姿」の表。楽屋の車（features/star_look.gd）で切り替わる。
## ふだんの姿と、中の人（特技・名前・選ぶ画面での場所）は同じ。体だけが別のモデルになる。
## 足す時：assets/cast/cast<新しいタグ>_game.glb を作って、ここへ1行足す。
##   role_wear.gd の FIT・CHEST、role_wear_body.gd の TABLE にも、そのタグの行を足す（役の衣装の合わせ方）
const UP := {"01": "01H", "02": "02H", "03": "03H", "04": "04H", "06": "06H", "09": "09H", "M02": "M02H"}
const SHOWN_OFF := {"01H": "hair", "02H": "hat", "03H": "sweep", "04H": "cue", "06H": "plant", "09H": "flap", "M02H": "rev"}      # 楽屋の車から出て来た時の、決めの動き


# ハリウッドの姿のタグ（まだ無いキャラは ""）
static func up_of(tag: String) -> String:
	return str(UP.get(tag, ""))


# ふだんの姿のタグ。キャラの番号（PLAYER_CASTS）・名前・特技を引く時は、これを通す
static func base_of(tag: String) -> String:
	for base: String in UP:
		if UP[base] == tag:
			return base
	return tag
