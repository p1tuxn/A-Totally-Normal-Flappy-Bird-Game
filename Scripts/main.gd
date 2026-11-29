extends Node2D

@export var building_scene: PackedScene
@export var BOOM: PackedScene

@onready var score_label: Label = $Control/ScoreLabel

var game_running: bool = false
var game_over: bool = false
var scroll: float = 0.0
var score: int = 0
var screen_size: Vector2i
var ground_height: int
var pipes: Array = []
var new_high_score: bool = false
# Session-only best; it resets when the game process closes.
var high_score: int = 0
var scroll_speed: float = 240.0

const parallax_speeds: Array[float] = [10.0, 20.0, 30.0, 40.0, 50.0, 60.0]
const pipe_delay: int = 100
const pipe_range: int = 200


func _ready() -> void:
	ground_height = $Ground.get_node("CollisionShape2D").shape.size.y
	screen_size = Vector2i(get_viewport_rect().size)
	new_game()


func new_game():
	new_high_score = false
	game_running = false
	game_over = false
	score = 0
	scroll_speed = 240.0
	$BuildingTimer.wait_time = 3.0
	score_label.text = str(score)
	for building in pipes:
		building.queue_free()
	pipes.clear()
	generate_pipe()
	scroll = 0
	_reset_parallax()
	$Plane.reset()

func _reset_parallax() -> void:
	for i in range(parallax_speeds.size()):
		var layer: Parallax2D = $Background.get_child(i)
		layer.autoscroll = Vector2.ZERO

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not game_over:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if not game_running:
				start_game()
			elif $Plane.flying:
				$Plane.flap()
	elif Input.is_action_just_pressed("ui_accept") and game_over:
		new_game()


func start_game():
	game_running = true
	$Plane.flying = true 
	$Plane.flap()
	$BuildingTimer.start()
	set_parallax_speed(1.0)

func stop_game():
	$BuildingTimer.stop()
	$Plane.flying = false
	game_running = false
	game_over = true
	set_parallax_speed()

func set_parallax_speed(speed: float = 0.0):
	for i in range(parallax_speeds.size()):
		var layer: Parallax2D = $Background.get_child(i)
		layer.autoscroll = Vector2(-parallax_speeds[i] * speed, 0)


func _process(delta: float) -> void:
	if not game_running:
		return
	
	check_top()
	
	scroll += scroll_speed * delta
	
	if scroll >= screen_size.x:
		scroll = 0
	$Ground.position.x = -scroll

	for i in range(pipes.size() - 1, -1, -1):
		var building = pipes[i]
		building.position.x -= scroll_speed * delta
		if building.position.x < -building.get_node("CollisionShape2D").shape.size.x:
			pipes.remove_at(i)
			building.queue_free()


func _on_building_timer_timeout() -> void:
	if game_running:
		generate_pipe()

func generate_pipe():
	var building = building_scene.instantiate()
	building.position.x = screen_size.x + pipe_delay
	building.position.y = float(screen_size.y - ground_height) / 2.0 + randi_range(-pipe_range, pipe_range)
	building.hit.connect(plane_hit)
	building.scored.connect(scored)
	add_child(building)
	pipes.append(building)

func scored():
	score += 1
	score_label.text = str(score)
	if score > high_score:
		high_score = score
	
	$BuildingTimer.wait_time = max(0.5, 3.0 / (1.0 + score * 0.06))
	scroll_speed = min(800.0, 240.0 * (1.0 + score * 0.04))
	
func check_high_score():
	if score > high_score:
		high_score = score
		new_high_score = true
	else:
		new_high_score = false

func save_leaderboard_score() -> void:
	# Submit the finished run under the temporary name entered in the menu.
	var player_name := Global.username.strip_edges()
	if player_name.is_empty():
		player_name = "Player"
	Global.username = player_name
	if score > 0:
		Global.submit_score(player_name, score)

func plane_hit():
	check_high_score()
	save_leaderboard_score()
	#if new_high_score:
		#score_label.text = "Wallah you are a fine pilot\nNew High Score!\nScore: " + str(score) + "\n\nPress Enter to continue"
	#else:
		#score_label.text = "Wallah you are a fine pilot\nScore: " + str(score) + "\nBest: " + str(high_score) + "\n\nPress Enter to continue"

	#var tween = create_tween()
	#tween.tween_property(score_label, "theme_override_font_sizes/font_size", 60, 1)

	$Plane.falling = false
	stop_game()
	boom()
func check_top():
	if $Plane.position.y < 0:
		check_high_score()
		save_leaderboard_score()
		$Plane.falling = true
		stop_game()

func _on_ground_hit() -> void:
	check_high_score()
	save_leaderboard_score()
	#if new_high_score:
		#score_label.text = "Wallah you are a shit pilot\nNew High Score!\nScore: " + str(score) + "\n\nPress Enter to continue"
	#else:
		#score_label.text = "Wallah you are a shit pilot \nScore: " + str(score) + "\nBest: " + str(high_score) + "\n\nPress Enter to continue"
#
	#var tween = create_tween()
	#tween.tween_property(score_label, "theme_override_font_sizes/font_size", 60, 1)

	$Plane.falling = true
	stop_game()
	boom()

func boom():
	var boom_effect = BOOM.instantiate()
	add_child(boom_effect)
	boom_effect.global_position = $Plane.global_position
