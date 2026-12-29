extends CharacterBody2D

const SPEED := 320.0
const ACCEL := 2000.0
const GRAVITY := 2000.0
const JUMP_VELOCITY := -800.0
const STOMP_BOUNCE := -450.0
const FALL_LIMIT := 900.0

var coins := 0
var won := false


func _physics_process(delta: float) -> void:
	if won:
		if Input.is_action_just_pressed("ui_accept"):
			die()
		return

	var direction := Input.get_axis("ui_left", "ui_right")
	velocity.x = move_toward(velocity.x, direction * SPEED, ACCEL * delta)
	velocity.y += GRAVITY * delta
	if is_on_floor() and Input.is_action_just_pressed("ui_accept"):
		velocity.y = JUMP_VELOCITY
	# Releasing early gives a shorter jump.
	if velocity.y < 0.0 and Input.is_action_just_released("ui_accept"):
		velocity.y *= 0.5
	if direction:
		$Visual.scale.x = signf(direction)
	move_and_slide()

	if position.y > FALL_LIMIT:
		die()


func add_coin() -> void:
	coins += 1
	$HUD/Coins.text = "Xu: %d" % coins


func bounce() -> void:
	velocity.y = STOMP_BOUNCE


func die() -> void:
	# Deferred: this can be called from a physics callback.
	get_tree().reload_current_scene.call_deferred()


func win(_body: Node2D) -> void:
	won = true
	$HUD/Win.show()
