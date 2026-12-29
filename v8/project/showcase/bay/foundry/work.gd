extends RefCounted
## Fixed workshop dressing. +Z points towards the operator of each local station.
const IRON := "363a39"
const FE := "4b5351"
const OIL := "222725"
const RUBBER := "rubber:181b1b"
const TIN := "steel:888a7e"
const NICKEL := "steel:acaa98"
const OLD := "6b5037"
const PAINT := "b88335"
const OXIDE := "834134"
const TEAL := "355754"
const CHALK := "d1c6a8"
const BLUED := "363e45"
const LAMP := "glow:ffe2ab"
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
var shop
var origin := Vector3.ZERO
var axes := Basis.IDENTITY

func build(b) -> void:
	shop = b
	place(Vector3(-4.56,0,-1.16),-.52)
	inspection_steps()
	place(Vector3(-2.86,0,2.67),.82)
	tool_trolley()
	place(Vector3(-3.69,0,2.38),1.91)
	work_light()
	place(Vector3(2.7,0,-3.53),-.31)
	oxy_cart()
	place(Vector3(3.62,0,-3.85),-.71)
	arc_set()
	place(Vector3(-10.39,0,-5.34),PI*.5)
	machine_shop()
	place(Vector3(-6.08,0,-3.23),1.16)
	fitter(true)
	place(Vector3(3.16,0,-9.04),-.89)
	fitter(false)
	shop = null

func place(at:Vector3,yaw:float) -> void:
	origin = at
	axes = Basis(UP,yaw)

func pt(v:Vector3) -> Vector3:
	return origin+axes*v

func box(x:float,y:float,z:float,sx:float,sy:float,sz:float,c:String,ang:=Vector3.ZERO) -> void:
	shop.box(pt(Vector3(x,y,z)),Vector3(sx,sy,sz),c,(axes*Basis.from_euler(ang)).get_euler())

func tube(a:Vector3,end:Vector3,r:float,c:String,n:=8) -> void:
	shop.rod(pt(a),pt(end),r,c,8 if n<=10 else 14)

func strut(a:Vector3,end:Vector3,w:float,d:float,c:String) -> void:
	shop.beam(pt(a),pt(end),w,d,c)

func wire(a:Vector3,end:Vector3,sag:float,r:float,c:String) -> void:
	shop.cable(pt(a),pt(end),sag,r,c)

func lettering(t:String,x:float,y:float,z:float,h:float,c:String=CHALK) -> void:
	shop.sign(t,pt(Vector3(x,y,z)),h,c,axes.get_euler().y)

func wheel(x:float,z:float,r:float) -> void:
	var p:=Vector3(x,r,z)
	tube(p-X*r*.32,p+X*r*.32,r,RUBBER,14)
	tube(p-X*r*.36,p+X*r*.36,r*.67,FE,12)
	for s in [-1.,1.]:
		var axle:Vector3 = p + X*(s*r*.39)
		strut(axle,axle+Vector3(0,r*.92,-r*.42),r*.16,r*.48,TIN)
	tube(p-X*r*.53,p+X*r*.53,r*.24,OIL)
	tube(p+Vector3(0,r*.85,-r*.42),p+Vector3(0,r*1.23,-r*.42),r*.33,IRON)

func hose(points:Array,r:float,c:String) -> void:
	# Rounded bends with a couple of short rigid ends.
	var curve:=Curve3D.new()
	for i in range(points.size()):
		var tangent:Vector3=(points[mini(points.size()-1,i+1)]-points[maxi(i-1,0)])*.15
		curve.add_point(points[i],-tangent,tangent)
	for i in range(points.size()-1):
		var a:=curve.sample(i,0.)
		for j in range(1,5):
			var end:=curve.sample(i,j*.25)
			tube(a,end,r,c,7)
			a=end

