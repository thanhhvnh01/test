extends Node3D
## Match flow, hit resolution, effects and camera.

const Fighter := preload("res://kombat/fighter.gd")
const Rig := preload("res://kombat/rig.gd")
const Moves := preload("res://kombat/moves.gd")
const Stage := preload("res://kombat/stage.gd")
const Hud := preload("res://kombat/hud.gd")
const Sfx := preload("res://kombat/sfx.gd")
const Tex := preload("res://kombat/tex.gd")
const HALF_WIDTH := 6.5
const BODY := 0.72
const FINISH_TIME := 480.0
const MODES := ["Đứng yên", "Đỡ đòn", "Đánh trả"]
const KEYS := {
	"k_left": [KEY_A, KEY_LEFT, JOY_BUTTON_DPAD_LEFT], "k_right": [KEY_D, KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT],
	"k_up": [KEY_W, KEY_UP, JOY_BUTTON_DPAD_UP], "k_down": [KEY_S, KEY_DOWN, JOY_BUTTON_DPAD_DOWN],
	"k_U": [KEY_U, KEY_KP_4, JOY_BUTTON_X], "k_I": [KEY_I, KEY_KP_5, JOY_BUTTON_Y], "k_J": [KEY_J, KEY_KP_1, JOY_BUTTON_A],
	"k_K": [KEY_K, KEY_KP_2, JOY_BUTTON_B], "k_block": [KEY_L, KEY_KP_3, JOY_BUTTON_RIGHT_SHOULDER],
	"k_help": [KEY_TAB, KEY_F1, JOY_BUTTON_BACK], "k_mode": [KEY_T, KEY_F2, JOY_BUTTON_LEFT_SHOULDER], "k_reset": [KEY_R, KEY_F5, JOY_BUTTON_START],
}

static var dummy_mode := 0   # Kept between rounds.

var p1: Fighter
var dummy: Fighter
var hud: Hud
var sfx: Sfx
var camera := Camera3D.new()
var phase := "intro"
var phase_time := 0.0
var hitstop := 0.0
var slowmo := 0.0
var trauma := 0.0
var bread: Node3D
var bread_dir := 1
var bread_life := 0.0
var bot_clock := 0
var focus := Vector3(0, 1.1, 0)
## Tests replace this to script player one: returns [axis, buttons, guard].
var player_input := _keyboard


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
	get_viewport().msaa_3d = Viewport.MSAA_4X
	sfx = Sfx.new()
	add_child(sfx)
	add_child(Stage.new())
	p1 = Fighter.new()
	dummy = Fighter.new()
	for f: Fighter in [p1, dummy]:
		f.arena = self
		add_child(f)
	p1.foe = dummy
	dummy.foe = p1
	p1.setup("jackson", "J4CKSON", -1.6, 1)
	dummy.setup("dummy", "DUMMIE", 1.6, -1)
	camera.fov = 42.0
	add_child(camera)
	camera.position = Vector3(-4.5, 2.2, 3.4)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.arena = self
	layer.add_child(hud)
	hud.announce("J4CKSON VS DUMMIE", Color("fff2c8"))
	play("gong", -2.0)


func _keyboard() -> Array:
	var axis := Vector2i(int(Input.is_action_pressed("k_right")) - int(Input.is_action_pressed("k_left")),
		int(Input.is_action_pressed("k_up")) - int(Input.is_action_pressed("k_down")))
	var buttons := []
	for b: String in ["U", "I", "J", "K"]:
		if Input.is_action_just_pressed("k_" + b):
			buttons.append(b)
	return [axis, buttons, Input.is_action_pressed("k_block")]


func controls_live() -> bool:
	return phase in ["fight", "finish"]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("k_help"):
		hud.help.visible = not hud.help.visible
	elif event.is_action_pressed("k_mode"):
		dummy_mode = (dummy_mode + 1) % MODES.size()
	elif event.is_action_pressed("k_reset"):
		get_tree().reload_current_scene()


