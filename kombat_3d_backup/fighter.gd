extends Node3D
## One fighter: input buffer, state machine, pose playback. Times are in frames (1/60 s).

const Rig := preload("res://kombat/rig.gd")
const Moves := preload("res://kombat/moves.gd")
const MAX_HP := 100.0
const GRAVITY := 21.0
const WALK := 2.7
const WALK_BACK := 2.1
const JUMP_SPEED := 7.6
const BUFFER := 9
const NEUTRAL := ["idle", "crouch", "block"]
const HURT := ["hit", "guard", "air_hit", "down", "getup", "dizzy", "dead"]

var arena: Node
var foe: Node3D
var rig: Rig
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
var combo := 0        # Hits taken in a row.
var combo_damage := 0.0
var heals := 3
var bread_out := false

var axis := Vector2i.ZERO   # x relative to the world, y: -1 down, 1 up.
var guarding := false
var taps: Array = []        # [token, frame]
var pressed := {}           # button -> frame
var clock := 0

var pose := Moves.pose({})
var track: Array = []
var walk_phase := 0.0
var life := 0.0


func setup(skin: String, title: String, x: float, face: int) -> void:
	display_name = title
	rig = Rig.new(skin)
	add_child(rig)
	facing = face
	position.x = x
	rotation.y = PI / 2 * facing
	rig.apply(pose)


## Called every real frame, also during hit-stop, so no press is lost.
func read(new_axis: Vector2i, buttons: Array, guard: bool) -> void:
	clock += 1
	if new_axis.x != axis.x and new_axis.x != 0:
		_tap("F" if new_axis.x == facing else "B")
	if new_axis.y != axis.y and new_axis.y != 0:
		_tap("U" if new_axis.y > 0 else "D")
	axis = new_axis
	guarding = guard
	for b: String in buttons:
		pressed[b] = clock


func _tap(token: String) -> void:
	taps.append([token, clock])
	if taps.size() > 6:
		taps.pop_front()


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
	return position.y > 0.0


func height() -> float:
	if state == "down":
		return 0.3
	if state == "crouch" or move.get("base", "") == "crouch" or (state in ["block", "guard"] and axis.y < 0):
		return 1.12
	return 1.8


func tick(step: float) -> void:
	var dt := step / 60.0
	t += step
	life += dt
	if not rig.debris.is_empty():
		rig.tick_debris(dt)
		return
	var before := position.x
	match state:
		"idle", "crouch", "block":
			_neutral(dt)
		"jump":
			_fly(dt)
			if state == "jump":
				if _take("U") or _take("I"):
					start_move("air_slash")
				elif _take("J") or _take("K"):
					start_move("air_kick")
		"dash_step":
			position.x += vel.x * dt
			if t >= duration:
				_to_idle()
			elif vel.x * facing > 0:
				_attacks()
		"attack":
			_attack(step, dt)
		"hit", "guard":
			_slide(dt)
			if t >= duration:
				_to_idle()
		"air_hit":
			_fly(dt)
		"down":
			_slide(dt)
			if t >= duration and (hp > 0.0 or arena.phase == "finish"):
				play("getup", 26, [[8, Moves.pose(Moves.KNEEL)], [26, Moves.pose({})]])
		"getup":
			if t >= duration:
				_to_idle()
	position.x = clampf(position.x, -arena.HALF_WIDTH, arena.HALF_WIDTH)
	_animate(step, (position.x - before) * facing / maxf(dt, 0.0001))


func _neutral(dt: float) -> void:
	combo = 0
	combo_damage = 0.0
	if hp <= 0.0 and arena.phase == "finish":
		_enter("dizzy")
		return
	_face()
	if not arena.controls_live():
		state = "idle"
		return
	if _attacks():
		return
	if guarding:
		state = "block"
		return
	if axis.y > 0:
		vel = Vector2(axis.x * 3.3, JUMP_SPEED)
		_enter("jump")
		position.y = 0.001
		arena.play("whoosh", -8.0, 0.7)
		return
	if axis.y < 0:
		state = "crouch"
		return
	state = "idle"
	for dir: String in ["F", "B"]:
		if _did(dir + dir) and clock - taps[-2][1] < 16:
			taps.clear()
			vel.x = facing * (7.5 if dir == "F" else -6.0)
			play("dash_step", 13, [[4, Moves.pose({"hip": Vector3(0, -0.24, 0.1 if dir == "F" else -0.12), "chest": Vector3(30 if dir == "F" else -8, -40, 0),
				"lf": Vector3(0.12, 0.16, 0.45), "rf": Vector3(-0.14, 0.14, -0.45)})], [13, Moves.pose({})]])
			arena.dust(global_position)
			arena.play("whoosh", -6.0, 1.2)
			return
	if axis.x != 0:
		var speed := WALK if axis.x == facing else WALK_BACK
		position.x += axis.x * speed * dt


