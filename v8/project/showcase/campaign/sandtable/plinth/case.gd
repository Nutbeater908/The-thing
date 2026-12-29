extends Node3D

const Parts=preload("res://showcase/campaign/sandtable/transport/casting.gd")
const SEAL:=Color("151716")
const IRON:=Color("4f4b40")
const RIM:=Color("786a54")
const BRASS:=Color("c4a16a")
const LABEL:=Color("dcc693")
const GREEN:=Color("39423a")
const GREEN_LIT:=Color("485141")
const GUN:=Color("262d2b")
const LATCH:=Color("817764")
const BLUE:=Color("38464a")
var steel:ShaderMaterial
var random:=RandomNumberGenerator.new()
func mount(item:Mesh,label:String,at:=Vector3.ZERO,angle:=0.):
    var node:=MeshInstance3D.new()
    node.position=at
    node.rotation.y=angle
    node.mesh=item
    node.name=label
    add_child(node)
    return node

func stud(d,x:float,y:float,z:float,r:=.073):
    var p:=Vector3(x,y,z)
    d.tube(p,p+Vector3.UP*.034,r*1.42,SEAL,12)
    d.tube(p+Vector3.UP*.03,p+Vector3.UP*.054,r*1.23,IRON,12)
    d.tube(p+Vector3.UP*.05,p+Vector3.UP*.072,r*.95,LATCH,10)
    var u:=random.randf_range(-2.5,2.5)
    var dir:=r*.82*Vector3(cos(u),0,sin(u))
    var top:=p+Vector3.UP*.072
    d.beam(top+dir,top-dir,.024,.006,SEAL)

# Mechanical plotter strokes. Each edge carries the same local ruler,
# increasing to the right when read from that edge of the case.
const ENGRAVE:=[
    "207091987929080120",
    "125059",
    "020120709193080999",
    "0080919374447495987909",
    "79700696",
    "9000047495987909",
    "80300208297998957404",
    "009039",
    "24749391702001032405082979989574",
    "19699791702001032494"
]
func numeral(d,digit:int,x:float):
    var path:String=ENGRAVE[digit]
    var last:=Vector3.ZERO
    for i in range(0,path.length(),2):
        var mark:=Vector3(x+(int(path[i])-4.5)*.014,.0008,15.544+.025*int(path[i+1]))
        if i>0:
            var off:=(mark-last).normalized()*.008
            d.beam(last-off,mark+off,.025,.004,LABEL)
        last=mark

func cabinet():
    var d:=Parts.new()
    d.box(0,-.937,0,32.13,.77,32.13,GUN)
    d.box(0,-1.36,0,31.83,.25,31.83,SEAL)
    d.box(0,-1.56,0,31.05,.21,31.05,GREEN)
    d.box(0,-1.71,0,30.85,.15,30.85,SEAL)
    mount(d.finish(steel),"Tray",Vector3(15,0,15))
    d=Parts.new()
    # Section looking south from the centre of the board.
    d.box(0,-.475,15.57,30.1,.91,1.13,GREEN)
    d.box(0,-.51,16.11,30.1,.74,.09,GUN)
    d.box(0,-.101,15.52,30.03,.181,1.06,SEAL)
    for strip in [[15.033,.075,.064,RIM],[15.116,.105,.093,SEAL],[15.16,.051,.083,LATCH],[15.54,.71,.078,GREEN_LIT],[15.91,.04,.092,BRASS],[15.992,.121,.126,GUN],[16.068,.083,.127,IRON],[16.13,.062,.097,GREEN]]:
        d.box(0,-.05,strip[0],30.,strip[2],strip[1],strip[3])
    for strip in [[-.15,.067,.058,IRON],[-.274,.071,.078,SEAL],[-.81,.059,.087,SEAL],[-.906,.084,.091,RIM],[-1.15,.061,.045,IRON]]:
        d.box(0,strip[0],16.113,30.,strip[1],strip[2],strip[3])
    # Brass plotting scale, individual notches and plate sections cast small shadows.
    for i in 151:
        var u:=i*.2-15.
        var l:=.245 if i%5==0 else .119
        d.box(u,-.005,15.212+l*.5,.025 if i%5==0 else .014,.009,l,BRASS if i%5==0 else LABEL)
    for j in range(-3,3):
        var p:=j*5.+2.5
        d.box(p,-.008,15.74,.019,.014,.35,SEAL)
        for side in [-1.,1.]:
            stud(d,p+side*.185,-.008,15.702,.061)
    for j in range(21):
        var p:=-14.+j*1.4
        d.tube(Vector3(p,-.524,16.148),Vector3(p,-.524,16.185),.105,SEAL)
        d.tube(Vector3(p,-.524,16.165),Vector3(p,-.524,16.226),.081,RIM,6)
    for sign_ in [-1.,1.]:
        var x:float=10.62*sign_
        d.box(x,-.558,16.206,2.47,.73,.1,SEAL)
        d.box(x,-.574,16.258,2.38,.63,.07,GREEN_LIT)
        for dx in [-1.,1.]:
            d.box(x+dx,-.54,16.33,.32,.44,.21,IRON)
            d.tube(Vector3(x+dx,-.54,16.296),Vector3(x+dx,-.518,16.72),.084,LATCH)
            d.tube(Vector3(x+dx,-.54,16.364),Vector3(x+dx,-.54,16.45),.115,BRASS)
        d.tube(Vector3(x-1.05,-.518,16.72),Vector3(x+1.05,-.518,16.72),.084,LATCH)
        d.tube(Vector3(x-.68,-.518,16.72),Vector3(x+.68,-.518,16.72),.115,SEAL,14)
        for i in 8:
            d.box(sign_*(4.64+i*.26),-.51,16.16,.135,.38,.076,SEAL)
    # Interlocking reinforced corner.
    d.box(15.572,-.63,15.57,1.174,1.32,1.17,SEAL)
    d.box(15.57,-.09,15.57,1.153,.29,1.151,RIM)
    d.box(15.57,.03,15.57,1.082,.106,1.08,GREEN)
    d.box(15.57,.084,15.57,.69,.007,.035,BRASS)
    d.box(15.57,.084,15.57,.035,.007,.69,BRASS)
    for x in [15.216,15.923]:
        for z in [15.216,15.923]:stud(d,x,.089,z,.092)
    for i in range(1,30,2):
        numeral(d,i/10,i-15.098)
        numeral(d,i%10,i-14.902)
    var piece:=d.finish(steel)
    for side in 4:
        var at:=Vector3(15,0,15)
        var angle:=side*PI*.5
        mount(piece,"Frame",at,angle)

func build(land):
    random.seed=8031
    steel=ShaderMaterial.new()
    steel.shader=preload("enamel.gdshader")
    steel.set_shader_parameter("grit",land.grit)
    cabinet()
    var m:=PlaneMesh.new()
    m.size=Vector2(340,340)
    var mat:=ShaderMaterial.new()
    mat.shader=preload("slab.gdshader")
    mat.set_shader_parameter("grit",land.grit)
    m.material=mat
    mount(m,"Slate",Vector3(15,-1.79,15))