func inspection_steps() -> void:
	# Mobile safety stair, rear frame braced to the landing, chain across the open side.
	var y:=2.08
	var end:=2.50
	for side in [-1.,1.]:
		var x:float=side*.461
		for z in [-.45,end-.06]:
			wheel(x,z,.104)
			box(0,.245,z,.98,.064,.075,FE)
		box(x,.268,1.015,.067,.11,3.15,FE)
		box(x,y*.5+.12,-.45,.072,y-.13,.074,TEAL)
		box(x,y*.5+.12,.45,.072,y-.13,.074,TEAL)
		strut(Vector3(x,.27,-.45),Vector3(x,y-.09,.46),.042,.038,FE)
		strut(Vector3(x,.31,1.65),Vector3(x,1.12,.43),.041,.04,TIN)
		var low:=Vector3(x,.27,end)
		var high:=Vector3(x,y-.056,.445)
		strut(low,high,.10,.061,TEAL)
		for z in [-.5,.47]:
			tube(Vector3(x,y-.11,z),Vector3(x,y+.988,z),.024,PAINT)
			tube(Vector3(x,y-.12,z),Vector3(x,y+.06,z),.038,FE)
		for h in [.53,.982]:
			tube(Vector3(x,y+h,-.50),Vector3(x,y+h,.47),.022,PAINT)
			tube(high+UP*(h+.056),low+UP*(h+.05),.024,PAINT)
		for t in [.48,1.]:
			var st:=high.lerp(low,t)
			tube(st,st+UP*1.042,.024,PAINT)
			tube(st-UP*.05,st+UP*.1,.034,IRON)
			tube(st+UP*.98,st+UP*1.03,.029,TIN)
		box(x,y+.04,0,.03,.14,1.04,TEAL)
		strut(Vector3(x,.3,-.45),Vector3(-x,y-.13,-.45),.035,.028,TEAL)
	for h in [y+.52,y+.98]:
		tube(Vector3(-.46,h,-.5),Vector3(.46,h,-.5),.024,PAINT)
	for i in 9:
		var z:=.556+i*.229
		var h:=y-(i+1)*.187
		box(0,h,z,.887,.05,.224,FE)
		box(0,h+.001,z+.112,.89,.049,.011,PAINT if i%4==0 else TIN)
		for j in 3:box(0,h+.028,z-.072+.058*j,.87,.009,.009,TIN)
	box(0,y-.05,0,.976,.09,1.05,TEAL)
	for i in 28:box(0,y,.48-i*.036,.91,.025,.018,TIN)
	wire(Vector3(-.46,y+.86,.45),Vector3(.46,y+.86,.45),.16,.011,OLD)
	box(0,1.632,.457,.7,.31,.032,IRON)
	box(0,1.632,.479,.664,.271,.008,OXIDE)
	lettering("06",0,1.63,.488,.17)
	# Folded work cloth on a rail.
	box(.463,y+.98,.17,.072,.04,.23,"6e3426")
	box(.497,y+.831,.17,.018,.305,.22,"71392b",Vector3(.025,0,.04))
	box(.432,y+.87,.17,.018,.244,.214,"5e322b")

func tool_trolley() -> void:
	for x in [-.377,.38]:
		for z in [-.23,.226]:wheel(x,z,.073)
	box(0,.524,0,.91,.732,.55,OXIDE)
	box(0,.556,.279,.851,.63,.025,OIL)
	for i in 5:
		var h:=.836-i*.099
		if i==4:h=.355
		var travel:=.125 if i==1 else .0
		box(0,h,.292+travel*.5,.838,.251 if i==4 else .087,.034+travel,"93483a")
		box(0,h+(.08 if i==4 else .019),.325+travel,.631,.027,.023,TIN)
	for x in [-.454,.454]:
		box(x,.588,.27,.031,.677,.027,TIN)
		for j in 2:tube(Vector3(x,.768,-.184+j*.345),Vector3(x*1.27,.825,-.184+j*.345),.015,FE)
		tube(Vector3(x*1.27,.825,-.195),Vector3(x*1.27,.825,.175),.016,TIN)
	box(0,.902,0,.958,.045,.582,OIL)
	box(0,.927,0,.91,.012,.551,FE)
	box(.286,.49,.316,.197,.055,.008,"cdb889")
	for i in 4:
		tube(Vector3(-.342+.052*i,.943,-.17),Vector3(-.245+.052*i,.943,.104-.018*i),.011,NICKEL)
		tube(Vector3(-.342+.052*i,.932,-.17),Vector3(-.342+.052*i,.955,-.17),.025,NICKEL,6)
	tube(Vector3(.3,.93,-.13),Vector3(.3,1.049,-.13),.054,"a39168",14)
	tube(Vector3(.3,1.049,-.13),Vector3(.3,1.051,-.13),.047,OIL,14)
	box(.136,.94,.1,.237,.015,.14,"a79672",UP*-.18)
	box(.159,.949,.089,.17,.006,.147,CHALK,UP*-.1)
	box(-.295,.456,-.29,.2,.18,.015,OLD)
	for j in 4:box(.165,.59+j*.056,-.283,.38,.023,.012,"542b26")

