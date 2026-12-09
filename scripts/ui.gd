class_name GameUI
extends CanvasLayer
## Builds the whole HUD and every menu in code.

signal play_requested
signal restart_requested
signal quit_requested

const COL_ACCENT := Color(0.88, 0.16, 0.13)
const COL_TEXT := Color(0.87, 0.89, 0.92)
const COL_DIM := Color(0.56, 0.59, 0.63)

var root: Control
var gameplay: Control
var vignette: ColorRect
var vignette_mat: ShaderMaterial
var crosshair: ColorRect
var task_box: VBoxContainer
var task_header: Label
var task_labels: Dictionary = {}
var catch_label: Label
var floor_label: Label
var stamina_bar: ProgressBar
var battery_bar: ProgressBar
var prompt_label: Label
var progress_bar: ProgressBar
var message_label: Label
var jumpscare: TextureRect
var scare_tint: ColorRect
var signal_noise: ColorRect
var fade: ColorRect
var _scare_tween: Tween

var title_panel: Control
var pause_panel: Control
var win_panel: Control
var lose_panel: Control

## End-screen widgets per outcome. The panels are see-through on the right so
## the scripted 3D ending shot stays visible behind the menu.
var _end_headline: Dictionary = {}
var _end_flavor: Dictionary = {}
var _end_stats: Dictionary = {}
var _end_flair: Dictionary = {}

var _panels: Dictionary = {}
var _msg_time := 0.0


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()

	GameState.task_completed.connect(_on_task_completed)
	GameState.message_requested.connect(show_message)
	GameState.catches_changed.connect(update_catches)
	refresh_tasks()
	update_catches(GameState.catches)
	_show_only("title")


# ---------------------------------------------------------------- build

func _full_rect(c: Control) -> void:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.offset_left = 0.0
	c.offset_top = 0.0
	c.offset_right = 0.0
	c.offset_bottom = 0.0


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 6)
	return l


func _panel_style(alpha: float = 0.7) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.03, 0.05, alpha)
	sb.border_color = Color(0.45, 0.09, 0.09, 0.9)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 16.0
	sb.content_margin_right = 16.0
	sb.content_margin_top = 12.0
	sb.content_margin_bottom = 12.0
	return sb


func _btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 10.0
	sb.content_margin_bottom = 10.0
	return sb


