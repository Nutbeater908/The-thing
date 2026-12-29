extends RefCounted
## 北河 06 号桥吊。厂房长度沿 Z，桥架横跨 X，小车起升绳轮在 YZ 平面。
## 所有工装落在场景自身的批次里，不依赖 V8 装配代码。
const U := 0.4576043068640646
const PAINT := "bb832d"
const SUN := "d49b43"
const SHADE := "79552b"
const RED := "894633"
const STRIPE := "242725"
const FRAME := "3b4545"
const DARK := "242a2b"
const OIL := "rubber:1d2223"
const CAST := "4b5150"
const ROPE := "steel:75746d"
const WIRE := "rubber:2b2d2d"
const TIN := "steel:aca895"
const BOLT := "steel:7a786c"
const TEXT := "e1d8ba"
const RUST := "734b34"
const GAUGE := 1.19
const TRUCK_X := 10.60
const RAIL_Y := 9.35
const TOP_Y := 10.56
const LIFT_Y := 7.57
const BAR_Y := 6.15

func build(b):
	for s:float in [-1.0,1.0]:
		_runway(b,s)
		_end_truck(b,s)
		_main_girder(b,s)
	_deck(b)
	_cab(b)
	_trolley(b)
	_lift(b)
	_sling(b)

func _runway(b,s:float):
	var x:=s*TRUCK_X
	# Rail on a riveted plate girder, with a tapered knee under each bearing.
	b.box(Vector3(x,8.865,0),Vector3(.115,.72,48),FRAME)
	for y:float in [8.49,9.216]:
		b.box(Vector3(x,y,0),Vector3(.46,.064,48),CAST)
	b.box(Vector3(x,9.276,0),Vector3(.088,.062,48),DARK)
	b.box(Vector3(x,RAIL_Y-.022,0),Vector3(.145,.044,48),BOLT)
	for i in range(-4,5):
		var z:=clampf(float(i)*6.,-23.8,23.8)
		b.box(Vector3(11.04*s,8.36,z),Vector3(1.48,.20,.51),FRAME)
		b.beam(Vector3(11.48*s,7.38,z),Vector3(10.49*s,8.36,z),.235,.31,FRAME)
		b.box(Vector3(11.41*s,7.82,z),Vector3(.07,1.13,.43),CAST)
		b.box(Vector3(x,8.865,z),Vector3(.375,.65,.074),CAST)
		b.box(Vector3(x,8.865,z-.16*signf(z)),Vector3(.18,.625,.34),FRAME)
		for v:float in [8.66,9.06]:
			b.rod(Vector3(x-.082*s,v,z-.17*signf(z)),Vector3(x-.108*s,v,z-.17*signf(z)),.031,BOLT,6)
		if i<4:
			b.box(Vector3(x,8.865,z+3.),Vector3(.37,.65,.057),FRAME)
	for z:float in [-23.6,23.6]:
		b.box(Vector3(x,9.52,z),Vector3(.38,.54,.31),RED)
		b.rod(Vector3(x,9.62,z),Vector3(x,9.62,z-.28*signf(z)),.15,OIL)
	# Busbars on porcelain stand-offs. The trolley is fed by a separate festoon.
	if s<0:
		for y in [8.59,8.76,8.93]:
			b.box(Vector3(-10.24,y,0),Vector3(.041,.039,48),RUST)
		for i in range(-7,8):
			b.box(Vector3(-10.34,8.76,3.*i),Vector3(.097,.52,.055),DARK)
			for y in [8.59,8.76,8.93]:
				b.rod(Vector3(-10.34,y,3.*i),Vector3(-10.256,y,3.*i),.046,"928e7b",8)

