extends SceneTree
## Rules check: godot --headless --fixed-fps 60 --quit-after 6000 --path . --script res://kombat/test_kombat.gd -- [part]
## Parts (combo, specials, guard, finish, bot, beast, actions, defence, frame_data, low_finish) are independent; no part runs them all.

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


## Presses each button and waits until its blow has landed.
func chain(keys: String) -> void:
	for key in keys:
		buttons = [key]
		await frames(1)
		while arena.hitstop > 0.0:
			await frames(1)
		for i in 40:
			if arena.hitstop > 0.0:
				break
			await frames(1)


func run() -> void:
	var wanted := OS.get_cmdline_user_args()
	for part: String in ["combo", "specials", "guard", "finish", "bot", "beast", "actions", "defence", "frame_data", "low_finish"]:
		if wanted.is_empty() or part in wanted:
			await call("_" + part)
	quit(int(failed))


func _combo() -> void:
	await reset(1.2)
	for skin: String in arena.Fighter.Moves.KITS:
		var kit: Dictionary = arena.Fighter.Moves.KITS[skin]
		var clips: SpriteFrames = load("res://kombat/art/%s.tres" % skin)
		var ids: Array = kit.stand.values() + kit.forward.values() + kit.back.values() + kit.crouch.values() + [kit.air] + kit.specials
		check(ids.all(func(id: String) -> bool: return kit.moves.has(id)), skin + " buttons lead to real moves")
		check(kit.moves.values().all(func(m: Dictionary) -> bool: return clips.has_animation(m.clip)), skin + " moves have clips")
		var strikes: Dictionary = arena.Fighter.Moves.STRIKES[skin]
		check(kit.moves.values().all(func(m: Dictionary) -> bool: return m.ac == 0 or strikes.has(m.clip)), skin + " attacks know their strike drawing")
	check(["idle", "walk", "dash", "run", "deep_crouch", "backstep", "parry", "jump", "crouch", "crouch_guard", "guard", "hurt", "gut", "knockdown", "get_up", "win"].all(func(c: String) -> bool: return p1.sprite.sprite_frames.has_animation(c) and dummy.sprite.sprite_frames.has_animation(c)), "every state has a clip")
	await reset(1.9)
	buttons = ["J"]
	await frames(20)
	check(dummy.hp < 100.0, "a jab that touches the foe hits")
	await reset(1.2)
	buttons = ["K"]
	while arena.hitstop <= 0.0:
		await frames(1)
	check(dummy.sprite.animation == "gut", "the frozen picture shows a body blow")
	await frames(3)
	check(dummy.sprite.position.x != 0.0, "the struck fighter shivers in hit-stop")
	buttons = ["J"]
	var waited := 0
	while arena.hitstop > 0.0:
		await frames(1)
		waited += 1
	check(waited > 9 - 3 and p1.pressed.get("J", -99) >= p1.clock - 2, "a press during hit-stop stays fresh")
	check(dummy.sprite.position.x == 0.0, "the shiver ends with the hit-stop")
	await reset(1.2)
	await chain("JJJ")
	check(dummy.combo == 3 and dummy.airborne(), "J J J is a 3 hit launcher combo")
	await frames(150)
	check(dummy.state == "idle" and dummy.hp < 100.0 and dummy.combo == 0, "foe lands, gets up, combo resets")
	await reset(9.0)
	axis = Vector2i(-1, 0)
	await frames(120)
	check(dummy.pos.x - p1.pos.x <= arena.MAX_GAP + 0.01, "fighters stay on one screen")


