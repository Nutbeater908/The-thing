extends Resource
## Presentation only. Visibility, damage and shooting belong to combat.
@export_group("受击 · 方位提示")
@export_range(0.,1.5,.05) var cockpit_gain:=1.
@export_range(0.,1.5,.05) var chase_gain:=.68
@export_range(0.,1.,.05) var zoom_gain:=.52
@export_range(.08,.65,.01,"suffix:s") var decay:=.34
@export_group("受击 · 舱内声")
@export var audio_enabled:=true
@export_range(-30.,0.,.5,"suffix:dB") var hit_db:=-1.5
@export_range(-20.,0.,.5,"suffix:dB") var outside_db:=-5.
@export_range(0.,1.,.05) var directionality:=.78
@export_range(.01,.12,.005,"suffix:s") var rattle_delay:=.04
@export_range(.01,.10,.001,"suffix:s") var breach_rattle_delay:=.028
@export_range(.15,.50,.01,"suffix:s") var rattle_interval:=.32
@export_range(.03,.18,.005,"suffix:s") var chips_delay:=.065
@export var stop:Array[AudioStream]
@export var glance:Array[AudioStream]
@export var breach:Array[AudioStream]
@export var rattle:Array[AudioStream]
@export var chips:Array[AudioStream]
