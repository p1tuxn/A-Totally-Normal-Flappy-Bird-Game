extends CharacterBody2D

const GRAVITY: int = 1000
const MAX_VEL: int = 600
const FLAP_SPEED: int = -500
const START_POSITION = Vector2(400, 600)

var flying: bool = false
var falling: bool = false


func _ready() -> void:
	reset()


func reset():
	falling = false
	flying = false
	position = START_POSITION
	set_rotation(0)


func _physics_process(delta: float) -> void:
	if flying or falling:
		velocity.y = min(velocity.y + GRAVITY * delta, MAX_VEL)
		
		if flying:
			set_rotation(deg_to_rad(velocity.y * 0.05))
		elif falling:
			set_rotation(PI/2)
		move_and_collide(velocity * delta)


func flap():
	velocity.y = FLAP_SPEED
	$flap.play()
