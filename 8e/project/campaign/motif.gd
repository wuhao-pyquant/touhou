extends RefCounted

# All paths leave the visible source. Spread into lanes before accelerating;
# after release no curve samples the player or changes collision eligibility.
static func cast(field,src:Vector2,id:int,player:Vector2,kind:String,n:int,v:int,radius:float,opening:float=0.0) -> void:
	var hand:=1 if v%2==0 else -1
	var aim:=Vector2.DOWN.angle_to(src.direction_to(player))
	var columns:=mini(n,clampi(roundi(sqrt(float(n))*1.85),5,16))
	for i in n:
		var col:=i%columns
		var row:=floori(float(i)/columns)
		var band:=ceili(float(n-col)/columns)
		var x:=(col+0.5)/columns-0.5
		var z:=(row+0.5)/band-0.5
		var side:=hand
		var layer:=row%3
		var velocity:=Vector2.DOWN
		var skin:="quill"
		var origin:=src
		match kind:
			"T","R","B":
				# Door arches, bellflower scallops and twin wings open from
				# the same emitter, then stream vertically through shifting seams.
				var strands:=3 if n>=56 else 2
				var slot:=floori(i/float(strands))
				var total:=ceili(n/float(strands))
				var band_id:=i%strands
				var u:=(slot+0.5)/total
				var split:=0.5+hand*0.048
				var wing:=1 if u>=split else -1
				var offset:=(u-0.5)*594.0+wing*32.0+hand*24.0
				# Carry an opening across overlapping crests. Quantize the cut
				# to a whole column, then spread both sides out to the same rim.
				# No checks against the player's position, no retired shots.
				if opening>0.0:
					var half_span:=346.0
					var drift:float=-0.33*half_span*sin(float(v)*TAU/10.0)*smoothstep(0.0,3.0,float(v))
					var half_gate:float=opening*(1.0-0.24*smoothstep(1.0,4.0,float(v)))
					var cut:=clampi(roundi(total*(0.5+drift/(2.0*(half_span-half_gate)))),1,total-1)
					wing=-1 if slot<cut else 1
					var count:=cut if wing<0 else total-cut
					var step:=cut-1-slot if wing<0 else slot-cut
					var extent:float=half_span-wing*drift-half_gate
					offset=drift+wing*(half_gate+(step+0.5)*extent/count)
				var advance:=0.0
				var margin:=0.0
				if kind=="T":
					advance=0.76*absf(offset)
					skin="arch"
				elif kind=="R":
					advance=61.0*(1.0+cos(6.0*PI*u))+34.0*absf(2*u-1)
					margin=(5.0 if opening>0.0 else 11.0)*sin(6*PI*u)
					skin="bellflower"
				else:
					advance=143.0*absf(sin(2.0*PI*u))
					margin=wing*(6.0 if opening>0.0 else 13.0)
					skin="wing"
				layer=band_id
				side=wing
				origin+=Vector2((u-0.5)*radius*1.8,radius*0.58+band_id*8)
				velocity=Vector2((360.0+offset+margin-origin.x)/104.0,1.12+(advance+band_id*25.0)/104.0)
			"F":
				# A fan has a stable pitch. The answer shifts half a tooth.
				var pitch:=2.06/columns
				var angle:=x*2.06+hand*pitch*0.24+z*0.052
				velocity=Vector2.DOWN.rotated(angle)*(3.0+1.38*z)
				origin+=velocity.normalized()*(radius+z*15)
				skin="quill" if layer!=1 else "pleat"
			"A":
				velocity=Vector2.DOWN.rotated(aim+(i-(n-1)*0.5)*0.112)*4.05
				origin+=velocity.normalized()*radius
				skin="aim"
				layer=2
			"G":
				# Strands open from a knot into moving columns. Leave out
				# one thread on alternating sides, no player-relative void.
				var slot:=col+int(col>=floori(columns*(0.38 if hand>0 else 0.62)))
				var gate:=(slot+0.5)*720.0/(columns+1)
				origin+=Vector2(x*radius*1.75,radius*0.66+z*20)
				velocity=Vector2((gate-origin.x)/96.0,2.68+z*1.64)
				skin="shuttle"
			"C":
				side=1 if (col+v)%2==0 else -1
				var bend:=side*(0.74+0.26*z)
				velocity=Vector2.DOWN.rotated(x*1.96+bend)*(2.92+1.34*z)
				origin+=velocity.normalized()*(radius+z*20)
				skin="bow"
			"D":
				# Alternate columns visibly brake, wait, then fall in two waves.
				side=1 if (col+v)%2==0 else -1
				velocity=Vector2.DOWN.rotated(x*2.36+z*0.18+hand*0.073)*(2.55+1.75*z)
				origin+=velocity.normalized()*(radius+z*20)
				skin="chime"
			"S":
				side=1 if col%2==0 else -1
				var lane:=floori(col/2.0)/float(ceili(columns/2.0))
				origin+=Vector2(side*radius*0.77,radius*0.47+z*20)
				var edge:=360.0+side*(96.0+lane*192.0)
				velocity=Vector2((edge-origin.x)/92.0,2.28+lane*0.69+z*1.62+side*hand*0.39)
				skin="shear"
			"P":
				var angle:=TAU*x+hand*0.24+z*0.37
				velocity=Vector2.DOWN.rotated(angle)*(1.92+z*0.9)
				origin+=velocity.normalized()*(radius+z*18+cos(5*angle)*8)
				side=1 if velocity.x>0 else -1
				skin="unfold"
		field.emit(origin,velocity,skin,id,side,layer)

static func evolve(b) -> void:
	var age:int=b.age
	match b.type:
		"shuttle":
			if age>80 and age<=112:
				b.velocity.x*=float(112-age)/(113-age)
			elif age>112:
				b.velocity.x=b.side*0.95*sin((age-112)*PI/92.0)
		"bow":
			if age<=98:
				var rate:=smoothstep(0,98,age)-smoothstep(0,98,age-1)
				b.velocity=b.velocity.rotated(-b.side*0.78*rate)
		"chime":
			var hold:=90 if b.side>0 else 126
			if age>=46 and age<=74:
				b.velocity*=float(75-age)/(76-age)
			elif age>hold and age<=hold+24:
				b.velocity*=pow(34.0,1.0/24.0)
		"arch","bellflower","wing":
			if age>78 and age<=130:
				var fall:float=2.78+b.layer*0.22
				b.velocity=b.velocity.lerp(Vector2(0,fall),1.0/(131-age))
			elif age>130 and b.type=="wing" and age<=212:
				b.velocity.x=-b.side*0.60*sin((age-130)*TAU/82.0)
		"shear":
			# Offset the two halves in time and separate the angles. No
			# common convergence point across the lower half.
			var early:bool=b.layer==1
			var pivot:=52 if early else 91
			if age>pivot and age<=pivot+52:
				b.velocity.x=lerpf(b.velocity.x,-b.side*(1.42+b.layer*0.31),1.0/(pivot+53-age))
		"unfold":
			if age>=48 and age<=76:
				b.velocity=b.velocity.lerp(Vector2(-b.side*0.69,1.0),1.0/(77-age))
			elif age>76 and age<=128:
				b.velocity+=Vector2(b.side*1.72,1.86)*(smoothstep(76,128,age)-smoothstep(76,128,age-1))
