extends Node2D
@onready var areyousure: Label = $MenuLayer/MenuLayer/Label2
@onready var line_edit: LineEdit = $MenuLayer/MenuLayer/LineEdit
@onready var enteryourusername: Label = $MenuLayer/MenuLayer/Label
func _ready() -> void:
	pass

func _process(delta: float) -> void:
	pass

func _on_button_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/main.tscn")

func _on_button_2_pressed() -> void:
	get_tree().quit()

func _on_line_edit_text_submitted(new_text: String) -> void:
	areyousure.visible = true
	
func _input(event: InputEvent) -> void:
	if areyousure.visible and Input.is_action_just_pressed("ui_accept"):
		line_edit.visible = false
		enteryourusername.visible = false
		areyousure.visible = false
		Global.username = line_edit.text
		print(Global.username) #checking
