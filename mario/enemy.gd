extends CharacterBody2D

const SPEED := 80.0
const GRAVITY := 2000.0

var direction := -1.0


func _physics_process(delta: float) -> void:
	velocity.x = direction * SPEED
	velocity.y += GRAVITY * delta
	move_and_slide()
	if is_on_wall() or (is_on_floor() and not $LedgeRay.is_colliding()):
		direction = -direction
		$LedgeRay.position.x = direction * 20.0


func _on_hitbox_body_entered(body: Node2D) -> void:
	if body.velocity.y > 0.0 and body.global_position.y < global_position.y:
		body.bounce()
		queue_free()
	else:
		body.die()
