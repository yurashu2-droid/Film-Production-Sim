extends RefCounted
## 機材レンタルの出張カウンター（荷車を店にした屋台。形と当たりは map_parts.gd の rentaru）。軽トラの東どなりに停めてある。
## ここで F を押すと、押した人の画面にだけ、発注の画面が開く（事務所の机の電話と同じ画面。品物は、軽トラの荷台と横に届く）
const Parts := preload("res://scripts/map_parts.gd")
const POINT := Vector3(89.6, 0, 16.0)        # カウンターの前に立つ場所の目安


static func build(parent: Node3D, _font: Font) -> Node3D:
	var root := Node3D.new()
	root.name = "RentalCounter"
	root.position = Vector3(91.0, 0, 16.0)
	root.rotation.y = -PI * 0.5              # 正面（+Z）を西の軽トラ側へ向ける
	parent.add_child(root)
	Parts.place(root, "rentaru", Vector3.ZERO)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.3, 0.9)
	lamp.light_color = Color("ffe2a5")
	lamp.light_energy = 0.9
	lamp.omni_range = 5.0
	lamp.shadow_enabled = false
	root.add_child(lamp)
	return root
