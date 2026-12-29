extends RefCounted
## Beyond the sliding doors. All dimensions in metres. +Z faces the shop floor.
const IRON := "3f423e"
const RUST := "665348"
const PALE := "b0aa8c"
const BLACK := "282d2b"
var rng := RandomNumberGenerator.new()

func build(b) -> void:
	rng.seed = 845018
	_apron(b)
	_track(b, -35.0)
	_track(b, -43.0)
	_flatcar(b, -5.65, -35.0)
	_cistern(b, 7.25, -43.0)
	_phone_line(b)
	_semaphore(b, 2.75, -37.8)
	_shed(b, -16.3, -64.0, 25.0, 7.2, "a27758")
	_shed(b, 17.2, -60.0, 21.0, 5.6, "967157")
	_water_tank(b, 6.9, -72.0)
	_gantry(b, -18.0, -48.0)
	for x in [-28.,-17.,-6.,5.,16.,27.]:
		var h := rng.randf_range(3.8,7.4)
		b.box(Vector3(x,h*.5,-94),Vector3(10.8,h,11),"796d5c")
		b.box(Vector3(x,h+.22,-94),Vector3(11,.44,11.6),IRON)
		b.box(Vector3(x,h+1,-94),Vector3(8,1.6,2.8),"5d5a4d")
	_stack(b,-12.9,-83.,22.,1.06)
	_stack(b,-9.3,-83.,19.,.91)
	_stack(b,-1.4,-87.,15.9,.86)
	_stack(b,22.,-80.,21.,1.25)
	_tree(b,6.21,-28.69,6.85)
	_tree(b,-8.5,-46.1,8.7)
	_tree(b,4.45,-52.2,6.4)

func _apron(b) -> void:
	b.box(Vector3(0,-.29,-66),Vector3(90,.46,68),"wall:817c6f")
	b.box(Vector3(0,-.26,-28),Vector3(90,.51,8),"floor:a8a596")
	for i in range(-7,8):
		b.box(Vector3(i*4,-.005,-28),Vector3(.027,.006,8),"49483e")
	for z in [-31.68,-28.0]:
		b.box(Vector3(0,-.004,z),Vector3(60,.006,.025),RUST)
	for s in [-1,1]:
		var x:float = 1.+3.75*s
		b.box(Vector3(x,0,-26.94),Vector3(.095,.005,5.7),"cba358")
		b.box(Vector3(x+s*.7,0,-29.8),Vector3(1.48,.005,.08),"bd9959")
		var pole := Vector3(1.+4.63*s,0,-25.4)
		b.rod(pole,pole+Vector3.UP*.83,.079,"d19c3d")
		for y in [.23,.58]:
			b.rod(pole+Vector3.UP*y,pole+Vector3.UP*(y+.15),.081,BLACK)
		b.rod(pole,pole+Vector3.UP*.09,.14,IRON)
	b.box(Vector3(0,-.004,-30.8),Vector3(21,.009,.32),IRON)
	for i in range(-20,21):
		b.box(Vector3(i*.45,.001,-30.8),Vector3(.39,.003,.05),BLACK)

func _track(b,z:float) -> void:
	b.box(Vector3(0,-.03,z),Vector3(84,.072,3.55),"wall:6f685d")
	for i in range(-36,37):
		b.box(Vector3(i*.72,.015,z),Vector3(.255,.074,2.65),["wood:473f39","wood:4e453a","wood:63574a"][rng.randi_range(0,2)])
	for side in [-1.,1.]:
		var rail:float = z+side*.75
		b.box(Vector3(0,.097,rail),Vector3(84,.102,.059),RUST)
		b.box(Vector3(0,.145,rail),Vector3(84,.034,.085),"steel:8d8c7c")
		b.box(Vector3(0,.057,rail),Vector3(84,.016,.153),"514539")

