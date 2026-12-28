extends Node3D
## GoobTest: loads the GoobLabs environment, player, avatar and VR control menu.

const MIRROR_Z := -1.5

var player: XROrigin3D
var me: Node3D
var twin: Node3D
var vr_menu: Node3D

func _ready() -> void:
	preload("res://map.gd").build(self, MIRROR_Z)
	player = preload("res://player.gd").new()
	add_child(player)
	var goob_script := preload("res://goob.gd")
	me = goob_script.new()
	add_child(me)
	me.setup(true)
	twin = goob_script.new()
	add_child(twin)
	twin.setup(false)
	player.moved.connect(_update_goobs)

	vr_menu = preload("res://menu.gd").new()
	vr_menu.setup(player.camera, player.grip[0], player.aim[0])

	var xr := XRServer.find_interface("OpenXR")
	if xr and xr.is_initialized():
		get_viewport().use_xr = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		xr.session_begun.connect(_on_session_begun.bind(xr))

func _on_session_begun(xr: XRInterface) -> void:
	var hz: float = xr.get_display_refresh_rate()
	if hz > 0:
		Engine.physics_ticks_per_second = int(round(hz))

func _mirror_point(p: Vector3) -> Vector3:
	return Vector3(p.x, p.y, 2.0 * MIRROR_Z - p.z)

func _mirror_basis(b: Basis) -> Basis:
	return Basis.from_scale(Vector3(1, 1, -1)) * b * Basis.from_scale(Vector3(-1, 1, 1))

func _update_goobs(delta: float) -> void:
	var head: Transform3D = player.camera.global_transform
	var hands: Array = []
	for i in 2:
		hands.append(Transform3D(player.aim_basis(i), player.hand_pos[i]))
	me.pose(head, hands[0], hands[1], delta)
	# Keep the existing mirrored avatar for the original test-map mirror mechanic.
	var th := Transform3D(_mirror_basis(head.basis), _mirror_point(head.origin))
	var tl := Transform3D(_mirror_basis(hands[1].basis), _mirror_point(hands[1].origin))
	var tr := Transform3D(_mirror_basis(hands[0].basis), _mirror_point(hands[0].origin))
	twin.pose(th, tl, tr, delta)