func work_light() -> void:
	var p:=Vector3(0,1.88,0)
	for i in 3:
		var f:=Vector3(cos(i*TAU/3),0,sin(i*TAU/3))*.415
		tube(f+UP*.024,UP*.491,.017,TIN)
		tube(f+UP*.021,f*.88+UP*.08,.024,RUBBER)
		tube(f*.58+UP*.22,UP*.196,.012,FE)
	tube(UP*.167,UP*1.17,.035,PAINT)
	tube(UP*1.16,p,.018,TIN)
	tube(UP*1.143,UP*1.22,.04,IRON)
	tube(UP*1.64,UP*1.722,.03,OLD)
	for side in [-1.,1.]:
		var edge:Vector3=p+X*(side*.173)
		strut(p,edge,.023,.029,FE)
		strut(edge,edge+UP*.227,.023,.026,TIN)
		tube(edge+UP*.22,edge+UP*.22+X*side*.04,.028,IRON)
	var head:=p+UP*.22
	var aim:=Vector3(0,.123,.992)
	tube(head-aim*.17,head+aim*.04,.106,FE,16)
	tube(head-aim*.01,head+aim*.084,.141,PAINT,16)
	tube(head+aim*.08,head+aim*.119,.16,IRON,18)
	tube(head+aim*.117,head+aim*.121,.143,LAMP,18)
	for i in [-1,0,1]:
		var start:Vector3=head+aim*.13+UP*i*.072
		tube(start-X*.13,start+X*.13,.006,IRON)
	hose([head-aim*.14,Vector3(-.07,1.66,-.16),Vector3(.02,.09,-.09),Vector3(.28,.024,-.2),Vector3(.39,.02,-.52),Vector3(.02,.021,-.63),Vector3(-.1,.022,-.22)],.012,RUBBER)

func oxy_cart() -> void:
	for s in [-1.,1.]:
		var x:float=s*.328
		var axle:=Vector3(x,.168,-.074)
		tube(axle-X*.039,axle+X*.039,.168,RUBBER,14)
		tube(axle-X*.044,axle+X*.044,.114,FE,12)
		tube(axle-X*.052,axle+X*.052,.04,TIN)
		tube(Vector3(x,.17,-.188),Vector3(x,1.18,-.188),.018,TEAL)
		tube(Vector3(x,1.18,-.188),Vector3(x,1.292,-.361),.019,TEAL)
		tube(Vector3(x,.119,.199),Vector3(x,.01,.199),.023,IRON)
	tube(Vector3(-.33,1.292,-.361),Vector3(.33,1.292,-.361),.018,TIN)
	box(0,.131,.019,.697,.052,.481,TEAL)
	box(0,.213,-.18,.674,.133,.04,TEAL)
	box(0,.87,-.169,.668,.087,.04,TEAL)
	bottle(-.145,1.58,"304947")
	bottle(.145,1.26,"81443a")
	for x in [-.322,.322]:tube(Vector3(x,.86,-.186),Vector3(x,.86,.176),.01,TIN)
	wire(Vector3(-.322,.86,.176),Vector3(.322,.86,.176),.048,.012,TIN)
	for j in 2:
		var h:=1.54 if j==0 else 1.22
		var s:=1. if j==0 else -1.
		var c:="2a3732" if j==0 else "5b2d23"
		var base:=Vector3(-.274*s,h,-.026)
		hose([base,Vector3(-.406*s,h-.144,.014),Vector3(-.46*s,.31,.05),Vector3(-.62*s,.024,.36),Vector3(-.304*s,.018,.82),Vector3(.5*s,.019,.62),Vector3(.734*s,.018,.69),Vector3(.81*s,.019,1.02)],.012,c)
		tube(Vector3(.81*s,.024,1.02),Vector3(.87*s,.024,1.17),.019,"937850")
	for i in 3:
		var center:=Vector3(.42,.69,-.04+i*.012)
		for j in 16:
			var start:float=j*TAU/16.
			var size:=.215+i*.013
			tube(center+Vector3(0,cos(start)*1.31,sin(start))*size,center+Vector3(0,cos(start+TAU/16.)*1.31,sin(start+TAU/16.))*size,.014,RUBBER)

