class_name RtsCamera
extends Camera3D
## Top-down camera: screen edges, arrow keys and middle mouse pan, the wheel zooms to the cursor.

const PITCH := deg_to_rad(-58.0)
const EDGE := 4.0
const PAN_SPEED := 1.3
const ZOOM_STEP := 1.18
const MIN_DISTANCE := 18.0
const MAX_DISTANCE := 330.0

## Point on the ground the camera looks at, in map coordinates.
var focus := Vector2.ZERO
var bounds := Vector2.ZERO
var distance := 55.0

var _wanted_distance := 55.0
var _pan := Vector2.ZERO


func _ready() -> void:
	fov = 45.0
	near = 1.0
	far = 800.0
	rotation = Vector3(PITCH, 0, 0)


func update(delta: float) -> void:
	var keys := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	# The arrows move in the text while the player writes.
	if get_viewport().gui_get_focus_owner() is LineEdit:
		keys = Vector2.ZERO
	var direction := (_edge_direction() + keys).limit_length()
	var speed: float = PAN_SPEED * Settings.read("controls/pan_speed")
	_pan = _pan.lerp(direction * speed, 1.0 - exp(-18.0 * delta))
	focus += _pan * distance * delta

	var new_distance := lerpf(distance, _wanted_distance, 1.0 - exp(-16.0 * delta))
	if absf(new_distance - distance) > 0.001:
		# Keep the ground under the cursor in place.
		var cursor := _cursor_offset()
		focus += cursor * (1.0 - new_distance / distance)
		distance = new_distance
	focus = focus.clamp(Vector2.ZERO, bounds)
	position = Vector3(focus.x, 0, focus.y) + basis.z * distance


## Cancel any panning, for jumps to a place.
func jump_to(at: Vector2) -> void:
	focus = at
	_pan = Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var step := pow(ZOOM_STEP, Settings.read("controls/zoom_speed"))
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_wanted_distance = maxf(_wanted_distance / step, MIN_DISTANCE)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_wanted_distance = minf(_wanted_distance * step, MAX_DISTANCE)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		var meters_per_pixel := 2.0 * distance * tan(deg_to_rad(fov) * 0.5) / get_viewport().get_visible_rect().size.y
		focus -= event.relative * Vector2(1.0, 1.0 / sin(-PITCH)) * meters_per_pixel


func view_projection() -> Projection:
	return get_camera_projection() * Projection(get_camera_transform().affine_inverse())


## From the focus to the ground under the cursor.
func _cursor_offset() -> Vector2:
	var mouse := get_viewport().get_mouse_position()
	var hit: Variant = Plane.PLANE_XZ.intersects_ray(project_ray_origin(mouse), project_ray_normal(mouse))
	if hit == null:
		return Vector2.ZERO
	return Vector2(hit.x, hit.z) - Vector2(position.x, position.z - basis.z.z * distance)


func _edge_direction() -> Vector2:
	if not get_window().has_focus() or not Settings.read("controls/edge_pan"):
		return Vector2.ZERO
	var mouse := get_viewport().get_mouse_position()
	var size := get_viewport().get_visible_rect().size
	if not Rect2(Vector2.ZERO, size).grow(1.0).has_point(mouse):
		return Vector2.ZERO
	return Vector2(
		float(mouse.x >= size.x - EDGE) - float(mouse.x < EDGE),
		float(mouse.y >= size.y - EDGE) - float(mouse.y < EDGE),
	).limit_length()