func _specials() -> void:
	for special: Array in [["DFJ", "throw", 3.5], ["DBI", "drill_rush", 1.6], ["BFI", "burrow_ambush", 3.5], ["DDI", "eat", 3.0]]:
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
	buttons = ["J"]
	await frames(30)
	check(dummy.hp > 99.0 and dummy.hp < 100.0, "guarding foe only takes chip damage")

	# Low must be guarded crouching, and a high swing misses a croucher.
	await reset(1.2)
	axis = Vector2i(-1, 0)
	await frames(3)
	dummy.start_move("tail_sweep")
	await frames(20)
	check(p1.hp < 95.0, "standing guard loses to a sweep")
	await reset(1.2)
	axis = Vector2i(-1, -1)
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
	buttons = ["J"]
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
	check(p1.kit.has("beast") and p1.rage == 100.0, "match starts in human form with a full gauge")
	p1.rage = 0.0
	buttons = ["I"]
	await frames(12)
	check(p1.state == "idle", "no change without a full gauge")
	await chain("JJJ")
	check(dummy.combo == 3 and dummy.airborne(), "human J J J is a 3 hit launcher combo")
	check(p1.rage > 20.0, "hits fill the gauge")
	await reset(1.9, "tu_nguoi")
	buttons = ["J"]
	await frames(20)
	check(dummy.hp < 100.0, "human jab lunges into range")
	await reset(3.5, "tu_nguoi")
	await enter("DFJ")
	await frames(80)
	check(dummy.hp < 100.0 and not p1.shot_out, "human knife hits")
	await reset(1.3, "tu_nguoi")
	p1.rage = 100.0
	buttons = ["I"]
	await frames(8)
	check(p1.state == "morph" and not p1.can_be_hit(), "I starts an untouchable change")
	await frames(60)
	check(p1.kit.has("human") and p1.state == "idle" and dummy.hp < 100.0, "beast breaks out and blasts the foe")
	var full: float = p1.rage
	await frames(120)
	check(p1.kit.has("human") and p1.rage == full, "the beast does not run out by itself")
	dummy.pos.x = p1.pos.x + 1.2
	dummy.start_move("jab")
	await frames(40)
	check(p1.rage < full and p1.kit.has("human"), "a blow drains the beast")
	p1.rage = 5.0
	dummy.pos.x = p1.pos.x + 1.2
	dummy.start_move("jab")
	await frames(60)
	check(p1.kit.has("beast") and p1.rage < 10.0, "empty gauge brings the human back")
	await reset(1.3, "tu_nguoi")
	dummy.hp = 1.0
	buttons = ["J"]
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
	await frames(30)
	from = p1.pos.x
	await enter("B")
	axis = Vector2i(-1, 0)
	await frames(4)
	check(p1.state == "backstep" and p1.facing == 1, "double tap back slides back, facing the foe")
	axis = Vector2i.ZERO
	await frames(20)
	check(p1.state == "idle" and p1.pos.x < from - 1.0, "the slide covers ground and ends")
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
	buttons = ["K"]
	await frames(4)
	check(p1.state == "attack", "kick starts")
	buttons = ["O"]
	await frames(2)
	check(p1.state == "idle", "cancel drops the attack")
	await frames(20)
	check(dummy.hp == 100.0, "a cancelled attack does not hit")
	buttons = ["J"]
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
	buttons = ["J"]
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
	for form: String in ["tu_nguoi", "tu_xeng"]:
		for blow: Array in [["J", "sprint_punch"], ["K", "sprint_kick"]]:
			await reset(4.0, form)
			await enter("F")
			axis = Vector2i(1, 0)
			await frames(14)
			buttons = [blow[0]]
			await frames(3)
			check(p1.move_id == blow[1], "%s sprint and %s" % [form, blow[0]])
			axis = Vector2i.ZERO
			await frames(30)
			check(dummy.hp < 100.0, "%s %s hits" % [form, blow[1]])
	for id: String in ["sprint_punch", "sprint_kick"]:
		await reset(2.0)
		dummy.start_move(id)
		await frames(30)
		check(p1.hp < 100.0, "foe knows " + id)
	# A held direction picks the blow, seen from either side.
	for form: String in ["tu_nguoi", "tu_xeng"]:
		for side: int in [1, -1]:
			for want: Array in [[Vector2i(1, 0), "J", "fwd_punch"], [Vector2i(1, 0), "K", "fwd_kick"], [Vector2i(-1, 0), "J", "back_punch"], [Vector2i(-1, 0), "K", "back_kick"], [Vector2i(0, -1), "J", ""], [Vector2i(0, -1), "K", "low_kick"]]:
				await reset(1.1 * side, form)
				await frames(2)
				axis = Vector2i(want[0].x * p1.facing, want[0].y)
				buttons = [want[1]]
				var id: String = want[2] if want[2] != "" else p1.kit.crouch.J
				await frames(2)
				var started: String = p1.move_id
				axis = Vector2i.ZERO
				await frames(45)
				check(p1.facing == side and started == id and dummy.hp < 100.0, "%s facing %d: %s hits" % [form, side, id])
	for id: String in ["fwd_punch", "fwd_kick", "back_punch", "back_kick", "low_punch"]:
		await reset(1.1, "tu_nguoi")
		dummy.start_move(id)
		await frames(45)
		check(p1.hp < 100.0, "foe knows " + id)
	await reset(1.2, "tu_nguoi")
	axis = Vector2i(1, 0)
	await chain("JJJ")
	check(dummy.combo == 3, "forward punch leads into the punch combo")
	# Heights: the axe kick beats a crouching guard, the sweep a standing one, the uppercut a jump.
	for want: Array in [["fwd_kick", -1, true], ["fwd_kick", 0, false], ["low_kick", 0, true], ["low_kick", -1, false]]:
		await reset(1.2, "tu_nguoi")
		arena.foe_input = func() -> Array: return [Vector2i(0, want[1]), [], true]
		await frames(3)
		p1.start_move(want[0])
		while arena.hitstop <= 0.0:
			await frames(1)
		check((dummy.state != "guard") == want[2], "%s against a %s guard: %s" % [want[0], "low" if want[1] < 0 else "high", dummy.state])
	await reset(1.0, "tu_nguoi")
	p1.start_move("back_punch")
	dummy.vel = Vector2(0, 2.0)
	dummy.play("jump", 0)
	dummy.pos.y = 1.6
	await frames(20)
	check(dummy.hp < 100.0, "the uppercut catches a jump")
	await reset(1.4)
	dummy.start_move("drop_kick")
	await frames(40)
	check(p1.hp < 90.0, "foe knows the drop kick")
	await reset(1.6)
	buttons = ["I"]
	await frames(2)
	check(p1.move_id == "double_rake", "beast button attacks in beast form")


