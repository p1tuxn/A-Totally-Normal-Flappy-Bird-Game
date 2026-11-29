extends Node2D
@onready var areyousure: Label = $MenuLayer/MenuLayer/Label2
@onready var line_edit: LineEdit = $MenuLayer/MenuLayer/LineEdit
@onready var enteryourusername: Label = $MenuLayer/MenuLayer/Label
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

func _on_button_2_pressed() -> void:
	get_tree().quit()

func _on_line_edit_text_submitted(new_text: String) -> void:
	Global.username = new_text.strip_edges().left(15)
	areyousure.visible = true
	
func _input(_event: InputEvent) -> void:
	if areyousure.visible and Input.is_action_just_pressed("ui_accept"):
		line_edit.visible = false
		enteryourusername.visible = false
		areyousure.visible = false
		Global.username = line_edit.text.strip_edges().left(15)