func _attacks() -> bool:
	if arena.phase == "finish" and foe.hp <= 0.0 and foe.state == "dizzy" and _did(Moves.FATALITY_SEQ) and absf(foe.position.x - position.x) < 2.2 and _take("I"):
		arena.start_fatality(self)
		return true
	for id: String in Moves.SPECIALS:
		var m: Dictionary = Moves.MOVES[id]
		if (id == "throw" and bread_out) or (id == "eat" and (heals <= 0 or bread_out)):
			continue
		if _did(m.seq) and _take(m.btn):
			taps.clear()
			start_move(id)
			return true
	var normals := {"U": "slash1", "I": "heavy", "J": "bread1", "K": "kick"}
	if axis.y < 0:
		normals = {"U": "low_slash", "I": "uppercut", "J": "low_bread", "K": "sweep"}
	for b: String in normals:
		if _take(b):
			start_move(normals[b])
			return true
	return false


func start_move(id: String) -> void:
	move = Moves.MOVES[id]
	hit_index = 0
	var keys := []
	for key: Array in move.keys:
		keys.append([key[0], Moves.pose(key[1], move.get("base", "stand"))])
	var active := move
	play("attack", keys[-1][0], keys)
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
			position.x += facing * f[2] * dt
	if move_id == "throw" and t >= move.su and t - step < move.su:
		arena.throw_bread(self)
	for bite: int in move.get("bites", []):
		if t >= bite and t - step < bite:
			arena.play("crunch", 0.0, randf_range(0.9, 1.1))
			arena.burst(rig.parts.head.global_position + Vector3(facing * 0.15, 0.1, 0.1), "crumbs", 10)
	if move.has("heal_at") and t >= move.heal_at and t - step < move.heal_at:
		heals -= 1
		hp = minf(MAX_HP, hp + 12.0)
	# Combos: chain only after the current hit has come out.
	if move.has("chain") and t >= move.su + move.ac:
		for b: String in move.chain:
			if _take(b):
				start_move(move.chain[b])
				return
	if hit_index > 0 and not move.has("special") and t >= move.su + 3 and not foe.state in NEUTRAL:
		for id: String in ["throw", "tornado", "dash"]:
			var m: Dictionary = Moves.MOVES[id]
			if not (id == "throw" and bread_out) and _did(m.seq) and _take(m.btn):
				taps.clear()
				_face()
				start_move(id)
				return
	if t >= duration:
		_to_idle()


func attack_ready() -> bool:
	if state != "attack" or move.ac == 0 or hit_index >= move.get("hits", 1):
		return false
	var start: float = move.su + hit_index * move.get("gap", 0)
	while t >= start + move.ac and hit_index < move.get("hits", 1) - 1:
		hit_index += 1
		start += move.gap
	return t >= start and t < start + move.ac


func can_be_hit() -> bool:
	return not state in ["down", "getup", "dead"] and rig.debris.is_empty()


## Returns "hit" or "blocked".
func receive(m: Dictionary, from: Node3D, last_hit: bool) -> String:
	var away := signf(position.x - from.position.x)
	if away == 0.0:
		away = from.facing
	var type: String = m.get("type", "mid")
	var low_guard := axis.y < 0
	if state in ["block", "guard"] and guarding and not (type == "low" and not low_guard) and not (type == "over" and low_guard):
		hp = maxf(1.0, hp - m.dmg * 0.12)
		vel.x = away * (absf(m.push) + 1.5)
		var guard_pose := Moves.pose(Moves.CROUCH_BLOCK, "crouch") if low_guard else Moves.pose(Moves.BLOCK)
		var shoved := guard_pose.duplicate()
		shoved.hip += Vector3(0, -0.04, -0.1)
		play("guard", 14, [[3, shoved], [14, guard_pose]])
		return "blocked"
	var damage: float = m.dmg * maxf(0.4, 1.0 - 0.1 * combo)
	combo += 1
	combo_damage += damage
	hp = maxf(0.0, hp - damage)
	facing = int(-away)
	var launch: float = m.get("launch", 0.0)
	if m.has("last_launch") and last_hit:
		launch = m.last_launch
	if arena.phase == "finish" or (hp <= 0.0 and self == arena.p1):
		launch = maxf(launch, 6.0)
	if launch > 0.0 or airborne():
		# Juggles get heavier with every hit so combos always end.
		vel = Vector2(away * (absf(m.push) * 0.6 + 0.8), maxf(launch, 4.6) * maxf(0.45, 1.0 - 0.07 * combo))
		position.y = maxf(position.y, 0.01)
		play("air_hit", 999, [[7, Moves.pose(Moves.AIR_HIT)], [26, Moves.pose({"body": Vector3(-88, 0, 0)}.merged(Moves.AIR_HIT))]])
	else:
		vel.x = away * m.push * 1.6
		var hurt := Moves.HIT_MID if m.get("react", "high") == "mid" else Moves.HIT_HIGH
		play("hit", m.stun, [[3, Moves.pose(hurt)], [m.stun * 0.5, Moves.pose(hurt)], [m.stun, Moves.pose({})]])
	return "hit"


