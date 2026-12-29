extends SceneTree
## Rules check: godot --headless --fixed-fps 60 --quit-after 6000 --path . --script res://kombat/test_kombat.gd -- [part]
## Parts (combo, specials, guard, finish, bot) are independent; no part runs them all.

var failed := false
var arena: Node
var p1: Node2D
var dummy: Node2D
var buttons: Array = []
var axis := Vector2i.ZERO
var guard := false


func _initialize() -> void:
	run()


func check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	failed = failed or not ok


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func reset(gap: float) -> void:
	change_scene_to_file("res://kombat/arena.tscn")
	await process_frame
	await process_frame
	arena = current_scene
	arena.dummy_mode = 0
	p1 = arena.p1
	dummy = arena.dummy
	axis = Vector2i.ZERO
	guard = false
	arena.player_input = func() -> Array:
		var sent := buttons
		buttons = []
		return [axis, sent, guard]
	arena.phase = "fight"
	arena.phase_time = 60.0
	p1.pos.x = -gap / 2
	dummy.pos.x = gap / 2


## "D", "F", "B" tap a direction; any other letter presses that button.
func enter(keys: String) -> void:
	for key in keys:
		match key:
			"D": axis = Vector2i(0, -1)
			"F": axis = Vector2i(p1.facing, 0)
			"B": axis = Vector2i(-p1.facing, 0)
			_: buttons = [key]
		await frames(2)
		axis = Vector2i.ZERO
		await frames(1)


func run() -> void:
	var wanted := OS.get_cmdline_user_args()
	for part: String in ["combo", "specials", "guard", "finish", "bot"]:
		if wanted.is_empty() or part in wanted:
			await call("_" + part)
	quit(int(failed))


func _combo() -> void:
	await reset(1.2)
	for skin: String in arena.Fighter.Moves.KITS:
		var kit: Dictionary = arena.Fighter.Moves.KITS[skin]
		var clips: SpriteFrames = load("res://kombat/art/%s.tres" % skin)
		var ids: Array = kit.stand.values() + kit.crouch.values() + [kit.air] + kit.specials
		check(ids.all(func(id: String) -> bool: return kit.moves.has(id)), skin + " buttons lead to real moves")
		check(kit.moves.values().all(func(m: Dictionary) -> bool: return clips.has_animation(m.clip)), skin + " moves have clips")
	for i in 3:
		buttons = [["U", "U", "I"][i]]
		await frames(20)
	check(dummy.combo == 3 and dummy.airborne(), "U U I is a 3 hit launcher combo")
	await frames(150)
	check(dummy.state == "idle" and dummy.hp < 100.0 and dummy.combo == 0, "foe lands, gets up, combo resets")
	await reset(9.0)
	axis = Vector2i(-1, 0)
	await frames(120)
	check(dummy.pos.x - p1.pos.x <= arena.MAX_GAP + 0.01, "fighters stay on one screen")


func _specials() -> void:
	for special: Array in [["DFJ", "throw", 3.5], ["DBU", "drill_rush", 1.6], ["BFI", "burrow_ambush", 3.5], ["DDJ", "eat", 3.0]]:
		await reset(special[2])
		p1.hp = 50.0
		await enter(special[0])
		check(p1.move_id == special[1], "%s starts %s" % [special[0], special[1]])
		if special[1] == "burrow_ambush":
			await frames(18)
			check(not p1.can_be_hit(), "underground is untouchable")
		await frames(100)
		if special[1] == "eat":
			check(p1.hp == 62.0 and p1.heals == 2, "eating heals 12 and uses a loaf")
		else:
			check(dummy.hp < 100.0, "%s hits" % special[1])
		check(p1.state == "idle" and p1.can_be_hit(), "%s recovers" % special[1])
		check(not p1.shot_out, "projectile is gone")
	for id: String in ["throw", "shell_roll", "drill_burst"]:
		await reset(2.0)
		dummy.start_move(id)
		await frames(90)
		check(p1.hp < 100.0, "foe's %s hits" % id)


func _guard() -> void:
	await reset(1.2)
	arena.dummy_mode = 1
	await frames(5)
	buttons = ["U"]
	await frames(30)
	check(dummy.hp > 99.0 and dummy.hp < 100.0, "guarding foe only takes chip damage")

	# Low must be guarded crouching, and a high swing misses a croucher.
	await reset(1.2)
	guard = true
	await frames(3)
	dummy.start_move("tail_sweep")
	await frames(20)
	check(p1.hp < 95.0, "standing guard loses to a sweep")
	await reset(1.2)
	guard = true
	axis = Vector2i(0, -1)
	await frames(3)
	dummy.start_move("tail_sweep")
	await frames(20)
	check(p1.hp > 98.0, "crouching guard stops a sweep")
	await reset(1.2)
	axis = Vector2i(0, -1)
	await frames(8)
	dummy.start_move("cross")
	await frames(25)
	check(p1.hp == 100.0, "crouching ducks a high swing")

	await reset(1.2)
	dummy.pos.x = arena.HALF_WIDTH
	p1.pos.x = arena.HALF_WIDTH - 1.0
	axis = Vector2i(1, 0)
	await frames(60)
	check(dummy.pos.x <= arena.HALF_WIDTH and dummy.pos.x - p1.pos.x > arena.BODY - 0.05, "corner keeps bodies apart")


func _finish() -> void:
	await reset(1.2)
	dummy.hp = 1.0
	buttons = ["U"]
	await frames(140)
	check(arena.phase == "finish" and dummy.state == "dizzy", "zero health leads to FINISH IT")
	await enter("DDFI")
	check(arena.phase == "fatality", "D D F I starts the fatality")
	await frames(150)
	check(dummy.buried > 80.0, "foe is buried")
	check(p1.move_id == "fatality" and arena.hud.announcer.text == "FATALITY", "fatality plays to the end")
	await frames(450)
	check(arena.phase == "over" and p1.state in ["win", "attack"], "match ends with a win")


func _bot() -> void:
	await reset(1.2)
	arena.dummy_mode = 2
	p1.hp = 6.0
	await frames(500)
	check(p1.hp == 0.0 and arena.phase == "over" and p1.state == "down", "sparring foe can win")
	arena.dummy_mode = 0
