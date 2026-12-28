extends XROrigin3D
## Gorilla locomotion: your hands stick to whatever they touch and your body
## moves the opposite way. Let go while moving fast and you keep the momentum.

signal moved(delta: float)

const HAND_RADIUS := 0.07
const BODY_RADIUS := 0.16
const BODY_DROP := 0.30        # second collision sphere, below the head
const ARM_REACH := 1.3         # your arms are this much longer in game
const GRAVITY := 9.8
const JUMP_BOOST := 1.15
const MAX_SPEED := 6.5
const SLIP := 0.03             # how much hands slide along surfaces
const SPAWN_HEAD := Vector3(0, 1.1, 1.5)

var camera: XRCamera3D
var grip: Array[XRController3D] = []
var aim: Array[XRController3D] = []
var hand_pos: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var touching: Array[bool] = [false, false]
var hand_normal: Array[Vector3] = [Vector3.UP, Vector3.UP]
var velocity := Vector3.ZERO
var manual := false            # set by the automated test
var _history: Array[Vector3] = []
var _spawned := false
var _head_seen := false
var _hand_seen: Array[bool] = [false, false]
var _wait := 0
var _turn_ready := true
var _reset_ready := true

func _ready() -> void:
	camera = XRCamera3D.new()
	camera.near = 0.05
	add_child(camera)
	for side in ["left_hand", "right_hand"]:
		grip.append(_controller(side, &"grip"))
		aim.append(_controller(side, &"aim"))
	var label := Label3D.new()
	label.name = "HeadText"
	label.text = "movement test"
	label.font_size = 64
	label.outline_size = 16
	label.pixel_size = 0.0009
	label.no_depth_test = true
	label.render_priority = 2
	label.outline_render_priority = 1
	label.position = Vector3(0, 0.22, -1.0)
	camera.add_child(label)

func _controller(tracker: String, pose_name: StringName) -> XRController3D:
	var c := XRController3D.new()
	c.tracker = tracker
	c.pose = pose_name
	add_child(c)
	return c

func _process(delta: float) -> void:
	if manual:
		return
	if not _spawned:
		_wait += 1
		if camera.position == Vector3.ZERO and _wait < 90:
			return
		respawn()
	_check_tracking()
	_read_buttons()
	step(minf(delta, 1.0 / 30.0))

## Tracking can arrive late; don't let that fling the player.
func _check_tracking() -> void:
	var head := XRServer.get_tracker(&"head") as XRPositionalTracker
	if not _head_seen and head and head.has_pose(&"default") and head.get_pose(&"default").has_tracking_data:
		_head_seen = true
		respawn()
	for i in 2:
		var seen := grip[i].get_has_tracking_data()
		if seen and not _hand_seen[i]:
			_place_hand(i)
		_hand_seen[i] = seen

func respawn() -> void:
	if camera.position == Vector3.ZERO:
		camera.position = Vector3(0, 1.4, 0)   # desktop preview without a headset
	global_position = SPAWN_HEAD - global_basis * camera.position
	velocity = Vector3.ZERO
	_history.clear()
	for i in 2:
		_place_hand(i)
	_spawned = true

func aim_basis(i: int) -> Basis:
	if manual or aim[i].get_has_tracking_data():
		return aim[i].global_basis.orthonormalized()
	return camera.global_basis.orthonormalized()

func _target(i: int) -> Vector3:
	var head := camera.global_position
	if not manual and not grip[i].get_has_tracking_data():
		var side := -0.3 if i == 0 else 0.3
		var yaw := Basis(Vector3.UP, camera.global_rotation.y)
		return head + yaw * Vector3(side, -0.35, -0.3)
	return head + (grip[i].global_position - head) * ARM_REACH

func step(delta: float) -> void:
	var start := global_position
	var push := [Vector3.ZERO, Vector3.ZERO]
	var hit_now: Array[bool] = [false, false]
	for i in 2:
		var target := _target(i)
		# A little extra gravity keeps a resting hand pressed on the ground.
		var motion := target - hand_pos[i] + Vector3.DOWN * 2.0 * GRAVITY * delta * delta
		var r := _stick(i, motion)
		if not r.hit:
			r = _hand_move(hand_pos[i], motion)
		if r.hit:
			push[i] = r.position - target
			hit_now[i] = true
			hand_normal[i] = r.normal
	var use := [hit_now[0] or touching[0], hit_now[1] or touching[1]]
	var total: Vector3 = push[0] + push[1]
	if use[0] and use[1]:
		total *= 0.5
	_move_body(total)

	var holding := hit_now[0] or hit_now[1]
	if holding:
		velocity = Vector3.ZERO
		_history.append((global_position - start) / delta)
		while _history.size() > 8:
			_history.pop_front()
	else:
		if not _history.is_empty():
			# Just let go: launch with the average speed of the push.
			var avg := Vector3.ZERO
			for v in _history:
				avg += v
			avg /= _history.size()
			if avg.length() > 0.5:
				velocity = (avg * JUMP_BOOST).limit_length(MAX_SPEED)
			_history.clear()
		velocity.y -= GRAVITY * delta
		velocity = velocity.limit_length(MAX_SPEED * 2.0)
		var before := global_position
		var normal := _move_body(velocity * delta)
		var real := global_position - before
		if normal != Vector3.ZERO and velocity.dot(normal) < 0.0:
			velocity = velocity.slide(normal)
			if normal.y > 0.7:
				velocity = velocity.move_toward(Vector3.ZERO, 12.0 * delta)
		elif real.length() < velocity.length() * delta * 0.5:
			velocity = real / delta     # wedged: don't keep building speed

	# Hands follow after the body has finished moving, so they can't skip through.
	for i in 2:
		var target := _target(i)
		var r := _hand_move(hand_pos[i], target - hand_pos[i])
		hand_pos[i] = r.position
		touching[i] = hit_now[i] or r.hit
		if r.hit:
			hand_normal[i] = r.normal
		if hand_pos[i].distance_to(target) > 0.8:   # snagged: let go
			_place_hand(i)

	if global_position.y < -6.0:
		respawn()
	moved.emit(delta)