func _end_truck(b,s:float):
	var x:=s*TRUCK_X
	b.box(Vector3(x,9.81,0),Vector3(.7,.26,3.95),SHADE)
	for side:float in [-1.,1.]:
		b.box(Vector3(x+side*.287,9.655,0),Vector3(.075,.43,4.09),PAINT)
		var z:=1.52*side
		b.rod(Vector3(x-.155,9.545,z),Vector3(x+.155,9.545,z),.195,CAST,16)
		b.rod(Vector3(x-.335,9.545,z),Vector3(x+.335,9.545,z),.134,RED,12)
		b.rod(Vector3(x-.385,9.545,z),Vector3(x+.385,9.545,z),.074,BOLT,8)
		b.rod(Vector3(x,9.64,1.88*side),Vector3(x,9.64,2.19*side),.16,OIL,12)
		b.box(Vector3(x,9.64,side*1.99),Vector3(.55,.33,.086),RED)
		var m:=Vector3(x-.64*s,9.66,z)
		b.rod(m-Vector3.RIGHT*.25,m+Vector3.RIGHT*.25,.171,RED,12)
		b.box(Vector3(m.x,9.86,z),Vector3(.56,.12,.37),SHADE)
		for j in 6:
			var a:=Vector3(m.x-.19+j*.065,m.y,m.z)
			b.rod(a,a+Vector3.RIGHT*.012,.185,CAST,12)

func _main_girder(b,s:float):
	var z:=s*GAUGE
	b.box(Vector3(0,10.003,z),Vector3(20.75,.78,.303),PAINT)
	b.box(Vector3(0,9.591,z),Vector3(20.9,.098,.54),SHADE)
	b.box(Vector3(0,10.412,z),Vector3(20.92,.07,.506),SUN)
	b.box(Vector3(0,10.47,z),Vector3(20.34,.044,.08),DARK)
	b.box(Vector3(0,TOP_Y-.035,z),Vector3(20.42,.07,.107),BOLT)
	for j:float in [-1.,1.]:
		b.box(Vector3(j*9.86,10.63,z),Vector3(.25,.48,.31),RED)
		b.box(Vector3(j*10.15,10.05,z),Vector3(.87,.43,.45),PAINT)
		b.rod(Vector3(j*9.87,10.71,z),Vector3(j*9.60,10.71,z),.108,STRIPE)
	for j in range(-8,9):
		var x:=float(j)*1.24
		if j not in [-5,0,5]:
			b.box(Vector3(x,10.002,z),Vector3(.048,.742,.465),SHADE)
			b.box(Vector3(x,10.002,z+s*.23),Vector3(.11,.742,.039),SUN)
			for y:float in [9.71,10.31]:
				b.rod(Vector3(x,y,z+s*.247),Vector3(x,y,z+s*.275),.029,SHADE,6)
		if abs(j)==3:
			b.box(Vector3(x,10.002,z-s*.177),Vector3(.34,.718,.042),SUN)
			for k:float in [-1.,1.]:
				for l in 4:
					var p:=Vector3(x+.115*k,9.74+l*.171,z-s*.199)
					b.rod(p,p-Vector3.BACK*s*.016,.024,SHADE,6)
	# Short strokes on rubbed flange edges give the rail some scale up close.
	var random:=RandomNumberGenerator.new()
	random.seed=1037+int(s)
	for i in 38:
		var x:=random.randf_range(-9.99,9.99)
		b.box(Vector3(x,9.627,z+s*.272),Vector3(random.randf_range(.043,.41),random.randf_range(.007,.023),.006),BOLT if i%4==0 else RUST)
	var direction:=0. if s>0 else PI
	b.box(Vector3(0,9.992,z+s*.168),Vector3(2.21,.553,.044),FRAME)
	b.sign("北 河   06",Vector3(0,9.987,z+s*.20),.37,TEXT,direction)
	b.sign("20 t",Vector3(6.2*s,10.,z+s*.18),.414,STRIPE,direction)
	for i in 6:
		b.box(Vector3(-s*6.2-.83+i*.33,10.0,z+s*.157),Vector3(.151,.76,.01),STRIPE,Vector3(0,0,-.45*s))

