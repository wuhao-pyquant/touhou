extends RefCounted

# Angles are measured from the downward axis. Only visible emitters call fire.
# Speeds draw a contour in velocity space. Every point still comes from
# the announced actor and inherits the ordinary motion, graze and hit rules.
static func _flowers(field, source, speed: float, volley: int, lobes: int, turn: float) -> void:
	var axis := (0.5+turn*sin(float(volley)*1.17))*TAU/lobes
	for lobe in lobes:
		var ray := Vector2.DOWN.rotated(axis+TAU*lobe/lobes)
		var normal := ray.orthogonal()
		for k in 12:
			var a := k*TAU/12
			var length := 0.83+0.31*cos(a)
			var width := (0.215 if lobes==5 else 0.18)*sin(a)
			var velocity := (ray*length+normal*width)*speed
			var layer := 0 if k==6 else (2 if k in [0,1,11] else 1)
			field.emit(source.pos,velocity,"bloom" if layer!=2 else "tip",source.id,1,layer)

# Twin ribbons are offset in depth. Gaps line up on the same side in both rows.
static func _pleats(field, source, speed: float, volley: int, folds: int) -> void:
	var turn := 1 if volley%2==0 else -1
	for i in range(-folds,folds+1):
		var lane := float(i)/folds
		if absf(lane-0.22*turn)<0.16: continue
		var a := lane*1.14
		var length := 0.91+0.17*cos(lane*TAU*1.5)
		field.emit(source.pos,Vector2.DOWN.rotated(a)*speed*length,"pleat",source.id,turn,1)
		field.emit(source.pos,Vector2.DOWN.rotated(a+0.028*turn)*speed*(length-0.18),"lining",source.id,turn,0)

# Aim for two groups of landing points after an ordinary single reflection.
# The omitted group moves slowly across the lower field between volleys.
static func _abacus(field, source, speed: float, volley: int, count: int) -> void:
	var centre := 360.0+125.0*sin(volley*0.76)
	var beads := 3 if count<10 else (8 if count<20 else 12)
	for side: int in [-1,1]:
		if count<10 and (source.id+volley)%2!=int(side==1): continue
		var wall := 12.0 if side<0 else 708.0
		for i in beads:
			var u := float(i)/(beads-1)
			var end := lerpf(centre+side*100.0, 42.0 if side<0 else 678.0,u)
			var path: Vector2 = Vector2(2.0*wall-end,800.0)-source.pos
			var layer := mini(2,int(3*u))
			field.emit(source.pos,path.normalized()*speed*(0.82+0.24*u),"bounce",source.id,side,layer)

# The opening is between two bouquets after division, not between the parents.
static func _orchid(field, source, speed: float, volley: int, count: int) -> void:
	var buds := 2 if count<10 else 6
	for side: int in [-1,1]:
		for i in buds:
			var u := float(i)/(buds-1)
			var a := side*(0.52+0.55*u)+0.12*sin(volley*1.28)
			var layer := mini(2,int(3*u))
			field.emit(source.pos,Vector2.DOWN.rotated(a)*speed*(0.76+0.28*u),"bud",source.id,side,layer)

# Bent quills rotate between launches. Every individual feather flies straight.
static func _quills(field, source, speed: float, volley: int, count: int) -> void:
	var length := 3 if count<10 else (7 if count<20 else 10)
	for blade in 5:
		var axis := TAU*blade/5.0+volley*0.24
		for i in length:
			var u := float(i)/(length-1)
			var v := Vector2.DOWN.rotated(axis+0.56*u*u)*speed*(0.62+0.46*u)
			field.emit(source.pos,v,"quill",source.id,1,mini(2,int(3*u)))

# Accelerating arcs with a long breath every second beat.
static func _chimes(field, source, speed: float, volley: int, count: int) -> void:
	var notes := 2 if count<10 else 6
	for bell in 7:
		var axis := TAU*(bell+0.5)/7.0+0.15*sin(0.9*volley)
		for i in notes:
			var u := float(i)/(notes-1)
			var scale := 0.54+0.15*sin(u*PI)+(0.08 if volley%2==0 else 0.0)
			var v := Vector2.DOWN.rotated(axis+(u-0.5)*0.49)*speed*scale
			field.emit(source.pos,v,"drum",source.id,1,roundi(sin(u*PI)*2.0))

