extends Node2D
## Match flow, hit resolution, effects and camera.

const Fighter := preload("res://kombat/fighter.gd")
const Stage := preload("res://kombat/stage.gd")
const Hud := preload("res://kombat/hud.gd")
const Sfx := preload("res://kombat/sfx.gd")
const DebugView := preload("res://kombat/debug.gd")
const PX := Fighter.PX
const ZOOM := 3.0
const HALF_WIDTH := 6.5
const MAX_GAP := 9.4   # Both fighters always fit on screen.
const BODY := 0.72
const FINISH_TIME := 480.0
const MODES := ["Đứng yên", "Đỡ đòn", "Đánh trả", "Khó"]
## The hard foe rolls once per attack it sees: parry, guard, or get caught.
const BOT_PARRY := 0.12
const BOT_GUARD := 0.6
const BOT_REST := [10, 28]   # Frames between its own attacks.
const KEYS := {
	"k_left": [KEY_A, KEY_LEFT, JOY_BUTTON_DPAD_LEFT], "k_right": [KEY_D, KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT],
	"k_jump": [KEY_W, KEY_UP, JOY_BUTTON_DPAD_UP], "k_crouch": [KEY_S, KEY_DOWN, JOY_BUTTON_DPAD_DOWN],
	"k_punch": [KEY_J, KEY_KP_1, JOY_BUTTON_X],
	"k_kick": [KEY_K, KEY_KP_2, JOY_BUTTON_B], "k_cancel": [KEY_O, KEY_KP_6, JOY_BUTTON_LEFT_STICK], "k_parry": [KEY_U, KEY_KP_4, JOY_BUTTON_RIGHT_SHOULDER],
	"k_beast": [KEY_I, KEY_KP_5, JOY_BUTTON_Y],
	"k_help": [KEY_TAB, KEY_F1, JOY_BUTTON_BACK], "k_mode": [KEY_T, KEY_F2, JOY_BUTTON_LEFT_SHOULDER], "k_reset": [KEY_R, KEY_F5, JOY_BUTTON_START],
	"k_debug": [KEY_F3, KEY_F4, JOY_BUTTON_RIGHT_STICK],
}
## Button letters used by the move lists.
const BUTTONS := {"J": "k_punch", "K": "k_kick", "I": "k_beast", "U": "k_parry", "O": "k_cancel"}

static var dummy_mode := 0   # Kept between rounds.
static var debug_on := false

var p1: Fighter
var dummy: Fighter
var hud: Hud
var sfx: Sfx
var stage: Stage
var camera := Camera2D.new()
var phase := "intro"
var phase_time := 0.0
var hitstop := 0.0
var struck: Array[Fighter] = []   # Shiver during hit-stop.
var running := true   # False on frames without a tick: hit-stop and the skipped ones of slow motion.
var contacts: Array = []   # Blows of this tick, as arguments of _land.
var kick := 0.0      # Camera knock along the blow, in pixels.
var slowmo := 0.0
var trauma := 0.0
var shot: Node2D
var shot_dir := 1
var shot_life := 0.0
var bot_clock := 0
var bot_plan: Array = []   # Inputs for the next frames.
var bot_wait := 30
var bot_answer := ""
var bot_seen := 0.0
## Tests replace these to script the fighters: each returns [axis, buttons, guard].
var player_input := _keyboard
var foe_input := _bot


func _ready() -> void:
	for action: String in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			for i in 2:
				var key := InputEventKey.new()
				key.physical_keycode = KEYS[action][i]
				InputMap.action_add_event(action, key)
			var pad := InputEventJoypadButton.new()
			pad.button_index = KEYS[action][2]
			InputMap.action_add_event(action, pad)
	texture_filter = TEXTURE_FILTER_NEAREST
	sfx = Sfx.new()
	add_child(sfx)
	stage = Stage.new()
	add_child(stage)
	p1 = Fighter.new()
	dummy = Fighter.new()
	for f: Fighter in [dummy, p1]:
		f.arena = self
		add_child(f)
	p1.foe = dummy
	dummy.foe = p1
	p1.setup("tu_nguoi", -1.6, 1)
	dummy.setup("te_van", 1.6, -1)
	add_child(camera)
	camera.zoom = Vector2.ONE * ZOOM
	camera.position = Vector2(0, -160)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.arena = self
	layer.add_child(hud)
	var debug := DebugView.new()
	debug.arena = self
	add_child(debug)
	hud.announce("%s VS %s" % [p1.display_name, dummy.display_name], Color("fff2c8"))
	play("gong", -2.0)