func _deck(b):
	# Access catwalk at the back with narrow toe boards and tubular rails.
	b.box(Vector3(0,9.626,-1.87),Vector3(20.61,.086,.91),"grate:4b5150")
	b.box(Vector3(0,9.7,-2.31),Vector3(20.65,.198,.04),SHADE)
	for i in range(-8,9):
		var x:=float(i)*1.26
		b.box(Vector3(x,9.537,-1.84),Vector3(.088,.097,.964),DARK)
		b.rod(Vector3(x,9.66,-2.29),Vector3(x,10.707,-2.29),.021,PAINT,8)
	for y:float in [10.139,10.707]:
		b.rod(Vector3(-10.10,y,-2.29),Vector3(10.10,y,-2.29),.023,PAINT,8)
	# Control cable loops, their low points clear of the hoist and maintenance lane.
	for i in 5:
		var x:=-9.81+float(i)*2.39
		b.box(Vector3(x,10.602,-1.397),Vector3(.052,.424,.066),SHADE)
		b.box(Vector3(x,10.796,-1.504),Vector3(.068,.046,.387),PAINT)
	b.box(Vector3(-4.96,10.83,-1.625),Vector3(10.12,.043,.09),DARK)
	for i in 9:
		var x:=-9.35+float(i)*1.01
		b.box(Vector3(x,10.81,-1.625),Vector3(.11,.122,.15),RED)
		if i<8:
			b.cable(Vector3(x,10.808,-1.625),Vector3(x+1.01,10.808,-1.625),.70+.075*cos(float(i)),.026,WIRE)
	for j in 3:
		var x:=-6.2+j*.7
		b.box(Vector3(x,10.092,-1.902),Vector3(.65,.854,.386),FRAME)
		b.box(Vector3(x,10.105,-2.105),Vector3(.60,.759,.04),CAST)
		for k in 4:
			b.box(Vector3(x,10.27+.047*k,-2.128),Vector3(.396,.022,.011),DARK)

func _cab(b):
	# Riveted driver's station and the separate access ladder.
	var x:=-7.78
	var z:=1.605
	b.box(Vector3(x,9.385,z),Vector3(1.99,.178,1.63),SHADE)
	b.box(Vector3(x,9.454,z),Vector3(1.95,.039,1.61),PAINT)
	b.box(Vector3(x,7.35,z),Vector3(1.79,.176,1.53),FRAME)
	b.box(Vector3(x,7.776,z),Vector3(1.728,.736,1.404),PAINT)
	b.box(Vector3(x,8.137,z),Vector3(1.823,.082,1.463),SUN)
	b.box(Vector3(x,8.728,z),Vector3(1.64,1.113,1.352),"glass:455153")
	for j:float in [-1.,1.]:
		b.box(Vector3(x+.84*j,8.529,z),Vector3(.098,1.925,.085),SHADE)
		for s:float in [-1.,1.]:
			b.box(Vector3(x+.84*j,8.495,z+s*.686),Vector3(.088,2.105,.11),PAINT)
			b.box(Vector3(x+.617*j,9.48,z+s*.466),Vector3(.162,.236,.21),CAST)
			b.box(Vector3(x+.396*j,8.73,z+s*.686),Vector3(.042,1.18,.055),SUN)
			b.rod(Vector3(x+.86*j,7.94,z+s*.7),Vector3(x+.86*j,7.62,z+s*.7),.021,TIN)
		b.box(Vector3(x,8.29,z+j*.715),Vector3(1.714,.037,.028),SHADE)
		b.box(Vector3(x,9.226,z+j*.706),Vector3(1.79,.115,.089),PAINT)
		b.box(Vector3(x,9.119,z+j*.677),Vector3(1.57,.045,.013),"887c5a")
		b.box(Vector3(x,8.097,z+j*.727),Vector3(1.798,.035,.018),SHADE)
		b.box(Vector3(x+.861*j,7.556,z),Vector3(.025,.307,.558),SHADE)
		for k in 4:
			b.box(Vector3(x+.88*j,7.45+k*.067,z),Vector3(.049,.038,.449),CAST)
	b.box(Vector3(x,7.758,z+.71),Vector3(.84,.467,.03),RED)
	b.sign("06",Vector3(x,7.765,z+.743),.352,TEXT)
	b.rod(Vector3(x+.57,9.255,z+.843),Vector3(x+.57,9.074,z+.843),.091,DARK)
	b.rod(Vector3(x+.57,9.074,z+.843),Vector3(x+.57,9.014,z+.843),.077,"glow:efa95e")
	# Ladder up to the crossover. First and last steps meet flush with each landing.
	b.box(Vector3(-9.129,7.334,1.69),Vector3(.95,.138,1.32),"grate:4b5150")
	b.box(Vector3(-9.098,9.611,-.041),Vector3(.862,.103,2.275),"grate:4b5150")
	b.box(Vector3(-9.58,8.481,1.91),Vector3(.076,2.243,.098),SHADE)
	b.beam(Vector3(-9.58,9.522,1.91),Vector3(-9.58,9.677,1.36),.098,.098,SHADE)
	for y:float in [7.87,8.31]:
		b.rod(Vector3(-9.58,y,1.1),Vector3(-9.58,y,2.27),.02,SUN,8)
		b.rod(Vector3(-9.58,y,2.27),Vector3(-8.638,y,2.27),.02,SUN,8)
	b.rod(Vector3(-9.58,7.327,1.1),Vector3(-9.58,8.31,1.1),.021,PAINT,8)
	b.rod(Vector3(-9.58,7.327,2.27),Vector3(-9.58,8.31,2.27),.021,PAINT,8)
	for s:float in [-1.,1.]:
		var x1:=-9.12+s*.294
		b.rod(Vector3(x1,7.375,.867),Vector3(x1,10.515,.867),.026,SUN,8)
		b.rod(Vector3(x1,10.515,.867),Vector3(x1,10.515,.42),.026,SUN,8)
		b.rod(Vector3(x1,10.515,.42),Vector3(x1,9.651,.42),.026,SUN,8)
		b.rod(Vector3(x1,7.375,.867),Vector3(x1,7.375,1.098),.025,PAINT,8)
	for i in 8:
		var y:=7.605+i*.275
		b.rod(Vector3(-9.41,y,.867),Vector3(-8.83,y,.867),.019,TIN,8)

