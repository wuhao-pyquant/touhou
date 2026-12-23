extends RefCounted

const Patterns = preload("res://campaign/patterns.gd")
const Finale = preload("res://campaign/finale.gd")
const Loom = preload("res://campaign/loom.gd")
const Parade=preload("res://campaign/parade.gd")
const ENTRY := 54
const WARN := 24
const LEAVE := 45

class Enemy:
	var id: int
	var pos: Vector2
	var anchor: Vector2
	var hp: int
	var warning := 0
	var flash := 0
	var texture: String
	var radius: float
	var leaving := false
	var shield := false
	var pose := ""

# A broken spell leaves the actor on stage, outside the damage/contact list.
var resident: Enemy
var bridge_from := Vector2.ZERO
var joining := false
var units: Array[Enemy] = []
var stage: Dictionary
var spec: Dictionary
var index := -1
var tick := 0
var volley := 0
var next_fire := ENTRY
var answer_at := -1
var attack: Dictionary
var boss := false
var entering := true
var defeated := 0
var escaped := 0
var fired := 0
var phases := 0
var first_clear := -1

func start(data: Dictionary) -> void:
	resident = null
	stage = data
	index = -1
	next()

func next() -> void:
	index += 1
	tick = 0
	volley = 0
	first_clear = -1
	entering = true
	spec = stage.encounters[index]
	next_fire = ENTRY
	answer_at = -1
	attack = spec.steps[0] if spec.has("steps") else spec
	boss = spec.kind != "wave"
	if boss: phases += 1
	joining = resident != null
	units.clear()
	if spec.has("music"):
		spec.cue=Parade.TIP[spec.music.fire[0].k]
		if not boss: return
	for i in spec.x.size():
		var unit := resident if joining else Enemy.new()
		if joining: bridge_from = unit.pos
		resident = null
		unit.id = int(stage.id) * 10000 + index * 100 + i
		unit.anchor = Vector2(spec.x[i], spec.y + (i%2)*32)
		unit.pos = bridge_from if joining else Vector2(unit.anchor.x, -65)
		unit.pose = spec.get("motion","")
		unit.hp = int(spec.hp)
		unit.radius = 32.0 if boss else 20.0
		if boss:
			unit.texture = "characters/bosses/%s_sprite" % stage[spec.kind]
		else:
			unit.texture = "enemies/enemy_" + spec.enemy
		units.append(unit)