func _running_gear(b,x:float,z:float,paint:String) -> void:
	b.box(Vector3(x,1.,z),Vector3(11.75,.285,2.59),IRON)
	for side in [-1.,1.]:
		var tx:float = x+3.78*side
		for d in [-.86,.86]:
			var w := Vector3(tx+d,.57,z)
			b.rod(w-Vector3.BACK*.92,w+Vector3.BACK*.94,.101,BLACK)
			for s in [-1.,1.]:
				b.rod(w+Vector3.BACK*.672*s,w+Vector3.BACK*.83*s,.406,BLACK,16)
				b.rod(w+Vector3.BACK*.7*s,w+Vector3.BACK*.784*s,.41,"7d796e",16)
			b.box(w+Vector3.BACK*1.04,Vector3(.28,.26,.3),"54504a")
		b.box(Vector3(tx,.635,z+.96),Vector3(2.03,.182,.18),IRON)
		b.box(Vector3(tx,.518,z+.99),Vector3(.75,.086,.18),BLACK)
		for d in [-.24,0.,.24]:
			b.rod(Vector3(tx+d,.545,z+.99),Vector3(tx+d,.865,z+.99),.084,RUST,8)
		b.box(Vector3(x,.974,z+side*1.29),Vector3(11.84,.259,.104),paint)
		b.box(Vector3(x,.878,z+side*1.3),Vector3(11.85,.044,.146),BLACK)
		var mirror:Vector3 = Vector3.RIGHT*side
		for d in [-.85,.85]:
			var end := Vector3(x+side*5.85,.957,z+d)
			b.rod(end,end+mirror*.49,.098,BLACK)
			b.rod(end+mirror*.485,end+mirror*.534,.193,IRON)
	for i in range(-6,7):
		b.box(Vector3(x+i*.905,.982,z+1.362),Vector3(.062,.238,.048),RUST)

func _flatcar(b,x:float,z:float) -> void:
	_running_gear(b,x,z,"655747")
	b.box(Vector3(x,1.151,z),Vector3(11.77,.136,2.76),"wood:8b7354")
	b.box(Vector3(x,1.13,z+1.394),Vector3(11.89,.11,.04),IRON)
	for i in [-4,-2,0,2,4]:
		b.box(Vector3(x+i,1.19,z+1.377),Vector3(.145,.408,.082),"51483e")
	for i in [-3.95,-.45,2.38]:
		var length := 3. if i<0. else 2.02
		var h := 1.56 if i<0. else .84
		var tx:float = x+i
		var base := Vector3(tx,1.225,z)
		b.box(base+Vector3.UP*h*.5,Vector3(length,h,2.28),"wood:6b7057" if i<0. else "wood:8a7554")
		for s in [-1.,1.]:
			var front := base+Vector3.BACK*1.16
			var end := base+Vector3.RIGHT*(length*.5+.025)
			b.box(front+Vector3(length*.46*s,h*.5,0),Vector3(.122,h,.078),"9c8762")
			b.box(end+Vector3(0,h*.5,1.06*s),Vector3(.066,h,.105),"8a795c")
			var y:float = h*.5+(h-.146)*.5*s
			b.box(front+Vector3.UP*y,Vector3(length,.132,.076),"9a835e")
			b.box(end+Vector3.UP*y,Vector3(.065,.13,2.27),"918061")
			var strap:Vector3 = base+Vector3.RIGHT*(length*.28*s)
			b.box(strap+Vector3(0,h*.5,1.207),Vector3(.043,h,.025),BLACK)
			b.box(strap+Vector3(0,h+.01,0),Vector3(.043,.027,2.408),BLACK)
		b.beam(base+Vector3(-length*.41,.16,1.165),base+Vector3(length*.41,h-.16,1.165),.109,.08,"94805b")
		b.box(base+Vector3(length*.5+.04,h*.63,-.4),Vector3(.016,.203,.46),PALE)
	b.sign("BH  46-027",Vector3(x+3.18,1.,z+1.366),.127,"d8cdb3")