func _trolley(b):
	# Four running wheels and open centre for the reeving.
	var wy:=TOP_Y+.142
	for s:float in [-1.,1.]:
		var z:=GAUGE*s
		b.box(Vector3(0,10.885,z),Vector3(2.796,.109,.474),SHADE)
		b.box(Vector3(0,10.719,z+s*.181),Vector3(2.855,.274,.061),PAINT)
		b.box(Vector3(0,10.719,z-s*.181),Vector3(2.855,.274,.061),CAST)
		b.box(Vector3(1.214*s,10.849,0),Vector3(.308,.178,2.306),PAINT)
		b.box(Vector3(.807*s,10.894,0),Vector3(.512,.116,1.973),FRAME)
		for d:float in [-1.,1.]:
			var w:=Vector3(1.15*d,wy,z)
			b.rod(w-Vector3.BACK*.109,w+Vector3.BACK*.109,.142,FRAME,16)
			b.rod(w-Vector3.BACK*.239,w+Vector3.BACK*.239,.107,RED,12)
			b.rod(w-Vector3.BACK*.271,w+Vector3.BACK*.271,.052,BOLT,8)
	# Drum, cheeks, reduction gearbox and finned motor casing.
	var y:=11.245
	b.rod(Vector3(-1.041,y,0),Vector3(1.04,y,0),.082,CAST,12)
	b.rod(Vector3(-.597,y,0),Vector3(.597,y,0),.271,FRAME,24)
	for s:float in [-1.,1.]:
		var x:=.583*s
		b.rod(Vector3(x-.027,y,0),Vector3(x+.027,y,0),.327,RED,20)
		b.box(Vector3(.742*s,11.084,0),Vector3(.262,.339,.44),SHADE)
		b.rod(Vector3(.604*s,y,0),Vector3(.877*s,y,0),.196,PAINT,16)
		for i in 19:
			var start:=(.049+i*.027)*s
			b.rod(Vector3(start,y,0),Vector3(start+.018*s,y,0),.286,ROPE,20)
	b.box(Vector3(-1.045,11.182,.265),Vector3(.309,.446,.736),RED)
	b.rod(Vector3(-1.22,11.244,0),Vector3(-.88,11.244,0),.265,RED,16)
	b.rod(Vector3(-1.253,11.244,0),Vector3(-1.201,11.244,0),.189,CAST,16)
	b.rod(Vector3(-1.223,11.20,.635),Vector3(-.508,11.20,.635),.153,DARK,14)
	b.rod(Vector3(-.705,11.20,.635),Vector3(.342,11.20,.635),.192,CAST,14)
	b.box(Vector3(-.12,11.304,.635),Vector3(.259,.231,.247),RED)
	for i in 12:
		var x:=.321-.082*i
		b.rod(Vector3(x,11.20,.635),Vector3(x-.028,11.20,.635),.207,FRAME,16)
	for x:float in [-.538,.181]:
		b.box(Vector3(x,11.006,.635),Vector3(.107,.127,.34),CAST)

