extends RefCounted
## Data adapter for the shared ZS-6. The atlas is baked from the neutral
## arena meshes in common saddle coordinates. No extra viewport or walker.
const Trial=preload("../../t2/trial.gd")
const Parts=preload("../../t2/fitting.gd")
const HANDS={"weapon_l":"L","weapon_r":"R"}
const ROUNDS={"AP-T":"曳光穿甲弹","AP-AP":"重穿甲弹","AP-FAST":"速射穿甲弹","HEAT":"破甲弹","HE":"高爆弹"}
var connected:=0

func _code(model:String)->String:
	return "T2" if model==Trial.T2 else "M1"

func _arm(build,side:String)->String:
	var weapon=build.weapons.get(side)
	if not weapon:return "空置"
	if weapon.is_pod():return Trial.POD.short_name+(" 高爆" if weapon.primary.high_explosive else " 破甲")
	return weapon.short_name

func _mount(crt,model:String,build,side:String):
	if not build.weapons.has(side):return
	var gun=build.weapons[side]
	var art:String=gun.part_id if gun.is_pod() or gun.is_missile() else Trial.Catalog.player_default.part_id
	crt.add_section(model+"."+side+"."+art,"weapon_"+side.to_lower())

func _whole(crt,model:String,build,legs:Array):
	_mount(crt,model,build,"L")
	crt.add_section(model+".L."+legs[0],"L")
	crt.add_section(model+".bed","bed")
	crt.add_section(model+".cab","cab")
	crt.add_section(model+".R."+legs[1],"R")
	_mount(crt,model,build,"R")
	crt.title=_code(model)+" 连接检测"
	crt.code="SYS"
	crt.rows=[["左挂",_arm(build,"L")],["右挂",_arm(build,"R")],
		["主甲",build.armor.short_name],["腿组",_code(legs[0])+" / "+_code(legs[1])]]

func _weapon(crt,model:String,build,side:String):
	var where:="左挂" if side=="L" else "右挂"
	if not build.weapons.has(side):
		crt.title=where+" 空置"
		crt.add_section(model+".cab","cab")
		crt.rows=[["接口","R04 / R05" if model==Trial.T2 else "R04"],["连接","断开"],
			["左挂",_arm(build,"L")],["右挂",_arm(build,"R")]]
		return
	var gun=build.weapons[side]
	_mount(crt,model,build,side)
	crt.title=where+" "+(Trial.POD.short_name if gun.is_pod() else gun.short_name)
	crt.status=gun.mount_profile.code
	var ammo=gun.primary
	var ammo_type:String=ROUNDS.get(ammo.label,ammo.label)
	var distance="%d M"%gun.effective_range()
	var pen="%d MM"%ammo.penetration(0.)
	if gun.is_pod():
		crt.rows=[["弹种",ammo_type],["初速","%d M/S"%gun.flight_speed],
			["爆炸半径","%.1f M"%ammo.blast_radius] if ammo.high_explosive else ["穿深",pen],["转鼓","%d 发"%gun.round_count]]
	elif gun.is_missile():
		crt.rows=[["弹种",ammo_type],["挂弹","2 枚"],["射程",distance],["穿深",pen]]
	else:
		crt.rows=[["弹种",ammo_type],["射速","%d 发/分"%gun.rpm],["射程",distance],["穿深",pen]]

func sync(crt,kind:String,slot:String,source:String):
	var bay=crt.bay
	var build=bay.outfit_build
	if not build:return
	var pick:Dictionary=bay.selection
	var model:String=pick.model
	var legs:=Parts.slots(pick)
	var drive=build.leg.mobility
	var armor=build.armor
	crt.parts.clear()
	crt.weapon_diagram=null
	crt.code="STK" if source=="stock" else "SET"
	crt.status=_code(model) if slot in Parts.KITS else ""
	connected=legs.size()+build.weapons.size()
	if source=="whole":
		_whole(crt,model,build,legs)
	elif HANDS.has(slot):
		_weapon(crt,model,build,HANDS[slot])
	elif slot in ["L","R","leg_L","leg_R"]:
		var side:=slot.right(1)
		var leg:String=legs[0 if side=="L" else 1]
		crt.add_section(model+"."+side+"."+leg,side)
		crt.title=("左腿 " if side=="L" else "右腿 ")+_code(leg)
		crt.rows=[["前进","%.1f M/S"%drive.forward],["后退","%.1f M/S"%drive.reverse],
			["横移","%.1f M/S"%drive.strafe],["腿甲","%d MM"%build.leg_protection["leg_"+side]]]
	elif slot=="bed":
		crt.add_section(model+".bed","bed")
		crt.title=_code(model)+" 底架"
		crt.rows=[["左髋",_code(legs[0])],["右髋",_code(legs[1])],["回转","%d°/S"%drive.yaw_speed_deg],
			["机舱","独立回转" if model==Trial.T2 else "固定连接"]]
	elif slot in Parts.KITS and build.modules.has(slot):
		var item=build.modules[slot]
		crt.add_section(model+"."+slot,slot)
		crt.title=item.short_name
		crt.rows=[["耐久","%d"%item.points],["极速","%d %%"%roundi(item.speed_factor*100.)],
			["推力","%d %%"%roundi(item.thrust_factor*100.)],["转向","%d %%"%roundi(item.traverse_factor*100.)]]
	elif slot in ["cab","skin","armor"] or kind==armor.part_id:
		crt.add_section(model+".cab","cab")
		crt.title=_code(model)+" "+("机舱" if slot=="cab" else "装甲")
		crt.rows=[["主甲",armor.short_name],["正面","%d MM"%armor.front],
			["侧面","%d MM"%armor.side],["后部","%d MM"%armor.rear]]
	else:
		_whole(crt,model,build,legs)
	crt.queue_redraw()