func _cistern(b,x:float,z:float) -> void:
	_running_gear(b,x,z,"50433a")
	var c := Vector3(x,2.493,z)
	var rail := "685243"
	b.rod(c-Vector3.RIGHT*4.61,c+Vector3.RIGHT*4.61,1.294,"606a63",24)
	for side in [-1.,1.]:
		var tip:Vector3 = Vector3.RIGHT*side
		b.rod(c+tip*4.596,c+tip*4.8,1.226,"5c685e",24)
		b.rod(c+tip*4.79,c+tip*4.96,1.079,"596358",20)
		b.rod(c+tip*4.95,c+tip*5.087,.848,"576156",20)
		b.rod(c+tip*5.082,c+tip*5.16,.558,"505c50",16)
		b.box(c+Vector3(side*3.12,-1.082,0),Vector3(.61,.47,2.18),IRON)
		b.rod(c+Vector3.UP*1.24+tip*1.34,c+Vector3.UP*2.086+tip*1.34,.042,rail)
	for dx in [-4.51,-3.05,-1.,1.,3.05,4.51]:
		b.rod(c+Vector3.RIGHT*(dx-.054),c+Vector3.RIGHT*(dx+.054),1.33,IRON,24)
	b.rod(c+Vector3.UP*1.256,c+Vector3.UP*1.742,.374,IRON,16)
	b.rod(c+Vector3.UP*1.715,c+Vector3.UP*1.845,.434,rail,16)
	b.rod(c+Vector3(-1.34,2.07,0),c+Vector3(1.34,2.07,0),.039,rail)
	for dx in [-3.53,-2.99]:
		b.rod(c+Vector3(dx,-1.38,1.392),c+Vector3(dx,1.49,1.392),.037,IRON)
		b.rod(c+Vector3(dx,1.49,1.392),c+Vector3(dx,1.22,.384),.038,IRON)
	for i in 9:
		b.rod(c+Vector3(-3.53,-1.1+i*.286,1.392),c+Vector3(-2.99,-1.1+i*.286,1.392),.028,IRON)

func _phone_line(b) -> void:
	var prev := Vector3.ZERO
	for i in range(-2,3):
		var tip := Vector3(-2.57+i*17.8,6.42,-31.86)
		b.rod(Vector3(tip.x,0.,tip.z),tip,.102,"66574a")
		b.rod(Vector3(tip.x,0.,tip.z),tip-Vector3.UP*5.2,.13,"544d43")
		b.box(tip-Vector3.UP*.259,Vector3(1.73,.132,.123),"605143")
		b.box(tip-Vector3.UP*.96,Vector3(1.1,.101,.12),"645645")
		for side in [-1.,1.]:
			b.beam(tip-Vector3.UP*.852,tip+Vector3(.545*side,-.31,0),.052,.052,"5b5041")
		for dx in [-.721,0.,.721]:
			var t:=tip+Vector3(dx,-.037 if dx!=0 else -.765, .139 if dx==0 else 0.)
			b.rod(t-Vector3.UP*.162,t,.057,"69796e",7)
			b.rod(t-Vector3.UP*.056,t,.086,"839082",7)
			if i>-2:
				b.cable(t+prev-tip,t,.689 if dx!=0. else 1.27,.017,BLACK)
		prev=tip

func _semaphore(b,x:float,z:float) -> void:
	var p:=Vector3(x,0,z)
	b.box(p+Vector3.UP*.125,Vector3(.709,.31,.456),"817e73")
	b.rod(p,p+Vector3.UP*4.52,.084,PALE)
	b.rod(p,p+Vector3.UP*1.12,.122,BLACK)
	var pivot:=p+Vector3.UP*4.032
	b.rod(pivot+Vector3.BACK*.05,pivot+Vector3.BACK*.26,.234,IRON)
	b.box(pivot+Vector3(-.644,0,.186),Vector3(1.68,.253,.094),"9e3926")
	b.box(pivot+Vector3(-1.144,0,.19),Vector3(.199,.261,.096),"e2ddbd")
	b.rod(pivot+Vector3.BACK*.259,pivot+Vector3.BACK*.287,.106,"aa4b36",12)
	b.rod(p+Vector3(.327,.21,0),p+Vector3(.327,3.826,0),.029,IRON)
	for i in 13:
		b.rod(p+Vector3(0,.263+i*.288,0),p+Vector3(.343,.263+i*.288,0),.023,IRON)

