extends RefCounted

const Keys = preload("res://campaign/controls.gd")
const Combat = preload("res://campaign/combat.gd")
const ROUTE := "miko/ofuda_trace/hard"
const RULES := "campaign-8e"
const MENU = ["开始异变调查", "关卡练习", "符卡练习", "上次回放", "退出游戏"]
var catalog: Array
var signature: String
var original: Array
var legacy := false
var state := "title"
var menu := 0
var pause_choice := 0
var chosen := 0
var spell := 0
var stage := 0
var route := "story"
var origin := 0
var battle := Combat.new()
var last_bits := 0
var timer := 0
var played := 0
var frames := PackedInt32Array()
var watching := false
var cursor := 0
var last_run: Dictionary = {}
var notice := ""
var save_pending := false
var completed: Array[int] = []
var menu_sound := ""
var reason := ""

func _init() -> void:
	var raw := FileAccess.get_file_as_string("res://campaign/stages.json")
	var data = JSON.parse_string(raw)
	assert(data is Dictionary and data.stages.size() == 6)
	original = data.stages
	var revision := FileAccess.get_file_as_string("res://campaign/encounters.json")
	var scripts: Dictionary = JSON.parse_string(revision)
	catalog = original.duplicate(true)
	for level in catalog:
		var script: Dictionary = scripts[level.boss]
		level.talk = {"mid":script.mid,"boss":script.boss}
		for i in level.encounters.size():
			if level.encounters[i].kind!="mid": continue
			if script.has("interlude"):
				level.encounters[i].merge(script.interlude,true)
			if script.has("lead_in"):
				level.encounters[i-1].merge(script.lead_in,true)
	var score := FileAccess.get_file_as_string("res://campaign/brocade.json")
	var suite:Dictionary=JSON.parse_string(score)
	for n in suite.road.size():
		preload("res://campaign/loom.gd").install(catalog[n],suite.road[n],suite.boss[n])
		if n>=2:catalog[n].encounters[-1].finale=suite.finale_cues[n-2]
	var pages := FileAccess.get_file_as_string("res://campaign/parade.json")
	var lib:Array=JSON.parse_string(pages)
	for n in lib.size(): preload("res://campaign/parade.gd").install(catalog[n],lib[n])
	signature = (RULES + ROUTE + raw + revision + score + pages).sha256_text()

func spells() -> Array:
	var opts := []
	for i in catalog[chosen].encounters.size():
		if catalog[chosen].encounters[i].kind == "boss": opts.append(i)
	return opts

func _start(mode: String, first: int, replay := false) -> void:
	battle = Combat.new()
	watching = replay
	legacy = false
	origin = first
	route = mode
	played = 0
	cursor = 0
	stage = first
	completed.clear()
	frames.clear()
	save_pending = false
	notice = ""
	reason = ""
	_begin_stage()
	menu_sound = "menu_confirm"

func _begin_stage() -> void:
	state = "fight"
	timer = 0
	var level: Dictionary = original[stage] if legacy else catalog[stage]
	if route == "spell":
		level = level.duplicate(true)
		level.encounters = [level.encounters[spells()[spell]]]
	battle.start(level)

func _back() -> void:
	state = "title"
	watching = false
	notice = ""
	timer = 0
	menu_sound = "menu_back"

func _watch() -> void:
	if last_run.get("signature","") != signature or last_run.get("identity","") != ROUTE:
		notice = "没有兼容的回放"
		return
	var start := int(last_run.get("start",-1))
	var mode := String(last_run.get("mode",""))
	var tape = last_run.get("frames",null)
	if mode not in ["story","practice","spell"] or start < 0 or start >= catalog.size() or (mode == "story" and start != 0) or not tape is Array or tape.is_empty() or tape.size() > 300000:
		notice = "回放信息不完整"
		return
	chosen = start
	spell = int(last_run.get("spell",0))
	if spell < 0 or spell >= spells().size():
		notice = "符卡信息不匹配"
		return
	for mask in tape:
		if not (mask is int or mask is float) or int(mask) != mask or mask < 0 or mask > 127:
			notice = "回放输入损坏"
			return
	_start(mode,start,true)

