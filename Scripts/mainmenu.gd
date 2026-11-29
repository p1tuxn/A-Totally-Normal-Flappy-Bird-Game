extends Node2D

@onready var line_edit: LineEdit = $MenuLayer/MenuLayer/LineEdit
func _ready() -> void:
	pass

func _process(_delta: float) -> void:
	pass

# Keep the entered name in the autoload only for this app session.
func _on_button_pressed() -> void:
	var entered_name := line_edit.text.strip_edges()
	if not entered_name.is_empty():
		Global.username = entered_name.left(15)
	if Global.username.is_empty():
		Global.username = "Player"
	get_tree().change_scene_to_file("res://Scenes/main.tscn")

func _on_leaderboard_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/leaderboard.tscn")

func _on_line_edit_text_submitted(new_text: String) -> void:
	Global.username = new_text.strip_edges().left(15)
	
func _input(_event: InputEvent) -> void:
	pass