func _defence() -> void:
	await reset(1.3, "tu_nguoi")
	var from: float = p1.pos.x
	axis = Vector2i(-1, 0)
	await frames(20)
	check(p1.pos.x < from - 0.4, "holding back walks when nothing comes")
	dummy.start_move("heel_kick")
	await frames(4)
	check(p1.state == "block", "holding back raises the guard against an attack")
	await reset(1.3, "tu_nguoi")
	axis = Vector2i(-1, 0)
	await frames(2)
	dummy.start_move("heel_kick")
	await frames(30)
	check(p1.hp > 98.0 and p1.hp < 100.0, "holding back blocks")

	await reset(1.3, "tu_nguoi")
	axis = Vector2i(1, 1)
	await frames(4)
	var right: float = p1.vel.x
	axis = Vector2i(-1, 0)
	await frames(20)
	check(right > 2.0 and p1.airborne() and p1.vel.x < -2.0, "a jump can be turned around")

	await reset(3.0, "tu_nguoi")
	await enter("DDD")
	check(p1.state == "deep_crouch" and p1.sprite.animation == "deep_crouch", "triple crouch sinks deep")
	await frames(40)
	check(p1.state == "idle", "and rises again")

	# Hits count from when the window opens.
	for late: int in [0, 5, 6]:
		await reset(1.2, "tu_nguoi")
		buttons = ["U"]
		while p1.parry_left <= 0.0:
			await frames(1)
		p1.parry_left = p1.PARRY_WINDOW - late
		if p1.parry_left <= 0.0:
			p1.parry_left = 0.0
		var before: float = p1.parry_left
		var result: String = p1.receive(dummy.kit.moves.jab, dummy, true)
		check((result == "parried") == (before > 0.0), "blow %d frames into a parry: %s" % [late, result])
	await reset(1.2, "tu_nguoi")
	buttons = ["U"]
	while p1.parry_left <= 0.0:
		await frames(1)
	var open := 0
	while p1.parry_left > 0.0:
		open += 1
		await frames(1)
	check(open == 6, "the parry window is 6 frames, 100 ms")
	await frames(30)
	buttons = ["U"]
	await frames(3)
	check(p1.state == "idle" and p1.parry_left == 0.0, "no second parry while it cools down")
	await frames(270 - 45)
	check(p1.parry_wait > 0, "still cooling just before 4.5 s")
	await frames(12)
	buttons = ["U"]
	await frames(2)
	check(p1.state == "parry", "ready again after 4.5 s")

	# Take the first hit of a combo, parry the second.
	await reset(1.2, "tu_nguoi")
	dummy.start_move("jab")
	while p1.state != "hit":
		await frames(1)
	var hurt: float = p1.hp
	while arena.hitstop > 0.0:
		await frames(1)
	dummy.start_move("cross")
	await frames(8)
	buttons = ["U"]
	await frames(6)
	check(p1.hp == hurt and p1.combo == 0 and dummy.state == "hit" and dummy.move.is_empty(), "a parry breaks the foe's combo")
	await frames(25)
	check(p1.state == "idle" and dummy.state == "hit", "the foe is left open")
	# A missed parry in hit stun must not free the victim early.
	await reset(1.2, "tu_nguoi")
	dummy.start_move("jab")
	while p1.state != "hit":
		await frames(1)
	buttons = ["U"]
	await frames(14)
	check(p1.state == "hit", "a missed parry does not end the stun")
	# Shots are parried too, without hurting the thrower.
	await reset(3.5, "tu_nguoi")
	dummy.start_move("throw")
	while not arena.shot or arena.shot.position.x / 36.0 > p1.pos.x + 0.75:
		await frames(1)
	buttons = ["U"]
	await frames(10)
	check(p1.hp == 100.0 and arena.shot == null and dummy.state != "hit", "a shot is parried")