func _physics_process(_delta: float) -> void:
	if hud.help.visible:
		return
	var step := 1.0
	if hitstop > 0.0:
		hitstop -= 1.0
		step = 0.0
	elif slowmo > 0.0:
		slowmo -= 1.0
		step = 0.3
	p1.read.callv(player_input.call())
	dummy.read.callv(_bot())
	phase_time += step
	_flow()
	if step > 0.0:
		p1.tick(step)
		dummy.tick(step)
		_separate()
		for pair: Array in [[p1, dummy], [dummy, p1]]:
			_try_hit(pair[0], pair[1])
		_fly_bread(step)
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
			if dummy.hp <= 0.0:
				_set_phase("finish")
				slowmo = 40.0
				hud.announce("FINISH IT!", Color("ff2a2a"))
				play("gong", 0.0, 0.7)
			elif p1.hp <= 0.0:
				_end("DUMMIE THẮNG?!")
		"finish":
			if phase_time > FINISH_TIME:
				dummy.play("down", 999, [[14, Moves.pose(Moves.KNEEL)], [34, Moves.pose(Moves.LYING)], [999, Moves.pose(Moves.LYING)]])
				_end("J4CKSON THẮNG")
		"fatality":
			_fatality()
		"over":
			if phase_time > 40.0 and p1.hp > 0.0 and p1.state == "idle" and dummy.hp <= 0.0:
				p1.play("win", 0, [])


func _end(text: String) -> void:
	_set_phase("over")
	hud.announce(text + "\n[R] đấu lại")


func start_fatality(killer: Fighter) -> void:
	killer.start_move("fatality")
	killer.set_meta("from", killer.position.x)
	_set_phase("fatality")
	hud.announce("")
	hud.show_move("")


func _fatality() -> void:
	var t := p1.t
	if t >= 40.0 and t <= 46.0:
		var end := clampf(dummy.position.x + p1.facing * 1.7, -HALF_WIDTH, HALF_WIDTH)
		p1.position.x = lerpf(p1.get_meta("from"), end, smoothstep(40.0, 45.0, t))
		if not p1.has_meta("cut"):
			p1.set_meta("cut", true)
			play("slash", 4.0, 0.8)
			play("clang", 0.0, 0.8)
			trauma = 0.3
			dummy.play("hit", 999, [[3, Moves.pose(Moves.HIT_HIGH)], [40, Moves.pose(Moves.DIZZY)]])
	elif t > 92.0 and dummy.rig.debris.is_empty():
		dummy.rig.fall_apart(p1.facing * 1.4)
		for y: float in [0.5, 1.0, 1.5]:
			burst(dummy.position + Vector3(0, y, 0), "straw", 45)
			burst(dummy.position + Vector3(0, y, 0), "sparks", 16)
		play("hit", 4.0, 0.7)
		play("thud", 3.0)
		trauma = 0.5
		slowmo = 50.0
		hud.announce("FATALITY", Color("e01818"))
		play("gong", 3.0, 0.55)
	elif t > 158.0 and not p1.has_meta("ate"):
		p1.set_meta("ate", true)
		play("crunch", 3.0)
		burst(p1.rig.parts.head.global_position + Vector3(0, 0.1, 0.12), "crumbs", 16)
	elif t > 210.0:
		_end("J4CKSON THẮNG")


func _bot() -> Array:
	bot_clock += 1
	var gap := p1.position.x - dummy.position.x
	if not controls_live() or dummy_mode == 0:
		return [Vector2i.ZERO, [], false]
	if dummy_mode == 1:
		# Guards the height the player attacks from, except overheads.
		var low: bool = p1.move.get("type", "") == "low"
		return [Vector2i(0, -1 if low else 0), [], true]
	if absf(gap) > 1.15:
		return [Vector2i(int(signf(gap)), 0), [], false]
	if bot_clock % 55 == 0:
		return [Vector2i(0, -int(randf() < 0.3)), [["J", "K", "J"].pick_random()], false]
	return [Vector2i.ZERO, [], false]