func _fly(dt: float) -> void:
	vel.y -= GRAVITY * dt
	position += Vector3(vel.x, vel.y, 0) * dt
	if position.y > 0.0 or vel.y > 0.0:
		return
	position.y = 0.0
	arena.dust(global_position)
	if state == "air_hit":
		arena.play("thud")
		arena.shake(0.05)
		vel.x *= 0.5
		play("down", 34, [[5, Moves.pose(Moves.LYING)], [34, Moves.pose(Moves.LYING)]])
	else:
		_to_idle()


func _slide(dt: float) -> void:
	position.x += vel.x * dt
	vel.x *= pow(0.02, dt * 1.6)


func _face() -> void:
	if absf(foe.position.x - position.x) > 0.05:
		facing = 1 if foe.position.x > position.x else -1


func _to_idle() -> void:
	vel = Vector2.ZERO
	_enter("idle")


func _enter(new_state: String) -> void:
	play(new_state, 0, [])


func play(new_state: String, length: float, keys: Array) -> void:
	state = new_state
	t = 0.0
	duration = length
	move = {}
	move_id = ""
	# Unwind finished spins so the next blend takes the short way.
	pose.body.y = wrapf(pose.body.y, -180.0, 180.0)
	track = keys
	if not keys.is_empty():
		track = [[0.0, pose.duplicate()]] + keys


func _animate(step: float, speed: float) -> void:
	var turn := lerp_angle(rotation.y, PI / 2 * facing, minf(1.0, 0.3 * step))
	rotation.y = turn
	if step <= 0.0:
		return
	if track.is_empty():
		pose = blend(pose, _loop_pose(speed, step), 1.0 - pow(0.62, step))
		rig.apply(pose)
	else:
		var trailing := state == "attack" and move.has("trail")
		var subs := 4 if trailing else 1
		for i in subs:
			pose = _sample(t - step + step * (i + 1) / subs)
			rig.apply(pose)
			if trailing:
				rig.record_trail(move.trail)
	var swinging: bool = state == "attack" and move.has("trail")
	rig.draw_trail(Color("8fd0ff") if move.get("trail", "sword") == "sword" else Color("ffb84d"), swinging)
	rig.sway(speed, life)


func _sample(time: float) -> Dictionary:
	for i in range(1, track.size()):
		if time <= track[i][0]:
			var a: float = track[i - 1][0]
			var w := clampf((time - a) / maxf(0.001, track[i][0] - a), 0.0, 1.0)
			# Long spins stay linear, everything else eases.
			if absf(track[i][1].body.y - track[i - 1][1].body.y) < 200.0:
				w = smoothstep(0.0, 1.0, w)
			return blend(track[i - 1][1], track[i][1], w)
	return track[-1][1].duplicate()


static func blend(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var out := {}
	for key: String in a:
		out[key] = a[key].lerp(b[key], w)
	return out


func _loop_pose(speed: float, step: float) -> Dictionary:
	var breath := sin(life * 3.4)
	match state:
		"crouch":
			return Moves.pose({}, "crouch")
		"block":
			return Moves.pose(Moves.CROUCH_BLOCK, "crouch") if axis.y < 0 else Moves.pose(Moves.BLOCK)
		"jump":
			var p := Moves.pose({}, "jump")
			if absf(vel.x) > 0.1:
				# Forward or backward somersault over the jump's air time.
				p.body.x = signf(vel.x * facing) * 360.0 * smoothstep(0.1, 0.9, t / (JUMP_SPEED * 2.0 / GRAVITY * 60.0))
				p.hip = Vector3(0, 0, 0)
				pose.body.x = p.body.x
			return p
		"dizzy":
			var d := Moves.pose(Moves.DIZZY)
			d.chest += Vector3(sin(life * 2.1) * 9, 0, cos(life * 2.6) * 13)
			d.head += Vector3(0, 0, sin(life * 2.6) * 22)
			d.hip += Vector3(cos(life * 2.6) * 0.06, 0, sin(life * 2.1) * 0.05)
			return d
		"win":
			var win_pose := Moves.pose(Moves.WIN)
			win_pose.chest.x += breath * 2.0
			return win_pose
	pose.body.x = wrapf(pose.body.x, -180.0, 180.0)
	var idle := Moves.pose({})
	if absf(speed) > 0.3:
		walk_phase += speed * step / 60.0 * PI / 0.52
		for foot: Array in [["lf", 0.0], ["rf", PI]]:
			var a: float = walk_phase + foot[1]
			idle[foot[0]].z = idle[foot[0]].z * 0.45 + sin(a) * 0.26
			idle[foot[0]].y += maxf(0.0, cos(a) * signf(speed)) * 0.11
		idle.hip.y += absf(sin(walk_phase)) * 0.025
		idle.chest.y += sin(walk_phase) * 7.0
	else:
		idle.hip.y += breath * 0.014
		idle.chest.x += breath * 2.0
		idle.lh += Vector3(0.0, breath * 0.022, cos(life * 3.4) * 0.015)
		idle.rh += Vector3(0.0, -breath * 0.018, sin(life * 1.7) * 0.02)
		idle.sword += Vector3(sin(life * 1.7) * 0.08, 0, breath * 0.06)
	return idle