func _keyboard() -> Array:
	var axis := Vector2i(int(Input.is_action_pressed("k_right")) - int(Input.is_action_pressed("k_left")),
		int(Input.is_action_pressed("k_jump")) - int(Input.is_action_pressed("k_crouch")))
	var buttons := []
	for b: String in BUTTONS:
		if Input.is_action_just_pressed(BUTTONS[b]):
			buttons.append(b)
	return [axis, buttons, false]   # Players guard by walking back.


func controls_live() -> bool:
	return phase in ["fight", "finish"]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("k_help"):
		hud.help.visible = not hud.help.visible
	elif event.is_action_pressed("k_mode"):
		dummy_mode = (dummy_mode + 1) % MODES.size()
	elif event.is_action_pressed("k_debug"):
		debug_on = not debug_on
	elif event.is_action_pressed("k_reset"):
		get_tree().reload_current_scene()


func _physics_process(_delta: float) -> void:
	if hud.help.visible:
		return
	# The fight only moves in whole ticks: slow motion runs one frame in three.
	running = true
	if hitstop > 0.0:
		hitstop -= 1.0
		running = false
		for f in struck:
			f.shiver(hitstop)
	elif slowmo > 0.0:
		slowmo -= 1.0
		running = fmod(slowmo, 3.0) == 0.0
	var step := float(running)
	p1.read.callv(player_input.call())
	dummy.read.callv(foe_input.call())
	phase_time += step
	_flow()
	if running:
		p1.tick(step)
		dummy.tick(step)
		_separate()
		_leash()
		for pair: Array in [[p1, dummy], [dummy, p1]]:
			_try_hit(pair[0], pair[1])
		_fly_shot(step)
		_apply_contacts()
	_move_camera()


func _set_phase(new_phase: String) -> void:
	phase = new_phase
	phase_time = 0.0


func _flow() -> void:
	match phase:
		"intro":
			if phase_time == 70.0:
				hud.announce("ROUND 1")
			elif phase_time >= 120.0:
				hud.announce("FIGHT!", Color("ff4a2a"))
				play("gong", 0.0, 1.3)
				_set_phase("fight")
		"fight":
			if phase_time == 45.0:
				hud.announcer.text = ""
			if dummy.hp <= 0.0 and p1.hp <= 0.0:
				if not dummy.airborne():
					dummy.play("down", 0)
				_end("HÒA")
			elif dummy.hp <= 0.0:
				_set_phase("finish")
				slowmo = 40.0
				hud.announce("FINISH IT!", Color("ff2a2a"))
				play("gong", 0.0, 0.7)
			elif p1.hp <= 0.0:
				_end("%s THẮNG" % dummy.display_name)
		"finish":
			if phase_time > FINISH_TIME:
				dummy.play("down", 999)
				_end("%s THẮNG" % p1.display_name)
		"fatality":
			_fatality()
		"over":
			if phase_time > 40.0 and p1.hp > 0.0 and p1.state == "idle" and dummy.hp <= 0.0:
				p1.play("win", 0)


func _end(text: String) -> void:
	_set_phase("over")
	hud.announce(text + "\n[R] đấu lại")


func beast_blast(who: Fighter) -> void:
	burst(who.pos + Vector2(0, 0.9), "sparks", 40)
	burst(who.pos + Vector2(0, 0.9), "fur", 30)
	burst(who.pos, "dirt", 20)
	_flash(who.pos + Vector2(0, 0.9), 1, who.facing, 2)
	play("heavy", 4.0, 0.8)
	sfx.duck()
	shake(0.35)
	if absf(who.foe.pos.x - who.pos.x) < 2.0 and who.foe.can_be_hit():
		_touch(who, who.foe, Fighter.Moves.MORPH_BLAST, who.foe.pos + Vector2(0, 0.9), true)