func _separate() -> void:
	if p1.move.has("ghost") or dummy.move.has("ghost") or absf(p1.position.y - dummy.position.y) > 1.1:
		return
	if p1.state == "down" or dummy.state == "down" or phase == "fatality" or not dummy.rig.debris.is_empty():
		return
	var gap := dummy.position.x - p1.position.x
	var overlap := BODY - absf(gap)
	if overlap <= 0.0:
		return
	var dir := signf(gap) if gap != 0.0 else float(p1.facing)
	p1.position.x -= dir * overlap / 2
	dummy.position.x += dir * overlap / 2
	# A cornered fighter cannot give way, so the other one does.
	for f: Fighter in [p1, dummy]:
		f.position.x = clampf(f.position.x, -HALF_WIDTH, HALF_WIDTH)
	if absf(dummy.position.x - p1.position.x) < BODY - 0.01:
		if absf(dummy.position.x) >= HALF_WIDTH:
			p1.position.x = dummy.position.x - dir * BODY
		else:
			dummy.position.x = p1.position.x + dir * BODY


func _try_hit(a: Fighter, b: Fighter) -> void:
	if not a.attack_ready() or not b.can_be_hit():
		return
	var ahead := (b.position.x - a.position.x) * a.facing
	var behind: float = -a.move.reach if a.move.has("ghost") or a.move_id == "tornado" else -0.3
	var low: float = a.position.y + a.move.y[0]
	var high: float = a.position.y + a.move.y[1]
	if ahead > a.move.reach or ahead < behind or low > b.position.y + b.height() or high < b.position.y:
		return
	a.hit_index += 1
	var point := Vector3(lerpf(a.position.x, b.position.x, 0.75), clampf((low + high) / 2, b.position.y + 0.2, b.position.y + 1.5), 0.25)
	_land(a, b, a.move, point, a.hit_index >= a.move.get("hits", 1))


func _land(a: Fighter, b: Fighter, m: Dictionary, point: Vector3, last_hit: bool) -> void:
	var result := b.receive(m, a, last_hit)
	if result == "blocked":
		burst(point, "sparks", 8)
		play("clang", -4.0, randf_range(0.95, 1.1))
		hitstop = 4.0
		return
	var heavy := m.has("heavy")
	burst(point, "sparks", 22 if heavy else 12)
	burst(point, "straw" if b == dummy else "blood", 26 if heavy else 12)
	if m.has("crumbs"):
		burst(point, "crumbs", 16)
	_flash(point, 1.3 if heavy else 0.8)
	play("slash" if m.get("trail", "") == "sword" and a == p1 else "hit", 2.0 if heavy else 0.0, randf_range(0.92, 1.08))
	hitstop = 9.0 if heavy else 5.0
	shake(0.22 if heavy else 0.08)
	if b.combo > 1 and b == dummy:
		hud.show_combo(b.combo, b.combo_damage)
	if phase == "finish" and phase_time > 1.0:
		slowmo = 45.0
		_end("J4CKSON THẮNG")


func throw_bread(owner_fighter: Fighter) -> void:
	owner_fighter.bread_out = true
	# The dummy uses the same moves but has no loaf in hand.
	if owner_fighter.rig.bread:
		owner_fighter.rig.bread.hide()
	bread = Rig.make_bread()
	bread.set_meta("owner", owner_fighter)
	add_child(bread)
	bread.position = owner_fighter.position + Vector3(owner_fighter.facing * 0.7, 1.3, 0)
	bread_dir = owner_fighter.facing
	bread_life = 0.0
	play("whoosh", 2.0, 0.6)