func _bot() -> void:
	await reset(1.2)
	arena.dummy_mode = 2
	p1.hp = 6.0
	await frames(500)
	check(p1.hp == 0.0 and arena.phase == "over" and p1.state == "down", "sparring foe can win")
	arena.dummy_mode = 0

	# The hard foe against someone who tries different things, compared with the old one.
	var dealt := {}
	for mode: int in [2, 3]:
		await reset(3.0, "tu_nguoi")
		seed(7)
		arena.dummy_mode = mode
		var seen := {}
		var hurt := 0.0
		var most := 0
		var guarded := 0
		var struck := 0
		for i in 3000:
			if i % 50 == 0:
				buttons = [["J", "J", "K"][(i / 50) % 3]]
			# Walks away now and then, so the foe has to come after.
			axis = Vector2i(-p1.facing if i % 600 > 400 else p1.facing * int(absf(dummy.pos.x - p1.pos.x) > 1.4), 0)
			var had: String = dummy.state
			await frames(1)
			hurt += 100.0 - p1.hp
			p1.hp = 100.0
			most = maxi(most, p1.combo)
			dummy.hp = 100.0
			if dummy.state != had:
				guarded += int(dummy.state == "guard")
				struck += int(dummy.state == "hit")
				seen[dummy.state] = true
			if dummy.move_id != "":
				seen[dummy.move_id] = true
		dealt[mode] = hurt
		print("mode %d: %d damage, longest combo %d, guarded %d, struck %d, saw %s" % [mode, hurt, most, guarded, struck, seen.keys()])
		if mode == 3:
			check(most >= 3, "the hard foe lands 3 hit combos")
			check(guarded > 0 and struck > 0, "it guards, but not always")
			check(seen.has("sprint"), "it sprints")
	var answers := {"parry": 0, "guard": 0, "hit": 0}
	for i in 40:
		await reset(1.2, "tu_nguoi")
		seed(i)
		arena.dummy_mode = 3
		arena.bot_wait = 99
		p1.start_move("kick")
		while p1.move_phase() == "startup" or (p1.move_phase() == "active" and arena.hitstop <= 0.0):
			await frames(1)
		if answers.has(dummy.state):
			answers[dummy.state] += 1
	check(answers.parry > 0 and answers.guard > answers.parry and answers.hit > 0, "its answers to 40 kicks: %s" % answers)
	var shots := 0
	for i in 12:
		await reset(6.0, "tu_nguoi")
		seed(i)
		arena.dummy_mode = 3
		arena.bot_wait = 0
		await frames(40)
		shots += int(dummy.shot_out)
	check(shots > 0 and shots < 12, "from afar it throws %d times in 12" % shots)
	check(dealt[3] > dealt[2] * 1.5, "the hard foe hurts more")
	arena.dummy_mode = 0


