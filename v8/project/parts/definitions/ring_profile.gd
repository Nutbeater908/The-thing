extends Resource
@export_group("机舱水平回转")
@export_range(1.,360.,1.,"suffix:°/s") var rate:=165.
@export_range(1.,2500.,5.,"suffix:°/s²") var acceleration:=760.
@export_group("静止时底架跟随起始角与回正角")
@export_range(5.,175.,1.,"suffix:°") var stationary_start:=55.
@export_range(0.,45.,1.,"suffix:°") var stationary_rest:=14.