func _fly_bread(step: float) -> void:
	if not bread:
		return
	var thrower: Fighter = bread.get_meta("owner")
	var target := thrower.foe
	bread_life += step
	bread.position.x += bread_dir * 8.5 * step / 60.0
	bread.rotation.z -= bread_dir * 0.42 * step
	if fmod(bread_life, 4.0) < step:
		burst(bread.position, "crumbs", 2)
	var hit: bool = absf(bread.position.x - target.position.x) < 0.45 and target.can_be_hit() \
		and bread.position.y < target.position.y + target.height() and bread.position.y > target.position.y - 0.1
	if hit:
		_land(thrower, target, Moves.MOVES.throw, bread.position + Vector3(0, 0, 0.2), true)
	if hit or bread_life > 75.0:
		bread.queue_free()
		bread = null
		thrower.bread_out = false
		if thrower.rig.bread:
			thrower.rig.bread.show()


func show_move(who: Fighter, text: String) -> void:
	if who == p1:
		hud.show_move(text)


func play(id: String, db := 0.0, pitch := 1.0) -> void:
	sfx.play(id, db, pitch)


func shake(amount: float) -> void:
	trauma = maxf(trauma, amount)


func dust(at: Vector3) -> void:
	burst(at + Vector3(0, 0.08, 0.1), "dust", 9)


func burst(at: Vector3, kind: String, amount: int) -> void:
	# [color, size, additive, speed, gravity, lifetime]
	var look: Array = {
		"sparks": [Color("ffd27a"), 0.09, true, 5.5, 9.0, 0.35], "straw": [Color("efc94f"), 0.075, false, 3.2, 8.0, 0.8],
		"crumbs": [Color("e2964a"), 0.06, false, 2.4, 8.0, 0.7], "blood": [Color("b3121a"), 0.08, false, 3.0, 9.0, 0.6],
		"dust": [Color(0.75, 0.7, 0.72, 0.35), 0.4, false, 1.1, -0.4, 0.5],
	}[kind]
	var p := Tex.particles(look[0], look[1], look[2])
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 1.0
	p.lifetime = look[5]
	p.direction = Vector3(0, 0.6, 0.2)
	p.spread = 90.0
	p.initial_velocity_min = look[3] * 0.3
	p.initial_velocity_max = look[3]
	p.gravity = Vector3(0, -look[4], 0)
	p.scale_amount_min = 0.4
	p.position = at
	p.finished.connect(p.queue_free)
	add_child(p)
	p.emitting = true


func _flash(at: Vector3, size: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = Tex.soft_dot()
	m.albedo_color = Color("ffd9a0")
	var node := Tex.add(self, quad, m, at + Vector3(0, 0, 0.2))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tween := create_tween()
	tween.tween_property(m, "albedo_color:a", 0.0, 0.14)
	tween.tween_callback(node.queue_free)


func _move_camera() -> void:
	var middle := (p1.position.x + dummy.position.x) / 2
	var gap := absf(p1.position.x - dummy.position.x)
	var top := maxf(p1.position.y, dummy.position.y)
	var target := Vector3(middle, 1.05 + top * 0.3, 0)
	var eye := Vector3(middle, 1.45 + top * 0.25, clampf(2.7 + gap * 0.72, 3.9, 7.4))
	if phase == "fatality":
		eye = Vector3(middle - p1.facing * 0.9, 0.8, 4.1)
		if p1.t > 130.0:
			target = p1.position + Vector3(0, 1.3, 0)
			eye = target + Vector3(p1.facing * 0.5, 0.1, 2.6)
	elif phase == "over" and p1.state == "win":
		target = p1.position + Vector3(0, 1.2, 0)
		eye = target + Vector3(0, 0.15, 3.4)
	var speed := 0.035 if phase == "intro" else 0.12
	camera.position = camera.position.lerp(eye, speed)
	focus = focus.lerp(target, speed)
	camera.look_at(focus)
	trauma = maxf(0.0, trauma - 0.018)
	camera.h_offset = randf_range(-1, 1) * trauma * 0.35
	camera.v_offset = randf_range(-1, 1) * trauma * 0.35
