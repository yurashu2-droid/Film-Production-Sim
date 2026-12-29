extends "res://tests/parkour_film_test.gd"
# 同じ確認を、名匠の編集で（切る・順番を変える・戻す）。
#   godot --headless --path godot --fixed-fps 60 --script res://tests/parkour_film_pro_test.gd


func _initialize() -> void:
	editor = "pro"
	super()
