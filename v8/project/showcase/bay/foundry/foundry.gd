extends RefCounted
const IRON="354042"
const EDGE="4c5551"
const DARK="212926"
const OXIDE="684536"
const YELLOW="bf8a36"
const H=0.250767
var b
func build(kit):
	b=kit
	foundation()
	structure()
	roof()
	endwalls()
	gallery()
	for z in [-12.,12.]:
		station(z)
func foundation():
	for s in [-1.,1.]:
		b.box(Vector3(0,-.125,s*12.18),Vector3(8,.25,23.64),"floor:696965")
		b.box(Vector3(s*8.,-.125,0),Vector3(8,.25,48),"floor:696965")
		b.box(Vector3(0,-.83,s*.456),Vector3(8,1.65,.192),"wall:54584f")
		b.box(Vector3(s*4.07,-.83,0),Vector3(.14,1.66,.93),"wall:666256")
		b.box(Vector3(0,-.32,s*.346),Vector3(7.9,.043,.024),"322b23")
		b.box(Vector3(0,-.092,s*.346),Vector3(7.9,.105,.038),"36392f")
		for x in [-2.93,-1.02,1.02,2.93]:
			b.box(Vector3(x,-.095,s*.322),Vector3(1.46,.052,.013),"lamp:ffd390")
		for i in range(12):
			var x=-3.63+i*.66
			b.box(Vector3(x,-.51,s*.333),Vector3(.045,.92,.057),DARK)
		b.box(Vector3(0,.079,s*.89),Vector3(7.96,.158,1.07),"323535")
		for z in [.405,.51,1.24,1.392]:
			b.box(Vector3(0,.166,s*z),Vector3(7.96,.119,.078),"steel:666157")
		b.box(Vector3(0,H-.045,s*.90),Vector3(4.37,.09,1.04),"grate:545850")
		for x in [-3.077,3.077]:
			b.box(Vector3(x,H-.042,s*.90),Vector3(1.767,.084,1.04),"grate:4d514c")
		for k in range(23):
			var x:float=-3.83+k*.35
			b.rod(Vector3(x,.23,s*1.345),Vector3(x,.264,s*1.345),.034,"steel:817b6b",6)
			b.box(Vector3(x,.091,s*1.43),Vector3(.072,.18,.037),"495051")
		b.box(Vector3(0,.175,s*1.444),Vector3(7.96,.108,.024),"danger:e1ac44")
		b.box(Vector3(0,.243,s*1.403),Vector3(7.96,.018,.073),"stripe:d4a550")
		for j in [-1.,1.]:
			b.box(Vector3(j*4.05,.077,s*.9),Vector3(.18,.154,1.04),"grate:53584c")
			b.box(Vector3(j*4.19,.032,s*.9),Vector3(.123,.064,1.04),"steel:5a5c4c")
		for x in [-4.59,4.59]:
			b.box(Vector3(x,.004,s*1.83),Vector3(.085,.008,1.63),"stripe:bf913d")
			b.box(Vector3(x*.833,.004,s*2.6),Vector3(1.56,.008,.085),"stripe:bf913d")
		for x in [-6.85,6.85]:
			b.box(Vector3(x,.003,s*12.4),Vector3(.17,.009,24.8),"272f2f")
			b.box(Vector3(x,.011,s*12.4),Vector3(.071,.008,24.8),"steel:686965")
			b.box(Vector3(x+.29,.004,s*12.4),Vector3(.061,.008,24.8),"stripe:bdad83")
	b.box(Vector3(0,-1.66,0),Vector3(8,.14,1.),"floor:393a36")
	for x in [-3.88,3.88]:
		b.box(Vector3(x,.11,0),Vector3(.15,.22,.78),IRON)
		for j in range(5):b.rod(Vector3(x*.98,-.3-j*.3,-.3),Vector3(x*.98,-.3-j*.3,.3),.02,EDGE)
