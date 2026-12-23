extends RefCounted

const TIP = {"T":"随灯门移向开口","R":"沿花瓣凹处下穿","B":"先让双翼  再回中","F":"认扇骨  移半格","A":"先引开  再折返","G":"跟着空列横穿","C":"绕过弧背  等拉直","D":"亮起前穿过停弹","S":"先调高低  再穿剪口","P":"等花瓣回缩再穿","d":"等鼓点加速再过","l":"循斜列逐缝过","m":"让过钟摆再回切","p":"看莲瓣停再横穿","g":"随横风移向下风口","r":"顺花瓣的缝穿过","c":"等交叉链分开","k":"跟弯弧慢移","h":"从星角间绕过","s":"扇面内小步换位","v":"待花苞分开","w":"注意两侧回弹","a":"引开点名再折返"}
const ROAD = ["灯下斜行","市集交班","竹影回身","山风俯冲","宴前鼓点","百鬼合流"]
const SKIN = ["fast_attacker","market_tool","festival_spirit","lantern_wisp","mechanism","formation_shooter"]

static func install(level:Dictionary,book:Dictionary) -> void:
	var bosses: Array = []
	for item in level.encounters:
		if item.kind != 'wave': bosses.append(item)
	var sequence: Array = []
	for i in book.w.size():
		var line:Dictionary=book.w[i]
		var wave := {"kind":"wave","name":ROAD[int(level.id)-1]+"  ·  "+str(i+1),"pattern":"brocade","cue":TIP[line.fire[0].k],"music":line,"duration":int(line.length)+45}
		sequence.append(wave)
		if i+1==int(book.mid): sequence.append(bosses[0])
	for i in bosses.size():
		var card: Dictionary = bosses[i]
		for key in ["weave","steps","finale","motion"]: card.erase(key)
		card.music=book.b[i]
		card.hp=int(card.music.hp)
		card.pattern="brocade"
		card.cue=TIP[card.music.fire[0].k]
		if i>0: sequence.append(card)
	level.encounters=sequence

static func point(code:int) -> Vector2:
	return Vector2(floori(code/10.0)*60,(code%10)*60)

static func track(role:Dictionary,t:int,length_ticks:int) -> Vector2:
	var route:Array=role.path
	var first:=point(int(route[0]))
	if t<36: return Vector2(first.x,lerpf(-55.0,first.y,1.0-pow(1.0-t/36.0,3)))
	var tail:=point(int(route[-1]))
	if t>length_ticks:
		return tail.lerp(Vector2(-65 if tail.x<360 else 785,tail.y-110),smoothstep(0.0,45.0,t-length_ticks))
	if route.size()==1: return first
	var at:=float(t-36)/maxi(length_ticks-36,1)*(route.size()-1)
	var seg:=mini(floori(at),route.size()-2)
	return point(int(route[seg])).lerp(point(int(route[seg+1])),smoothstep(0,1,at-seg))

static func step(d,field,player:Vector2) -> void:
	var m:Dictionary=d.spec.music
	var tick:int=d.tick
	var length_ticks:=int(m.length)
	var beat:int=(tick-1)%length_ticks+1 if d.boss else tick
	d.entering = d.boss and tick<d.ENTRY
	if not d.boss:
		for i in m.actors.size():
			var role:Dictionary=m.actors[i]
			if tick==int(role.delay)+1:
				var e=d.new_enemy()
				e.id=int(d.stage.id)*10000+d.index*100+i
				e.radius=20.0
				e.anchor=point(int(role.path[0]))
				e.texture="enemies/enemy_"+SKIN[int(d.stage.id)-1]
				e.pose="skater"
				for f in m.fire:
					if f.when!="" and absi(int(f.when))==i:
						e.texture="enemies/enemy_elite_yokai"
						e.pose="sentinel"
						break
				if i==int(m.lead):
					e.texture="enemies/enemy_elite_yokai"
					e.pose="sentinel"
				e.hp=int(role.hp)
				d.units.append(e)
	for e in d.units:
		var idx:=int(e.id)%100
		e.flash=maxi(0,e.flash-1)
		e.warning=0
		if d.boss:
			var theta:float=(tick-54)*0.016
			var home:Vector2=e.anchor+Vector2(float(d.spec.travel)*sin(theta),22*sin(theta*1.36))
			var u:=minf(tick/54.0,1.0)
			e.pos=d.bridge_from.lerp(home,smoothstep(0,1,u)) if d.joining else Vector2(home.x,lerpf(-64,home.y,1.0-pow(1.0-u,3)))
		else:
			var role:Dictionary=m.actors[idx]
			var age:=tick-int(role.delay)
			e.pos=track(role,age,length_ticks-int(role.delay))
			e.shield=age<36
			e.leaving=tick>length_ticks
	var soon := 25
	for f in m.fire:
		var ahead:=int(f.t)-beat
		if ahead<0 or ahead>24: continue
		var owner=null
		var mate:=false
		for e in d.units:
			if e.id%100==int(f.i):owner=e
			if f.when!="" and e.id%100==absi(int(f.when)):mate=true
		if owner==null:continue
		if f.when.begins_with("+") and not mate:continue
		if ahead>0:
			owner.warning=ahead
			if ahead<soon:
				d.spec.cue=TIP[f.k]
				soon=ahead
			continue
		if f.when.begins_with("-") and mate:continue
		cast(field,owner,player,f.k,int(f.n),d.volley,d.boss,int(d.stage.id),float(m.get("opening",0)))
		d.volley+=1
		d.fired+=1
	if not d.boss and tick>=int(d.spec.duration):
		d.escaped+=d.units.size()
		d.units.clear()

