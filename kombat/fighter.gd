extends Node2D
## One fighter: input buffer, state machine, sprite playback.
## pos is in metres with y up; the node position is derived from it. Times are in frames (1/60 s).

const Moves := preload("res://kombat/moves.gd")
const PX := 36.0   # Pixels per metre.
const MAX_HP := 100.0
const GRAVITY := 21.0
const WALK := 2.7
const WALK_BACK := 2.1
const JUMP_SPEED := 7.6
const AIR_TURN := 22.0        # How fast a jump can be steered, m/s2.
const PARRY_WINDOW := 6.0     # 100 ms.
const PARRY_COOLDOWN := 270   # 4.5 s.
const BACKSTEP := 16.0
const SPRINT := 8.75
const SPRINT_MIN := 13.0   # Frames a quick double tap lasts.
const BUFFER := 5
const CHAIN_GRACE := 12      # Frames after a move in which its chain can still go on.
const COUNTER_DAMAGE := 1.2
const COUNTER_STUN := 4
const COMBO_LOSS := 0.1      # Damage, hitstun and lift lost with every hit of a combo.
const MIN_DAMAGE := 0.4
const MIN_STUN := 4          # Below the fastest startup, so no combo goes on for ever.
const HURT_HALF := 0.25      # Half the width of a hurtbox.
const MAX_RAGE := 100.0
const RAGE_LOSS := 2.5     # Gauge a beast loses per point of damage taken.
const MORPH_AT := 24.0      # Length of the human half of the change.
const NEUTRAL := ["idle", "crouch", "block"]
const HURT := ["hit", "guard", "air_hit", "down", "getup", "dizzy", "dead"]

var arena: Node
var foe: Node2D
var skin := ""
var kit := {}
var pos := Vector2.ZERO
var sprite := AnimatedSprite2D.new()
var shadow := Sprite2D.new()
var slash := Sprite2D.new()
var flash := 0.0
var reaction := "hurt"   # Clip of the last blow taken: "hurt" to the head, "gut" to the body.
var beast_frames: SpriteFrames
var landing := 0.0    # Frames left of the bent-knee landing.
var buried := 0.0     # Pixels pulled into the ground by the fatality.
var display_name := ""
var hp := MAX_HP
var facing := 1
var state := "idle"
var t := 0.0
var duration := 0.0
var vel := Vector2.ZERO
var move := {}
var move_id := ""
var hit_index := 0
var parry_left := 0.0   # Frames in which a blow is turned away.
var parry_wait := 0     # Real frames until the next parry.
var landed := false   # The current attack touched the foe.
var queued: Array = []   # Buttons tapped during a chain, one blow each; "DK" is K with down held.
var chain_next := {}     # Chain of the move that just ended, open until chain_until.
var chain_until := 0
var combo := 0        # Hits taken in a row.
var combo_damage := 0.0
var heals := 3
var rage := 0.0       # Full at the start. A beast loses it only when hit; a human wins it back by fighting.
var shot_out := false

var axis := Vector2i.ZERO   # x relative to the world, y: -1 down, 1 up.
var guarding := false        # Holding back, or told to by the training dummy.
var forced_guard := false
var taps: Array = []        # [token, frame]
var pressed := {}           # button -> frame
var clock := 0

var walk_clock := 0.0
var life := 0.0


func setup(new_skin: String, x: float, face: int) -> void:
	skin = new_skin
	kit = Moves.KITS[skin]
	if kit.has("beast"):
		rage = MAX_RAGE
		beast_frames = load("res://kombat/art/%s.tres" % kit.beast)   # Loaded now so the change does not stutter.
	display_name = kit.title
	facing = face
	pos.x = x
	shadow.texture = load("res://kombat/art/shadow.png")
	add_child(shadow)
	sprite.sprite_frames = load("res://kombat/art/%s.tres" % skin)
	sprite.centered = false
	sprite.offset = Vector2(-92, -122)   # The feet anchor of every frame.
	var hide_below := ShaderMaterial.new()
	hide_below.shader = Shader.new()
	hide_below.shader.code = """shader_type canvas_item;
uniform float depth = 0.0;
uniform float flash = 0.0;
varying float y;
void vertex() { y = VERTEX.y; }
void fragment() {
	if (y > 1.0 - depth) discard;
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.97, 0.88), flash);
}"""
	sprite.material = hide_below
	add_child(sprite)
	slash.texture = load("res://kombat/art/slash.png")
	slash.hframes = 3
	slash.modulate = Color(kit.slash)
	add_child(slash)
	_animate(0.0, 0.0)