func _tree(b,x:float,z:float,h:float) -> void:
	var close:=z>-35.
	var foot:=Vector3(x,-.073,z)
	if close:
		# A round planting pit in the apron outside the rail doors.
		b.rod(foot,foot+Vector3.UP*.099,.695,"wall:544637",16)
		for i in 5:
			var a:=TAU*i/5.
			b.rod(foot+Vector3.UP*.372,foot+Vector3(cos(a)*.395,.058,sin(a)*.395),.074,"514338",6)
	var base:=foot
	var phase:=rng.randf_range(0.,TAU)
	for i in 7:
		var a:=phase+2.4*i
		var step:=h*(.172 if i<2 else .062)
		var next:=base+Vector3(cos(a)*.1,step,sin(a)*.086)
		b.rod(base-Vector3.UP*.029,next+Vector3.UP*.028,h*(.022-i*.00236),"51483c",7)
		if i>=1:
			var y:=.33+i*.132+rng.randf_range(-.19,.19)
			var v:=Vector3(cos(a),y,sin(a)).normalized()
			_branch(b,next,v,h*rng.randf_range(.126,.161),h*(.013-.00079*i),3 if close or i<3 else 2)
		base=next
	_branch(b,base,Vector3(.1,.97,.15).normalized(),h*.135,h*.0067,3 if close else 2)

func _branch(b,p:Vector3,axis:Vector3,length_m:float,r:float,depth:int) -> void:
	var cross_axis:=axis.cross(Vector3.FORWARD).normalized().rotated(axis,rng.randf_range(-PI,PI))
	var end:=p+axis*length_m
	var bend:=p.lerp(end,.52)+cross_axis*length_m*rng.randf_range(-.138,.132)
	var bark:="574839" if depth>1 else "604633"
	b.rod(p-axis*r*.45,bend+axis*r*.4,r,bark,6)
	b.rod(bend-axis*r*.18,end,r*.795,bark,6)
	if depth>0:
		var up:=Vector3.UP*.194
		var lead:=(axis+up+cross_axis*rng.randf_range(.14,.57)).normalized()
		var side:=(axis*.64+up-cross_axis*rng.randf_range(.51,1.1)).normalized()
		_branch(b,end,lead,length_m*rng.randf_range(.685,.932),r*.702,depth-1)
		_branch(b,bend.lerp(end,rng.randf_range(.12,.89)),side,length_m*rng.randf_range(.51,.842),r*.552,depth-1)
	else:
		var twig:=end+length_m*(axis*.39+Vector3.UP*.46-cross_axis*.49)
		b.rod(end,twig,.008,"503b2f",6)
		b.rod(bend,bend+length_m*(Vector3.UP*.58+cross_axis*.62),.007,"614736",6)
		# A few remaining leaves, thin enough to read edge-on as a broken line.
		if rng.randf()<.36:
			for k in 3:
				var n:=cross_axis.rotated(axis,k*2.19)
				var c:=end.lerp(twig,k*.45)+n*.029
				var shade:String=["92612b","ba7930","bf8534","966326"][rng.randi_range(0,3)]
				b.rod(c-n*.005,c+n*.005,rng.randf_range(.031,.061),shade,5)

func _shed(b,x:float,z:float,width:float,h:float,brick:String) -> void:
	var front:=Vector3(x,0,z)
	b.box(front+Vector3(0,h*.5,-8),Vector3(width,h,16),"brick:"+brick)
	b.box(front+Vector3(0,.341,.022),Vector3(width,.77,.177),"766c60")
	b.box(front+Vector3(0,h+.105,-8),Vector3(width+.36,.26,16.5),"tin:4e514d")
	b.box(front+Vector3(0,h+1.074,-8),Vector3(width-.29,1.79,7.86),IRON)
	b.box(front+Vector3(0,h+2.,-8),Vector3(width+.2,.21,8.36),"474841")
	b.box(front+Vector3(0,h+1.05,-4.025),Vector3(width-.6,1.22,.12),"87928f")
	b.box(front+Vector3(0,h-.34,.12),Vector3(width+.28,.23,.252),RUST)
	var step:=width/5.
	for i in 6:
		var p:=front+Vector3.RIGHT*step*(i-2.5)
		b.box(p+Vector3(0,h*.5,.086),Vector3(.289,h,.32),"88644d")
		b.box(p+Vector3(0,h+1.08,-3.94),Vector3(.148,1.782,.14),IRON)
		if i==5:break
		p.x+=step*.5
		if i==2:
			b.box(p+Vector3(0,h*.38,.149),Vector3(step-.605,h*.76,.215),"tin:"+IRON)
			b.box(p+Vector3(0,h*.76,.69),Vector3(step,.16,1.38),RUST)
			b.box(p+Vector3(0,h*.38,.28),Vector3(.109,h*.76,.085),BLACK)
		else:
			var grid:=p+Vector3(0,h*.605,.039)
			var tall:=h*.49
			b.box(grid,Vector3(step-.956,tall,.127),"586567" if i%2==0 else "697270")
			for j in range(-2,3):
				b.box(grid+Vector3(j*(step-.956)/6.,0,.087),Vector3(.091,tall,.067),IRON)
			for j in [-1,0,1]:
				b.box(grid+Vector3(0,tall*.25*j,.089),Vector3(step-.947,.079,.076),IRON)
			b.box(grid+Vector3(0,-tall*.5,.075),Vector3(step-.677,.121,.206),RUST)
		for j in 2:
			b.box(p+Vector3((j-.5)*step*.333,h+1.04,-3.935),Vector3(.103,1.36,.075),IRON)
	b.sign("05" if x<0. else "09",front+Vector3(0,h*.841,.24),h*.117,"e1d5b6")

