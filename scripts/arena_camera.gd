class_name ArenaCamera
extends Camera2D
## Arena camera: pan with the cam_pan_* actions (WASD / arrow keys) or by dragging
## with cam_drag (right or middle mouse button), zoom toward the cursor with
## cam_zoom_in / cam_zoom_out (mouse wheel). The view centre stays inside `bounds`
## (the arena's world rectangle). Actions live in project.godot [input]; the left
## mouse button is not used here (team units, P2-4).

const ACTION_LEFT := &"cam_pan_left"
const ACTION_RIGHT := &"cam_pan_right"
const ACTION_UP := &"cam_pan_up"
const ACTION_DOWN := &"cam_pan_down"
const ACTION_DRAG := &"cam_drag"
const ACTION_ZOOM_IN := &"cam_zoom_in"
const ACTION_ZOOM_OUT := &"cam_zoom_out"
## Mouse buttons bound to ACTION_DRAG, as a button mask.
const DRAG_BUTTON_MASK := MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE

## Closest and farthest zoom (Camera2D zoom: bigger = closer).
const ZOOM_MIN := 0.5
const ZOOM_MAX := 2.5
## Zoom factor for one mouse wheel notch.
const ZOOM_STEP := 1.15
## Keyboard pan speed in screen pixels per second (same feel at every zoom).
const PAN_SPEED := 700.0

## World rectangle the view centre is kept inside. Empty = no clamping.
var bounds: Rect2 = Rect2():
	set(value):
		bounds = value
		position = clamp_to_bounds(position)

## Height in screen pixels of the strip at the top covered by the HUD (the area bar). The
## board is centred, and the pan limits are measured, in the free area below it.
var top_inset: float = 0.0:
	set(value):
		top_inset = maxf(value, 0.0)
		position = clamp_to_bounds(position)

var _dragging: bool = false


## Clamps a zoom level to [ZOOM_MIN, ZOOM_MAX].
static func clamp_zoom(value: float) -> float:
	return clampf(value, ZOOM_MIN, ZOOM_MAX)


## Camera position after zooming from `old_zoom` to `new_zoom` so the world point
## `anchor` stays under the same screen pixel.
static func zoom_about(camera_pos: Vector2, anchor: Vector2, old_zoom: float, new_zoom: float) -> Vector2:
	return anchor + (camera_pos - anchor) * (old_zoom / new_zoom)


## Keeps a camera position inside `bounds`.
func clamp_to_bounds(pos: Vector2) -> Vector2:
	if not bounds.has_area():
		return pos
	# The point at the centre of the free area is what stays inside the bounds.
	var shift := _free_centre_offset()
	return (pos + shift).clamp(bounds.position, bounds.end) - shift


## World-space distance from the view centre down to the centre of the free area.
func _free_centre_offset() -> Vector2:
	return Vector2(0.0, top_inset / 2.0) / zoom.x


## Zooms by `factor` around the world point `anchor`.
func zoom_by(factor: float, anchor: Vector2) -> void:
	var old_zoom := zoom.x
	var new_zoom := clamp_zoom(old_zoom * factor)
	if is_equal_approx(old_zoom, new_zoom):
		return
	zoom = Vector2(new_zoom, new_zoom)
	position = clamp_to_bounds(zoom_about(position, anchor, old_zoom, new_zoom))


## World point under a viewport (screen) position, from the camera's own position and
## zoom. Unlike get_global_mouse_position() it is right even before the canvas
## transform catches up, so several zoom steps in one frame stay anchored.
func screen_to_world(screen_pos: Vector2) -> Vector2:
	var view_size := get_viewport_rect().size
	return position + (screen_pos - view_size / 2.0) / zoom.x


## Moves the view by a distance in screen pixels.
func pan_screen(screen_delta: Vector2) -> void:
	position = clamp_to_bounds(position + screen_delta / zoom.x)


## Centres the bounds in the free area below the top inset, at zoom 1.
func reset_view() -> void:
	zoom = Vector2.ONE
	position = bounds.get_center() - _free_centre_offset()


func _process(delta: float) -> void:
	var dir := Input.get_vector(ACTION_LEFT, ACTION_RIGHT, ACTION_UP, ACTION_DOWN)
	if dir != Vector2.ZERO:
		pan_screen(dir * PAN_SPEED * delta)


func _unhandled_input(event: InputEvent) -> void:
	if handle_input(event):
		get_viewport().set_input_as_handled()


## Applies one input event (zoom or drag-pan). Returns true when the camera used it.
func handle_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.is_action_pressed(ACTION_ZOOM_IN):
			zoom_by(ZOOM_STEP, screen_to_world(button.position))
			return true
		if button.is_action_pressed(ACTION_ZOOM_OUT):
			zoom_by(1.0 / ZOOM_STEP, screen_to_world(button.position))
			return true
		if button.is_action(ACTION_DRAG):
			# Releasing one drag button keeps dragging while the other is still held.
			_dragging = button.pressed or (button.button_mask & DRAG_BUTTON_MASK) != 0
			return false
	elif event is InputEventMouseMotion and _dragging:
		var motion := event as InputEventMouseMotion
		# The release may never reach us (eaten by GUI, let go outside the window).
		if (motion.button_mask & DRAG_BUTTON_MASK) == 0:
			_dragging = false
			return false
		pan_screen(-motion.relative)
		return true
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_dragging = false


## True while a cam_drag button is held.
func is_dragging() -> bool:
	return _dragging