func _button(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 52)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", COL_TEXT)
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 0.92, 0.9))
	b.add_theme_stylebox_override("normal", _btn_style(Color(0.06, 0.06, 0.08, 0.9), Color(0.52, 0.14, 0.14, 0.95)))
	b.add_theme_stylebox_override("hover", _btn_style(Color(0.18, 0.05, 0.05, 0.96), Color(0.92, 0.2, 0.16, 1)))
	b.add_theme_stylebox_override("pressed", _btn_style(Color(0.24, 0.06, 0.06, 1), Color(1, 0.28, 0.2, 1)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(cb)
	return b


func _build() -> void:
	root = Control.new()
	root.name = "Root"
	_full_rect(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	gameplay = Control.new()
	gameplay.name = "Gameplay"
	_full_rect(gameplay)
	gameplay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(gameplay)

	_build_vignette()
	_build_hud()
	_build_overlays()
	_build_title()
	_build_pause()
	_build_end_panels()


func _build_vignette() -> void:
	vignette_mat = ShaderMaterial.new()
	vignette_mat.shader = load("res://shaders/vignette.gdshader")
	vignette_mat.set_shader_parameter("strength", 1.15)
	vignette_mat.set_shader_parameter("danger", 0.0)
	vignette = ColorRect.new()
	vignette.material = vignette_mat
	vignette.color = Color(1, 1, 1, 1)
	_full_rect(vignette)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay.add_child(vignette)


func _build_hud() -> void:
	# crosshair
	crosshair = ColorRect.new()
	crosshair.color = Color(0.9, 0.92, 0.95, 0.5)
	crosshair.anchor_left = 0.5
	crosshair.anchor_top = 0.5
	crosshair.anchor_right = 0.5
	crosshair.anchor_bottom = 0.5
	crosshair.offset_left = -3.0
	crosshair.offset_top = -3.0
	crosshair.offset_right = 3.0
	crosshair.offset_bottom = 3.0
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay.add_child(crosshair)

	# chore list
	var panel := PanelContainer.new()
	panel.anchor_left = 0.0
	panel.anchor_top = 0.0
	panel.anchor_right = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_left = 20.0
	panel.offset_top = 16.0
	panel.offset_right = 440.0
	panel.offset_bottom = 288.0
	panel.add_theme_stylebox_override("panel", _panel_style(0.6))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay.add_child(panel)

	task_box = VBoxContainer.new()
	task_box.add_theme_constant_override("separation", 3)
	panel.add_child(task_box)
	task_header = _label("НЕДОДЕЛАНО ЗДЕСЬ", 19, COL_ACCENT)
	task_box.add_child(task_header)
	# the entries themselves are built by refresh_tasks(), which knows which
	# chores the current floor actually asks for

	# caught counter
	catch_label = _label("ПОЙМАН: 0 / 3", 22, COL_TEXT)
	catch_label.anchor_left = 1.0
	catch_label.anchor_right = 1.0
	catch_label.offset_left = -330.0
	catch_label.offset_right = -20.0
	catch_label.offset_top = 20.0
	catch_label.offset_bottom = 58.0
	catch_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	catch_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay.add_child(catch_label)

	# which floor you are on
	floor_label = _label("ЭТАЖ 1", 18, Color(0.72, 0.68, 0.9))
	floor_label.anchor_left = 1.0
	floor_label.anchor_right = 1.0
	floor_label.offset_left = -330.0
	floor_label.offset_right = -20.0
	floor_label.offset_top = 58.0
	floor_label.offset_bottom = 88.0
	floor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	floor_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay.add_child(floor_label)

	# stamina (bottom-left)
	stamina_bar = _make_bar("ВЫНОСЛИВОСТЬ", Color(0.85, 0.75, 0.25), false)
	# battery (bottom-right)
	battery_bar = _make_bar("ФОНАРИК", Color(0.35, 0.7, 0.9), true)

	# interaction prompt
	var pc := VBoxContainer.new()
	pc.anchor_left = 0.5
	pc.anchor_top = 1.0
	pc.anchor_right = 0.5
	pc.anchor_bottom = 1.0
	pc.offset_left = -260.0
	pc.offset_right = 260.0
	pc.offset_top = -150.0
	pc.offset_bottom = -80.0
	pc.alignment = BoxContainer.ALIGNMENT_END
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay.add_child(pc)

	prompt_label = _label("", 18, COL_TEXT)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.visible = false
	pc.add_child(prompt_label)

	progress_bar = ProgressBar.new()
	progress_bar.max_value = 100.0
	progress_bar.value = 0.0
	progress_bar.show_percentage = false
	progress_bar.custom_minimum_size = Vector2(280, 12)
	progress_bar.visible = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = COL_ACCENT
	fill.set_corner_radius_all(3)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.65)
	back.set_corner_radius_all(3)
	progress_bar.add_theme_stylebox_override("fill", fill)
	progress_bar.add_theme_stylebox_override("background", back)
	pc.add_child(progress_bar)

	# centre message
	message_label = _label("", 20, Color(0.95, 0.9, 0.75))
	message_label.anchor_left = 0.0
	message_label.anchor_right = 1.0
	message_label.offset_top = 96.0
	message_label.offset_bottom = 132.0
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay.add_child(message_label)


func _make_bar(title: String, color: Color, right_side: bool) -> ProgressBar:
	var box := VBoxContainer.new()
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	if right_side:
		box.anchor_left = 1.0
		box.anchor_right = 1.0
		box.offset_left = -240.0
		box.offset_right = -20.0
	else:
		box.anchor_left = 0.0
		box.anchor_right = 0.0
		box.offset_left = 20.0
		box.offset_right = 240.0
	box.offset_top = -74.0
	box.offset_bottom = -26.0
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay.add_child(box)

	var l := _label(title, 14, COL_DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right_side else HORIZONTAL_ALIGNMENT_LEFT
	box.add_child(l)

	var bar := ProgressBar.new()
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(200, 10)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(3)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.6)
	back.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)
	box.add_child(bar)
	return bar


func _build_overlays() -> void:
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 1)
	fade.modulate.a = 0.0
	_full_rect(fade)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(fade)

	jumpscare = TextureRect.new()
	jumpscare.texture = AssetUtil.load_texture("res://assets/generated/jumpscare_face2.png", false)
	jumpscare.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	jumpscare.stretch_mode = TextureRect.STRETCH_SCALE
	_full_rect(jumpscare)
	jumpscare.visible = false
	jumpscare.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(jumpscare)

	scare_tint = ColorRect.new()
	scare_tint.color = Color(0.65, 0.01, 0.02, 0.0)
	_full_rect(scare_tint)
	scare_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(scare_tint)

	signal_noise = ColorRect.new()
	signal_noise.color = Color(0.75, 0.92, 1.0, 0.0)
	_full_rect(signal_noise)
	signal_noise.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(signal_noise)


