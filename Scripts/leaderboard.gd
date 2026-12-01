extends Control

@export var row_scene: PackedScene

@onready var rows: VBoxContainer = $Frame/Layout/ScrollContainer/Rows
@onready var status_label: Label = $Frame/Layout/Status
@onready var empty_label: Label = $Frame/Layout/ScrollContainer/Rows/Empty

var _entries: Array[Dictionary] = []


func _ready() -> void:
	Global.leaderboard_loaded.connect(_on_leaderboard_loaded)
	_render([])
	
	if Global.is_supabase_configured():
		status_label.text = "Loading all-time scores…"
	else:
		status_label.text = "Supabase is not configured."
		empty_label.text = "Add your Supabase URL and anon key to enable global scores."
	
	Global.fetch_leaderboard()


func _on_refresh_pressed() -> void:
	status_label.text = "Refreshing all-time scores…"
	Global.fetch_leaderboard()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/mainmenu.tscn")


func _on_leaderboard_loaded(entries: Array, is_online: bool, message: String) -> void:
	_entries.clear()
	
	for entry in entries:
		if entry is Dictionary and not str(entry.get("username", "")).is_empty():
			_entries.append({"username": str(entry.username), "score": int(entry.score)})
	
	_render(_entries)
	status_label.text = message
	
	if _entries.is_empty() and is_online:
		empty_label.text = "No scores yet. Play a round to join!"
	elif _entries.is_empty():
		empty_label.text = "Fix the setup, then press Refresh."


func _render(entries: Array) -> void:
	for child in rows.get_children():
		if child != empty_label:
			rows.remove_child(child)
			child.queue_free()
	
	empty_label.visible = entries.is_empty()
	
	# Build each visible score row from the reusable scene.
	for index in range(min(entries.size(), 100)):
		var row := row_scene.instantiate()
		rows.add_child(row)
		row.get_node("Content/Rank").text = str(index + 1)
		row.get_node("Content/Name").text = str(entries[index].username)
		row.get_node("Content/ScorePanel/Score").text = str(entries[index].score)
