extends Node2D

@onready var line_edit: LineEdit = $MenuLayer/MenuLayer/LineEdit


func _ready() -> void:
	line_edit.text = Global.username
	if line_edit.text.is_empty():
		line_edit.call_deferred("grab_focus")


# Save the player's optional name in their local profile.
func _on_button_pressed() -> void:
	_commit_username()
	get_tree().change_scene_to_file("res://Scenes/main.tscn")


func _on_leaderboard_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/leaderboard.tscn")


func _on_line_edit_text_submitted(new_text: String) -> void:
	line_edit.text = Global.set_username(new_text)


func _input(event: InputEvent) -> void:
	# Commit when focus moves away from the name field, without interrupting edits inside it.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not line_edit.get_global_rect().has_point(event.position):
			_commit_username()


func _commit_username() -> void:
	var entered_name := line_edit.text.strip_edges().left(15)
	if entered_name == Global.username:
		line_edit.text = entered_name
		return
	line_edit.text = Global.set_username(entered_name)