func _make_overlay_panel(pname: String) -> VBoxContainer:
	var c := Control.new()
	c.name = pname
	_full_rect(c)
	c.visible = false
	root.add_child(c)

	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.02, 0.03, 0.94)
	_full_rect(bg)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)

	var center := CenterContainer.new()
	_full_rect(center)
	c.add_child(center)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	center.add_child(vb)

	_panels[pname] = c
	return vb


func _build_title() -> void:
	var c := Control.new()
	c.name = "TitlePanel"
	_full_rect(c)
	c.visible = false
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(c)

	# Keep the 3D corridor visible: only a light cinematic wash, not a poster.
	var wash := ColorRect.new()
	wash.color = Color(0.01, 0.01, 0.02, 0.22)
	_full_rect(wash)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(wash)

	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.02, 0.04, 0.78)
	shade.anchor_left = 0.0
	shade.anchor_top = 0.0
	shade.anchor_right = 0.42
	shade.anchor_bottom = 1.0
	shade.offset_right = 0.0
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	c.add_child(shade)

	var edge := ColorRect.new()
	edge.color = Color(0.72, 0.12, 0.12, 0.85)
	edge.anchor_left = 0.42
	edge.anchor_right = 0.42
	edge.anchor_top = 0.0
	edge.anchor_bottom = 1.0
	edge.offset_left = -2.0
	edge.offset_right = 0.0
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(edge)

	var margin := MarginContainer.new()
	margin.anchor_left = 0.0
	margin.anchor_top = 0.0
	margin.anchor_right = 0.42
	margin.anchor_bottom = 1.0
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 88)
	margin.add_theme_constant_override("margin_bottom", 56)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(margin)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(vb)

	var t := _label(GameState.GAME_TITLE, 72, Color(0.96, 0.22, 0.18))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(t)

	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(148, 3)
	bar.color = Color(0.88, 0.16, 0.13)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_child(bar)

	var sub := _label("Заброшка не пустая.\nЗдесь всё ещё ждут, что работу доделают.", 20, COL_TEXT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(sub)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 18)
	vb.add_child(spacer)

	var play := _button("НАЧАТЬ", func() -> void: play_requested.emit())
	play.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_child(play)

	var quit := _button("ВЫХОД", func() -> void: quit_requested.emit())
	quit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_child(quit)

	var spacer2 := Control.new()
	spacer2.custom_minimum_size = Vector2(0, 16)
	vb.add_child(spacer2)

	var rules := _label("На каждом этаже найди все дела, отмеченные свечением.\nСделал этаж — выход открыт, поднимайся выше. Этажей три.\nЕсли он поймает тебя 3 раза — всё кончено.\n\nWASD — идти  ·  Shift — бежать  ·  Ctrl — красться\nF — фонарик  ·  E — действие", 15, COL_DIM)
	rules.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vb.add_child(rules)

	title_panel = c


