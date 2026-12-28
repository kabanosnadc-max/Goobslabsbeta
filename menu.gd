extends Node3D
## Floating VR menu rendered to a texture, with controller-ray pointer input.

const VIEW_SIZE := Vector2i(1000, 700)
const PANEL_SIZE := Vector2(1.05, 0.735)
const MODEL_SCENE := preload("res://assets/goob.glb")

var left_grip: XRController3D
var left_aim: XRController3D
var _viewport: SubViewport
var _panel: MeshInstance3D
var _preview: Node3D
var _root_ui: Control
var _content: VBoxContainer
var _status: Label
var _progress: ProgressBar
var _open := false
var _menu_was_down := false
var _trigger_was_down := false
var _loading := true
var _load_time := 0.0

func setup(camera: XRCamera3D, grip_controller: XRController3D, aim_controller: XRController3D) -> void:
	left_grip = grip_controller
	left_aim = aim_controller
	set_as_top_level(false)
	camera.add_child(self)
	position = Vector3(0, -0.04, -1.25)

	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)

	var surface := StandardMaterial3D.new()
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.albedo_texture = _viewport.get_texture()
	surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	var quad := QuadMesh.new()
	quad.size = PANEL_SIZE
	_panel = MeshInstance3D.new()
	_panel.mesh = quad
	_panel.material_override = surface
	_panel.visible = false
	add_child(_panel)

	_root_ui = Control.new()
	_root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport.add_child(_root_ui)
	_build_ui()

	_preview = MODEL_SCENE.instantiate()
	_preview.name = "LoadingPlayerPreview"
	_preview.scale = Vector3.ONE * 0.48
	_preview.position = Vector3(0.67, -0.30, -0.28)
	_preview.rotation.y = PI
	camera.add_child(_preview)

	_show_loading()
	_finish_loading()

func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.025, 0.035, 0.045, 0.97)
	_root_ui.add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 32)
	_root_ui.add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 18)
	margin.add_child(layout)

	var heading := Label.new()
	heading.text = "GOOBS LABS"
	heading.add_theme_font_size_override("font_size", 42)
	heading.add_theme_color_override("font_color", Color(0.88, 0.94, 1.0))
	layout.add_child(heading)

	var subtitle := Label.new()
	subtitle.text = "VR EXPERIENCE  /  CONTROL PANEL"
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.add_theme_color_override("font_color", Color(0.42, 0.68, 0.78))
	layout.add_child(subtitle)

	var rule := HSeparator.new()
	layout.add_child(rule)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	layout.add_child(tabs)
	for tab in ["OVERVIEW", "SETTINGS", "CUSTOMIZATION", "SERVERS", "MOD MENU"]:
		var button := Button.new()
		button.text = tab
		button.custom_minimum_size = Vector2(0, 48)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_show_tab.bind(tab))
		tabs.add_child(button)

	_content = VBoxContainer.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 14)
	layout.add_child(_content)

	var footer := Label.new()
	footer.text = "LEFT MENU BUTTON  •  CLOSE"
	footer.add_theme_color_override("font_color", Color(0.45, 0.53, 0.60))
	footer.add_theme_font_size_override("font_size", 14)
	layout.add_child(footer)
	_show_tab("OVERVIEW")

func _show_loading() -> void:
	_panel.visible = true
	_status = Label.new()
	_status.text = "Preparing the laboratory..."
	_status.add_theme_font_size_override("font_size", 25)
	_status.position = Vector2(70, 430)
	_status.size = Vector2(800, 45)
	_root_ui.add_child(_status)
	_progress = ProgressBar.new()
	_progress.position = Vector2(70, 495)
	_progress.size = Vector2(650, 22)
	_progress.min_value = 0
	_progress.max_value = 100
	_progress.value = 8
	_root_ui.add_child(_progress)

func _finish_loading() -> void:
	await get_tree().create_timer(2.4).timeout
	if not is_inside_tree():
		return
	_loading = false
	_status.text = "LAB READY"
	_progress.value = 100
	await get_tree().create_timer(0.45).timeout
	_panel.visible = false
	_preview.visible = false
	_status.queue_free()
	_progress.queue_free()