func bottle(x:float,h:float,c:String) -> void:
	var pos:=Vector3(x,.159,.012)
	tube(pos,pos+UP*(h-.46),.131,c,18)
	tube(pos,pos+UP*.082,.14,IRON,14)
	tube(pos+UP*(h-.723),pos+UP*(h-.65),.133,"cfbc96",18)
	for i in 6:
		tube(pos+UP*(h-.462+.02*i),pos+UP*(h-.44+.02*i),.13*sqrt(1.-pow((i+.3)/6.,2.)),c,14)
	var neck:=pos+UP*(h-.344)
	tube(neck,neck+UP*.052,.049,FE)
	tube(neck+UP*.046,neck+UP*.178,.023,"aa8754")
	tube(neck+UP*.151,neck+UP*.174,.06,OXIDE)
	tube(neck+UP*.101,neck+UP*.101+X*signf(x)*.135,.019,"bb9763")
	var gauge:=neck+UP*.136+X*signf(x)*.103
	tube(gauge-Z*.025,gauge+Z*.021,.052,IRON,14)
	tube(gauge+Z*.021,gauge+Z*.023,.046,CHALK,14)
	tube(gauge+Z*.024,gauge+Vector3(.019,.032,.024),.005,IRON)

func arc_set() -> void:
	for x in [-.261,.261]:
		for z in [-.273,.278]:wheel(x,z,.084)
	box(0,.221,0,.652,.075,.812,IRON)
	box(0,.522,0,.627,.548,.742,"586057")
	box(0,.576,.379,.577,.364,.035,IRON)
	for i in 11:
		box(.312,.442+i*.026,0,.019,.009,.477,OIL)
		box(-.312,.442+i*.026,0,.019,.009,.477,OIL)
	for j in [-.161,.11]:
		box(j,.684,.4,.14,.086,.022,TIN)
		box(j,.684,.413,.12,.061,.009,CHALK)
		tube(Vector3(j-.02,.659,.42),Vector3(j,.693,.42),.004,RUBBER)
		tube(Vector3(j,.519,.392),Vector3(j,.519,.446),.047,RUBBER)
		box(j,.51,.447,.018,.05,.012,NICKEL)
	tube(Vector3(-.21,.877,.027),Vector3(.21,.877,.027),.019,OIL)
	for j in [-.21,.21]:tube(Vector3(j,.803,.027),Vector3(j,.877,.027),.021,FE)
	hose([Vector3(.12,.342,.379),Vector3(.237,.258,.524),Vector3(.353,.027,.737),Vector3(.972,.022,.511),Vector3(.884,.022,.052),Vector3(.478,.018,.121),Vector3(.565,.019,.715),Vector3(1.201,.02,.946)],.017,OIL)

