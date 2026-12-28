extends Node3D
## Goob skin driven by two-bone IK: controllers move the arms, headset moves the head.

const MODEL := preload("res://assets/goob.glb")
const SIZE := 0.65
const HEAD_CENTER := Vector3(0, 0.69, 0.03)   # model space
const NECK := Vector3(0, 0.56, 0)
# [upper arm, forearm, hand, side]. Side is the arm's X sign in the model.
const RIGHT := ["Bone.005.L_08", "Bone.006.L_09", "Bone.007.L_010", -1.0]
const LEFT := ["Bone.005.R_023", "Bone.006.R_024", "Bone.007.R_025", 1.0]
const HEAD_BONES := ["Bone.001_02"]     # parent of the whole head

var skeleton: Skeleton3D
var first_person := false
var _to_model := Transform3D.IDENTITY    # skeleton space -> this node's space
var _bones := {}
var _rest := {}                           # bone rest transforms in model space
var _yaw := 0.0
var _has_yaw := false

func setup(is_first_person: bool) -> void:
	first_person = is_first_person
	var model := MODEL.instantiate()
	add_child(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	_to_model = skeleton.transform
	var p := skeleton.get_parent()
	while p != self:
		_to_model = (p as Node3D).transform * _to_model
		p = p.get_parent()
	for wanted in RIGHT.slice(0, 3) + LEFT.slice(0, 3) + HEAD_BONES:
		var idx := _find(wanted)
		assert(idx >= 0, "missing bone " + wanted)
		_bones[wanted] = idx
		_rest[wanted] = _to_model * skeleton.get_bone_global_rest(idx)
	for mesh in model.find_children("*", "MeshInstance3D", true, false):
		mesh.extra_cull_margin = 4.0

func _find(wanted: String) -> int:
	var key := wanted.replace(".", "_")
	for i in skeleton.get_bone_count():
		if skeleton.get_bone_name(i).replace(".", "_") == key:
			return i
	return -1

func pose(head: Transform3D, left: Transform3D, right: Transform3D, delta: float) -> void:
	var forward := -head.basis.z
	forward.y = 0.0
	if forward.length() > 0.2:
		var want := atan2(-forward.x, -forward.z)
		_yaw = want if not _has_yaw else lerp_angle(_yaw, want, minf(1.0, delta * 8.0))
		_has_yaw = true
	var yaw := Basis(Vector3.UP, _yaw)
	var turn := yaw * Basis(Vector3.UP, PI)     # the model faces +Z
	var back := yaw * Vector3(0, 0, 0.07 if first_person else 0.0)
	var b := turn.scaled(Vector3.ONE * SIZE)
	global_transform = Transform3D(b, head.origin + back - b * HEAD_CENTER)

	_pose_head(head.basis.orthonormalized(), yaw, turn)
	_solve_arm(RIGHT, right)
	_solve_arm(LEFT, left)

func _pose_head(head: Basis, yaw: Basis, turn: Basis) -> void:
	var rot := turn.inverse() * (head * yaw.inverse()) * turn
	for bone_name in HEAD_BONES:
		var rest: Transform3D = _rest[bone_name]
		var t: Transform3D
		if first_person:
			# Shrink your own head away so the camera is not inside it.
			t = Transform3D(rest.basis.scaled(Vector3.ONE * 0.001), NECK)
		else:
			t = Transform3D(rot * rest.basis, NECK + rot * (rest.origin - NECK))
		_set_bone(bone_name, t)

func _frame(dir: Vector3, pole: Vector3) -> Basis:
	var d := dir.normalized()
	var p := pole - d * pole.dot(d)
	if p.length() < 0.001:
		p = d.cross(Vector3.RIGHT)
	p = p.normalized()
	return Basis(d, p, d.cross(p))

func _solve_arm(arm: Array, hand: Transform3D) -> void:
	var side: float = arm[3]
	var upper: Transform3D = _rest[arm[0]]
	var fore: Transform3D = _rest[arm[1]]
	var wrist: Transform3D = _rest[arm[2]]
	var a := upper.origin.distance_to(fore.origin)
	var b := fore.origin.distance_to(wrist.origin)

	var inv := global_transform.affine_inverse()
	var fingers_world := (hand.basis * Vector3(0, -0.25, -1)).normalized()
	var back_world := hand.basis * Vector3(-side, 0.15, 0)   # back of the hand faces outward
	var target := inv * (hand.origin - fingers_world * 0.07)
	var fingers := (inv.basis * fingers_world).normalized()
	var back := (inv.basis * back_world).normalized()

	var shoulder := upper.origin
	var v := target - shoulder
	var u := v.normalized()
	var d := clampf(v.length(), absf(a - b) + 0.02, (a + b) * 0.999)
	var x := (a * a - b * b + d * d) / (2.0 * d)
	var h := sqrt(maxf(a * a - x * x, 0.0))
	var pole := Vector3(side * 0.8, -0.35, -0.5)
	pole = (pole - u * pole.dot(u)).normalized()
	var elbow := shoulder + u * x + pole * h
	var end := shoulder + u * d

	var rest_pole := Vector3(0, 0, -1)
	var d_up := _frame(elbow - shoulder, pole) * _frame(fore.origin - upper.origin, rest_pole).transposed()
	var d_fore := _frame(end - elbow, pole) * _frame(wrist.origin - fore.origin, rest_pole).transposed()
	var d_hand := _frame(fingers, back) * _frame(Vector3(side, 0, 0), Vector3.UP).transposed()
	_set_bone(arm[0], Transform3D(d_up * upper.basis, shoulder))
	_set_bone(arm[1], Transform3D(d_fore * fore.basis, elbow))
	_set_bone(arm[2], Transform3D(d_hand * wrist.basis, end))

func _set_bone(bone_name: String, model_space: Transform3D) -> void:
	skeleton.set_bone_global_pose(_bones[bone_name], _to_model.affine_inverse() * model_space)