func _frame_data() -> void:
	for skin: String in arena_kits():
		var moves: Dictionary = arena_kits()[skin].moves
		for id: String in moves:
			var m: Dictionary = moves[id]
			var need := ["su", "ac", "rec", "dmg"] + (["stun", "stop", "push"] if m.dmg > 0 else []) + (["cancel"] if m.has("chain") else [])
			if not need.all(func(key: String) -> bool: return m.has(key)):
				check(false, "%s %s has all its frame data" % [skin, id])
	for pair: Array in [["tu_nguoi", "stab", "slash"], ["tu_xeng", "claw_jab", "claw_cross"], ["te_van", "jab", "cross"]]:
		var light: Dictionary = arena_kits()[pair[0]].moves[pair[1]]
		var heavy: Dictionary = arena_kits()[pair[0]].moves[pair[2]]
		check([light.su, light.ac, light.rec, light.stun] == [4, 3, 7, 14] and [heavy.su, heavy.ac, heavy.rec, heavy.stun] == [12, 4, 18, 20], pair[0] + " light 4/3/7/14, heavy 12/4/18/20")
		check(light.chain.J == pair[2], pair[0] + " light leads to heavy")

	# Phases, one tick at a time, out of reach.
	await reset(6.0, "tu_nguoi")
	buttons = ["J"]
	var seen := {}
	await frames(1)
	while p1.state != "attack":
		await frames(1)
	while p1.state == "attack":
		seen[p1.move_phase()] = seen.get(p1.move_phase(), 0) + 1
		if p1.move_phase() == "active" and seen.active == 1:
			check(p1.sprite.frame == strike_frame("stab"), "the first active frame shows the strike drawing")
		await frames(1)
	check(seen == {"startup": 4, "active": 3, "recovery": 7}, "a light punch runs 4, 3, 7 frames: %s" % seen)

	# J J J always gives the three blows: missed, guarded or landed, at any tapping speed.
	for case: Array in [["missed", 6.0, 0], ["guarded", 1.2, 1], ["landed", 1.2, 0]]:
		for pace: int in [6, 9, 14]:
			await reset(case[1], "tu_nguoi")
			arena.dummy_mode = case[2]
			await frames(3)
			var blows := []
			var swings := {}
			for i in 90:
				if i % pace == 0 and i < pace * 3:
					buttons = ["J"]
				await frames(1)
				if p1.move_id != "" and not p1.move_id in blows:
					blows.append(p1.move_id)
				if p1.move_phase() == "active":
					swings[p1.move_id] = swings.get(p1.move_id, 0) + 1
			check(blows == ["stab", "slash", "rise"], "J J J %s, a tap every %d frames: %s" % [case[0], pace, blows])
			if case[0] == "missed":
				check(swings == {"stab": 3, "slash": 4, "rise": 7}, "missed blows keep their active frames")
	arena.dummy_mode = 0
	await reset(6.0, "tu_nguoi")
	buttons = ["J"]
	await frames(40)
	buttons = ["J"]
	await frames(3)
	check(p1.move_id == "stab", "after a pause the chain starts over")
	await reset(1.2, "tu_nguoi")
	p1.start_move("stab")
	await enter("DFJ")
	await frames(20)
	check(p1.move_id == "throw", "a special still cancels a punch that landed")

	for form: String in ["tu_nguoi", "tu_xeng"]:
		await reset(1.2, form)
		await chain("JJ")
		check(dummy.combo == 2 and p1.move_id in ["slash", "claw_cross"], form + " light punch combos into heavy punch")
		check(absf(dummy.combo_damage - (p1.kit.moves[p1.kit.stand.J].dmg + p1.move.dmg * 0.9)) < 0.01 and dummy.duration == 18.0, form + " second hit does 90% damage and hitstun")
		while dummy.state == "hit":
			await frames(1)
		check(dummy.combo == 0, form + " combo resets when hitstun ends")

	# Input buffer: 5 frames before the move ends is early enough, 6 is not.
	for early: int in [5, 6]:
		await reset(6.0, "tu_nguoi")
		p1.start_move("kick")
		while p1.t < p1.duration - early:
			await frames(1)
		buttons = ["J"]
		while p1.move_id == "kick":
			await frames(1)
		await frames(1)
		check((p1.state == "attack") == (early == 5), "press %d frames early: %s" % [early, p1.state])

	# Counter hit.
	await reset(1.2, "tu_nguoi")
	dummy.start_move("cross")
	buttons = ["J"]
	while arena.hitstop <= 0.0:
		await frames(1)
	check(dummy.state == "hit" and dummy.move.is_empty(), "a light punch interrupts a heavy punch in startup")
	check(absf(dummy.hp - (100.0 - 4 * 1.2)) < 0.01 and dummy.duration == 18.0, "counter hit: 1.2 damage, 4 more frames")
	await frames(60)
	check(p1.hp == 100.0, "the interrupted punch never comes out")
	await reset(1.2, "tu_nguoi")
	dummy.start_move("jab")
	dummy.t = 7.0
	p1.start_move("stab")
	p1.t = 3.0
	while arena.hitstop <= 0.0:
		await frames(1)
	check(dummy.hp == 96.0 and dummy.duration == 14.0, "a hit in recovery is no counter")

	# Trade.
	await reset(1.2, "tu_nguoi")
	p1.start_move("stab")
	dummy.start_move("jab")
	while arena.hitstop <= 0.0:
		await frames(1)
	check(p1.state == "hit" and dummy.state == "hit" and p1.hp < 100.0 and p1.hp == dummy.hp, "two blows on one frame hit both")
	await reset(1.2, "tu_nguoi")
	p1.hp = 1.0
	dummy.hp = 1.0
	p1.start_move("stab")
	dummy.start_move("jab")
	await frames(120)
	check(arena.phase == "over" and arena.hud.announcer.text.begins_with("HÒA") and p1.state == "down" and dummy.state == "down", "double knock-out is a draw")

	# Armor and invulnerability.
	for kind: String in ["armor", "inv"]:
		await reset(1.2, "tu_nguoi")
		dummy.start_move("cross")
		dummy.move = dummy.move.merged({kind: [0, 12]})
		p1.start_move("stab")
		await frames(7)
		check(dummy.move_id == "cross" and (dummy.hp < 100.0) == (kind == "armor"), "%s: hp %.1f, still attacking" % [kind, dummy.hp])

	# One attack, one hit.
	await reset(1.2, "tu_nguoi")
	p1.start_move("stab")
	await frames(40)
	check(dummy.hp == 96.0, "one punch hits once")

	# No endless combo, in the open or in the corner, whatever is mashed.
	for corner: bool in [false, true]:
		for mash: String in ["J", "K", "JK", "JJJK"]:
			await reset(1.2, "tu_xeng")
			if corner:
				dummy.pos.x = arena.HALF_WIDTH
				p1.pos.x = arena.HALF_WIDTH - 1.0
			var most := 0
			var stuck := 0
			var longest := 0
			var before := 0
			for i in 900:
				if i % 3 == 0:
					buttons = [mash[(i / 3) % mash.length()]]
				axis = Vector2i(1 if dummy.pos.x - p1.pos.x > 1.2 else 0, 0)
				dummy.hp = 100.0
				await frames(1)
				most = maxi(most, dummy.combo)
				# A lower count is a new combo: the foe was free, even if only for that tick.
				stuck = stuck + 1 if dummy.combo >= before and dummy.combo > 0 else 0
				before = dummy.combo
				longest = maxi(longest, stuck)
			check(most >= 1 and most <= 14 and longest < 400, "mashing %s%s: %d hits at most, held %d frames" % [mash, " in the corner" if corner else "", most, longest])
	# The first free tick after getting up can already be guarded.
	await reset(1.2, "tu_nguoi")
	dummy.play("getup", 26)
	dummy.t = 25.0
	arena.dummy_mode = 1
	p1.start_move("stab")
	p1.t = 3.0
	while arena.hitstop <= 0.0:
		await frames(1)
	check(dummy.state == "guard" and dummy.combo == 0, "a blow on the wake-up tick can be guarded")
	arena.dummy_mode = 0
	# Even hits without any gap end: the stun falls below the fastest startup.
	await reset(1.2, "tu_nguoi")
	for i in 12:
		dummy.receive(p1.kit.moves.stab, p1, true)
	var fastest := 99
	for kit: Dictionary in arena_kits().values():
		for m: Dictionary in kit.moves.values():
			if m.ac > 0:
				fastest = mini(fastest, m.su)
	check(dummy.duration <= fastest, "hitstun ends up at %d, the fastest startup is %d" % [dummy.duration, fastest])