func machine_shop() -> void:
	# Main bench, perforated pegboard, angle lamp and shelves.
	box(0,.923,0,3.218,.085,.904,"wood:80603f")
	box(0,.865,0,3.185,.079,.855,FE)
	for x in [-1.50,-.575,.61,1.512]:
		for z in [-.349,.349]:
			box(x,.444,z,.057,.889,.067,TEAL)
			box(x,.02,z,.1,.04,.104,FE)
	box(0,.232,0,3.12,.058,.7,TEAL)
	for x in [-1.03,1.055]:
		box(x,.546,-.038,.81,.575,.713,TEAL)
		for i in 4:
			box(x,.336+i*.136,.345,.776,.121,.044,"44635e")
			box(x,.366+i*.136,.372,.41,.023,.018,TIN)
	box(0,1.68,-.403,3.13,1.56,.056,FE)
	box(-.43,1.64,-.368,1.782,1.14,.021,"766349")
	box(1.042,1.68,-.368,.921,1.25,.028,"293c35")
	for i in 7:
		var h:=1.474+.326*(i%2)
		var x:=.751+i%4*.183
		var tilt:=float((i%3)-1)*.112
		box(x,h,-.338,.17,.249,.004,CHALK if i%3 else "b2a188",Z*tilt)
		for j in 5:box(x,h-.006+.029*j,-.335,.115,.006,.004,OLD,Z*tilt)
		tube(Vector3(x,h+.1,-.319),Vector3(x,h+.1,-.335),.009,OXIDE)
	lettering("工  票",1.038,2.083,-.339,.109)
	for i in 9:
		var x:=-1.218+.177*i
		var h:=2.073-i*.012
		tube(Vector3(x,h,-.322),Vector3(x,h-.57+i*.027,-.322),.023,TIN)
		for h1 in [h,h-.57+i*.027]:
			tube(Vector3(x,h1,-.347),Vector3(x,h1,-.296),.054-i*.002,NICKEL,7)
			tube(Vector3(x,h1,-.298),Vector3(x,h1,-.287),.027-i*.001,OLD,6)
	box(0,2.46,-.303,3.275,.065,.328,TEAL)
	box(-.28,2.407,-.192,1.74,.068,.085,LAMP)
	# Radio, headphones, oily rag, small vice.
	box(-1.092,1.132,.037,.565,.32,.223,"786751")
	box(-1.092,1.13,.153,.523,.278,.022,"b2a288")
	tube(Vector3(-1.216,1.13,.165),Vector3(-1.216,1.13,.172),.104,IRON,16)
	for i in 9:box(-1.216,1.053+i*.018,.177,.17,.003,.004,OLD)
	box(-.961,1.17,.17,.179,.061,.016,OIL)
	for i in 8:box(-1.034+i*.02,1.161,.181,.004,.026,.003,CHALK)
	for x in [-1.012,-.918]:tube(Vector3(x,1.067,.17),Vector3(x,1.067,.202),.027,IRON)
	tube(Vector3(-.855,1.292,-.042),Vector3(-.604,1.793,-.046),.006,TIN)
	box(.963,1.024,.236,.321,.133,.316,TEAL)
	for x in [.851,1.055]:
		box(x,1.123,.29,.108,.149,.254,TEAL)
		box(x,1.203,.29,.102,.046,.29,TIN)
	tube(Vector3(.994,1.094,.265),Vector3(1.285,1.094,.265),.028,TIN)
	tube(Vector3(1.258,.997,.265),Vector3(1.258,1.224,.265),.012,TIN)
	for i in 3:
		box(-.16+i*.226,1.008,.257,.195,.075,.226,OXIDE if i==2 else IRON)
		tube(Vector3(-.7+i*.14,.965,-.05),Vector3(-.7+i*.14,1.165,-.05),.048,OLD)
	for i in 2:locker(-2.09-i*.86)
	press(2.401)
	for i in 3:crate(Vector3(3.451,.258+.522*i,-.011),.98,.50,.775)
	crate(Vector3(3.722,.258,.859),.956,.50,.73)
	crate(Vector3(-3.757,.235,0),.789,.45,.696)
	crate(Vector3(-3.311,.235,.925),.948,.456,.768)

func locker(x:float) -> void:
	box(x,1.041,-.052,.822,2.05,.662,"35534e")
	for j in 2:
		var dx:=x-.194+j*.392
		box(dx,1.043,.286,.38,1.952,.032,"4c675e")
		for i in 6:
			box(dx,1.812-i*.036,.306,.216,.019,.013,OIL)
			box(dx,.299-i*.036,.306,.216,.019,.013,OIL)
		box(dx,1.462,.307,.153,.059,.009,CHALK)
		box(dx+.144,1.05,.334,.023,.17,.034,TIN)