func _build_pause() -> void:
	var vb := _make_overlay_panel("PausePanel")
	var t := _label("ПАУЗА", 48, COL_ACCENT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var resume := _button("ПРОДОЛЖИТЬ", _do_resume)
	resume.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(resume)
	var restart := _button("НАЧАТЬ ЗАНОВО", func() -> void: _request_restart())
	restart.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(restart)
	var quit := _button("ВЫХОД", func() -> void: quit_requested.emit())
	quit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(quit)
	pause_panel = _panels["PausePanel"]


func _build_end_panels() -> void:
	win_panel = _build_end_panel("WinPanel", Color(0.45, 0.92, 0.62), "СНОВА")
	lose_panel = _build_end_panel("LosePanel", Color(0.92, 0.2, 0.16), "ПОПРОБОВАТЬ СНОВА")


## A card that sits on the left third and leaves the rest of the frame to the
## live 3D ending shot behind it.
func _build_end_panel(pname: String, accent: Color, restart_text: String) -> Control:
	var c := Control.new()
	c.name = pname
	_full_rect(c)
	c.visible = false
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(c)

	# soft right-to-left scrim: opaque behind the card, gone by mid-screen
	var scrim := ColorRect.new()
	scrim.color = Color(0.01, 0.01, 0.02, 0.55)
	scrim.anchor_left = 0.0
	scrim.anchor_top = 0.0
	scrim.anchor_right = 0.52
	scrim.anchor_bottom = 1.0
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(scrim)

	var plate := ColorRect.new()
	plate.color = Color(0.02, 0.02, 0.035, 0.82)
	plate.anchor_left = 0.0
	plate.anchor_top = 0.0
	plate.anchor_right = 0.34
	plate.anchor_bottom = 1.0
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(plate)

	var edge := ColorRect.new()
	edge.color = accent
	edge.anchor_left = 0.34
	edge.anchor_right = 0.34
	edge.anchor_top = 0.0
	edge.anchor_bottom = 1.0
	edge.offset_left = -1.5
	edge.offset_right = 1.5
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(edge)

	var margin := MarginContainer.new()
	margin.anchor_left = 0.0
	margin.anchor_top = 0.0
	margin.anchor_right = 0.34
	margin.anchor_bottom = 1.0
	margin.add_theme_constant_override("margin_left", 44)
	margin.add_theme_constant_override("margin_right", 30)
	margin.add_theme_constant_override("margin_top", 64)
	margin.add_theme_constant_override("margin_bottom", 48)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(margin)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(vb)

	var eyebrow := _label("КОНЕЦ НОЧИ", 13, Color(accent.r, accent.g, accent.b, 0.75))
	vb.add_child(eyebrow)

	var head := _label("", 40, accent)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.custom_minimum_size = Vector2(300, 0)
	vb.add_child(head)
	_end_headline[pname] = head

	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(96, 3)
	bar.color = accent
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_child(bar)

	var flavor := _label("", 17, COL_DIM)
	flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	flavor.custom_minimum_size = Vector2(300, 0)
	vb.add_child(flavor)
	_end_flavor[pname] = flavor

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	vb.add_child(gap)

	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 6)
	vb.add_child(stats)
	_end_stats[pname] = stats

	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 20)
	vb.add_child(gap2)

	var restart := _button(restart_text, func() -> void: _request_restart())
	restart.custom_minimum_size = Vector2(300, 48)
	restart.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_child(restart)

	var quit := _button("ВЫХОД", func() -> void: quit_requested.emit())
	quit.custom_minimum_size = Vector2(300, 48)
	quit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	vb.add_child(quit)

	var hint := _label("Enter — заново  ·  Esc — курсор", 12, Color(1, 1, 1, 0.28))
	hint.custom_minimum_size = Vector2(0, 18)
	vb.add_child(hint)

	_end_flair[pname] = c
	return c


# ---------------------------------------------------------------- behaviour

