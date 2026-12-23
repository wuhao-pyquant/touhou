extends RefCounted

# The visible bracket tips are also the exact release points. The delayed
# bank belongs to the same living actor and is not spawned after defeat.
static func port(pos:Vector2,row:Array,arm:int,v:int) -> Vector2:
	var sign_x:=1 if arm%2==0 else -1
	var n:=ceili((int(row[2])-(1 if sign_x<0 else 0))*0.5)
	var u:=floorf(arm*0.5)/maxf(1.0,n-1.0)
	var theta:=lerpf(0.35,2.12,u)
	match int(row[0]):
		3: theta+=0.13*sin(v*0.88)
		1: theta=lerpf(0.60,1.96,u)
		4: theta=lerpf(0.26,1.86,u)+0.14*(v%2)
		5: theta=lerpf(0.30,2.32,u)+0.10*sin(v*1.05)
	return pos+Vector2(sign_x*sin(theta),cos(theta))*58.0

static func cast(field,actor,player:Vector2,row:Array,v:int,bank:int) -> void:
	var form:=int(row[0])
	var branches:=int(row[2])
	var speed:=float(row[4])/10.0
	var accent:=int(row[7])
	var parity:=1 if v%2==0 else -1
	var swing:=sin(v*0.58)
	if form==1:swing=sin(v*0.91-0.53)
	if form==4:swing=sin(floorf(v/2.0)*1.41)
	if form==5:swing=sin(v*0.78+0.38*cos(v*0.46))
	var opening:=360.0+float(row[6])*swing
	for arm in branches:
		var side:=1 if arm%2==0 else -1
		var group:=floori(arm*0.5)
		var groups:=ceili((branches-(1 if side<0 else 0))*0.5)
		var origin:=port(actor.pos,row,arm,v)
		var start:=atan2(opening+side*float(row[5])*0.5-origin.x,800.0-origin.y)
		var end:=2.27 if form!=5 else 2.60
		var band:=(end-side*start)/groups
		# Each packet carries both the leading and the trailing contours.
		var line:=bank
		if form==1:line=(bank+arm+v)%2
		if form==4:line=(bank+group)%2
		if form==5:line=(bank+arm)%2
		var samples:=maxi(4,roundi(float(row[3])*(0.72 if line==0 else 0.36)))
		for j in samples:
			var u:=float(j)/(samples-1)
			var offset:=0.05+0.9*u
			var r:=1.0
			var kind:="bloom"
			match form:
				3:
					# Two ranks of hooks brake into a crescent before unfurling.
					offset=0.04+0.92*u
					r=0.83+0.31*sin(PI*u)+0.065*parity*(2.0*u-1.0)
					kind="curl"
				1:
					# Opposite slopes interlace, followed by a three-shot call.
					offset=0.04+0.92*u
					r=0.94+(u-0.5)*0.66*parity*side*(1 if line==0 else -1)
					kind="pleat" if line==0 else "quill"
				4:
					# Angular paired fans open, hold the same seam for two beats, close.
					var crease:=absf(2.0*u-1.0)
					offset=0.05+u*(0.88 if parity==1 else 0.67)
					r=0.78+0.31*(crease if parity==1 else 1.0-crease)
					kind="tip" if line==0 else "lining"
				5:
					# Staggered scallops around four pairs of crown points.
					offset=0.05+0.89*u
					r=0.96+0.19*sin(PI*3.0*u+0.47*parity)
					kind="crown" if line==0 else "lining"
			var theta:=start+side*(group+offset)*band
			var drift:=Vector2(sin(theta),cos(theta))*speed*r*(1.0 if line==0 else 0.66)
			if form==3:drift=drift.rotated(-side*0.42)
			var tier:=0 if line==1 else (2 if r>1.01 else 1)
			field.emit(origin,drift,kind,actor.id,side,tier)
	if bank!=1 or v%3!=2:return
	if accent==1:
		var mark:=port(actor.pos,row,v%2,v)
		for n in [-1,0,1]:
			field.emit(mark,mark.direction_to(player).rotated(n*0.059)*2.55,"aim",actor.id,parity,1)
	elif accent==2:
		for n in [-1,1]:
			var mark:=port(actor.pos,row,0 if n>0 else 1,v)
			for delay in 3:
				var goal:=Vector2(opening-n*(float(row[5])*0.5-24.0-delay*10.0),800)
				field.emit(mark,mark.direction_to(goal)*(2.38+delay*0.28),"pleat",actor.id,n,1)