func start_fatality(killer: Fighter) -> void:
	# Finishers belong to the beast.
	if killer.kit.has("beast"):
		killer.become(killer.kit.beast)
		burst(killer.pos + Vector2(0, 0.9), "fur", 30)
	killer.start_move("fatality")
	killer.set_meta("from", killer.pos.x)
	_set_phase("fatality")
	hud.announce("")
	hud.show_move("")


func _fatality() -> void:
	var t := p1.t
	if t < 26.0:
		if t >= 15.0:
			p1.pos.x = lerpf(p1.get_meta("from"), dummy.pos.x, smoothstep(15.0, 26.0, t))
	elif t < 88.0:
		# The foe is dragged down by whatever digs below.
		p1.pos.x = dummy.pos.x
		if t >= 34.0:
			dummy.buried = maxf(dummy.buried, lerpf(1.0, 82.0, clampf((t - 34.0) / 50.0, 0.0, 1.0)))
			trauma = maxf(trauma, 0.12)
			if fmod(t, 6.0) < 1.0:
				burst(dummy.pos, "dirt", 10)
				play("crunch", -4.0, 0.6)
	elif t < 96.0:
		dummy.buried = 82.0
		p1.pos.x = clampf(dummy.pos.x - p1.facing * 1.5 * (t - 88.0) / 8.0, -HALF_WIDTH, HALF_WIDTH)
	if t >= 96.0 and not p1.has_meta("out"):
		p1.set_meta("out", true)
		burst(p1.pos, "dirt", 40)
		play("hit", 4.0, 0.7)
		play("thud", 3.0)
		trauma = 0.5
		slowmo = 40.0
		hud.announce("FATALITY", Color("e01818"))
		play("gong", 3.0, 0.55)
	elif t > 163.0 and not p1.has_meta("ate"):
		p1.set_meta("ate", true)
		play("crunch", 3.0)
		burst(p1.pos + Vector2(p1.facing * 0.75, 1.25), "crumbs", 16)
	elif t > 210.0:
		_end("%s THẮNG" % p1.display_name)


func _bot() -> Array:
	bot_clock += 1
	var gap := p1.pos.x - dummy.pos.x
	if not controls_live() or dummy_mode == 0:
		return [Vector2i.ZERO, [], false]
	if dummy_mode == 1:
		# Guards the height the player attacks from, except overheads.
		var low: bool = p1.move.get("type", "") == "low"
		return [Vector2i(0, -1 if low else 0), [], true]
	if dummy_mode == 3:
		return _hard_bot(gap)
	if absf(gap) > 1.15:
		return [Vector2i(int(signf(gap)), 0), [], false]
	if bot_clock % 55 == 0:
		return [Vector2i(0, -int(randf() < 0.3)), [["J", "K"].pick_random()], false]
	return [Vector2i.ZERO, [], false]