func _input(event: InputEvent) -> void:
	# End screens: Enter starts a new run, Escape always frees the cursor.
	if GameState.state == GameState.RunState.WON or GameState.state == GameState.RunState.LOST:
		if event.is_action_pressed("ui_accept"):
			_request_restart()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_cancel"):
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		if GameState.state == GameState.RunState.PLAYING:
			_do_pause()
			get_viewport().set_input_as_handled()
		elif GameState.state == GameState.RunState.PAUSED:
			_do_resume()
			get_viewport().set_input_as_handled()
		return
	# Escape always frees the cursor, on every screen, so nobody is ever trapped.
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	# On the end screens Enter starts a fresh run.
	if event.is_action_pressed("ui_accept"):
		if GameState.state == GameState.RunState.WON or GameState.state == GameState.RunState.LOST:
			get_viewport().set_input_as_handled()
			_request_restart()


func _do_pause() -> void:
	GameState.set_state(GameState.RunState.PAUSED)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_only("pause")


func _do_resume() -> void:
	get_tree().paused = false
	GameState.set_state(GameState.RunState.PLAYING)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_show_only("")


func _request_restart() -> void:
	get_tree().paused = false
	restart_requested.emit()


func _show_only(which: String) -> void:
	title_panel.visible = which == "title"
	pause_panel.visible = which == "pause"
	win_panel.visible = which == "win"
	lose_panel.visible = which == "lose"
	gameplay.visible = which == "" or which == "pause"


func show_title() -> void:
	_show_only("title")


func show_game() -> void:
	_show_only("")


## Fills and presents the end card that floats over the scripted 3D ending.
## `rows` is an Array of {"label": String, "value": String} stat lines.
func show_end_screen(won: bool, headline: String, flavor: String, rows: Array) -> void:
	var key := "WinPanel" if won else "LosePanel"
	var head: Label = _end_headline.get(key)
	var flare: Label = _end_flavor.get(key)
	var box: VBoxContainer = _end_stats.get(key)
	if head == null or flare == null or box == null:
		return
	head.text = headline
	flare.text = flavor
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	for row in rows:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		var l := _label(str(row.get("label", "")), 13, Color(1, 1, 1, 0.42))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(l)
		var v := _label(str(row.get("value", "")), 18, COL_TEXT)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(v)
		box.add_child(line)

	_show_only("win" if won else "lose")
	var panel: Control = win_panel if won else lose_panel
	if panel != null:
		panel.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(panel, "modulate:a", 1.0, 0.45)


## Rebuilds the chore list for whichever floor is being played.
func refresh_tasks() -> void:
	for l in task_labels.values():
		if is_instance_valid(l):
			l.queue_free()
	task_labels.clear()
	if task_header != null:
		task_header.text = "%s · НЕДОДЕЛАНО ЗДЕСЬ" % GameState.floor_name()
	if floor_label != null:
		floor_label.text = GameState.floor_name()
	for id in GameState.active_tasks():
		var tid := str(id)
		var line := "  [ ] " + GameState.task_name(tid)
		var room := GameState.task_room(tid)
		if room != "":
			line += "   · " + room
		var l := _label(line, 16, COL_DIM)
		if GameState.task_room(tid) != "":
			l.text += "   · " + GameState.task_room(tid)
		task_box.add_child(l)
		task_labels[tid] = l
	for tid in task_labels.keys():
		if GameState.is_task_done(str(tid)):
			_mark_done(str(tid))
	update_catches(GameState.catches)


func _mark_done(id: String) -> void:
	var l: Label = task_labels.get(id)
	if l == null:
		return
	l.text = "  [X] " + GameState.task_name(id)
	if GameState.task_room(id) != "":
		l.text += "   · " + GameState.task_room(id)
	l.add_theme_color_override("font_color", Color(0.45, 0.88, 0.5))


func update_catches(count: int) -> void:
	if catch_label == null:
		return
	catch_label.text = "ПОЙМАН: %d / %d" % [count, GameState.MAX_CATCHES]
	if count >= GameState.MAX_CATCHES - 1:
		catch_label.add_theme_color_override("font_color", COL_ACCENT)
	else:
		catch_label.add_theme_color_override("font_color", COL_TEXT)


func _on_task_completed(id: String) -> void:
	_mark_done(id)