# Groups share a spine, not an exclusion zone. All angles fixed at release.
static func cast(field,e,player:Vector2,kind:String,count:int,v:int,boss:bool,stage:int,opening:float=0.0) -> void:
	var src:Vector2=e.pos
	var radius:=49.0 if boss else 22.0
	if src.distance_to(player)<radius+58: return
	if kind in ["T","R","B","F","A","G","C","D","S","P"]:
		preload("res://campaign/motif.gd").cast(field,src,e.id,player,kind,count,v,radius,opening)
		return
	var sign_side:=1 if (v+e.id)%2==0 else -1
	var phase:=0.31*sin(v*1.73+stage*0.83)
	var aim:=Vector2.DOWN.angle_to(src.direction_to(player))
	var groups:=maxi(3,roundi(sqrt(count)*1.28))
	for i in count:
		var group:=i%groups
		var row:=floori(i/float(groups))
		var bands:=ceili(float(count-group)/groups)
		var x:=(group+0.5)/groups-0.5
		var z:=(row+0.5)/bands-0.5
		var side:=1 if group%2==0 else -1
		var layer:=row%3
		var angle:=0.0
		var speed:=2.66+z*1.38
		var skin:="bloom"
		var port:=0.0
		match kind:
			"a":
				angle=aim+(i-(count-1)*0.5)*0.15
				speed=3.85
				skin="aim"
				layer=2
			"r":
				angle=x*TAU+phase+z*0.31*side
				speed+=0.43*cos(x*TAU*5)
				skin="bloom" if row%2==0 else "lining"
			"c":
				port=side*1.21+x*0.74+0.26*z
				angle=x*2.48+side*(0.42+z*0.38)+phase*0.45
				speed+=0.33*side
				skin="cross"
			"k":
				angle=x*3.55+phase+z*0.22
				speed+=0.25
				skin="curl"
			"s":
				angle=x*2.78+phase*1.32+0.14*sin(z*PI)
				skin="pleat" if layer==2 else "quill"
			"v":
				angle=x*4.3+phase+0.28*z
				speed-=0.22
				skin="bud" if row==0 else "petal"
			"d":
				angle=x*3.86+phase+0.39*z
				speed=1.76+z*0.86
				skin="drum"
			"l":
				# Parallel slanting pennants, reading in the direction of travel.
				angle=0.32*sign_side+x*1.94+0.07*z
				speed=2.35+z*1.41+0.22*sin(x*TAU)
				skin="lining" if row%2==0 else "tip"
			"m":
				# Pairs of hanging fans cross after leaving their respective stalls.
				var hand:=1 if src.x>=360 else -1
				angle=hand*(0.51+x*1.82+0.23*cos(z*TAU))
				speed=2.46+z*1.6
				skin="reed"
				side=-hand
			"p":
				angle=x*TAU+phase+0.48*z
				speed=2.0
				port=angle
				skin="lotus"
			"g":
				angle=x*2.42+z*0.19
				speed=2.23+z*1.1
				side=sign_side
				skin="gust"
			"w":
				angle=(0.48+absf(x)*1.77+z*0.12)*side+phase*0.28
				speed+=0.16
				skin="bounce"
			"h":
				angle=x*TAU+phase*2.0+sign_side*z*0.45
				speed=2.63+0.83*cos(x*TAU*5+z*2.0)+0.72*z
				skin="crown"
		if kind!="c":port=angle
		var start:=src+Vector2.DOWN.rotated(port)*(radius+z*13)
		if kind=="p":start=src+Vector2.DOWN.rotated(port)*(radius+z*20+9*cos(5.0*angle))
		field.emit(start,Vector2.DOWN.rotated(angle)*speed,skin,e.id,side,layer)
