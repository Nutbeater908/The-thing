extends "res://showcase/driver.gd"
# T2 uses the same command and footstep scheduler as M1. The geometry, two
# different leg bind poses, hydraulic pivots and ground contacts are its own.
const BODY:="res://showcase/t2/geometry/body"
# Centre aperture of the three upper prisms, in cabin space. The low
# oblique viewer on the nose is for terrain inspection.
const CabDetails=preload("geometry/furniture.gd")
const LENS:=CabDetails.MAIN
const EYE:=LENS+Vector3(.08,0.,0.)

func t2_chassis()->bool:
    return true

func _ready():
    _assemble(true)
    CabDetails.fit(cabin,steel)

func pose(location:Vector3,yaw:float):
    super.pose(location,yaw)
    eyes=driver_eye(self)

static func driver_eye(rig)->Vector3:
    # AI drivers use the same lens when a human takes over a moving unit.
    var port:Vector3=rig.cabin.transform*EYE
    var smooth_eye:Vector3=rig.to_global(port+Vector3(.41*rig.inertia,rig.standing+.255*rig.heave,.31*rig.shift))
    return smooth_eye.lerp(rig.cabin.to_global(EYE),.105)
