extends Control
## Health bars, combo counter, announcer text and the move list.

const HELP := """[b]ĐÒN THƯỜNG[/b]
U  Cào nhanh         I  Bổ đôi (phá đỡ ngồi)
J  Cào chéo          K  Húc mũ
↓+U/J Cào thấp   ↓+I Xẻng hất (hất tung)
↓+K Xúc chân      Trên không: U I J K vồ
[b]COMBO[/b]
U U I      U U K      J I      J K
[b]TUYỆT CHIÊU[/b] (→ là hướng về đối thủ)
↓ → J   Ném Đá
↓ ← U   Mũi Khoan (4 hit)
← → I   Phục Kích Đất (chui đất, né đòn)
↓ ↓ J   Ăn Bánh Mì (hồi 12 máu, 3 lần)
[b]KẾT LIỄU[/b] (đứng gần, khi hiện FINISH IT!)
↓ ↓ → I   Fatality"""

const LOAF := preload("res://kombat/art/loaf.png")

var arena: Node
var lag := [100.0, 100.0]
var font := SystemFont.new()
var announcer: Label
var combo_label: Label
var move_label: Label
var status: Label
var help: PanelContainer
var combo_timer := 0.0
var move_timer := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	font.font_names = PackedStringArray(["Segoe UI", "Arial"])
	font.font_weight = 900
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	texture_filter = TEXTURE_FILTER_NEAREST
	announcer = _label(64, Color("ffcf3a"), Rect2(0, 0.12, 1, 0.2), HORIZONTAL_ALIGNMENT_CENTER)
	combo_label = _label(36, Color("ff7a2a"), Rect2(0.03, 0.27, 0.4, 0.2), HORIZONTAL_ALIGNMENT_LEFT)
	move_label = _label(30, Color("9fe0ff"), Rect2(0.03, 0.17, 0.5, 0.08), HORIZONTAL_ALIGNMENT_LEFT)
	status = _label(16, Color("e8e2d0"), Rect2(0, 0.94, 1, 0.05), HORIZONTAL_ALIGNMENT_CENTER)
	help = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.03, 0.08, 0.9)
	style.border_color = Color("c99a3c")
	style.set_border_width_all(2)
	style.set_content_margin_all(18)
	help.add_theme_stylebox_override("panel", style)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.autowrap_mode = TextServer.AUTOWRAP_OFF
	text.add_theme_font_size_override("normal_font_size", 17)
	text.add_theme_font_size_override("bold_font_size", 18)
	text.text = HELP
	help.add_child(text)
	add_child(help)
	help.set_anchors_and_offsets_preset(PRESET_CENTER)
	help.grow_horizontal = GROW_DIRECTION_BOTH
	help.grow_vertical = GROW_DIRECTION_BOTH
	help.hide()


func _label(font_size: int, color: Color, area: Rect2, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("1a0508"))
	label.add_theme_constant_override("outline_size", maxi(6, font_size / 5))
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(label)
	label.anchor_left = area.position.x
	label.anchor_top = area.position.y
	label.anchor_right = area.end.x
	label.anchor_bottom = area.end.y
	return label


func announce(text: String, color := Color("ffcf3a")) -> void:
	announcer.text = text
	announcer.add_theme_color_override("font_color", color)
	announcer.pivot_offset = announcer.size / 2
	announcer.scale = Vector2.ONE * 1.8
	create_tween().tween_property(announcer, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func show_move(text: String) -> void:
	move_label.text = text
	move_timer = 1.4


func show_combo(hits: int, damage: float) -> void:
	combo_label.text = "%d HIT COMBO\n%d%% DAMAGE" % [hits, roundi(damage)]
	combo_timer = 1.6


func _process(delta: float) -> void:
	combo_timer -= delta
	move_timer -= delta
	combo_label.modulate.a = clampf(combo_timer * 3.0, 0.0, 1.0)
	move_label.modulate.a = clampf(move_timer * 3.0, 0.0, 1.0)
	for i in 2:
		var fighter: Node = [arena.p1, arena.dummy][i]
		if fighter.state in ["idle", "down", "dizzy", "block", "crouch", "attack"] or fighter.hp > lag[i]:
			lag[i] = move_toward(lag[i], fighter.hp, delta * 60.0)
	status.text = "WASD/mũi tên: di chuyển   U J: cào   I: bổ   K: húc   L: đỡ   |   TAB: chiêu thức   T: đối thủ [%s]   R: đấu lại" % arena.MODES[arena.dummy_mode]
	queue_redraw()


func _draw() -> void:
	var w := size.x * 0.41
	for i in 2:
		var fighter: Node = [arena.p1, arena.dummy][i]
		var dir := 1.0 if i == 0 else -1.0
		var x := size.x * 0.03 if i == 0 else size.x * 0.97
		_bar(x, dir, w, 1.0, 6.0, Color("c99a3c"))
		_bar(x, dir, w, 1.0, 3.0, Color("3a0a0c"))
		_bar(x, dir, w, lag[i] / 100.0, 0.0, Color("f4e3b0"))
		var ratio: float = fighter.hp / 100.0
		_bar(x, dir, w, ratio, 0.0, Color("28b83c") if ratio > 0.3 else Color("e0482a"))
		var at := Vector2(x + 14 if i == 0 else x - w - 10, 53)
		draw_string_outline(font, at, fighter.display_name, HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT, w - 6, 24, 8, Color("1a0508"))
		draw_string(font, at, fighter.display_name, HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT, w - 6, 24, Color("fff2c8"))
	for i in arena.p1.heals:
		draw_texture_rect(LOAF, Rect2(size.x * 0.03 + i * 60, 74, 54, 27), false)


func _bar(x: float, dir: float, w: float, ratio: float, grow: float, color: Color) -> void:
	if ratio <= 0.0:
		return
	# Bars drain towards the outer edge, in whole 3 px blocks like the sprites.
	var from := snappedf(x, 3.0) - dir * grow
	var to := from + dir * (snappedf(maxf(w * ratio, 3.0), 3.0) + grow * 2.0)
	var area := Rect2(minf(from, to), 27.0 - grow, absf(to - from), 33.0 + grow * 2.0)
	draw_rect(area, color)
	if grow == 0.0:
		draw_rect(Rect2(area.position, Vector2(area.size.x, 6)), color.lightened(0.35))
		draw_rect(Rect2(area.position + Vector2(0, 27), Vector2(area.size.x, 6)), color.darkened(0.3))
