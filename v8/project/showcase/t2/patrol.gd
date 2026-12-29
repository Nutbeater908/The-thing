extends "../combat/patrol.gd"
const Body=preload("walker.gd")

func t2_chassis()->bool:
    return true

func _ready():
    _assemble(true)
    Body.CabDetails.fit(cabin,steel)

func pose(location:Vector3,yaw:float):
    super.pose(location,yaw)
    eyes=Body.driver_eye(self)
