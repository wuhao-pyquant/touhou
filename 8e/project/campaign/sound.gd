extends Node

var music := AudioStreamPlayer.new()
var outgoing := AudioStreamPlayer.new()
const BLEND := 36
var blend_left := 0
var channels: Array[AudioStreamPlayer] = []
var pointer := 0
var track := ""
var cache := {}

func _ready() -> void:
	for deck in [music,outgoing]:
		add_child(deck)
		deck.volume_db = -12
		deck.finished.connect(_loop.bind(deck))
	for i in 10:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		channels.append(voice)

func _loop(deck: AudioStreamPlayer) -> void:
	if deck == music and not track.is_empty(): deck.play()

func cue(name: String) -> void:
	if name == "": return
	if not cache.has(name): cache[name] = load("res://audio/sfx/sfx_%s.wav" % name)
	var voice := channels[pointer]
	pointer = (pointer+1)%channels.size()
	voice.stream = cache[name]
	voice.volume_db = -26 if name == "shoot" else -12
	voice.play()

func sync(session) -> void:
	cue(session.menu_sound)
	var desired := ""
	if session.state in ["fight","pause","clear"]:
		var section := "boss" if session.battle.director.spec.kind == "boss" else "mid"
		desired = "res://audio/bgm/bgm_stage%d_%s.ogg" % [session.stage+1,section]
	if desired != track:
		outgoing.stop()
		var old := music
		music = outgoing
		outgoing = old
		track = desired
		blend_left = BLEND
		if not track.is_empty():
			music.stream = load(track)
			music.volume_db = -64
			music.play()
	for deck in [music,outgoing]: deck.stream_paused = session.state == "pause"
	if blend_left>0 and session.state!="pause":
		blend_left-=1
		var mix_in := 1.0-float(blend_left)/BLEND
		music.volume_db = -12+linear_to_db(maxf(0.001,mix_in))
		outgoing.volume_db = -12+linear_to_db(maxf(0.001,1.0-mix_in))
		if blend_left==0:
			outgoing.stop()
			outgoing.stream = null
	if session.state == "fight":
		for effect in session.battle.sounds: cue(effect)

func shutdown() -> void:
	for child in get_children():
		child.stop()
		child.stream = null
	cache.clear()