## Plays with the same buttons and rules as a person.
func _hard_bot(gap: float) -> Array:
	if not running:
		return [dummy.axis, [], dummy.forced_guard]
	var near := absf(gap)
	var toward := Vector2i(1 if gap > 0.0 else -1, 0)
	var shot_near := p1.shot_out and shot and absf(shot.position.x / PX - dummy.pos.x) < 1.6
	var threat: bool = shot_near or (p1.state == "attack" and p1.move.ac > 0 and p1.move_phase() != "recovery" and near < 3.0)
	if not threat:
		bot_answer = ""
	elif bot_answer == "" or (p1.t < bot_seen and not shot_near):
		var roll := randf()
		bot_answer = "parry" if roll < BOT_PARRY and dummy.parry_wait == 0 else ("guard" if roll < BOT_PARRY + BOT_GUARD else "caught")
	bot_seen = p1.t
	if threat and dummy.state != "attack":
		if bot_answer == "parry":
			var now: bool = absf(shot.position.x / PX - dummy.pos.x) < 0.9 if shot_near else p1.t >= p1.move.su - 4
			return [Vector2i.ZERO, ["U"] if now else [], false]
		if bot_answer == "guard":
			bot_plan.clear()
			return [Vector2i(0, -1 if p1.move.get("type", "") == "low" else 0), [], true]
	if not bot_plan.is_empty():
		return bot_plan.pop_front()
	if dummy.state == "attack":
		# Finishes a combo that hit, seldom one that was guarded.
		if dummy.landed and dummy.move.has("chain") and dummy.queued.is_empty() and (p1.state != "guard" or randf() < 0.05):
			var next: String = dummy.move.chain.keys().pick_random()
			return [Vector2i(0, -1) if next.length() > 1 else Vector2i.ZERO, [next.right(1)], false]
		return [Vector2i.ZERO, [], false]
	if dummy.state == "sprint":
		return [toward, [["J", "K"].pick_random()] if near < 2.2 else [], false]
	if not dummy.state in Fighter.NEUTRAL or not p1.can_be_hit():
		return [Vector2i.ZERO, [], false]
	if p1.move_phase() == "recovery" and near < 1.6:
		return [Vector2i.ZERO, ["J"], false]   # Punishes a miss.
	bot_wait -= 1
	if near > 3.2 and bot_wait <= 0:
		bot_wait = randi_range(30, 70)
		if randf() < 0.6:
			bot_plan = [[Vector2i.ZERO, [], false], [toward, [], false], [Vector2i.ZERO, [], false], [toward, [], false], [toward, [], false]]
		else:
			bot_plan = [[Vector2i(0, -1), [], false], [Vector2i.ZERO, [], false], [toward, ["J"], false]]
		return bot_plan.pop_front()
	if near > 1.25:
		return [toward, [], false]
	if bot_wait <= 0:
		bot_wait = randi_range(BOT_REST[0], BOT_REST[1])
		var low := randf() < 0.3
		return [Vector2i(0, -1) if low else toward * [0, 0, 1, -1].pick_random(), [["J", "J", "K"].pick_random()], false]
	return [Vector2i.ZERO, [], false]


func _separate() -> void:
	if p1.move.has("ghost") or dummy.move.has("ghost") or absf(p1.pos.y - dummy.pos.y) > 1.1:
		return
	if p1.state == "down" or dummy.state == "down" or phase == "fatality" or dummy.buried > 0.0:
		return
	var gap := dummy.pos.x - p1.pos.x
	var overlap := BODY - absf(gap)
	if overlap <= 0.0:
		return
	var dir := signf(gap) if gap != 0.0 else float(p1.facing)
	p1.pos.x -= dir * overlap / 2
	dummy.pos.x += dir * overlap / 2
	# A cornered fighter cannot give way, so the other one does.
	for f: Fighter in [p1, dummy]:
		f.pos.x = clampf(f.pos.x, -HALF_WIDTH, HALF_WIDTH)
	if absf(dummy.pos.x - p1.pos.x) < BODY - 0.01:
		if absf(dummy.pos.x) >= HALF_WIDTH:
			p1.pos.x = dummy.pos.x - dir * BODY
		else:
			dummy.pos.x = p1.pos.x + dir * BODY


## Stops whoever walks away once the screen is full.
func _leash() -> void:
	var extra := absf(p1.pos.x - dummy.pos.x) - MAX_GAP
	if extra > 0.0:
		var dir := signf(dummy.pos.x - p1.pos.x)
		p1.pos.x += dir * extra / 2
		dummy.pos.x -= dir * extra / 2


func _try_hit(a: Fighter, b: Fighter) -> void:
	if not a.attack_ready() or not b.can_be_hit():
		return
	var box := a.hitbox()
	if not box.intersects(b.hurtbox(), true):
		return
	a.hit_index += 1
	a.landed = true
	var point := Vector2(lerpf(a.pos.x, b.pos.x, 0.75), clampf(box.get_center().y, b.pos.y + 0.2, b.pos.y + 1.5))
	_touch(a, b, a.move, point, a.hit_index >= a.move.get("hits", 1))


## Notes a blow. Nothing changes until every blow of the tick is known, so two can land at once.
func _touch(a: Fighter, b: Fighter, m: Dictionary, point: Vector2, last_hit: bool) -> void:
	contacts.append([a, b, m, point, last_hit, b.move_phase() in ["startup", "active"]])


