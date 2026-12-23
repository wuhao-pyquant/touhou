extends Node2D

const Session = preload("res://campaign/session.gd")
const Controls = preload("res://campaign/controls.gd")
const Clock = preload("res://scripts/runtime/fixed_tick_clock.gd")
const Store = preload("res://campaign/storage.gd")
const View = preload("res://campaign/view.gd")
const Sound = preload("res://campaign/sound.gd")
var session := Session.new()
var clock := Clock.new()
var view := View.new()
var audio := Sound.new()
var latched := 0
var resources := preload("res://campaign/prefetch.gd").new()

func _ready() -> void:
	var profile := Store.read_profile()
	view.best = int(profile.best)
	session.last_run = profile.run
	view.game = session
	add_child(view)
	add_child(audio)
	Engine.max_fps = 60
	if "--campaign-profile" in OS.get_cmdline_args():
		add_child(preload("res://campaign/performance.gd").new())
	if "--release-smoke" in OS.get_cmdline_args():
		_smoke.call_deferred()

func _smoke() -> void:
	await get_tree().process_frame
	if session.state != "title" or get_tree().current_scene != self:
		get_tree().quit(1)
		return
	print("PASS: campaign title ready, stages=",session.catalog.size(),", user_dir=",OS.get_user_data_dir().replace("\\","/"))

func _process(delta: float) -> void:
	var input := Controls.read()
	latched |= input
	clock.push_frame_delta(delta)
	while clock.consume_tick():
		advance(latched | input)
		latched = 0
	view.queue_redraw()
	resources.poll(session)

func advance(bits: int) -> void:
	session.step(bits)
	audio.sync(session)
	if session.save_pending:
		session.save_pending = false
		if session.route == "story": view.best = maxi(view.best,session.battle.score)
		if not Store.store(session.last_run,view.best):
			session.notice = "保存失败"
			push_warning(session.notice)
	if session.state == "exit": get_tree().quit()

func _exit_tree() -> void:
	audio.shutdown()
	resources.close()
