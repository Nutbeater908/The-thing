extends RefCounted
## Read the current draft, and delegate actual fitting to the bench transaction.
const Trial=preload("res://showcase/t2/trial.gd")
const ROUNDS=preload("../arena_signal.gd").ROUNDS
const Kit=Trial.Fit
const Fit=preload("../../fit.gd")
const LABEL={Trial.M1:"M1",Trial.T2:"T2"}

static func sheet(slot:String,station)->Dictionary:
	var data:Dictionary=station.selection
	var key:String={"cab":"skin","bed":"ENG"}.get(slot,slot)
	var result:={"code":LABEL[data.model],"active_tab":key,"rows":[],"tabs":[],"note":"点选后预览，确认装配后生效"}
	if key=="stats":
		result.title="整机数据"
		result.build=station.outfit_build
	elif key in Fit.WEAPON_SLOTS:
		_weapons(result,station,key,data)
	elif key in ["L","R"]:
		_legs(result,station,key,data)
	elif key=="model" or key=="skin" or Kit.KITS.has(key):
		_hull(result,station,key,data)
	else:
		return {}
	return result

static func apply_row(slot:String,row:Dictionary,station):
	var key:String=row.get("slot",slot)
	if key=="model":
		station.switch_model(row.id)
	else:
		station.install_from_slot(key,row.id,row.get("explosive",false))

static func ammo_label(gun)->String:
	return ROUNDS.get(gun.primary.label,gun.primary.label)

static func model_label(gun)->String:
	return Trial.POD.short_name if gun.part_id==Trial.POD.part_id else gun.short_name

static func ballistics(gun)->String:
	var ammo=gun.primary
	if ammo.high_explosive:return "爆炸半径 %.1f m   %d m/s"%[ammo.blast_radius,gun.flight_speed]
	var penetration:="穿深 %d mm"%roundi(ammo.penetration(0.))
	if gun.is_missile():return "%s   %d m/s"%[penetration,gun.missile_speed]
	if gun.is_pod():return "%s   %d m/s"%[penetration,gun.flight_speed]
	return "%s   %d 发/分"%[penetration,gun.rpm]

static func _weapons(out:Dictionary,station,key:String,data:Dictionary):
	var hand:="L" if key==Fit.LEFT else "R"
	out.title="左侧武器" if hand=="L" else "右侧武器"
	out.tabs=[[Fit.LEFT,"左挂点"],[Fit.RIGHT,"右挂点"]]
	for id in Trial.options(data.model==Trial.T2):
		if id=="":continue
		for explosive in ([false,true] if id==Trial.POD.part_id else [false]):
			var candidate:=data.duplicate()
			candidate[hand]=id
			Trial.set_explosive(candidate,hand,explosive)
			var gun=Trial.loaded(candidate,hand)
			var title:="%s    /    %s    %s"%[model_label(gun),gun.mount_profile.code,ammo_label(gun)]
			var tip:String=gun.description
			if gun.is_pod():
				tip="%s  ·  %d 发%s，%.0f 发/分"%[gun.display_name,gun.round_count,ammo_label(gun),gun.rpm]
			var active:bool=data[hand]==id and Trial.explosive(data,hand)==explosive
			out.rows.append({"id":id,"title":title,"text":ballistics(gun),"active":active,
				"explosive":explosive,"photo":station.hud.photo(id),"tip":tip})
	var empty:bool=data[hand]==""
	out.rows.append({"id":"","title":"空置" if empty else "卸下武器","text":"保留空挂点","active":empty})

static func _legs(out:Dictionary,station,key:String,data:Dictionary):
	var leg:="leg_"+key
	out.title="双腿联动" if station.paired else Kit.NAMES[leg]
	out.tabs=[["L","左腿"],["R","右腿"]]
	for id in Kit.choices(data,leg):
		var candidate:=data.duplicate()
		for side in (["L","R"] if station.paired else [key]):
			Kit.set_option(candidate,"leg_"+side,id)
		var build=Trial.resolve(candidate)
		var drive=build.leg.mobility
		var text:="%.2f m/s    %.1f °/s    腿甲 %d mm"%[drive.forward,drive.yaw_speed_deg,build.leg_protection[leg]]
		var active:bool=Kit.pick(data,leg)==id and (not station.paired or Kit.slots(data)==[id,id])
		out.rows.append({"id":id,"title":Kit.LEG_NAMES[id],"text":text,"active":active,
			"photo":station.hud.photo("leg_"+LABEL[id].to_lower())})

static func _hull(out:Dictionary,station,key:String,data:Dictionary):
	for category in ["skin","ENG","GEN","BAT","RAD","BUS","FEED"]:
		if category=="FEED" and not station.outfit_build.modules.has("FEED"):continue
		out.tabs.append([category,Kit.NAMES[category]])
	out.tabs.append(["model","机型"])
	if key=="model":
		out.title="切换机型"
		out.note="各机型分别保留装配草稿"
		for id in [Trial.M1,Trial.T2]:
			var build=Trial.resolve(station.draft_for(id))
			out.rows.append({"id":id,"slot":key,"title":Trial.Names.display_name(id),
				"text":build.armor.short_name+"    "+build.weapon_label(true),"active":id==data.model,
				"photo":station.hud.photo("cab_"+LABEL[id].to_lower())})
		return
	out.title=Kit.NAMES[key]
	if key=="FEED" and not station.outfit_build.modules.has(key):
		out.empty="当前挂载无需舱内供弹机"
		out.note=""
		return
	var image:String="cab_"+LABEL[data.model].to_lower() if key=="skin" else key.to_lower()
	for item in Kit.choices(data,key):
		var description:String
		if key=="skin":
			description="正 %d    侧 %d    后 %d mm"%[item.front,item.side,item.rear]
		else:
			description=_module(key,item)
		out.rows.append({"id":item.part_id,"slot":key,"title":item.short_name,"text":description,
			"active":Kit.pick(data,key)==item,"photo":station.hud.photo(image),"tip":item.description})

static func _module(key:String,item)->String:
	var metrics:=PackedStringArray(["耐久 %d"%item.points])
	if key=="BAT":metrics.append("应急 %.1f s"%item.emergency_seconds)
	if key=="RAD":metrics.append("受损保速 %d%%"%roundi(item.damaged_speed_ratio*100))
	for factor in [["速度",item.speed_factor],["加速",item.thrust_factor],["转向",item.traverse_factor]]:
		if is_equal_approx(factor[1],1.):continue
		metrics.append("%s%+d%%"%[factor[0],roundi((factor[1]-1.)*100)])
	if metrics.size()==1:metrics.append("阻穿 %.1f mm"%item.drag_mm)
	return "   ".join(metrics)
