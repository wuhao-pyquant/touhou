extends RefCounted

const LEFT = 1
const RIGHT = 2
const UP = 4
const DOWN = 8
const FIRE = 16
const FOCUS = 32
const BOMB = 64
const OK = 128
const BACK = 256
const RETRY = 512
const MENU = 1024
const ACTIONS = ["move_left","move_right","move_up","move_down","shoot","focus","bomb","ui_accept","pause","restart","return_title"]

static func read() -> int:
	var bits := 0
	for i in ACTIONS.size():
		if Input.is_action_pressed(ACTIONS[i]) or Input.is_action_just_pressed(ACTIONS[i]):
			bits |= 1 << i
	if Input.is_action_pressed("ui_left"): bits |= LEFT
	if Input.is_action_pressed("ui_right"): bits |= RIGHT
	if Input.is_action_pressed("ui_up"): bits |= UP
	if Input.is_action_pressed("ui_down"): bits |= DOWN
	return bits

static func axis(bits: int) -> Vector2:
	return Vector2(int(bool(bits & RIGHT))-int(bool(bits & LEFT)),int(bool(bits & DOWN))-int(bool(bits & UP))).normalized()
