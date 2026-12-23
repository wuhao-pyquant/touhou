extends RefCounted

# Two fans face each other across a gap projected onto the player's row.
# Change the velocity contour at release. Nothing clips an active trajectory.
const MOTION = ["herald","relay","diver","scales","curtain","sail"]
const CUES = ["循花边小步挪","先等羽链交错","跟两层弧间走","看弯向再穿过","等扇收，再横移","沿星冠缺口走"]
const TYPES = ["bloom","pleat","tip","curl","quill","crown"]

static func install(level: Dictionary,road: Array,boss: Array) -> void:
	var w := 0
	var k := 0
	for attack in level.encounters:
		var wave: bool = attack.kind=="wave"
		var row: Array = road[w] if wave else boss[k]
		if wave:
			attack.motion=MOTION[int(row[8])]
			w+=1
		else: k+=1
		attack.interval=int(row[1])
		attack.pattern="brocade"
		attack.weave=row
		attack.cue=hint(row,0)
		# Preserve the banquet's double beat and mirrored gate's three beats.
		if attack.has("steps"):
			for i in attack.steps.size():
				var part: Dictionary=attack.steps[i]
				part.weave=row.duplicate()
				if part.pattern=="aim": part.weave[7]=1
				elif part.pattern=="mirror": part.weave[0]=3
				part.pattern="brocade"
				part.cue=hint(part.weave,i)
	assert(w==8 and k==boss.size())

static func hint(row:Array,v:int) -> String:
	if v%3==2:
		if int(row[7])==1: return "点名 · 引开后侧移"
		if int(row[7])==2: return "错拍 · 让过交点"
	return CUES[int(row[0])]

static func cast(field,unit,player:Vector2,row:Array,v:int,idx:int,count:int,stage:int) -> void:
	var origin:Vector2=unit.pos
	var form:=int(row[0])
	var petals:=int(row[2])
	var speed:=float(row[4])*0.1
	var swing:=sin(v*0.61+stage*0.42)
	if stage==2: swing=sin(v*0.85-1.1)
	if stage==3: swing=sin(v*0.48)*0.74
	if stage==4: swing=cos(v*0.73)
	if stage==5: swing=sin(floorf(v*0.5)*1.28)
	if stage==6: swing=sin(v*0.57+0.5*cos(v*0.82))
	var opening:=360.0+float(row[6])*swing
	var radius:=float(row[5])*0.5
	var parity:=1 if v%2==0 else -1
	var extra:=int(row[7])*3 if v%3==2 else 0
	var reserve:=maxi(0,petals*(int(row[3])+ceili(float(row[3])/2.0))+extra-145)
	for arm in range(idx,petals,count):
		var side:=1 if arm%2==0 else -1
		var branch:=floori(arm*0.5)
		var branches:=ceili((petals-(1 if side<0 else 0))*0.5)
		var inner:=atan2(opening+side*radius-origin.x,800.0-origin.y)
		var aperture:=2.14 if row.size()==9 else 2.64
		var span:=(aperture-side*inner)/float(branches)
		# For flank emitters fan towards the playable area first.
		var pitch:=float(branch)*span
		for layer in 2:
			# Radial sampling pitch widens near the emitter. Keep the tips and
			# inside edges intact instead of drawing solid knots at the source.
			var density:=0.68 if row.size()==8 else (1.0 if v==0 else 0.81)
			var samples:=maxi(4,roundi(float(row[3])*density*(1.0 if layer==0 else 0.50)))
			# Reserve optional accent slots before emitting, never retire live shots.
			if layer==1 and arm<reserve and samples>4: samples-=1
			for j in samples:
				var u:=float(j)/(samples-1)
				var a:=(float(j)/samples if form==0 else u)*TAU
				var shift:=parity*(0.045 if layer==0 else -0.045)
				var t:=0.5+0.39*sin(a)+shift
				var r:=0.93+0.21*cos(a)
				match form:
					0: # An open petal with a narrower returning lip.
						t=0.5+sin(a)*(0.34+0.08*cos(a))+shift
						r+=0.065*sin(2.0*a)
					1: # Alternating diagonal strings intersect in depth.
						t=0.05+0.90*u
						r=0.95+(u-0.5)*0.62*parity*(1 if layer==0 else -1)
					2:
						t=0.06+0.88*u
						r=0.80+0.29*sin(PI*u)+0.065*cos(2.0*a+v)
					3:
						t=0.08+0.84*u
						r=1.0+0.18*cos(a+shift*12.0)
					4:
						t=0.05+0.9*u
						r=0.79+0.33*absf(2.0*u-1.0) if parity>0 else 1.10-0.33*absf(2.0*u-1.0)
					5:
						t=0.055+0.89*u
						r=0.91+0.19*sin(1.5*a+shift*8.0)
				# Later stages bring the front seam nearer the announced opening.
				# The opening itself is never an exclusion zone for old volleys.
				if branch==0 and stage>1:
					var bias:=0.84 if stage<5 else 0.72
					t=t*bias if form!=3 else t*0.86
				var theta:=inner+side*(pitch+t*span)
				var vel:=Vector2(sin(theta),cos(theta))*speed*r*(1.0 if layer==0 else 0.66)
				if stage==5 and form==4:
					vel*=1.0+0.07*parity*side
				var skin:String=TYPES[form] if layer==0 else "lining"
				if form==2 and r>0.98 and layer==0: skin="bloom"
				if form==3:
					skin="curl"
					vel=vel.rotated(-side*0.42)
				var tier:=0 if layer==1 else (2 if r>1.02 else 1)
				if form==0 and tier==2: skin="tip"
				field.emit(origin,vel,skin,unit.id,side,tier)
	if idx!=0 or v%3!=2: return
	if int(row[7])==1:
		for n in [-1,0,1]:
			field.emit(origin,origin.direction_to(player).rotated(n*0.059)*2.55,"aim",unit.id,parity,1)
	elif int(row[7])==2:
		for n in [-1,1]:
			for delay in 3:
				var goal:=Vector2(opening+n*(radius-24.0-delay*10.0),800)
				field.emit(origin,origin.direction_to(goal)*(2.38+delay*0.28),"pleat",unit.id,n,1)