## Swaps body and move list; health, position and state stay.
func become(new_skin: String) -> void:
	skin = new_skin
	kit = Moves.KITS[skin]
	sprite.sprite_frames = load("res://kombat/art/%s.tres" % skin)
	slash.modulate = Color(kit.slash)


## Called every real frame, also while the fight is frozen, so no press is lost. The input clock stands still then.
func read(new_axis: Vector2i, buttons: Array, guard: bool) -> void:
	parry_wait = maxi(0, parry_wait - 1)
	if arena.running:
		clock += 1
	if new_axis.x != axis.x and new_axis.x != 0:
		_tap("F" if new_axis.x == facing else "B")
	if new_axis.y != axis.y and new_axis.y != 0:
		_tap("U" if new_axis.y > 0 else "D")
	axis = new_axis
	guarding = guard or (axis.x != 0 and axis.x == -facing)
	forced_guard = guard
	for b: String in buttons:
		pressed[b] = clock
		if move.has("chain") and b in kit.stand and queued.size() < 2:
			queued.append("D" + b if axis.y < 0 else b)


func _tap(token: String) -> void:
	taps.append([token, clock])
	if taps.size() > 6:
		taps.pop_front()
	if token == "D" and state in NEUTRAL and arena.controls_live() and _did("DDD"):
		play("deep_crouch", 24)
		flash = 3.0   # A gleam says the kick is ready.
		arena.dust(pos)
		arena.play("whoosh", -2.0, 0.6)


func _did(seq: String) -> bool:
	if taps.size() < seq.length() or clock - taps[-1][1] > 18:
		return false
	for i in seq.length():
		var tap: Array = taps[taps.size() - seq.length() + i]
		if tap[0] != seq[i] or clock - tap[1] > 45:
			return false
	return true


func _take(button: String) -> bool:
	if pressed.has(button) and clock - pressed[button] <= BUFFER:
		pressed.erase(button)
		return true
	return false


func airborne() -> bool:
	return pos.y > 0.0


func height() -> float:
	if state == "down":
		return 0.3
	if state == "deep_crouch":
		return 0.9
	if state == "crouch" or move.get("base", "") == "crouch" or (state in ["block", "guard"] and axis.y < 0):
		return 1.12
	return 1.8