func _low_finish() -> void:
	# J J then down + K ends in the low kick, at any tapping speed and from any distance the punches reach.
	for form: String in ["tu_nguoi", "tu_xeng", "te_van"]:
		var low_kick: String = arena_kits()[form].crouch.K
		for gap: float in [0.8, 1.2, 1.5]:
			for pace: int in [6, 10, 16, 24]:
				await reset(gap, form)
				var blows := []
				var most := 0
				for i in 110:
					axis = Vector2i(0, -1) if i >= pace * 2 - 2 and i < pace * 2 + 4 else Vector2i.ZERO
					if i % pace == 0 and i < pace * 3:
						buttons = ["J" if i < pace * 2 else "K"]
					await frames(1)
					if p1.move_id != "" and not p1.move_id in blows:
						blows.append(p1.move_id)
					most = maxi(most, dummy.combo)
				check(blows.size() == 3 and blows[2] == low_kick and most == (3 if pace <= 10 else 2), "%s J J down+K from %.1f m, a tap every %d frames: %s, %d hits" % [form, gap, pace, blows, most])
	await reset(1.2, "tu_nguoi")
	await chain("JJK")
	check(p1.move_id == "kick" and dummy.combo == 3, "J J K without down is still the standing kick")


func arena_kits() -> Dictionary:
	return load("res://kombat/moves.gd").KITS


func strike_frame(clip: String) -> int:
	var clips: SpriteFrames = p1.sprite.sprite_frames
	var ticks: float = p1.Moves.STRIKES[p1.skin][clip]
	var i := 0
	while ticks > 0.01:
		ticks -= clips.get_frame_duration(clip, i) / clips.get_animation_speed(clip) * 60.0
		i += 1
	return i
