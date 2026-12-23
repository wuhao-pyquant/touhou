extends Node
# Opt-in, local counters only. No image readback, audio samples, input values
# or filesystem writes on the measured frame path.
const LIMIT := 60000
const WIDTH := 10
var records := PackedInt64Array()
var count := 0
var started := 0
var state := ""
var summary := {}
var events := []
var music_bus := -1
var effect_bus := -1
var track := ""
var cue_names := {}
var engine_audio := ""
var phase := -1
var level := -1

func _meter_bus(label: String) -> int:
	var index := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(index,label)
	AudioServer.set_bus_send(index,"Master")
	return index

func _ready() -> void:
	records.resize(LIMIT*WIDTH)
	engine_audio = AudioServer.get_driver_name()
	music_bus = _meter_bus("FestivalMusic")
	effect_bus = _meter_bus("FestivalEffects")
	var audio = get_parent().audio
	audio.music.bus = AudioServer.get_bus_name(music_bus)
	for voice in audio.channels: voice.bus = AudioServer.get_bus_name(effect_bus)
	RenderingServer.frame_post_draw.connect(_post_draw)
	print("Campaign timing armed")

func _process(_delta: float) -> void:
	started = Time.get_ticks_usec()

func _peak(index: int) -> float:
	return maxf(AudioServer.get_bus_peak_volume_left_db(index,0),AudioServer.get_bus_peak_volume_right_db(index,0))

func _post_draw() -> void:
	var now := Time.get_ticks_usec()
	if count>=LIMIT or started==0: return
	var game = get_parent()
	var s = game.session
	var audio = game.audio
	var b = s.battle
	var i := count*WIDTH
	records[i] = started
	records[i+1] = now
	records[i+2] = s.stage+1
	records[i+3] = b.director.index+1
	records[i+4] = s.played
	records[i+5] = b.field.active.size()
	records[i+6] = game.clock.dropped_ticks
	records[i+7] = b.score
	records[i+8] = b.misses
	records[i+9] = b.bombs_used
	if state!=s.state or phase!=b.director.index or level!=s.stage or track!=audio.track:
		state = s.state
		level = s.stage
		phase = b.director.index
		track = audio.track
		var event := {"frame":count,"us":now,"stage":level+1,"segment":phase+1,"state":state,"played":s.played,"watch":s.watching,"track":track.get_file()}
		if state=="fight": event["name"] = b.director.spec.name
		if state=="ending" or state=="results":
			event["digest"] = s.summary()
			event["completed"] = s.completed.duplicate()
			event["score"] = b.score
		events.append(event)
	if count%6==0:
		var pos: float = audio.music.get_playback_position() if audio.music.playing else -1.0
		var bg := _peak(music_bus)
		var fx := _peak(effect_bus)
		var key := track.get_file()
		if not summary.has(key):
			summary[key] = {"samples":0,"playing":0,"max_position":0.0,"music_db":-200.0,"fx_db":-200.0,"audible":0}
		var row: Dictionary = summary[key]
		row.samples+=1
		if audio.music.playing: row.playing+=1
		if bg > -65.0 and pos>0.20: row.audible+=1
		row.max_position=maxf(row.max_position,pos)
		row.music_db=maxf(row.music_db,bg)
		row.fx_db=maxf(row.fx_db,fx)
		for player in audio.channels:
			if player.playing and player.stream!=null and player.get_playback_position()>0:
				var name: String = player.stream.resource_path.get_file()
				cue_names[name]=cue_names.get(name,0)+1
	count+=1

func _exit_tree() -> void:
	RenderingServer.frame_post_draw.disconnect(_post_draw)
	var dir := "user://campaign-metrics-%d" % OS.get_process_id()
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))!=OK:
		push_error("Cannot create timing folder")
		return
	var report := FileAccess.open(dir+"/session.json",FileAccess.WRITE)
	var table := FileAccess.open(dir+"/frames.csv",FileAccess.WRITE)
	if report==null or table==null:
		push_error("Cannot write frame metrics")
		return
	report.store_string(JSON.stringify({"driver":engine_audio,"frames":count,"limit":count>=LIMIT,"tracks":summary,"playing_effect_observations":cue_names,"events":events}))
	report.close()
	table.store_line("process_us,post_us,stage,segment,played,active,dropped,score,miss,bombs")
	for frame in count:
		var i := frame*WIDTH
		table.store_line("%d,%d,%d,%d,%d,%d,%d,%d,%d,%d" % [records[i],records[i+1],records[i+2],records[i+3],records[i+4],records[i+5],records[i+6],records[i+7],records[i+8],records[i+9]])
	table.close()
	print("Campaign timing frames=",count," events=",events.size())