func station(z:float):
	for side in [-1.,1.]:
		b.box(Vector3(0,.09,z+side*.94),Vector3(7.2,.18,1.12),"323939")
		b.box(Vector3(0,H-.07353*.5,z+side*.94),Vector3(7.2,.07353,1.19),"grate:4e514c")
		b.box(Vector3(0,.11,z+side*1.512),Vector3(7.2,.116,.035),"danger:b99142")
		b.box(Vector3(0,.008,z+side*2.5),Vector3(8.3,.016,.075),"stripe:9d8555")
	for x in [-3.6,3.6]:
		b.box(Vector3(x,.11,z),Vector3(.1,.22,.8),EDGE)
func structure():
	for side in [-1.,1.]:
		var X=side*12.
		for i in range(8):
			var z:float=-21.+i*6.
			b.box(Vector3(X,2.8,z),Vector3(.28,5.6,6.),"brick:8b6753")
			b.box(Vector3(X-side*.055,1.03,z),Vector3(.22,2.06,6.),"wall:52635c")
			b.box(Vector3(X-side*.159,2.07,z),Vector3(.054,.082,6.),"867351")
			b.box(Vector3(X,10.23,z),Vector3(.28,3.18,6.),"wall:878276")
			b.box(Vector3(X,7.12,z),Vector3(.144,3.03,5.96),"day:c0d0d5" if (i+int(side))%3!=0 else "glass:7d979f")
			for j in range(-5,6):
				b.box(Vector3(X-side*.1,7.11,z+j*.508),Vector3(.112,3.18,.045 if j%3 else .085),DARK)
			for y in [5.6,6.32,7.06,7.8,8.6]:
				b.box(Vector3(X-side*.125,y,z),Vector3(.14,.051 if y>5.7 else .154,6),IRON)
			for y in [2.61,3.8,8.66,11.1]:
				b.box(Vector3(X-side*.19,y,z),Vector3(.18,.162,6.),IRON)
			if i in [0,3,6]:
				for j in [-1.,1.]:b.beam(Vector3(X-side*.26,2.5,z-j*2.75),Vector3(X-side*.26,5.4,z+j*2.75),.099,.087,IRON)
		for i in range(9):
			var z:float=i*6.-24.
			b.box(Vector3(side*11.56,5.95,z),Vector3(.54,11.9,.13),IRON)
			for x in [11.27,11.85]:
				b.box(Vector3(side*x,5.96,z),Vector3(.086,11.9,.52),EDGE)
			b.box(Vector3(side*11.53,.68,z),Vector3(.89,1.36,.91),"wall:827b6c")
			b.box(Vector3(side*11.53,1.43,z),Vector3(.88,.14,.79),IRON)
			for y in [1.75,4.36,5.2,8.56,11.33]:
				b.box(Vector3(side*11.55,y,z),Vector3(.76,.24,.61),IRON)
				for off in [-.18,.18]:
					b.rod(Vector3(side*11.189,y,z+off),Vector3(side*11.15,y,z+off),.044,"68706b",6)
			for n in [-1.,1.]:
				b.beam(Vector3(side*11.35,10.52,z),Vector3(side*9.43,11.83,z+n*.06),.15,.11,IRON)
		for j in range(5):
			var loc:=Vector3(side*(10.98-.16*(j%2)),2.49+.31*j,0)
			var r:float=.136 if j<2 else .074
			var p:String=[OXIDE,"77735f",IRON,"515858","856343"][j]
			b.rod(loc-Vector3.BACK*23.8,loc+Vector3.BACK*23.8,r,p,12)
			for k in range(-22,24,4):
				var o:=loc+Vector3.BACK*k
				b.rod(o-Vector3.BACK*.04,o+Vector3.BACK*.04,r*1.24,"514d40",12)
