extends SceneTree
## Rules check: godot --headless --fixed-fps 60 --quit-after 6000 --path . --script res://kombat/test_kombat.gd -- [part]
## Parts (combo, specials, guard, finish, bot, beast, actions) are independent; no part runs them all.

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


## Most checks use the beast, which has every move.
func reset(gap: float, form := "tu_xeng") -> void:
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
	if form != "tu_nguoi":
		p1.become(form)
		p1.rage = 100.0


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
	for part: String in ["combo", "specials", "guard", "finish", "bot", "beast", "actions"]:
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
		var strikes: Dictionary = arena.Fighter.Moves.STRIKES[skin]
		check(kit.moves.values().all(func(m: Dictionary) -> bool: return m.ac == 0 or absf(m.su * m.get("rate", 1.0) - strikes[m.clip]) < 0.75), skin + " hits land on the strike drawing")
	check(["idle", "walk", "dash", "run", "jump", "crouch", "crouch_guard", "guard", "hurt", "gut", "knockdown", "get_up", "win"].all(func(c: String) -> bool: return p1.sprite.sprite_frames.has_animation(c) and dummy.sprite.sprite_frames.has_animation(c)), "every state has a clip")
	await reset(1.9)
	buttons = ["U"]
	await frames(20)
	check(dummy.hp < 100.0, "a jab that touches the foe hits")
	await reset(1.2)
	buttons = ["K"]
	while arena.hitstop <= 0.0:
		await frames(1)
	check(dummy.sprite.animation == "gut", "the frozen picture shows a body blow")
	await frames(3)
	check(dummy.sprite.position.x != 0.0, "the struck fighter shivers in hit-stop")
	buttons = ["U"]
	var waited := 0
	while arena.hitstop > 0.0:
		await frames(1)
		waited += 1
	check(waited > 9 - 3 and p1.pressed.get("U", -99) >= p1.clock - 2, "a press during hit-stop stays fresh")
	check(dummy.sprite.position.x == 0.0, "the shiver ends with the hit-stop")
	await reset(1.2)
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


func _beast() -> void:
	await reset(1.3, "tu_nguoi")
	check(p1.kit.has("beast") and p1.rage == 0.0, "match starts in human form")
	buttons = ["H"]
	await frames(12)
	check(p1.state == "idle", "no change without a full gauge")
	for i in 3:
		buttons = [["U", "U", "I"][i]]
		await frames(20)
	check(dummy.combo == 3 and dummy.airborne(), "human U U I is a 3 hit launcher combo")
	check(p1.rage > 20.0, "hits fill the gauge")
	await reset(1.9, "tu_nguoi")
	buttons = ["U"]
	await frames(20)
	check(dummy.hp < 100.0, "human jab lunges into range")
	await reset(3.5, "tu_nguoi")
	await enter("DFJ")
	await frames(80)
	check(dummy.hp < 100.0 and not p1.shot_out, "human knife hits")
	await reset(1.3, "tu_nguoi")
	p1.rage = 100.0
	buttons = ["H"]
	await frames(8)
	check(p1.state == "morph" and not p1.can_be_hit(), "H starts an untouchable change")
	await frames(60)
	check(p1.kit.has("human") and p1.state == "idle" and dummy.hp < 100.0, "beast breaks out and blasts the foe")
	p1.rage = 1.0
	await frames(30)
	check(p1.kit.has("beast") and p1.rage == 0.0, "empty gauge brings the human back")
	await reset(1.3, "tu_nguoi")
	dummy.hp = 1.0
	buttons = ["U"]
	await frames(140)
	await enter("DDFI")
	check(arena.phase == "fatality" and p1.kit.has("human"), "finisher is done by the beast")
	await frames(150)
	check(arena.hud.announcer.text == "FATALITY", "human can finish too")


func _actions() -> void:
	await reset(6.0, "tu_nguoi")
	check(arena.BUTTONS.values().all(func(a: String) -> bool: return InputMap.has_action(a)), "every button has an input action")
	var from: float = p1.pos.x
	await enter("F")
	axis = Vector2i(1, 0)
	await frames(30)
	check(p1.state == "sprint" and p1.pos.x > from + 2.5, "double tap and hold sprints")
	axis = Vector2i.ZERO
	await frames(3)
	check(p1.state == "idle", "letting go ends the sprint")
	from = p1.pos.x
	await enter("B")
	axis = Vector2i(-1, 0)
	await frames(20)
	check(p1.state == "sprint" and p1.facing == -1 and p1.pos.x < from - 1.0, "sprints away too")
	axis = Vector2i.ZERO
	await frames(20)
	check(p1.facing == 1, "faces the foe again afterwards")
	await reset(1.4, "tu_nguoi")
	await enter("F")
	axis = Vector2i(1, 0)
	await frames(2)
	from = dummy.pos.x
	var ran := 0
	while p1.state == "sprint" and ran < 60:
		await frames(1)
		ran += 1
	check(ran > 0 and ran < 60 and dummy.pos.x - from < 0.1, "a sprint stops at the foe without shoving")

	await reset(1.3, "tu_nguoi")
	buttons = ["I"]
	await frames(6)
	check(p1.state == "attack", "heavy starts")
	buttons = ["O"]
	await frames(2)
	check(p1.state == "idle", "cancel drops the attack")
	await frames(20)
	check(dummy.hp == 100.0, "a cancelled attack does not hit")
	buttons = ["U"]
	while arena.hitstop <= 0.0:
		await frames(1)
	buttons = ["O"]
	await frames(9)
	check(p1.state == "attack", "no cancel once the blow has landed")
	await reset(3.0, "tu_nguoi")
	axis = Vector2i(0, 1)
	await frames(3)
	axis = Vector2i.ZERO
	await frames(5)
	buttons = ["U"]
	await frames(3)
	check(p1.state == "attack" and p1.airborne(), "air attack starts")
	buttons = ["O"]
	await frames(2)
	check(p1.state == "jump", "air cancel goes back to the jump")
	await frames(60)
	check(p1.state == "idle", "and lands")

	for form: String in ["tu_nguoi", "tu_xeng"]:
		await reset(1.6, form)
		await enter("DDDK")
		check(p1.move_id == "drop_kick", form + " triple crouch and kick")
		await frames(40)
		check(dummy.hp < 90.0, form + " drop kick hits")
	await reset(1.4)
	dummy.start_move("drop_kick")
	await frames(40)
	check(p1.hp < 90.0, "foe knows the drop kick")
	await reset(1.6)
	buttons = ["H"]
	await frames(2)
	check(p1.move_id == "double_rake", "beast button attacks in beast form")


func _bot() -> void:
	await reset(1.2)
	arena.dummy_mode = 2
	p1.hp = 6.0
	await frames(500)
	check(p1.hp == 0.0 and arena.phase == "over" and p1.state == "down", "sparring foe can win")
	arena.dummy_mode = 0