func tick(step: float) -> void:
	var dt := step / 60.0
	t += step
	life += dt
	if buried > 0.0:
		_animate(step, 0.0)
		return
	if fmod(t, 3.0) < step and (state in ["sprint", "backstep"] or (state == "attack" and (move.has("heavy") or move.has("special")) and t > move.su - 4 and t < move.su + 6)):
		arena.ghost(self)
	var before := pos.x
	parry_left = maxf(0.0, parry_left - step)
	if (state in NEUTRAL or state in ["hit", "guard", "deep_crouch"]) and arena.controls_live() and _take("U"):
		_parry()
	match state:
		"idle", "crouch", "block":
			_neutral(dt)
		"jump":
			if axis.x != 0:
				# Steering never brakes a running jump that already goes that way.
				var top := maxf(3.3, vel.x * axis.x)
				vel.x = move_toward(vel.x, axis.x * top, AIR_TURN * dt)
			_fly(dt)
			if state == "jump":
				for b: String in kit.stand:
					if _take(b):
						_face()
						start_move(kit.air)
						break
		"sprint":
			_sprint(step, dt)
		"backstep":
			pos.x -= facing * 11.0 * (1.0 - t / BACKSTEP) * dt
			if fmod(t, 4.0) < step:
				arena.burst(pos, "dust", 3)
			if t >= duration:
				_to_idle()
		"deep_crouch":
			if _take("K"):
				taps.clear()
				start_move("drop_kick")
			elif _attacks():
				pass
			elif axis.y > 0:
				_jump(axis.x * 3.3)
			elif t >= duration and axis.y >= 0:
				_to_idle()
		"parry":
			if t >= duration:
				_to_idle()
		"attack":
			if not _cancel():
				_attack(step, dt)
		"hit", "guard":
			_slide(dt)
			if absf(vel.x) > 1.5 and fmod(t, 5.0) < step:
				arena.burst(pos, "dust", 3)   # Heels skid.
			if t >= duration:
				_to_idle()
		"air_hit":
			_fly(dt)
		"down":
			_slide(dt)
			if t >= duration and (hp > 0.0 or arena.phase == "finish"):
				play("getup", 26)
		"getup":
			if t >= duration:
				_to_idle()
		"morph":
			if t >= MORPH_AT and kit.has("beast"):
				become(kit.beast)
				arena.beast_blast(self)
			if t >= duration:
				_to_idle()
	if kit.has("human") and arena.phase == "fight" and rage == 0.0 and state in NEUTRAL:
		become(kit.human)
		arena.burst(pos + Vector2(0, 0.8), "dust", 30)
		arena.play("whoosh", 0.0, 0.6)
	pos.x = clampf(pos.x, -arena.HALF_WIDTH, arena.HALF_WIDTH)
	_animate(step, (pos.x - before) * facing / maxf(dt, 0.0001))


func _neutral(dt: float) -> void:
	if hp <= 0.0 and arena.phase == "finish":
		_enter("dizzy")
		return
	_face()
	if not arena.controls_live():
		state = "idle"
		return
	if _attacks():
		return
	if kit.has("beast") and rage >= MAX_RAGE and _take("I"):
		play("morph", 46)
		arena.play("gong", -4.0, 1.6)
		arena.show_move(self, "HÓA THÚ!")
		return
	if axis.y > 0:
		_jump(axis.x * 3.3)
		return
	if forced_guard or (guarding and _threatened() and not _did("BB")):
		state = "block"
		return
	if axis.y < 0:
		state = "crouch"
		return
	state = "idle"
	for dir: String in ["F", "B"]:
		if _did(dir + dir) and clock - taps[-2][1] < 16:
			taps.clear()
			if dir == "F":
				vel = Vector2(facing * SPRINT, 0)
				play("sprint", SPRINT_MIN)
			else:
				play("backstep", BACKSTEP)
			arena.dust(pos)
			arena.play("whoosh", -6.0, 1.2)
			return
	if axis.x != 0:
		var speed := WALK if axis.x == facing else WALK_BACK
		pos.x += axis.x * speed * dt


## Runs for as long as the direction is held.
func _sprint(step: float, dt: float) -> void:
	pos.x += vel.x * dt
	var gap: float = (foe.pos.x - pos.x) * facing
	if fmod(t, 12.0) < step:
		arena.dust(pos)
	if not arena.controls_live():
		_to_idle()
	elif _take("J"):
		start_move("sprint_punch")
	elif _take("K"):
		start_move("sprint_kick")
	elif _attacks():
		return
	elif axis.y > 0:
		_jump(facing * 5.0)
	elif (t >= duration and axis.x != facing) or guarding or axis.y < 0 or gap < arena.BODY + 0.1:
		_to_idle()


## An attack is coming: holding back stops the walk and raises the guard.
func _threatened() -> bool:
	return foe.shot_out or (foe.state == "attack" and absf(foe.pos.x - pos.x) < 3.0)


## Also works between the hits of a combo. A miss there does not end the stun, so it is no free escape.
func _parry() -> void:
	if parry_wait > 0:
		return
	parry_wait = PARRY_COOLDOWN
	parry_left = PARRY_WINDOW
	arena.play("whoosh", -2.0, 1.5)
	if state == "hit":
		flash = 2.0
	else:
		play("parry", 20)