func _show_tab(tab: String) -> void:
	for child in _content.get_children():
		child.queue_free()
	var title := Label.new()
	title.text = tab
	title.add_theme_font_size_override("font_size", 28)
	_content.add_child(title)
	var description := Label.new()
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_font_size_override("font_size", 19)
	_content.add_child(description)
	match tab:
		"OVERVIEW":
			description.text = "Welcome back. Explore the GoobLabs environment and configure your session."
			var ready := Label.new()
			ready.text = "MAP  •  GOOBLABS FINAL\nPLAYER  •  GOOB"
			ready.add_theme_color_override("font_color", Color(0.45, 0.78, 0.72))
			_content.add_child(ready)
		"SETTINGS":
			description.text = "Session preferences. These controls are local to this build."
			_add_toggle("Comfort vignette", false)
			_add_toggle("Smooth turning", false)
			_add_toggle("Ambient audio", true)
		"CUSTOMIZATION":
			description.text = "Player appearance preview. More cosmetic slots can be connected to the skin system."
			_add_choice("Player colour", ["Default", "Slate", "Mint", "Amber"])
			_add_choice("Eye style", ["Default", "Bright", "Dark"])
		"SERVERS":
			description.text = "No multiplayer backend or server list is configured in this project yet."
			var refresh := Button.new()
			refresh.text = "CHECK LOCAL SERVER CONFIG"
			refresh.pressed.connect(func(): description.text = "No server endpoint configured. Add a backend URL to enable server discovery.")
			_content.add_child(refresh)
		"MOD MENU":
			description.text = "Mod support is not installed yet. This panel is a safe placeholder; no external code is loaded."
			_add_toggle("Enable local mod loader (not installed)", false)

func _add_toggle(label_text: String, initial: bool) -> void:
	var row := HBoxContainer.new()
	_content.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var toggle := CheckButton.new()
	toggle.button_pressed = initial
	row.add_child(toggle)

func _add_choice(label_text: String, choices: Array) -> void:
	var row := HBoxContainer.new()
	_content.add_child(row)
	var label := Label.new()
	label.text = label_text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var picker := OptionButton.new()
	for choice in choices:
		picker.add_item(str(choice))
	row.add_child(picker)

func _process(_delta: float) -> void:
	if left_grip == null or left_aim == null:
		return
	if _loading and _preview:
		_preview.rotation.y += _delta * 0.45
	var menu_down := left_grip.is_button_pressed("menu_button")
	if menu_down and not _menu_was_down and not _loading:
		_open = not _open
		_panel.visible = _open
		if _open:
			_panel.scale = Vector3.ONE * 0.94
			var tween := create_tween()
			tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tween.tween_property(_panel, "scale", Vector3.ONE, 0.22)
	_menu_was_down = menu_down
	if not _open or not left_aim.get_has_tracking_data():
		return

	var ray_origin := left_aim.global_position
	var ray_direction := -left_aim.global_basis.z
	var plane := Plane(_panel.global_basis.z, _panel.global_position)
	var hit = plane.intersects_ray(ray_origin, ray_direction)
	if hit == null:
		return
	var local_point: Vector3 = _panel.to_local(hit)
	if absf(local_point.x) > PANEL_SIZE.x * 0.5 or absf(local_point.y) > PANEL_SIZE.y * 0.5:
		return
	var mouse_pos := Vector2(
		(local_point.x / PANEL_SIZE.x + 0.5) * VIEW_SIZE.x,
		(0.5 - local_point.y / PANEL_SIZE.y) * VIEW_SIZE.y
	)
	var motion := InputEventMouseMotion.new()
	motion.position = mouse_pos
	_viewport.push_input(motion)
	var trigger_down := left_grip.is_button_pressed("trigger_click")
	if trigger_down and not _trigger_was_down:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = mouse_pos
		_viewport.push_input(click)
	elif not trigger_down and _trigger_was_down:
		var release := InputEventMouseButton.new()
		release.button_index = MOUSE_BUTTON_LEFT
		release.pressed = false
		release.position = mouse_pos
		_viewport.push_input(release)
	_trigger_was_down = trigger_down