func _lift(b):
	var y:=LIFT_Y
	# Twin sheaves between two cheek plates with a common spindle.
	for s:float in [-1.,1.]:
		var x:=s*.266
		var p:=Vector3(x,y,0)
		for d:float in [-1.,1.]:
			var a:=p+Vector3.BACK*d*.286
			b.rod(a,Vector3(a.x,11.245,a.z),.0158,ROPE,8)
			b.rod(a+Vector3.UP*.056,a+Vector3.UP*.144,.0187,BOLT,8)
			b.rod(a+Vector3.UP*2.853,a+Vector3.UP*2.951,.0196,SHADE,8)
		b.rod(p-Vector3.RIGHT*.079,p+Vector3.RIGHT*.079,.286,CAST,20)
		for d:float in [-1.,1.]:
			var flange:=p+Vector3.RIGHT*d*.057
			b.rod(flange-Vector3.RIGHT*.013,flange+Vector3.RIGHT*.013,.306,FRAME,20)
		var a:=Vector3(.379*s,y,0)
		b.rod(a-Vector3.RIGHT*.037,a+Vector3.RIGHT*.037,.343,PAINT,18)
		b.box(a-Vector3.UP*.19,Vector3(.066,.302,.443),PAINT)
		b.rod(a,a+Vector3.RIGHT*.074*s,.176,SHADE,14)
		b.rod(a,a+Vector3.RIGHT*.092*s,.128,RED,12)
		b.rod(a,a+Vector3.RIGHT*.108*s,.082,TIN,6)
		for i in 8:
			var t:=TAU*i*.125
			var start:=a+Vector3(0,.235*sin(t),.235*cos(t))
			b.rod(start,start+Vector3(.059*s,0,0),.026,SHADE,6)
		# Striped guard across the flanged sheaves.
		var q:=Vector3(0,y-.056,.34*s)
		b.box(q,Vector3(.779,.269,.046),SUN)
		for i in 5:
			b.box(q+Vector3(-.294+i*.147,0,.025*s),Vector3(.071,.271,.008),STRIPE,Vector3(0.,0.,-.454*s))
		for dy:float in [-.133,.133]:
			b.box(q+Vector3(0,dy,.025*s),Vector3(.81,.031,.027),SHADE)
	b.box(Vector3(0,y-.347,0),Vector3(.802,.114,.405),SHADE)
	b.rod(Vector3(0,y-.374,0),Vector3(0,y-.441,0),.154,FRAME,14)
	b.rod(Vector3(0,y-.441,0),Vector3(0,y-.542,0),.11,RED,12)
	b.rod(Vector3(0,y-.445,0),Vector3(0,y-.479,0),.125,BOLT,14)
	# Hook with a sprung latch. Rounded stock is tapered toward its point.
	var curve:=[Vector2(0,7.068),Vector2(-.015,7.013),Vector2(-.085,6.98),Vector2(-.147,6.914),Vector2(-.16,6.846),Vector2(-.138,6.79),Vector2(-.098,6.747),Vector2(-.04,6.727),Vector2(.017,6.729),Vector2(.076,6.753),Vector2(.112,6.798),Vector2(.134,6.852),Vector2(.139,6.894)]
	for i in range(1,curve.size()):
		var from:=Vector3(curve[i-1].x,curve[i-1].y,0)
		var to:=Vector3(curve[i].x,curve[i].y,0)
		var r:=.046 if i<8 else .046-(i-7)*.0055
		var extra:=from.direction_to(to)*r*.42
		b.rod(from-extra,to+extra,r,"82624a" if i<4 else BOLT,10)
	b.beam(Vector3(-.049,6.951,0),Vector3(.134,6.869,0),.022,.042,TIN)
	# Master link on edge relative to the hook.
	var last:=Vector3(0,6.794,0)
	for i in range(1,17):
		var a:=TAU*i/16.
		var p:=Vector3(0,6.652+.142*cos(a),.099*sin(a))
		var extra:=last.direction_to(p)*.007
		b.rod(last-extra,p+extra,.023,TIN,8)
		last=p