## The attacker loses the rest of the combo and stands open.
func stagger(away_from: float) -> void:
	pressed.clear()
	taps.clear()
	reaction = "hurt"
	vel = Vector2(-away_from * 5.0, 0)
	if airborne():
		vel.y = 3.0
		play("air_hit", 999)
	else:
		play("hit", 38)
	_animate(0.0, 0.0)


func _jump(speed: float) -> void:
	vel = Vector2(speed, JUMP_SPEED)
	_enter("jump")
	pos.y = 0.001
	arena.play("whoosh", -8.0, 0.7)


## Drops the attack before it connects. Once it has touched the foe only chains go on, or jabs would never end.
func _cancel() -> bool:
	if landed or move_id == "fatality" or not can_be_hit() or not _take("O"):
		return false
	arena.play("whoosh", -4.0, 1.6)
	if airborne():
		play("jump", 0)
		t = (JUMP_SPEED - vel.y) / GRAVITY * 60.0
	else:
		arena.dust(pos)
		landing = 6.0
		_to_idle()
	return true


func _attacks() -> bool:
	if arena.phase == "finish" and foe.hp <= 0.0 and foe.state == "dizzy" and _did(Moves.FATALITY_SEQ) and absf(foe.pos.x - pos.x) < 2.2 and _take("I"):
		arena.start_fatality(self)
		return true
	for id: String in kit.specials:
		var m: Dictionary = kit.moves[id]
		if (id == "throw" and shot_out) or (id == "eat" and (heals <= 0 or shot_out)):
			continue
		if _did(m.seq) and _take(m.btn):
			taps.clear()
			start_move(id)
			return true
	var normals: Dictionary = kit.crouch if axis.y < 0 else kit.stand
	if axis.y >= 0 and axis.x != 0:
		normals = kit.stand.merged(kit.forward if axis.x == facing else kit.back, true)
	for b: String in normals:
		if _take(b):
			var follow: bool = axis.y >= 0 and clock <= chain_until and chain_next.has(b)
			start_move(chain_next[b] if follow else normals[b])
			return true
	return false


func start_move(id: String) -> void:
	move = kit.moves[id]
	hit_index = 0
	landed = false
	queued = []
	chain_next = {}
	pressed.erase("O")
	var active := move
	play("attack", _active_end(move) + move.rec)
	move = active
	move_id = id
	if move.has("special"):
		arena.show_move(self, move.name)
	if id != "eat":
		arena.play("whoosh", -3.0, 0.75 if move.has("heavy") else 1.1)


func _attack(step: float, dt: float) -> void:
	if airborne():
		_fly(dt)
		return
	for f: Array in move.get("fwd", []):
		if t >= f[0] and t < f[1]:
			pos.x += facing * f[2] * dt
	if move.has("seek") and t >= move.seek[0] and t < move.seek[1]:
		pos.x = move_toward(pos.x, foe.pos.x - facing * 0.5, 9.0 * dt)
	if move.has("inv"):
		for edge: int in move.inv:
			if t >= edge and t - step < edge:
				arena.burst(pos, "dirt", 26)
				arena.play("thud", -2.0, 1.2)
	if move.has("shot") and t >= move.su and t - step < move.su:
		arena.throw_shot(self)
	for bite: int in move.get("bites", []):
		if t >= bite and t - step < bite:
			arena.play("crunch", 0.0, randf_range(0.9, 1.1))
			arena.burst(pos + Vector2(facing * 0.75, 1.25), "crumbs", 10)
	if move.has("heal_at") and t >= move.heal_at and t - step < move.heal_at:
		heals -= 1
		hp = minf(MAX_HP, hp + 12.0)
	var special := _wanted_special()
	if special != "":
		if hit_index > 0 and not move.has("special") and t >= move.su + 3 and not foe.state in NEUTRAL:
			pressed.erase(kit.moves[special].btn)
			taps.clear()
			_face()
			start_move(special)
			return
	elif move.has("chain"):
		# A miss still swings through its active frames first.
		var opens: int = move.cancel[0] if landed else maxi(move.cancel[0], _active_end(move))
		while not queued.is_empty() and t >= opens and t < move.cancel[1]:
			var b: String = queued.pop_front()
			if axis.y < 0 and move.chain.has("D" + b):
				b = "D" + b   # Down came just after the button.
			elif not move.chain.has(b):
				b = b.right(1)
			if move.chain.has(b):
				var later := queued
				pressed.erase(b.right(1))
				start_move(move.chain[b])
				queued = later
				return
	if t >= duration:
		chain_next = move.get("chain", {})
		chain_until = clock + CHAIN_GRACE
		_to_idle()