func roof():
	for z in range(-24,25,6):
		b.box(Vector3(0,11.94,z),Vector3(23.85,.276,.18),IRON)
		for y in [11.8,12.077]:b.box(Vector3(0,y,z),Vector3(23.92,.045,.33),EDGE)
		for s in [-1.,1.]:
			b.beam(Vector3(s*11.95,12.27,z),Vector3(0,15.06,z),.218,.24,IRON)
			for i in range(8):
				var x:float=s*1.49*i
				var a:=Vector3(x,12.,z)
				var c:=Vector3(x,14.97-absf(x)*.232,z)
				b.beam(a,c,.11,.113,IRON)
				b.beam(a+Vector3.RIGHT*s*1.49,c,.124,.128,EDGE)
				b.box(c,Vector3(.3,.25,.24),IRON)
			if z<24:
				for i in range(8):
					var x:float=s*(.76+i*1.5)
					var y:=15.21-.232*absf(x)
					var pane:bool= i in [2,3,4] and z!=18 and z!=-24
					b.box(Vector3(x,y,z+3),Vector3(1.555,.063,6.),"day:d3dbe0" if pane else "tin:323a3a",Vector3(0,0,-s*.228))
					b.box(Vector3(x+s*.739,y-.264,z+3),Vector3(.106,.145,6.03),IRON)
					if pane:
						for j in range(1,5):b.box(Vector3(x,y-.058,z+j*1.2),Vector3(1.53,.089,.063),IRON,Vector3(0,0,-s*.228))
	for x in [-10.2,0.,10.2]:
		b.box(Vector3(x,12.06,0),Vector3(.16,.24,47.94),IRON)
	for x in [-6.93,6.93]:
		for z in range(-21,23,6):
			b.rod(Vector3(x,13.4,z),Vector3(x,10.6,z),.02,DARK)
			b.rod(Vector3(x,10.6,z),Vector3(x,10.32,z),.134,DARK,12)
			for i in range(4):
				b.rod(Vector3(x,10.34-i*.056,z),Vector3(x,10.28-i*.056,z),.187+i*.069,IRON,16)
			b.rod(Vector3(x,10.124,z),Vector3(x,10.096,z),.344,"lamp:ffe8bd",18)
func endwalls():
	for s in [-1.,1.]:
		var z:float=s*24.
		for i in [-1.,1.]:
			var x:float=-8 if i<0 else 9
			var span:float=8. if i<0 else 6.
			b.box(Vector3(x,4.45,z),Vector3(span,8.9,.23),"brick:896454")
			b.box(Vector3(x,1.115,z-s*.07),Vector3(span,2.23,.168),"wall:56635e")
			b.box(Vector3(x,2.22,z-s*.17),Vector3(span,.11,.079),YELLOW)
			for xx in [x-span*.48,x+span*.48]:
				b.box(Vector3(xx,6,z-s*.2),Vector3(.31,12,.34),IRON)
		b.box(Vector3(1,8.76,z),Vector3(10,.5,.28),"wall:85847b")
		b.box(Vector3(0,10.15,z),Vector3(24,2.35,.102),"day:a6b4bd")
		for x in range(-12,13):
			b.box(Vector3(x,10.14,z-s*.13),Vector3(.07,2.45,.19),IRON)
		for y in [8.89,9.68,10.48,11.29]:
			b.box(Vector3(0,y,z-s*.141),Vector3(24,.092,.23),IRON)
		b.box(Vector3(0,11.7,z),Vector3(24,.746,.16),"tin:3d4441")
		for i in range(21):
			b.box(Vector3(0,12.1+i*.15,z),Vector3(24.-i*1.175,.16,.122),"tin:414640")
		for y in [5.,8.55,8.86,11.34]:
			var w:float=24. if y>8. else 7.8
			b.box(Vector3(-8 if y<8. else 0,y,z-s*.31),Vector3(w,.195,.23),IRON)
		if s>0:
			b.box(Vector3(1,4.25,z),Vector3(10.,8.5,.2),"tin:444f4e")
			for k in range(27):b.box(Vector3(1,k*.31,z-.17),Vector3(10,.052,.13),"343a39")
		else:
			for x in [-4.23,6.23]:
				b.box(Vector3(x,4.25,z+.4),Vector3(.31,8.49,.41),OXIDE)
				b.box(Vector3(x,1.19,z+.61),Vector3(.23,2.38,.08),"danger:c59143")
			b.box(Vector3(-5.15,4.23,z+.18),Vector3(3.33,8.41,.22),"tin:53625b")
			for i in range(10):b.box(Vector3(-6.58+i*.333,4.23,z+.31),Vector3(.084,8.4,.09),IRON)
			b.box(Vector3(-3.59,4.23,z+.35),Vector3(.16,8.43,.22),"766549")
			for j in range(4):
				b.box(Vector3(-5.12,1.02+2.05*j,z+.414),Vector3(3.28,.098,.154),EDGE)
			b.box(Vector3(-8.97,5.12,z+.384),Vector3(4.05,4.85,.055),"wall:48514d")
			b.sign("06",Vector3(-8.97,5.46,z+.43),2.16,"d4cba8")
			b.sign("重   修   跨",Vector3(-8.97,3.73,z+.43),.35,"cfb165")