func _apply_contacts() -> void:
	if contacts.is_empty():
		return
	struck.clear()
	for contact: Array in contacts:
		_land.callv(contact)
	contacts.clear()


func _land(a: Fighter, b: Fighter, m: Dictionary, point: Vector2, last_hit: bool, counter: bool) -> void:
	var result := b.receive(m, a, last_hit, counter)
	struck.append(b)
	var dir := signf(b.pos.x - a.pos.x)
	if result == "parried":
		burst(point, "sparks", 24)
		_flash(point, 0, -dir, 1, Color(0.45, 0.85, 1.6))   # Blue, so it never reads as a hit.
		play("clang", 2.0, 1.35)
		play("hit", 0.0, 0.8)
		sfx.duck()
		hitstop = maxf(hitstop, 12.0)
		kick = -dir * 4.0
		show_move(b, "PARRY!")
		if not m.has("shot"):
			struck[-1] = a
			a.stagger(dir)
		return
	if result == "blocked":
		burst(point, "sparks", 8)
		play("clang", -4.0, randf_range(0.95, 1.1))
		hitstop = maxf(hitstop, 5.0)
		kick = dir * 2.0
		return
	var heavy := m.has("heavy")
	burst(point, "sparks", 22 if heavy else 12)
	burst(point, b.kit.chips, 26 if heavy else 12)
	_flash(point, int(heavy), dir)
	var pitch := randf_range(0.92, 1.08)
	if m.has("cut"):
		_flash(point, 2, dir)
		play("slash", 0.0, pitch)
	if heavy:
		burst(b.pos, "dirt", 14)
		play("heavy", 3.0, pitch)
		play("crack", 0.0, pitch)
		sfx.duck()
		camera.zoom *= 1.04
	else:
		play("hit", -3.0 if m.has("cut") else 1.0, pitch)
	hitstop = maxf(hitstop, m.stop)
	shake(0.32 if heavy else 0.1)
	kick = dir * (7.0 if heavy else 2.5)
	if b.combo > 1 and b == dummy:
		hud.show_combo(b.combo, b.combo_damage)
	if phase == "finish" and phase_time > 1.0:
		slowmo = 45.0
		_end("%s THẮNG" % p1.display_name)


func throw_shot(thrower: Fighter) -> void:
	thrower.shot_out = true
	shot = Node2D.new()
	shot.set_meta("owner", thrower)
	var look := AnimatedSprite2D.new()
	look.sprite_frames = thrower.sprite.sprite_frames
	look.centered = false
	look.offset = thrower.sprite.offset + Vector2(0, thrower.move.shot_height)
	look.play(thrower.move.shot)
	shot.add_child(look)
	add_child(shot)
	shot_dir = thrower.facing
	shot.scale.x = shot_dir
	shot.position = Vector2(thrower.pos.x + shot_dir * 1.2, -1.0) * PX
	shot_life = 0.0
	play("whoosh", 2.0, 0.6)


func _fly_shot(step: float) -> void:
	if not shot:
		return
	var thrower: Fighter = shot.get_meta("owner")
	var target := thrower.foe
	shot_life += step
	shot.position.x += shot_dir * 8.5 * PX * step / 60.0
	if thrower.kit.moves.throw.has("spin"):
		# Quarter turns keep the pixels square.
		shot.rotation = floorf(shot_life / 5.0) * PI / 2 * shot_dir
	var at := Vector2(shot.position.x, -shot.position.y) / PX
	var hit: bool = target.can_be_hit() and shot_box().intersects(target.hurtbox(), true)
	if hit:
		_touch(thrower, target, thrower.kit.moves.throw, at, true)
	if hit or shot_life > 75.0:
		shot.queue_free()
		shot = null
		thrower.shot_out = false


func shot_box() -> Rect2:
	return Rect2(shot.position.x / PX - 0.2, -shot.position.y / PX, 0.4, 0.1)