func attack_ready() -> bool:
	if state != "attack" or move.ac == 0 or hit_index >= move.get("hits", 1):
		return false
	var start: float = move.su + hit_index * move.get("gap", 0)
	while t >= start + move.ac and hit_index < move.get("hits", 1) - 1:
		hit_index += 1
		start += move.gap
	return t >= start and t < start + move.ac


## The special whose motion and button were just entered, if it can follow a normal move.
func _wanted_special() -> String:
	for id: String in kit.specials:
		var m: Dictionary = kit.moves[id]
		if id != "eat" and not (id == "throw" and shot_out) and _did(m.seq) and clock - pressed.get(m.btn, -99) <= BUFFER:
			return id
	return ""


func _active_end(m: Dictionary) -> int:
	return m.su + m.get("gap", 0) * (m.get("hits", 1) - 1) + m.ac


## "startup", "active" or "recovery"; empty outside an attack.
func move_phase() -> String:
	if state != "attack":
		return ""
	return "startup" if t < move.su else ("active" if t < _active_end(move) else "recovery")


## Boxes are in metres, y up.
func hitbox() -> Rect2:
	var back: float = -move.reach if move.has("ghost") or move.has("wide") else -0.3
	var a := pos.x + facing * (back + HURT_HALF)
	var b: float = pos.x + facing * (move.reach - HURT_HALF)
	return Rect2(minf(a, b), pos.y + move.y[0], absf(b - a), move.y[1] - move.y[0])


func hurtbox() -> Rect2:
	return Rect2(pos.x - HURT_HALF, pos.y, HURT_HALF * 2.0, height())


func _within(key: String) -> bool:
	return move.has(key) and t >= move[key][0] and t < move[key][1]


func can_be_hit() -> bool:
	if _within("inv"):
		return false
	return not state in ["down", "getup", "dead", "morph"] and buried == 0.0


## counter = this fighter was caught in the startup or active frames of an attack.
## Returns "hit", "armored", "blocked" or "parried".
func receive(m: Dictionary, from: Node2D, last_hit: bool, counter := false) -> String:
	var away := signf(pos.x - from.pos.x)
	if away == 0.0:
		away = from.facing
	var type: String = m.get("type", "mid")
	var low_guard := axis.y < 0
	if parry_left > 0.0:
		parry_left = 0.0
		combo = 0
		combo_damage = 0.0
		vel = Vector2.ZERO
		play("parry", 8)
		_animate(0.0, 0.0)
		return "parried"
	if (state in NEUTRAL or state in ["guard", "deep_crouch"]) and guarding and not (type == "low" and not low_guard) and not (type == "over" and low_guard):
		hp = maxf(1.0, hp - m.dmg * 0.12)
		vel.x = away * (absf(m.push) + 1.5)
		play("guard", 14)
		_animate(0.0, 0.0)
		return "blocked"
	var damage: float = m.dmg * maxf(MIN_DAMAGE, 1.0 - COMBO_LOSS * combo) * (COUNTER_DAMAGE if counter else 1.0)
	var stun := maxi(MIN_STUN, roundi(m.stun * (1.0 - COMBO_LOSS * combo))) + (COUNTER_STUN if counter else 0)
	flash = 3.0
	if kit.has("human"):
		rage = maxf(0.0, rage - damage * RAGE_LOSS)
	gain_rage(damage * 1.6)
	from.gain_rage(damage * 2.0)
	hp = maxf(0.0, hp - damage)
	if _within("armor") and hp > 0.0:
		return "armored"
	combo += 1
	combo_damage += damage
	facing = int(-away)
	var launch: float = m.get("launch", 0.0)
	if m.has("last_launch") and last_hit:
		launch = m.last_launch
	if arena.phase == "finish" or (hp <= 0.0 and self == arena.p1):
		launch = maxf(launch, 6.0)
	if launch > 0.0 or airborne():
		# Every hit lifts less, down to nothing, so the foe always lands in the end.
		vel = Vector2(away * (absf(m.push) * 0.6 + 0.8), maxf(launch, 4.6) * maxf(0.0, 1.0 - COMBO_LOSS * (combo - 1)))
		pos.y = maxf(pos.y, 0.01)
		play("air_hit", 999)
	else:
		vel.x = away * m.push * 1.6
		reaction = "gut" if m.get("react", "") == "mid" else "hurt"
		play("hit", stun)
	_animate(0.0, 0.0)   # The hurt drawing must be up while the hit-stop freezes the picture.
	return "hit"


