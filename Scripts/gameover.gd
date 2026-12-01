extends Control

signal restart

@onready var canvas_layer: CanvasLayer = $CanvasLayer
@onready var score_value: Label = $CanvasLayer/PanelContainer/MarginContainer/VBoxContainer/HBoxContainer2/ScoreValue
@onready var best_value: Label = $CanvasLayer/PanelContainer/MarginContainer/VBoxContainer/HBoxContainer2/BestValue

var final_score: int = 0
var best_score: int = 0


func _ready() -> void:
	score_value.text = str(final_score)
	best_value.text = str(best_score)
	
	# Slide up animation
	canvas_layer.offset.y = 1200
	var tween = create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT) 
	tween.tween_property(canvas_layer, "offset:y", 0.0, 0.4)


func set_scores(current:int, best:int):
	final_score = current
	best_score = best


func _on_play_again_pressed() -> void:
	restart.emit()
	queue_free()


func _on_leaderboard_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/leaderboard.tscn")