## A fading copy of the fighter, left behind by fast moves.
func ghost(who: Fighter) -> void:
	var copy := Sprite2D.new()
	copy.texture = who.sprite.sprite_frames.get_frame_texture(who.sprite.animation, who.sprite.frame)
	copy.centered = false
	copy.offset = who.sprite.offset
	copy.position = who.position
	copy.scale.x = who.scale.x
	copy.modulate = Color(who.kit.slash) * Color(0.7, 0.6, 1.0, 0.45)
	add_child(copy)
	move_child(copy, dummy.get_index())
	var tween := create_tween()
	tween.tween_property(copy, "modulate:a", 0.0, 0.16)
	tween.tween_callback(copy.queue_free)


func show_move(who: Fighter, text: String) -> void:
	if who == p1:
		hud.show_move(text)


func play(id: String, db := 0.0, pitch := 1.0) -> void:
	sfx.play(id, db, pitch)


func shake(amount: float) -> void:
	trauma = maxf(trauma, amount)


func dust(at: Vector2) -> void:
	burst(at + Vector2(0, 0.05), "dust", 9)


## at is in metres, y up.
func burst(at: Vector2, kind: String, amount: int) -> void:
	# [colors, largest pixel, speed, gravity, lifetime]
	var look: Array = {
		"sparks": [["fff6c8", "ffc04a", "ff7a2a"], 2.0, 170.0, 200.0, 0.3], "crumbs": [["f7c777", "d98e3f", "96551f"], 2.0, 70.0, 260.0, 0.6],
		"fur": [["8d7b98", "5f5070", "3d3350"], 2.0, 95.0, 220.0, 0.6], "scale": [["e8a05a", "b8682f", "74381f"], 3.0, 105.0, 260.0, 0.7],
		"dirt": [["a5835a", "7a5a3c", "4d3828"], 3.0, 110.0, 300.0, 0.6], "dust": [["8d8399", "6d627d"], 3.0, 32.0, -20.0, 0.4],
	}[kind]
	var p := CPUParticles2D.new()
	var colors := Gradient.new()
	colors.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	colors.offsets = range(look[0].size()).map(func(i: int) -> float: return float(i) / look[0].size())
	colors.colors = look[0].map(func(c: String) -> Color: return Color(c))
	p.color_initial_ramp = colors
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = look[4]
	p.direction = Vector2.UP
	p.spread = 90.0
	p.initial_velocity_min = look[2] * 0.3
	p.initial_velocity_max = look[2]
	p.gravity = Vector2(0, look[3])
	p.scale_amount_min = 1.0
	p.scale_amount_max = look[1]
	p.position = Vector2(at.x, -at.y) * PX
	p.finished.connect(p.queue_free)
	add_child(p)
	p.emitting = true


## kind: 0 light, 1 heavy, 2 cut (the rows of spark.png).
func _flash(at: Vector2, kind: int, dir: float, size := 1, tint := Color.WHITE) -> void:
	var spark := Sprite2D.new()
	spark.texture = load("res://kombat/art/spark.png")
	spark.hframes = 5
	spark.vframes = 3
	spark.frame = kind * 5
	spark.flip_h = dir < 0.0
	spark.scale = Vector2.ONE * size
	spark.modulate = tint
	spark.position = (Vector2(at.x, -at.y) * PX).round()
	add_child(spark)
	var tween := create_tween()
	tween.tween_property(spark, "frame", kind * 5 + 4, 0.18 if kind == 0 else 0.28)
	tween.tween_callback(spark.queue_free)


func _move_camera() -> void:
	var top := maxf(p1.pos.y, dummy.pos.y)
	var target := Vector2((p1.pos.x + dummy.pos.x) / 2, 1.8 + top * 0.35)
	var zoom := ZOOM
	if phase == "fatality" or (phase == "over" and p1.state == "win"):
		target = Vector2(p1.pos.x, 1.35)
		zoom = ZOOM + 1.0
	var speed := 0.035 if phase == "intro" else 0.12
	camera.zoom = camera.zoom.lerp(Vector2.ONE * zoom, speed)
	camera.position = camera.position.lerp(Vector2(target.x, -target.y) * PX, speed)
	trauma = maxf(0.0, trauma - 0.018)
	kick *= 0.8
	camera.offset = (Vector2(randf_range(-1, 1) * trauma * 14.0 + kick, randf_range(-1, 1) * trauma * 14.0)).round()
	stage.scroll(camera.position.x)
