extends Resource
## Playback and contact presentation only. No mobility or gun parameters.
@export_group("空间声学 · F10 对比")
@export var spatial_b:=true
## 露天底声、厂厅底声及局部排气口的总电平。
@export_range(-45.,6.,.5,"suffix:dB") var mill_db:=0.
@export_range(0.,1.5,.05) var foot_width:=1.
@export_range(0.,1.5,.05) var hall_return:=1.
@export_range(0.,1.5,.05) var world_reflections:=1.
@export_group("动力和关节 · 全段循环")
@export var engine_idle:AudioStream
@export var engine_load:AudioStream
@export var generator:AudioStream
@export var joint_move:AudioStream
@export_range(0.02,1.0,0.01,"suffix:s") var rise_s:=.18
@export_range(0.05,2.0,0.01,"suffix:s") var fall_s:=.55
@export_range(0.01,.2,.005,"suffix:s") var servo_s:=.05
@export_range(0.,1.,.01) var pivot_load:=.42
@export_range(0.,1.,.01) var joint_gain:=.69
@export_group("单次声 · 接触与失能")
@export var release:Array[AudioStream]
@export var plant:Array[AudioStream]
@export var settle:AudioStream
@export var brake:AudioStream
@export var engine_cut:AudioStream
@export_range(.05,.16,.005,"suffix:s") var settle_delay:=.09
@export_range(0.,1.5,.01) var plant_gain:=.88
@export_group("混音 · 本机和周围机体")
@export var audio_enabled:=true
@export_range(-40.,0.,.5,"suffix:dB") var pilot_db:=-5.
@export_range(-40.,0.,.5,"suffix:dB") var remote_db:=-9.
@export_range(1200,18000,100,"suffix:Hz") var cabin_cutoff:=5200
@export_range(10.,120.,1.,"suffix:m") var sound_radius:=54.
@export_range(0,8,1) var remote_engines:=4
@export_group("落脚 · 硬质地面")
@export var dust_enabled:=true
@export_range(0.,2.,.05) var dust_gain:=1.
@export_range(5.,100.,1.,"suffix:m") var dust_radius:=36.
@export_range(0.,2.,.05) var cockpit_response:=1.
@export_range(0.,2.,.05) var exterior_response:=.42