## Puts a hand at its target without letting it end up behind a surface.
func _place_hand(i: int) -> void:
	var head := camera.global_position
	hand_pos[i] = _sweep(head, _target(i) - head, HAND_RADIUS).position
	touching[i] = false

# --- collision helpers -----------------------------------------------------

func _query(from: Vector3, radius: float, motion := Vector3.ZERO) -> PhysicsShapeQueryParameters3D:
	var shape := SphereShape3D.new()
	shape.radius = radius
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, from)
	q.motion = motion
	q.margin = 0.0
	return q

func _sweep(from: Vector3, motion: Vector3, radius: float) -> Dictionary:
	var none := {"hit": false, "position": from + motion, "normal": Vector3.ZERO}
	if motion.length() < 0.000001:
		return none
	var space := get_world_3d().direct_space_state
	var free := _free(from, radius)
	motion += from - free
	from = free
	none.position = from + motion
	var frac := space.cast_motion(_query(from, radius, motion))
	if frac[0] >= 1.0:
		return none
	var rest := space.get_rest_info(_query(from + motion * frac[1], radius + 0.004))
	var normal: Vector3 = rest.get("normal", -motion.normalized())
	return {"hit": true, "position": from + motion * frac[0] + normal * 0.001, "normal": normal}

## A planted hand stays planted while you keep pressing, so none of your
## push is lost. It lets go when you lift it or slide off the edge.
func _stick(i: int, motion: Vector3) -> Dictionary:
	var n: Vector3 = hand_normal[i]
	var no := {"hit": false, "position": hand_pos[i], "normal": n}
	if not touching[i] or motion.dot(n) > 0.0005:
		return no
	var slid := _sweep(hand_pos[i], motion.slide(n) * SLIP, HAND_RADIUS)
	if not _sweep(slid.position, -n * 0.02, HAND_RADIUS).hit:
		return no
	return {"hit": true, "position": slid.position, "normal": n}

## Pushes a sphere out of anything it overlaps.
func _free(center: Vector3, radius: float) -> Vector3:
	var space := get_world_3d().direct_space_state
	for _i in 3:
		var rest := space.get_rest_info(_query(center, radius))
		if rest.is_empty():
			break
		var depth: float = radius - (center - rest.point).dot(rest.normal)
		if depth <= 0.0:
			break
		center += rest.normal * (depth + 0.001)
	return center

func _hand_move(from: Vector3, motion: Vector3) -> Dictionary:
	var r := _sweep(from, motion, HAND_RADIUS)
	if not r.hit:
		return r
	var left: Vector3 = (from + motion - r.position).slide(r.normal) * SLIP
	var s := _sweep(r.position, left, HAND_RADIUS)
	return {"hit": true, "position": s.position, "normal": r.normal}

## Moves the whole player, sliding along walls. Returns the last surface normal.
func _move_body(motion: Vector3) -> Vector3:
	var last := Vector3.ZERO
	for _i in 4:
		if motion.length() < 0.00001:
			break
		var head := camera.global_position
		var frac := 1.0
		var normal := Vector3.ZERO
		for offset in [Vector3.ZERO, Vector3.DOWN * BODY_DROP]:
			var r := _sweep(head + offset, motion, BODY_RADIUS)
			if r.hit:
				var f: float = clampf((r.position - head - offset).dot(motion) / motion.length_squared(), 0.0, 1.0)
				if f < frac:
					frac = f
					normal = r.normal
		global_position += motion * frac
		if normal == Vector3.ZERO:
			break
		last = normal
		motion = (motion * (1.0 - frac)).slide(normal)
	var pushed := _depenetrate()
	return pushed if pushed != Vector3.ZERO else last

func _depenetrate() -> Vector3:
	var last := Vector3.ZERO
	var space := get_world_3d().direct_space_state
	for _i in 3:
		for offset in [Vector3.ZERO, Vector3.DOWN * BODY_DROP]:
			var center: Vector3 = camera.global_position + offset
			var rest := space.get_rest_info(_query(center, BODY_RADIUS))
			if rest.is_empty():
				continue
			var depth: float = BODY_RADIUS - (center - rest.point).dot(rest.normal)
			if depth > 0.0005:
				global_position += rest.normal * depth
				last = rest.normal
	return last

# --- buttons ---------------------------------------------------------------

func _read_buttons() -> void:
	var x: float = grip[1].get_vector2("primary").x
	if absf(x) > 0.7 and _turn_ready:
		_turn_ready = false
		var pivot := camera.global_position
		var rot := Basis(Vector3.UP, deg_to_rad(-45.0 * signf(x)))
		global_transform = Transform3D(rot * global_basis, pivot + rot * (global_position - pivot))
		for i in 2:
			_place_hand(i)
	elif absf(x) < 0.3:
		_turn_ready = true
	var reset: bool = grip[0].is_button_pressed("by_button") or grip[1].is_button_pressed("by_button")
	if reset and _reset_ready:
		respawn()
	_reset_ready = not reset