## Trembles in place while hit-stop runs down; the white flash only lasts its first frames.
func shiver(left: float) -> void:
	sprite.position.x = 0.0 if left <= 0.0 else (1.0 if fmod(left, 4.0) < 2.0 else -1.0) * ceilf(left / 5.0)
	if state != "guard" and flash > 0.0:
		flash -= 1.0
		if flash <= 0.0:
			sprite.material.set_shader_parameter("flash", 0.0)


func gain_rage(amount: float) -> void:
	if kit.has("beast"):
		rage = minf(MAX_RAGE, rage + amount)


func _fly(dt: float) -> void:
	vel.y -= GRAVITY * dt
	pos += vel * dt
	if pos.y > 0.0 or vel.y > 0.0:
		return
	pos.y = 0.0
	arena.dust(pos)
	if state == "air_hit":
		arena.play("thud", 2.0)
		arena.shake(0.14)
		arena.burst(pos, "dirt", 12)
		vel.x *= 0.5
		play("down", 34)
	else:
		landing = 6.0
		_to_idle()


func _slide(dt: float) -> void:
	pos.x += vel.x * dt
	vel.x *= pow(0.02, dt * 1.6)


func _face() -> void:
	if absf(foe.pos.x - pos.x) > 0.05:
		facing = 1 if foe.pos.x > pos.x else -1


func _to_idle() -> void:
	vel = Vector2.ZERO
	combo = 0
	combo_damage = 0.0
	life = 0.0   # Breathing starts at the pose the last clip ended on.
	_enter("idle")


func _enter(new_state: String) -> void:
	play(new_state, 0)


func play(new_state: String, length: float) -> void:
	state = new_state
	t = 0.0
	duration = length
	move = {}
	move_id = ""


