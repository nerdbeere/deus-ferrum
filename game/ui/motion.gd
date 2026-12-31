class_name Motion
## How the interface moves. All screens use these functions, so that everything moves alike.
##
## They move `offset_transform_*` of a control and never its position or size. So they also work
## inside of containers, and the layout does not change. The mouse still finds the control at
## its real place.
##
## Things that arrive are fast at first and then settle. Things that leave are faster.

## Seconds.
const QUICK := 0.09
const SHORT := 0.18
const LONG := 0.38
## Between two things of a list that arrive one after another.
const STEP := 0.035
## A long list still arrives in this time.
const LONGEST_WAIT := 0.3

const FROM_LEFT := Vector2(-28, 0)
const FROM_RIGHT := Vector2(28, 0)
const FROM_BELOW := Vector2(0, 18)
const FROM_ABOVE := Vector2(0, -18)


## A control fades in and glides to its place.
static func enter(control: Control, from := FROM_BELOW, delay := 0.0, seconds := LONG) -> Tween:
	control.show()
	control.modulate.a = 0.0
	control.offset_transform_enabled = true
	control.offset_transform_visual_only = true
	control.offset_transform_position = from
	var tween := _start(control, "enter")
	tween.tween_property(control, "modulate:a", 1.0, seconds * 0.6).set_delay(delay)
	tween.tween_property(control, "offset_transform_position", Vector2.ZERO, seconds).set_delay(delay).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	return tween


## The things of a list or a page arrive one after another.
static func enter_all(controls: Array, from := FROM_BELOW, delay := 0.0, step := STEP) -> void:
	var visible := controls.filter(func(control: Node) -> bool: return control is Control and control.visible)
	step = minf(step, LONGEST_WAIT / maxi(visible.size(), 1))
	for i in visible.size():
		enter(visible[i], from, delay + i * step)


## A control fades out and is hidden afterwards. Await `finished` to do something after that.
static func leave(control: Control, to := Vector2.ZERO, seconds := SHORT) -> Tween:
	control.offset_transform_enabled = true
	control.offset_transform_visual_only = true
	var tween := _start(control, "enter")
	tween.tween_property(control, "modulate:a", 0.0, seconds)
	tween.tween_property(control, "offset_transform_position", to, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(control.hide)
	return tween


## Ends all movements at once, with the control visible at its place.
static func settle(control: Control) -> void:
	_stop(control, "enter")
	_stop(control, "scale")
	control.offset_transform_scale = Vector2.ONE
	control.modulate.a = 1.0
	control.offset_transform_position = Vector2.ZERO


## A short blow for something that has just changed: a number, a level, an ability that is ready.
static func pulse(control: Control, strength := 0.14) -> Tween:
	_center(control)
	control.offset_transform_scale = Vector2.ONE * (1.0 + strength)
	var tween := _start(control, "scale")
	tween.tween_property(control, "offset_transform_scale", Vector2.ONE, LONG).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return tween


## Something heavy lands: large at first, then it strikes its place.
static func strike(control: Control, from := 1.6, delay := 0.0) -> Tween:
	_center(control)
	control.show()
	control.modulate.a = 0.0
	control.offset_transform_position = Vector2.ZERO
	control.offset_transform_scale = Vector2.ONE * from
	# A press or a pulse replaces the scale, but not the fade.
	_start(control, "enter").tween_property(control, "modulate:a", 1.0, SHORT).set_delay(delay)
	var tween := _start(control, "scale")
	tween.tween_property(control, "offset_transform_scale", Vector2.ONE, LONG).set_delay(delay).set_trans(Tween.TRANS_QUINT).set_ease(Tween.EASE_IN_OUT)
	return tween


## "No": shakes from side to side.
static func refuse(control: Control) -> Tween:
	settle(control)
	control.offset_transform_enabled = true
	control.offset_transform_visual_only = true
	var tween := _start(control, "enter", false)
	for way: float in [6.0, -5.0, 3.0, 0.0]:
		tween.tween_property(control, "offset_transform_position:x", way, 0.045)
	return tween


## A button sinks a little while it is pressed, and glows up when the mouse comes.
## `Style.button` does this for all buttons.
static func press(button: BaseButton) -> void:
	button.button_down.connect(func() -> void: _scale(button, 0.965, QUICK))
	button.button_up.connect(func() -> void: _scale(button, 1.0, SHORT))
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			button.self_modulate = Color(1.35, 1.3, 1.22)
			_start(button, "glow").tween_property(button, "self_modulate", Color.WHITE, LONG)
	)
	# If its page closes while it is held, `button_up` never comes.
	button.hidden.connect(func() -> void:
		_stop(button, "scale")
		button.offset_transform_scale = Vector2.ONE
	)


static func _scale(control: Control, to: float, seconds: float) -> void:
	_center(control)
	_start(control, "scale").tween_property(control, "offset_transform_scale", Vector2.ONE * to, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


static func _center(control: Control) -> void:
	control.offset_transform_enabled = true
	control.offset_transform_visual_only = true
	control.offset_transform_pivot_ratio = Vector2(0.5, 0.5)


## A new movement replaces the one of the same kind that still goes on.
static func _start(control: Control, kind: StringName, is_parallel := true) -> Tween:
	_stop(control, kind)
	var tween := control.create_tween().set_parallel(is_parallel)
	control.set_meta(kind, tween)
	return tween


static func _stop(control: Control, kind: StringName) -> void:
	if control.has_meta(kind):
		var tween: Tween = control.get_meta(kind)
		tween.kill()