func gallery():
	for s in [-1.,1.]:
		var x:float=s*10.26
		b.box(Vector3(x,4.385,0),Vector3(2.64,.218,47.57),"grate:434641")
		b.box(Vector3(s*8.94,4.26,0),Vector3(.22,.31,47.68),"47504b")
		for z in range(-23,24,2):
			b.box(Vector3(s*8.89,5.,z),Vector3(.044,1.08,.044),YELLOW)
			if (z+23)%4==0:
				b.beam(Vector3(s*11.09,3.12,z),Vector3(s*9.08,4.247,z),.123,.105,IRON)
		for y in [4.58,5.03,5.546]:
			b.box(Vector3(s*8.89,y,0),Vector3(.052,.048,47.76),YELLOW)
		for z in [-21,-15,-9,-3,3,9,15,21]:
			b.box(Vector3(s*9.425,4.18,z),Vector3(.51,.17,2.4),DARK)
			b.box(Vector3(s*9.425,4.066,z),Vector3(.36,.066,2.23),"glow:ffdb97")
			b.box(Vector3(s*9.24,4.068,z),Vector3(.058,.085,2.38),"glow:ffddae")
		for z in [-17.,-4.,9.,18.]:
			b.box(Vector3(s*11.125,1.04,z),Vector3(.976,2.03,1.91),"505b54")
			for n in range(3):
				b.box(Vector3(s*10.625,1.04,z-.63+n*.63),Vector3(.06,1.93,.598),EDGE)
				for k in range(5):
					b.box(Vector3(s*10.587,1.535+k*.067,z-.63+n*.63),Vector3(.028,.032,.349),DARK)
				b.box(Vector3(s*10.578,.88,z-.45+n*.63),Vector3(.044,.17,.057),"a8a38e")
	# Glass-fronted timekeeper's office.
	b.box(Vector3(-10.343,5.82,-8.97),Vector3(2.055,2.612,5.46),"wall:4f5e58")
	b.box(Vector3(-9.25,5.987,-8.97),Vector3(.154,1.42,5.37),"glow:734c2b")
	for i in range(10):b.box(Vector3(-9.161,5.987,-11.63+i*.59),Vector3(.124,1.46,.048),DARK)
	for y in [5.275,6.175,6.686]:
		b.box(Vector3(-9.16,y,-8.97),Vector3(.145,.079,5.46),DARK)
	b.box(Vector3(-10.14,7.14,-8.97),Vector3(2.62,.174,5.64),IRON)
	for i in range(21):
		b.box(Vector3(-8.13,.114+i*.216,6.135-i*.286),Vector3(1.52,.074,.306),"grate:545d58")
		if i%4==0:
			b.box(Vector3(-7.411,.638+i*.216,6.135-i*.286),Vector3(.043,1.077,.043),YELLOW)
	for x in [-7.42,-8.855]:
		b.beam(Vector3(x,.04,6.29),Vector3(x,4.43,.311),.16,.165,IRON)
		b.rod(Vector3(x,1.12,6.239),Vector3(x,5.5,.36),.033,YELLOW)

