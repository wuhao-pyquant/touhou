extends RefCounted

const Keys = preload("res://campaign/controls.gd")
const Director = preload("res://campaign/director.gd")
const Field = preload("res://campaign/projectiles.gd")
const SPAWN := Vector2(360,806)

class Charm:
	var pos: Vector2
	var velocity := Vector2.UP*19.0
	var age := 0
	var direct_target_id := -1
	var skin := "homing_charm"
	var points := 4

class Prize:
	var pos: Vector2
	var kind: String
	var age := 0
	var recall := false

# A stage can bring its normal transition allowance forward, not award it twice.
var power := 0
var rank := 0
var life_parts := 0
var bomb_parts := 0
var early_life := 0
var early_bomb := 0
var reward_text := ""
var reward_ticks := 0
var taken := {}
var overflow_score := 0
var volley_serial := 0
var wave_kills := 0
var reward_priority := 0

var director := Director.new()
var field := Field.new()
var player := SPAWN
var lives := 4
var bombs := 3
var score := 0
var misses := 0
var bombs_used := 0
var ticks := 0
var invincible := 0
var bomb_ticks := 0
var focus := false
var shots: Array[Charm] = []
var drops: Array[Prize] = []
var sounds: Array[String] = []
var kills := 0
var boss_kills := 0
var damage := 0
var last_fire := -10
var last_chime := -10
var time_up := false

func start(stage: Dictionary) -> void:
	field.clear("stage")
	player = SPAWN
	shots.clear()
	drops.clear()
	invincible = 60
	bomb_ticks = 0
	if ticks > 0:
		bombs = mini(5,bombs+2-early_bomb)
		lives = mini(6,lives+1-early_life)
	early_life=0
	early_bomb=0
	wave_kills=0
	volley_serial=0
	reward_ticks=0
	reward_text=""
	# Entry starts a fresh weapon rhythm. Session.played owns total time.
	ticks = 0
	last_fire = -10
	last_chime = -10
	focus = false
	sounds.clear()
	director.start(stage)

func _charm(offset: float, drift: float, points: int, skin: String) -> void:
	var shot := Charm.new()
	shot.pos=player+Vector2(offset,-22)
	shot.velocity=Vector2.UP.rotated(drift)*19.0
	shot.points=points
	shot.skin=skin
	shots.append(shot)

func _shoot() -> void:
	last_fire = ticks
	volley_serial+=1
	var side := 1.0 if volley_serial%4<2 else -1.0
	var span := 15.0 if focus else 31.0
	var fan := 0.12 if focus else 0.43
	match rank:
		0: _charm(10 if ticks%2 else -10,0,4,"homing_charm")
		1:
			_charm(0,0,4,"homing_charm")
			if volley_serial%2: _charm(-span*side, -fan*side,1,"spread_petal")
		2:
			_charm(span*side,fan*side,3,"focus_lance")
			_charm(-span*side,-fan*side,2,"spread_petal")
		_:
			_charm(0,0,3,"focus_lance")
			for wing in [-1,1]:
				_charm(span*wing,fan*wing,2 if volley_serial%2 and wing==side else 1,"orbit_star")
	if ticks-last_chime >= 10:
		last_chime = ticks
		sounds.append("shoot")

func _resolve_shots() -> void:
	for i in range(shots.size()-1,-1,-1):
		var shot := shots[i]
		var closest = null
		var locked = null
		var best := INF
		for target in director.units:
			if target.hp <= 0 or target.pos.y < 5 or target.leaving: continue
			if target.id == shot.direct_target_id:
				locked = target
			var distance := target.pos.distance_squared_to(shot.pos)
			if distance < best:
				best = distance
				closest = target
		if shot.direct_target_id != -1:
			if locked != null:
				closest = locked
			else:
				shot.direct_target_id = -1
		shot.age += 1
		if closest != null:
			var desired := shot.pos.direction_to(closest.pos)
			var direct_range: float = closest.radius + 50.0
			var broadside := desired.dot(shot.velocity.normalized()) < 0.75
			if broadside or shot.direct_target_id == closest.id or shot.pos.distance_squared_to(closest.pos) <= direct_range*direct_range:
				shot.direct_target_id = closest.id
				if not desired.is_zero_approx():
					shot.velocity = desired*20
			else:
				shot.velocity = shot.velocity.lerp(desired*20,0.30 if focus else 0.22).normalized()*20
		shot.pos += shot.velocity
		if closest != null and shot.pos.distance_squared_to(closest.pos) <= (closest.radius+10)**2:
			# Contact with an entry shield consumes the charm without damage.
			# No hovering projectiles can be banked for the first vulnerable tick.
			if director.entering or closest.shield:
				shots.remove_at(i)
				continue
			closest.hp -= shot.points
			damage += shot.points
			closest.flash = 3
			shots.remove_at(i)
		elif shot.age > 90 or not Field.BOUNDS.has_point(shot.pos):
			shots.remove_at(i)

func _notice(label: String, priority: int) -> void:
	if reward_ticks > 25 and priority < reward_priority: return
	reward_ticks = 68
	reward_text = label
	reward_priority = priority