func _stack(b,x:float,z:float,h:float,r:float) -> void:
	for i in 10:
		var radius:=r*(1.13-i*.061)
		var p:=Vector3(x,h*i*.1,z)
		b.rod(p,p+Vector3.UP*(h*.1+.038),radius,"86553d" if i not in [6,8] else "bdac88",12)
		b.rod(p,p+Vector3.UP*.087,radius+.043,"513e34",12)
	var rim:=Vector3(x,h,z)
	b.rod(rim,rim+Vector3.UP*.48,r*.668,"554338",12)

func _water_tank(b,x:float,z:float) -> void:
	var foot:=Vector3(x,0,z)
	var top:=foot+Vector3.UP*9.35
	for side in [-1.,1.]:
		for face in [-1.,1.]:
			var lower:=foot+Vector3(side*1.63,0,face*1.63)
			var upper:=top+Vector3(side*1.285,0,face*1.285)
			b.beam(lower,upper,.178,.178,IRON)
			for k in 3:
				var start:=lower.lerp(upper,k/3.)
				var end:=lower.lerp(upper,(k+1.)/3.)
				end.x=x-(end.x-x)
				b.beam(start,end,.083,.083,IRON)
			b.box(top+Vector3(side*1.511,-.166,0),Vector3(.153,.273,3.49),BLACK)
	b.rod(top-Vector3.UP*.115,top+Vector3.UP*.153,2.103,IRON,16)
	b.rod(top,top+Vector3.UP*3.725,1.816,"6c6754",16)
	for i in 6:
		var p:=top+Vector3.UP*(.25+i*.631)
		b.rod(p,p+Vector3.UP*.065,1.844,IRON,16)
	for i in 6:
		var p:=top+Vector3.UP*(3.721+i*.124)
		b.rod(p,p+Vector3.UP*.135,2.04-i*.369,"4e554f",16)

func _gantry(b,x:float,z:float) -> void:
	var mid:=Vector3(x,0,z)
	for side in [-1.,1.]:
		for s in [-1.,1.]:
			b.beam(mid+Vector3(side*13.,0,s*2.1),mid+Vector3(side*13.,7.78,s*.595),.432,.379,"705549")
		b.box(mid+Vector3(side*13.,1.466,0),Vector3(.387,.369,3.451),IRON)
	for y in [7.67,9.]:
		b.box(mid+Vector3.UP*y,Vector3(29.88,.233,1.453),"76584b")
	for i in 28:
		var base:=mid+Vector3(i-14.,7.67 if i%2==0 else 9.,.566)
		b.beam(base,base+Vector3(1.,1.33 if i%2==0 else -1.33,0),.153,.148,"7f5945")
	var hook:=mid+Vector3(6.31,7.586,0)
	b.box(hook,Vector3(2.68,.72,1.96),RUST)
	for side in [-1.,1.]:
		b.rod(hook+Vector3.RIGHT*side*.66,hook+Vector3(side*.161,-3.22,0),.052,BLACK)
	b.box(hook-Vector3.UP*3.345,Vector3(.68,.48,.493),"93622e")