func _animate(step: float, speed: float) -> void:
	position = (Vector2(pos.x, -pos.y) * PX).round()
	scale.x = facing
	shadow.position.y = roundf(pos.y * PX) + 1.0
	shadow.visible = buried == 0.0 and not _within("inv")
	match state:
		"attack":
			if move_id == "fatality":
				_fatality_clip()
			else:
				_show(move.clip, _clip_time())
		"crouch":
			_show("crouch", t + 3.0)
		"block", "guard":
			_show("crouch_guard" if axis.y < 0 else "guard", t + (3.0 if state == "guard" else 0.0))
		"jump":
			# Skips the crouched take-off and landing drawings.
			_show("jump", 4.0 + 19.0 * clampf(t / (JUMP_SPEED * 2.0 / GRAVITY * 60.0), 0.0, 1.0))
		"deep_crouch", "backstep", "parry":
			_show(state, t)
		"sprint":
			if t < 5.0:
				_show("dash", t)
			else:
				_stride("run", speed, step, 2.0)
		"hit":
			_show(reaction, t / duration * _length(reaction))
		"air_hit":
			_show("knockdown", minf(t, 6.0))
		"down":
			_show("knockdown", 999.0)
		"getup":
			_show("get_up", t / duration * _length("get_up"))
		"dizzy":
			_show("hurt", 12.0 + 4.0 * sin(life * 4.0))
		"morph":
			# The beast half ends on the raised claws of its overhead.
			if kit.has("beast"):
				_show("morph", t)
			else:
				_show("double_rake", clampf(t - MORPH_AT, 0.0, 6.0))
		"win":
			_show("win", fmod(t, _length("win")))
		_:
			if landing > 0.0 and state == "idle":
				_show("crouch", 3.0 if landing > 3.0 else 0.0)
			elif absf(speed) > 0.3:
				_stride("walk", speed, step, 1.0)
			else:
				_show("idle", fmod(life * 60.0, _length("idle")))
	if state == "dizzy" and buried > 0.0 and buried >= 80.0:
		_show(kit.mound[0], kit.mound[1])
		sprite.position.y = 0.0
	else:
		# A body bounces once when it drops.
		sprite.position.y = buried - (roundf(7.0 * sin(PI * t / 10.0)) if state == "down" and t < 10.0 else 0.0)
	sprite.material.set_shader_parameter("depth", sprite.position.y)
	flash = maxf(0.0, flash - step)
	landing = maxf(0.0, landing - step)
	var glow := 0.45 if flash > 0.0 else 0.0
	if state == "morph":
		# One smooth swell of light, no strobing.
		glow = 0.85 * (t / MORPH_AT if t < MORPH_AT else maxf(0.0, 1.0 - (t - MORPH_AT) / 12.0))
	sprite.material.set_shader_parameter("flash", glow)
	var since: float = t - move.su if move.has("arc") else -1.0
	slash.visible = since >= 0.0 and since < 9.0
	if slash.visible:
		slash.frame = int(since / 3.0)
		slash.position = Vector2(move.arc[0], move.arc[1])
		slash.rotation = move.arc[2] * PI / 2
		slash.scale = Vector2.ONE * move.arc[3]


## Stretches the clip over the frame data: the strike drawing always shows on the first active frame.
func _clip_time() -> float:
	var length := _length(move.clip)
	var strike: float = Moves.STRIKES[skin].get(move.clip, -1.0)
	if strike < 0.0:
		return t / duration * length
	return t * strike / move.su if t < move.su else strike + (t - move.su) * (length - strike) / (duration - move.su)


## Dive under the foe, stay below while they sink, come back up and celebrate with a snack.
func _fatality_clip() -> void:
	if t < 26.0:
		_show("burrow_ambush", t)
	elif t < 96.0:
		_show("burrow_move", fmod(t, _length("burrow_move")))
	elif t < 122.0:
		_show("burrow_ambush", t - 62.0)
	elif t < 150.0 or t >= 210.0:
		_show("win", fmod(t, _length("win")))
	else:
		_show("eat", t - 150.0)


## Distance drives the cycle, so feet do not slide. longer = stride length compared with a walk.
func _stride(clip: String, speed: float, step: float, longer: float) -> void:
	var cycle := _length(clip)
	walk_clock = fposmod(walk_clock + speed * step / 60.0 / (kit.stride * longer) * cycle, cycle)
	_show(clip, walk_clock)


## Shows the drawing that belongs to this moment of a clip, in 1/60 s.
func _show(clip: String, ticks: float) -> void:
	var frames := sprite.sprite_frames
	var last := frames.get_frame_count(clip) - 1
	var i := 0
	while i < last:
		ticks -= frames.get_frame_duration(clip, i) / frames.get_animation_speed(clip) * 60.0
		if ticks < -0.01:
			break
		i += 1
	sprite.animation = clip
	sprite.frame = i


func _length(clip: String) -> float:
	var frames := sprite.sprite_frames
	var sum := 0.0
	for i in frames.get_frame_count(clip):
		sum += frames.get_frame_duration(clip, i)
	return sum / frames.get_animation_speed(clip) * 60.0