func move(field, player: Vector2) -> void:
	tick += 1
	if spec.has("music"):
		Parade.step(self,field,player)
		return
	entering = tick < ENTRY
	var remaining := next_fire-tick
	var choreography: String = spec.get("motion","")
	if attack.has("finale"):
		attack.cue=attack.finale
	elif attack.has("weave"): attack.cue=Loom.hint(attack.weave,volley)
	var leave := not boss and tick > int(spec.duration)-LEAVE
	for unit in units:
		unit.flash = maxi(0,unit.flash-1)
		unit.leaving = leave
		var phase := (tick-ENTRY)*0.016 + (unit.id%2)*PI
		var x := clampf(unit.anchor.x + sin(phase)*float(spec.travel),48,672)
		var y := unit.anchor.y + 22.0*sin(phase*1.36)
		var entry := clampf(float(tick)/ENTRY,0.0,1.0)
		match choreography:
			"scales":
				# Alternating pans descend towards the centre, then lift back out.
				var side := signf(unit.anchor.x-360.0)
				y += 56.0*cos(phase*1.6)
				x = unit.anchor.x-side*62.0*(0.5+0.5*cos(phase*1.6))
			"curtain":
				var flank := signf(unit.anchor.x-360.0)
				var beat := (tick-ENTRY)*TAU/float(spec.interval*2)
				x = unit.anchor.x+flank*83.0*cos(beat)
				y = unit.anchor.y+45.0*sin(beat)
			"sail":
				var flank := signf(unit.anchor.x-360.0)
				x = clampf(unit.anchor.x+flank*84.0*sin(phase),44,676)
				y = unit.anchor.y+70.0*sin(phase+0.8)
			"herald":
				# Opposing side entrances; close in while silent, lean back at the beat.
				var flank := -1.0 if unit.anchor.x<360 else 1.0
				var sweep := sin(phase*1.4)*52.0
				var recoil := maxf(0.0,1.0-float(int(spec.interval)-remaining)/16.0) if volley>0 else 0.0
				x = lerpf(360+flank*382,unit.anchor.x+flank*(sweep+recoil*25.0),smoothstep(0,ENTRY-WARN,tick))
				y = unit.anchor.y-28.0*cos(phase*1.4)-15.0*recoil
			"relay":
				# The centre climbs as the outside pair descends, then trades places.
				var wing := 1.0 if absf(unit.anchor.x-360)>90 else -1.0
				var arc := phase-float(unit.id%2)*PI
				y = unit.anchor.y+wing*68.0*cos(arc*1.5)
				x = unit.anchor.x+wing*42.0*sin(arc*1.5)
			"porter":
				# Walk in pairs, then hold still for the aimed warning.
				if remaining <= WARN:
					x = clampf(unit.anchor.x + sin(phase+(remaining-WARN)*0.016)*float(spec.travel),48,672)
				elif volley > 0:
					var since := int(spec.interval) - remaining
					x = lerpf(clampf(unit.anchor.x+sin(phase-(since+WARN)*0.016)*float(spec.travel),48,672),x,smoothstep(0,32,since))
			"diver":
				y += 70.0*sin(phase*1.35)*sin(phase*1.35)
			"sentinel":
				y -= 32.0*sin(phase*1.6)
				x = unit.anchor.x + float(spec.travel)*sin(phase)*0.42
			"skater":
				x = clampf(x + 26.0*sin(phase*2.0),48,672)
				y += 34.0*sin(phase*2.0)
		if attack.has("weave"):
			x=clampf(x,46.0,674.0)
			y=maxf(78.0,y)
		if joining:
			unit.pos = bridge_from.lerp(Vector2(x,y),smoothstep(0.0,1.0,entry))
		else:
			unit.pos = Vector2(x, lerpf(-64.0,y,1.0-pow(1.0-entry,3.0)))
		unit.warning = 0
		if leave:
			var retreat := float(tick-int(spec.duration)+LEAVE)
			if choreography in ["herald","relay","sail","curtain"]:
				unit.pos.x+=(-1 if unit.anchor.x<360 else 1)*retreat*7.0
				unit.pos.y-=retreat*7.5
			else: unit.pos.y-=retreat*9.0
		elif tick >= ENTRY-WARN:
			if remaining>0 and remaining<=WARN:
				unit.warning = remaining
			if attack.has("finale") and tick==answer_at:
				Finale.cast(field,unit,player,attack.weave,volley-1,1)
				fired+=1
				answer_at=-1
			if remaining == 0:
				if attack.has("finale"):
					Finale.cast(field,unit,player,attack.weave,volley,0)
					answer_at=tick+int(attack.weave[8])
				elif attack.has("weave"):
					Loom.cast(field,unit,player,attack.weave,volley,units.find(unit),units.size(),int(stage.id))
				else: Patterns.fire(field,unit,player,attack,volley)
				fired += 1
	if remaining == 0:
		next_fire += int(attack.get("after",spec.interval))
		if attack.has("finale"):next_fire+=int(attack.weave[9])*(1 if volley%2==0 else -1)
		volley += 1
		if spec.has("steps"): attack = spec.steps[volley%spec.steps.size()]
	if not boss and tick >= int(spec.duration):
		escaped += units.size()
		units.clear()

func retire(unit: Enemy) -> void:
	if spec.kind == "boss" and not last() and stage.encounters[index+1].kind == "boss":
		unit.flash = 0
		unit.warning = 0
		resident = unit

func ended() -> bool:
	if not units.is_empty(): return false
	if not boss and spec.has("music"):
		for role in spec.music.actors:
			if role.delay>=tick: return false
	if first_clear == -1: first_clear = tick
	return tick - first_clear >= (50 if boss else 32)

func last() -> bool:
	return index+1 == stage.encounters.size()

func new_enemy() -> Enemy:
	return Enemy.new()