# Alternating scalloped arches: bright tips and a recessed inner chain.
static func _garland(field, source, speed: float, volley: int, count: int) -> void:
	var beads := 5 if count<10 else 10
	for arch in 6:
		var axis := TAU*(arch+0.5)/6.0+0.24*sin(volley*0.77)
		for i in beads:
			var u := float(i)/(beads-1)
			var a := axis+0.68*(u-0.5)
			var lift := sin(u*PI)
			var v := Vector2.DOWN.rotated(a)*speed*(0.67+0.39*lift)
			var layer := roundi(lift*2.0)
			field.emit(source.pos,v,"tip" if layer==2 else "bloom",source.id,1,layer)
			if count>=24 and i%2==0:
				field.emit(source.pos,Vector2.DOWN.rotated(a+0.036)*speed*(0.65-0.13*lift),"lining",source.id,1,0)

static func fire(field, source, player: Vector2, spec: Dictionary, volley: int) -> void:
	var count := int(spec.count)
	var speed := float(spec.speed)
	var mode := String(spec.pattern)
	var signum := 1 if (volley + source.id) % 2 == 0 else -1
	if mode=="abacus":
		_abacus(field,source,speed,volley,count)
		return
	if mode=="orchid":
		_orchid(field,source,speed,volley,count)
		return
	if mode=="quills":
		_quills(field,source,speed,volley,count)
		return
	if mode=="chimes":
		_chimes(field,source,speed,volley,count)
		return
	if mode=="garland":
		_garland(field,source,speed,volley,count)
		return
	if mode=="blossom":
		_flowers(field,source,speed,volley,5,0.27)
		return
	if mode=="fold":
		_pleats(field,source,speed,volley,9 if count<18 else 13)
		return
	var aim := Vector2.DOWN.angle_to(player-source.pos)
	# Two children share one slot pair in the original volley budget.
	if mode == "bud": count = floori(count/2.0)
	for i in count:
		var u := float(i) / maxf(1, count-1) - 0.5
		var phase := TAU * i / count
		var layer := (i + volley) % 3
		var angle := u * 2.5
		var side := signum
		var scale := 1.0
		match mode:
			"trail":
				angle = aim + u * 0.76
				scale = 0.90
			"bud":
				angle = u * 1.48
				scale = 0.88
			"reed":
				angle = u * 1.86 - signum * 0.34
				scale = 0.84
			"gate":
				if absf(u - signum * 0.16) < 0.13: continue
				angle = u * 2.2
			"aim": angle = aim + u * 0.95
			"return":
				side = 1 if i % 2 else -1
				angle = u * 1.75 - side * 0.9
			"bounce": angle = signf(u) * (0.57 + absf(u)*1.64)
			"mirror": angle = u * 2.05 + 0.24 * signum
			"mist":
				side = 1 if i % 2 else -1
				angle = u * 1.55
				scale = 0.46
			"spiral": angle = phase + volley * 0.39
			"wind": angle = u * 1.95 + signum * 0.35
			"cross":
				angle = Vector2.DOWN.angle_to(Vector2(360,600) - source.pos) + u * 1.35
			"drum":
				angle = phase + volley * PI / count
				scale = 0.74 if volley % 2 else 1.05
			"echo":
				angle = phase + 0.2 * signum
				field.emit(source.pos, Vector2.DOWN.rotated(angle + 0.10)*speed*0.67, mode, source.id, side, 0)
			"crown":
				angle = phase + volley * 0.143
				scale = 0.95 + 0.31*cos(5*phase)
			_: assert(false, "Unknown pattern " + mode)
		var velocity: Vector2 = Vector2.DOWN.rotated(angle) * speed * scale * [0.78,1.0,1.24][layer]
		field.emit(source.pos, velocity, mode, source.id, side, layer)