func press(x:float) -> void:
	box(x,.097,0,.97,.194,1.159,TEAL)
	var col:=Vector3(x,.173,-.306)
	tube(col,col+UP*1.898,.164,FE,18)
	for y in [.261,.863,1.72,2.026]:tube(Vector3(x,y,-.306),Vector3(x,y+.081,-.306),.231,TEAL,16)
	box(x,.818,-.009,.372,.201,.76,TEAL)
	box(x,.936,.197,.819,.123,.671,FE)
	for j in 7:box(x-.335+j*.11,1.003,.209,.017,.013,.615,OIL)
	box(x,1.877,.035,.502,.473,1.035,TEAL)
	box(x,2.142,.019,.621,.119,1.16,"466863")
	tube(Vector3(x,1.358,.353),Vector3(x,1.79,.353),.092,NICKEL)
	tube(Vector3(x,1.251,.353),Vector3(x,1.397,.353),.062,IRON)
	tube(Vector3(x,1.081,.353),Vector3(x,1.261,.353),.015,NICKEL)
	tube(Vector3(x+.234,1.753,.261),Vector3(x+.349,1.753,.261),.077,TIN)
	for j in 3:
		var a:=Vector3(x+.328,1.753,.261)
		var end:=a+Vector3(0,cos(TAU*j/3.),sin(TAU*j/3.))*.35
		tube(a,end,.015,NICKEL)
		tube(end-X*.03,end+X*.03,.039,OXIDE)
	wire(Vector3(x-.28,2.091,-.481),Vector3(x-.35,.576,-.372),.342,.016,RUBBER)

func crate(p:Vector3,w:float,h:float,d:float) -> void:
	var c:="wood:565742"
	box(p.x,p.y,p.z,w,h,d,c)
	for i in 4:box(p.x,p.y-h*.3+i*h*.212,p.z+d*.5,w,.008,.005,"3a4032")
	for s in [-.406,.406]:
		box(p.x+w*s,p.y,p.z,.067,h+.013,d+.049,"676348")
		box(p.x,p.y,p.z+d*s,w+.007,h+.019,.026,"343b36")
	box(p.x-.146,p.y+.04,p.z+d*.5,.192,.09,.009,"ada37f")
	box(p.x,p.y+h*.38,p.z+d*.5,w+.01,.047,.018,OLD)

# Two fixed, distant figures, proportioned in metres. One signs an inspection
# sheet, the other strides toward the bay with a heavy tool case at his side.
func sleeve(a:Vector3,e:Vector3,r0:float,r1:float,c:String) -> void:
	for i in 4:
		var f:=i*.25
		tube(a.lerp(e,f-.024),a.lerp(e,f+.274),lerpf(r0,r1,f),c)
	tube(a.lerp(e,.79),a.lerp(e,.87),r1*1.106,c)
	tube(a.lerp(e,.88),a.lerp(e,.94),r1*1.11,c)