func _award(kind: String) -> void:
	taken[kind] = int(taken.get(kind,0))+1
	score += 175 if player.y < 350 else 90
	sounds.append("item_collect")
	match kind:
		"power_small","power_large":
			if power < 16:
				var last := rank
				var old_power := power
				power = mini(16,power+(2 if kind=="power_large" else 1))
				rank = int(power>=3)+int(power>=8)+int(power>=16)
				if last!=rank: _notice("火力 %d 阶"%rank,3)
				else: _notice("火力 +%d"%(power-old_power),1)
				return
		"life_fragment":
			if early_life<1 and lives<6:
				life_parts+=1
				if life_parts==2:
					life_parts=0
					early_life+=1
					lives+=1
					_notice("残机 +1",3)
				else: _notice("命片 1/2",2)
				return
		"bomb_fragment":
			if early_bomb<2 and bombs<5:
				bomb_parts+=1
				if bomb_parts==2:
					bomb_parts=0
					early_bomb+=1
					bombs+=1
					_notice("灵击 +1",3)
				else: _notice("灵片 1/2",2)
				return
		_: return
	score+=60
	overflow_score+=60
	_notice("满额 +60",0)

func _drop(pos: Vector2, kind: String, recall: bool=false) -> void:
	var prize := Prize.new()
	prize.pos = pos.clamp(Vector2(20,65),Vector2(700,929))
	prize.kind = kind
	prize.recall = recall
	drops.append(prize)

func _loot(pos: Vector2) -> void:
	if director.boss:
		_drop(pos-Vector2(44,0),"power_large" if power<16 else "score_large",true)
		_drop(pos+Vector2(44,0),"life_fragment" if director.spec.kind=="mid" or director.last() else "bomb_fragment",true)
		return
	# First pair teaches power. Later enemies alternate supply types by defeat order.
	var sequence := ["power_small","power_small","bomb_fragment","power_small","life_fragment","bomb_fragment","power_small","score_large","life_fragment","power_small","bomb_fragment","score_large"]
	var kind: String = sequence[wave_kills%sequence.size()]
	wave_kills+=1
	if power==16 and kind=="power_small": kind="score_large"
	_drop(pos,kind)

func _collect() -> void:
	for i in range(drops.size()-1,-1,-1):
		var item := drops[i]
		var distance := item.pos.distance_squared_to(player)
		if distance < 28*28:
			_award(item.kind)
			drops.remove_at(i)
		elif item.pos.y > 990:
			drops.remove_at(i)
		else:
			item.age+=1
			var magnet := player.y < 340 or distance < (165 if focus else 90)**2
			if item.recall:
				var wait := 5 if item.kind in ["power_large","score_large"] else 12
				if item.age>wait: item.pos=item.pos.move_toward(player,32)
			elif magnet: item.pos=item.pos.move_toward(player,15)
			else: item.pos+=Vector2(0,3.5)

func step(bits: int, pressed: int) -> String:
	sounds.clear()
	ticks += 1
	reward_ticks=maxi(0,reward_ticks-1)
	invincible = maxi(0,invincible-1)
	bomb_ticks = maxi(0,bomb_ticks-1)
	focus = bool(bits & Keys.FOCUS)
	player = (player + Keys.axis(bits)*(2.45 if focus else 5.5)).clamp(Vector2(18,38),Vector2(702,938))
	director.move(field,player)
	if pressed & Keys.BOMB and bombs > 0 and bomb_ticks == 0:
		bombs -= 1
		bombs_used += 1
		bomb_ticks = 100
		invincible = maxi(invincible,125)
		sounds.append("bomb_miko_start")
		for unit in director.units:
			if not director.entering and not unit.shield: unit.hp -= 52
	if bomb_ticks > 0: field.clear("bomb")
	if bits & Keys.FIRE and ticks-last_fire >= 5: _shoot()
	_resolve_shots()
	for i in range(director.units.size()-1,-1,-1):
		var unit = director.units[i]
		if unit.hp > 0: continue
		kills += 1
		director.defeated += 1
		score += 2500 if director.boss else 150
		_loot(unit.pos)
		director.retire(unit)
		director.units.remove_at(i)
		if director.boss:
			boss_kills += 1
			field.clear("spell")
			sounds.append("boss_phase_clear")
		else: sounds.append("enemy_defeat")
	_collect()
	var prior_graze := field.grazes
	var hit := field.advance(player,invincible == 0)
	if not hit and invincible == 0:
		for unit in director.units:
			if unit.pos.distance_squared_to(player) < unit.radius**2: hit = true
	if field.grazes > prior_graze:
		score += 10*(field.grazes-prior_graze)
		sounds.append("graze")
	if hit:
		lives -= 1
		misses += 1
		sounds.append("player_hit")
		invincible = 165
		bombs = maxi(2,bombs)
		field.clear("miss")
		player = SPAWN
		if lives <= 0: return "lost"
	if director.boss and not director.units.is_empty() and director.tick >= int(director.spec.duration):
		time_up = true
		return "lost"
	if director.ended():
		if director.last():
			field.clear("stage")
			return "clear"
		director.next()
		if director.boss: sounds.append("spell_announce")
	return "fight"