func summary() -> String:
	return str([stage,played,battle.score,battle.lives,battle.bombs,battle.misses,battle.field.grazes,battle.kills,battle.power,battle.rank,battle.life_parts,battle.bomb_parts,battle.early_life,battle.early_bomb,battle.bombs_used,battle.overflow_score,completed,reason]).sha256_text()

func _finish(result: String) -> void:
	reason = result
	state = "lost" if result == "lost" else ("ending" if route == "story" else "results")
	timer = 0
	if watching:
		if cursor != last_run.frames.size() or summary() != last_run.digest:
			state = "diverged"
			notice = "回放偏差 · 第 %d 帧" % cursor
		return
	last_run = {"signature":signature,"identity":ROUTE,"start":origin,"mode":route,"spell":spell,"frames":Array(frames),"digest":summary(),"score":battle.score,"result":result}
	save_pending = true

func _menu_input(edge: int) -> void:
	if edge & (Keys.DOWN | Keys.UP):
		menu = posmod(menu+(1 if edge & Keys.DOWN else -1),MENU.size())
		notice = ""
		menu_sound = "menu_move"
	if menu in [1,2] and edge & (Keys.LEFT | Keys.RIGHT):
		var delta := 1 if edge & Keys.RIGHT else -1
		if menu == 2 and last_bits & Keys.FOCUS:
			spell = posmod(spell+delta,spells().size())
		else:
			chosen = posmod(chosen+delta,catalog.size())
			spell = 0
		menu_sound = "menu_move"
	if edge & (Keys.OK | Keys.FIRE):
		match menu:
			0:
				spell = 0
				_start("story",0)
			1: _start("practice",chosen)
			2: _start("spell",chosen)
			3: _watch()
			4: state = "exit"

func step(bits: int) -> void:
	var edge := bits & ~last_bits
	last_bits = bits
	menu_sound = ""
	timer += 1
	if state == "title":
		_menu_input(edge)
		return
	if edge & Keys.MENU or (watching and edge & Keys.BACK):
		_back()
		return
	if state in ["lost","results","diverged","ending"]:
		if state == "ending" and (timer >= 480 or edge & (Keys.FIRE | Keys.OK)):
			state = "results"
		elif not watching and edge & Keys.RETRY:
			_start(route,origin)
		elif edge & (Keys.OK | Keys.FIRE | Keys.BACK):
			_back()
		return
	if state == "pause":
		if edge & Keys.BACK:
			state = "fight"
		elif edge & Keys.RETRY:
			_start(route,origin)
		elif edge & (Keys.UP|Keys.DOWN):
			pause_choice = posmod(pause_choice+(1 if edge&Keys.DOWN else -1),3)
			menu_sound = "menu_move"
		elif edge & (Keys.OK|Keys.FIRE):
			match pause_choice:
				0: state = "fight"
				1: _start(route,origin)
				2: _back()
		return
	if not watching and state == "fight" and edge & Keys.BACK:
		pause_choice = 0
		timer = 0
		state = "pause"
		menu_sound = "pause"
		return
	if state == "clear":
		if timer >= 126:
			if route != "story" or stage+1 == catalog.size():
				_finish("clear")
			else:
				stage += 1
				_begin_stage()
		return
	if state != "fight": return
	var controls := bits & 127
	if watching:
		if cursor >= last_run.frames.size():
			state = "diverged"
			notice = "回放提前结束 · 第 %d 帧" % cursor
			return
		controls = int(last_run.frames[cursor])
		cursor += 1
	var pressed := controls & ~(0 if frames.is_empty() else frames[-1])
	frames.append(controls)
	played += 1
	var result := battle.step(controls,pressed)
	if result == "clear":
		completed.append(stage+1)
		state = "clear"
		timer = 0
	elif result == "lost":
		_finish("lost")