func update_from_player(p: Player) -> void:
	if p == null:
		return
	stamina_bar.value = p.stamina
	battery_bar.value = p.battery
	if p.interact_target != null:
		prompt_label.visible = true
		prompt_label.text = p.interact_prompt
		if p.interact_locked:
			prompt_label.add_theme_color_override("font_color", COL_ACCENT)
			progress_bar.visible = false
		else:
			prompt_label.add_theme_color_override("font_color", COL_TEXT)
			progress_bar.visible = true
			progress_bar.value = p.interact_progress * 100.0
	else:
		prompt_label.visible = false
		progress_bar.visible = false


func set_danger(value: float) -> void:
	if vignette_mat != null:
		vignette_mat.set_shader_parameter("danger", clampf(value, 0.0, 1.0))


func show_message(text: String, seconds: float = 3.0) -> void:
	message_label.text = text
	message_label.modulate.a = 1.0
	_msg_time = seconds


func clear_message() -> void:
	message_label.text = ""
	_msg_time = 0.0


## One hard impact frame only, then it clears so the 3D lunge is the real scare.
func flash_jumpscare(variant: int = 0) -> void:
	var image_path: String = "res://assets/generated/jumpscare_face2.png"
	if variant == 1:
		image_path = "res://assets/generated/screamer_sluKhach.png"
	elif variant == 2:
		image_path = "res://assets/generated/screamer_morok.png"
	jumpscare.texture = AssetUtil.load_texture(image_path, false)
	jumpscare.visible = true
	jumpscare.pivot_offset = jumpscare.size * 0.5
	jumpscare.scale = Vector2(2.1, 2.1) if variant == 2 else Vector2(1.9, 1.9)
	jumpscare.modulate = Color(0.72, 0.92, 1.0, 0.9) if variant == 1 else Color(1.0, 0.78, 0.72, 0.92)
	var tint_color: Color = Color(0.02, 0.35, 0.55, 0.35) if variant == 1 else Color(0.7, 0.01, 0.02, 0.48)
	scare_tint.color = tint_color
	var tw: Tween = create_tween()
	tw.tween_property(jumpscare, "scale", Vector2(1.04, 1.04), 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(scare_tint, "color:a", 0.0, 0.48)
	tw.tween_property(jumpscare, "modulate:a", 0.0, 0.32)
	tw.tween_callback(func() -> void: jumpscare.visible = false)
	if variant == 1:
		_play_signal_glitch()
	else:
		_play_red_pulse()


func _play_signal_glitch() -> void:
	if _scare_tween != null and _scare_tween.is_running():
		_scare_tween.kill()
	_scare_tween = create_tween()
	for i in 6:
		var offset_x: float = randf_range(-34.0, 34.0)
		_scare_tween.tween_property(jumpscare, "position:x", offset_x, 0.025)
		_scare_tween.tween_property(signal_noise, "color:a", 0.2 if i % 2 == 0 else 0.0, 0.025)
	_scare_tween.tween_property(jumpscare, "position:x", 0.0, 0.06)
	_scare_tween.tween_property(signal_noise, "color:a", 0.0, 0.08)


func _play_red_pulse() -> void:
	if _scare_tween != null and _scare_tween.is_running():
		_scare_tween.kill()
	_scare_tween = create_tween()
	_scare_tween.tween_property(scare_tint, "color:a", 0.66, 0.06)
	_scare_tween.tween_property(scare_tint, "color:a", 0.12, 0.10)
	_scare_tween.tween_property(scare_tint, "color:a", 0.38, 0.09)
	_scare_tween.tween_property(scare_tint, "color:a", 0.0, 0.3)


func fade_to(alpha: float, duration: float) -> void:
	if fade == null:
		return
	var tw := create_tween()
	tw.tween_property(fade, "modulate:a", alpha, duration)


func _process(delta: float) -> void:
	if _msg_time > 0.0:
		_msg_time -= delta
		if _msg_time < 1.0:
			message_label.modulate.a = clampf(_msg_time, 0.0, 1.0)
		if _msg_time <= 0.0:
			message_label.text = ""
