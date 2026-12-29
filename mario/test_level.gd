extends SceneTree
## Bot check: godot --headless --fixed-fps 60 --path . --script res://mario/test_level.gd

var failed := false


func _initialize() -> void:
	run()


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	failed = failed or not ok


func restart() -> Node:
	change_scene_to_file("res://mario/level.tscn")
	await process_frame
	await process_frame
	for i in 20:
		await physics_frame
	return current_scene


func run() -> void:
	var level := await restart()
	var player = level.get_node("Player")
	var enemies := level.get_node("Enemies")

	player.position = enemies.get_node("Enemy1").position + Vector2(0, -150)
	for i in 40:
		await physics_frame
	check(is_instance_valid(player) and enemies.get_child_count() == 3, "stomp kills enemy, player survives")

	var old_id := level.get_instance_id()
	player.position = enemies.get_node("Enemy2").position + Vector2(-60, -5)
	for i in 60:
		await physics_frame
	check(current_scene.get_instance_id() != old_id, "side hit restarts level")

	level = await restart()
	old_id = level.get_instance_id()
	level.get_node("Player").position = Vector2(1180, 700)
	for i in 60:
		await physics_frame
	check(current_scene.get_instance_id() != old_id, "pit restarts level")

	level = await restart()
	player = level.get_node("Player")
	old_id = level.get_instance_id()
	Input.action_press("ui_right")
	var hold := 0
	for i in 1800:
		if not is_instance_valid(player) or player.won:
			break
		if hold > 0:
			hold -= 1
			if hold == 0:
				Input.action_release("ui_accept")
		elif player.is_on_floor() and should_jump(player, level):
			Input.action_press("ui_accept")
			hold = 25
		await physics_frame
	Input.action_release("ui_right")
	Input.action_release("ui_accept")
	check(current_scene.get_instance_id() == old_id and player.won, "bot reaches the flag without dying")
	if is_instance_valid(player):
		check(player.coins > 0, "coins collected: %d" % player.coins)
	quit(int(failed))


func should_jump(player: CharacterBody2D, level: Node) -> bool:
	if player.is_on_wall():
		return true
	for enemy in level.get_node("Enemies").get_children():
		var offset: Vector2 = enemy.position - player.position
		if offset.x > 0 and offset.x < 110 and absf(offset.y) < 40:
			return true
	var ahead := player.position + Vector2(30, 0)
	var query := PhysicsRayQueryParameters2D.create(ahead, ahead + Vector2(0, 400), 1)
	return player.get_world_2d().direct_space_state.intersect_ray(query).is_empty()