func _sling(b):
	# Fabricated spreader. The shorter side of each diagonal is pinned to its own lug.
	var y:=BAR_Y
	b.box(Vector3(0,y,0),Vector3(1.681,.151,.135),PAINT)
	for dy:float in [-1.,1.]:
		b.box(Vector3(0,y+.082*dy,0),Vector3(1.816,.026,.204),SUN if dy>0. else SHADE)
		b.box(Vector3(0,y,.074*dy),Vector3(.53,.139,.02),FRAME)
		b.sign("B H   0 6",Vector3(0,y,.091*dy),.086,TEXT,0.0 if dy>0. else PI)
	for s:float in [-1.,1.]:
		var x:=.837*s
		var top:=Vector3(x*.817,y+.137,0)
		var joint:=Vector3(0,6.525,.023*s)
		var axis:=top.direction_to(joint)
		b.rod(top,joint,.022,ROPE)
		b.rod(top+axis*.053,top+axis*.154,.033,BOLT)
		b.rod(joint-axis*.123,joint-axis*.035,.032,BOLT)
		b.box(Vector3(top.x,y+.113,0),Vector3(.139,.1,.084),RED)
		b.rod(top-Vector3.BACK*.052,top+Vector3.BACK*.052,.063,RED,12)
		b.rod(top-Vector3.BACK*.079,top+Vector3.BACK*.079,.025,TIN,8)
		b.box(Vector3(x,y,0),Vector3(.122,.146,.811),PAINT)
		b.box(Vector3(x,y+.08,0),Vector3(.164,.023,.857),SUN)
		b.box(Vector3(x,y-.08,0),Vector3(.164,.023,.857),SHADE)
		for d:float in [-1.,1.]:
			b.box(Vector3(x,y,d*.398),Vector3(.123,.131,.058),RED)
			var top_pin:=Vector3(x,y-.116,d*.336)
			for k:float in [-1.,1.]:
				b.box(top_pin+Vector3(.046*k,.007,0),Vector3(.016,.084,.069),SHADE)
			b.rod(top_pin-Vector3.RIGHT*.069,top_pin+Vector3.RIGHT*.069,.018,TIN,8)

# These four wires and shackles terminate at M1 lifting eyes. T2 is on
# its feet with the spreader disconnected above it.
func m1_slings(b):
	for s:float in [-1.,1.]:
		for d:float in [-1.,1.]:
			var upper:=Vector3(.837*s,BAR_Y-.116,d*.336)
			var foot:=(Vector3(2.288,2.248,d*.657) if s>0. else Vector3(-2.01,2.993,d*.843))*U+Vector3.UP*7.08*U
			var step:=foot.direction_to(upper)
			# Shackle centres on the existing cabin eye, oriented along the local pin.
			b.rod(foot-Vector3.BACK*.068,foot+Vector3.BACK*.068,.023,BOLT,12)
			for k:float in [-1.,1.]:
				var eye:=foot+Vector3.BACK*.04*k
				b.rod(eye-Vector3.BACK*.01,eye+Vector3.BACK*.01,.037,RED,10)
				b.rod(eye,foot+step*.117,.0165,PAINT,8)
				b.rod(eye+Vector3.BACK*.011*k,eye+Vector3.BACK*.032*k,.024,TIN,6)

			b.rod(foot+step*.105,upper,.0127,ROPE,10)
			b.rod(foot+step*.112,foot+step*.252,.031,CAST,10)
			b.rod(foot+step*.122,foot+step*.151,.034,SUN,10)
			b.rod(foot+step*.219,foot+step*.236,.033,BOLT,10)
			b.rod(upper-step*.105,upper,.026,BOLT,10)


