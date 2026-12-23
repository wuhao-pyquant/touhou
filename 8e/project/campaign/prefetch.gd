extends RefCounted

# Hold the current and next stage's heavy resources in Godot's path cache.
# A request already in flight is always collected, even on a menu switch.
# Nothing here advances the clock or decides when a stage may begin.
var requested := -1
var pending := ""
var queue: Array[String] = []
var held := {}
var needed := {}

func _plan(catalog: Array, first: int) -> void:
	requested = first
	needed.clear()
	queue.clear()
	for i in range(first,mini(first+2,catalog.size())):
		var spec: Dictionary = catalog[i]
		var prefix := "res://assets/backgrounds/stage_%02d/" % (i+1)
		needed[prefix+"far.png"] = true
		needed[prefix+"mid.png"] = true
		needed["res://audio/bgm/bgm_stage%d_mid.ogg" % (i+1)] = true
		needed[prefix+"spell.png"] = true
		for role in ["mid","boss"]:
			needed["res://assets/characters/bosses/%s_sprite.png" % spec[role]] = true
		needed["res://audio/bgm/bgm_stage%d_boss.ogg" % (i+1)] = true
		if i+1==catalog.size(): needed["res://assets/endings/miko_ending.png"] = true
	for path in held.keys():
		if not needed.has(path): held.erase(path)
	for path in needed:
		if path!=pending and not held.has(path): queue.append(path)

func poll(session) -> void:
	var first: int = session.stage
	if session.state=="title":
		first = session.chosen if session.menu in [1,2] else 0
	if first!=requested: _plan(session.catalog,first)
	if not pending.is_empty():
		if ResourceLoader.load_threaded_get_status(pending)==ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		var resource := ResourceLoader.load_threaded_get(pending)
		if resource==null: push_error("Could not preload "+pending)
		elif needed.has(pending): held[pending]=resource
		pending=""
	if queue.is_empty(): return
	var next: String = queue.pop_front()
	if ResourceLoader.load_threaded_request(next)==OK:
		pending=next
	else:
		push_error("Cannot queue "+next)

func close() -> void:
	if not pending.is_empty():
		ResourceLoader.load_threaded_get(pending)
		pending=""
	held.clear()
	queue.clear()
