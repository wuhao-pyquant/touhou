extends RefCounted

# Each enemy shot has exactly one owner. Retired shots never enter a later query.
const BOUNDS = Rect2(-34,-48,788,1056)
const CAPACITY = 4096
const CORE = 3.0
const GRAZE = 22.0

class Shot:
	var pos: Vector2
	var velocity: Vector2
	var origin_id: int
	var type: String
	var age := 0
	var grazed := false
	var turned := false
	var side: int
	var radius: float
	var layer: int

var active: Array[Shot] = []
var peak := 0
var spawned := 0
var overflow := false
var retirements := {}
var grazes := 0
var hits := 0

func emit(from: Vector2, velocity: Vector2, type: String, source: int, side: int, layer: int) -> void:
	if active.size() >= CAPACITY:
		overflow = true
		return
	var b := Shot.new()
	b.pos = from
	b.velocity = velocity
	b.type = type
	b.origin_id = source
	b.side = side
	b.layer = layer
	b.radius = [5.0,4.0,3.5][layer]
	active.append(b)
	spawned += 1
	peak = maxi(peak,active.size())

func clear(reason: String) -> void:
	retirements[reason] = retirements.get(reason,0) + active.size()
	active.clear()

func _advance(b: Shot) -> void:
	b.age += 1
	match b.type:
		"shuttle","bow","chime","shear","unfold","arch","bellflower","wing":
			preload("res://campaign/motif.gd").evolve(b)
		"curl":
			# Predictable deceleration and a continuous bend, no snap.
			if b.age<=76:
				var ratio:=1.0-0.84*pow(sin(PI*b.age/76.0),2)
				var prior:=1.0-0.84*pow(sin(PI*(b.age-1)/76.0),2)
				b.velocity=b.velocity.rotated(b.side*0.42/76.0)*(ratio/prior)
		"reed":
			# Spring into the curve, ease off again before the crossing.
			if b.age <= 84:
				var delta := sin(PI*b.age/84.0) - sin(PI*(b.age-1)/84.0)
				b.velocity = b.velocity.rotated(b.side*0.012) * (1.0+0.18*delta)
		"bounce":
			if not b.turned and ((b.pos.x <= 12 and b.velocity.x < 0) or (b.pos.x >= 708 and b.velocity.x > 0)):
				b.velocity.x = -b.velocity.x
				b.turned = true
		"return":
			if b.age < 86:
				b.velocity = b.velocity.rotated(b.side * 0.014)
		"mist":
			if b.age == 48:
				b.velocity = b.velocity.rotated(b.side * 0.42) * 2.25
		"lotus":
			# The fall direction is signalled by the petal as it comes to rest.
			if b.age>=36 and b.age<=52:
				b.velocity=b.velocity.normalized()*2.0*(1.0-smoothstep(36,52,b.age))
			elif b.age>52 and b.age<=72:
				b.velocity=Vector2.DOWN.rotated(b.side*0.28)*1.6*smoothstep(52,72,b.age)
		"gust":
			# 24 ticks of unbent travel then a gradual crosswind up to 84 px/s.
			if b.age>24 and b.age<=84:
				b.velocity.x+=b.side*1.4*(smoothstep(24,84,b.age)-smoothstep(24,84,b.age-1))
		"wind":
			if b.age <= 100: b.velocity.x += 0.018 * b.side
		"mirror":
			if b.age == 82: b.velocity.x *= -1
		"drum":
			if b.age == 42: b.velocity *= 1.55
	b.pos += b.velocity

func advance(player: Vector2, vulnerable: bool) -> bool:
	var write := 0
	var hit := false
	var forks: Array[Shot] = []
	for b in active:
		if b.type == "bud" and b.age == 52 and b.pos.distance_squared_to(player) > 160*160:
			forks.append(b)
		_advance(b)
		var reason := ""
		if not BOUNDS.has_point(b.pos):
			reason = "exit"
		elif vulnerable and not hit:
			var distance := b.pos.distance_squared_to(player)
			if distance < (b.radius + CORE) ** 2:
				hit = true
				hits += 1
				reason = "hit"
			elif not b.grazed and distance < (b.radius + GRAZE) ** 2:
				b.grazed = true
				grazes += 1
		if reason.is_empty():
			active[write] = b
			write += 1
		else:
			retirements[reason] = retirements.get(reason,0) + 1
	active.resize(write)
	# A child never enters the collision pass on its birth tick. No fork near
	# the player, nor from a retired emitter. Preserve both original hit radii.
	for b in forks:
		if not BOUNDS.has_point(b.pos): continue
		var v := b.velocity
		b.velocity = v.rotated(-0.34)
		b.type = "petal"
		emit(b.pos,v.rotated(0.34),"petal",b.origin_id,1,b.layer)
	return hit