func fitter(inspector:bool) -> void:
	var suit:="414956" if inspector else "575646"
	var pale:="525b63" if inspector else "686453"
	var flesh:="9e6b4c"
	var glove:="775135"
	var helmet:="bd8733" if inspector else "c3b899"
	var hip_height:=.914 if inspector else .892
	var lean:=.081 if inspector else .028
	for s in [-1.,1.]:
		var foot:=Vector3(s*.155,.147,s*(.067 if inspector else .269))
		var hip:=Vector3(s*.102,hip_height,0)
		var knee:=Vector3(s*.123,.502,foot.z*.6+.062)
		# Small relief from boot sole, heel, toe cap and gaiter.
		var toe:=foot+Vector3(.035*s,-.061,.153)
		tube(foot-UP*.027,toe,.068,OIL)
		tube(toe-UP*.054,toe+UP*.017,.068,OIL)
		tube(foot-UP*.081,foot+UP*.044,.071,OLD)
		box(foot.x,.061,foot.z+.044,.137,.067,.203,RUBBER,UP*s*.11)
		box(foot.x+.013*s,.021,foot.z+.048,.148,.042,.279,RUBBER,UP*s*.11)
		sleeve(hip,knee,.111,.078,suit)
		sleeve(knee,foot+UP*.047,.089,.063,suit)
		tube(knee-UP*.038,knee+UP*.046,.092,pale)
		tube(foot+UP*.042,foot+UP*.086,.084,suit)
		box(hip.x+s*.081,hip.y-.153,hip.z+.038,.036,.134,.117,pale,Z*(-.081*s))
		tube(Vector3(s*.061,hip_height-.042,0),Vector3(s*.076,1.056,.021),.129,suit)
	# Elliptical jacket from short transverse courses, waist belt and sleeve seams.
	for i in 8:
		var y:=1.048+i*.048
		var u:=i/7.
		var width:=.064+u*.039
		var radius:float=.115+.011*sin(u*PI)-.033*pow(u,5.)
		var center:=Vector3(0,y,.022+u*lean)
		tube(center-X*width,center+X*width,radius,suit,12)
		for s in [-1.,1.]:
			var border:Vector3=center+X*width*s
			tube(border-UP*.028,border+UP*.028,radius*.92,suit,10)
	for x in [-.07,0.,.07]:
		tube(Vector3(x,1.007,.018),Vector3(x,1.051,.018),.133,OLD)
	box(0,1.029,.158,.074,.039,.015,TIN)
	strut(Vector3(0,1.075,.147),Vector3(0,1.375,lean+.148),.014,.011,pale)
	for s in [-1.,1.]:
		box(.082*s,1.279,lean+.115,.103,.102,.024,pale,X*.095)
		box(.082*s,1.314,lean+.134,.113,.034,.021,suit,X*.095)
		var arm:=Vector3(.203*s,1.345,lean)
		var elbow:Vector3
		var hand:Vector3
		if inspector:
			elbow=Vector3(.257*s,1.099,lean+.08)
			hand=Vector3(.123*s,1.128,.424) if s==1. else Vector3(-.012,1.273,.399)
		else:
			elbow=Vector3(.254*s,1.042,.027-s*.084)
			hand=Vector3(.292*s,.754,.067) if s==1. else Vector3(-.231,.839,.382)
		tube(arm-UP*.052,arm+UP*.036,.088,suit)
		sleeve(arm,elbow,.084,.061,suit)
		tube(elbow-UP*.036,elbow+UP*.042,.069,pale)
		var wrist:=elbow.lerp(hand,.84)
		sleeve(elbow,wrist,.071,.046,suit)
		tube(elbow.lerp(hand,.759),wrist,.055,pale)
		tube(wrist,hand,.044,glove)
		tube(hand-UP*.023,hand+UP*.029,.046,glove)
		tube(hand+UP*.015,hand+Vector3(-s*.037,.036,.02),.022,glove)
	var head:=Vector3(0,1.597,lean+(.125 if inspector else .052))
	tube(Vector3(0,1.409,lean),head-UP*.022,.079,flesh)
	tube(Vector3(0,1.397,lean+.015),Vector3(0,1.474,lean+.048),.113,pale)
	# Head pitched towards notes, with brow shaded by the short peak of the helmet.
	var normal:=Vector3(0,.899,.437) if inspector else Vector3.UP
	var front:=Vector3(0,-normal.z,normal.y)
	tube(head-normal*.079,head+normal*.059,.098,flesh,12)
	tube(head-normal*.103+front*.023,head-normal*.064+front*.017,.078,flesh)
	tube(head+front*.095-normal*.007,head+front*.124-normal*.014,.015,flesh)
	tube(head-X*.112,head+X*.112,.026,flesh)
	tube(head-front*.058-normal*.046,head-front*.044+normal*.051,.068,"42332a")
	tube(head+normal*.017,head+normal*.043,.107,OLD,12)
	var cap:=head+normal*.048
	tube(cap+front*.022,cap+front*.022+normal*.012,.133,helmet,14)
	for i in 4:
		tube(cap+normal*(i*.021),cap+normal*(i*.021+.022),.123-.0048*i*i,helmet,14)
	if inspector:
		box(.017,1.168,.441,.272,.029,.318,OLD,X*.541)
		box(.017,1.183,.449,.243,.013,.291,CHALK,X*.541)
		tube(Vector3(.015,1.221,.421),Vector3(-.054,1.319,.332),.005,PAINT)
	else:
		box(.293,.532,.064,.184,.243,.416,"63352c")
		box(.293,.631,.064,.193,.052,.425,IRON)
		for z in [-.012,.159]:tube(Vector3(.293,.646,z),Vector3(.293,.759,z),.013,OIL)
		tube(Vector3(.293,.759,-.012),Vector3(.293,.759,.159),.018,OLD)
