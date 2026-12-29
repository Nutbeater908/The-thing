extends RefCounted
## Prepare a quote against the selected account, then commit all changes together.
const Fit=preload("../../fit.gd")
const Supply=preload("../../../career/supply.gd")
const Session=preload("../../../career/session.gd")
var ledger
var machine:=0

func _init(window):
	if not window.has_meta(Session.ACCOUNT):
		Session.select_run(window,Session.drill_company(),false)
	ledger=window.get_meta(Session.ACCOUNT)
	machine=clampi(window.get_meta("fleet_index",0),0,ledger.fleet.size()-1)

func actual()->Dictionary:
	var slots=ledger.fleet[machine].slots
	var state=Fit.START.duplicate(true)
	state.cab.plate=slots.armor if slots.armor!="" else "original"
	for key in ["bed","L","R",Fit.LEFT,Fit.RIGHT]:
		var parent=Fit.PORTS[key].parent
		if slots[key]!="" and state.has(parent):
			state[key]={"part":slots[key],"parent":parent,"socket":key,"pitch":0}
	return state

func quote(proposed:Dictionary)->Dictionary:
	var before=ledger.fleet[machine].slots
	var change={"stock":ledger.stock.duplicate(),"slots":before.duplicate(),"bill":{},"cost":0,"edits":0,"returned":[],"error":"","ip":ledger.ip}
	for s in ["cab","armor","bed","L","R",Fit.LEFT,Fit.RIGHT]:
		var id=proposed.get(s,{}).get("part","")
		if s=="armor":id=proposed.get("cab",{}).get("plate",before.armor)
		if id!="" and id not in Supply.slot_ids(s):
			change.error="该腿仅供试装"
			return change
		if proposed.get(s,{}).get("pitch",0)!=0:
			change.error="实装须使用标准髋角"
			return change
		if before[s]==id:continue
		change.edits+=1
		change.slots[s]=id
		if before[s]!="":
			change.stock[before[s]]+=1
			change.returned.append(before[s])
	for s in change.slots:
		var id=change.slots[s]
		if before[s]==id or id=="":continue
		if change.stock[id]>0:
			change.stock[id]-=1
			# 同一单中拆下后装到另一侧的实物不计入净归库。
			change.returned.erase(id)
		else:
			var price=ledger.price(id)
			if price<=0:
				change.error="缺件不可订购"
				return change
			change.bill[id]=change.bill.get(id,0)+1
			change.cost+=price
	if change.cost>ledger.ip:change.error="工业点不足"
	return change

func submit(proposed:Dictionary,signed:Dictionary)->bool:
	if signed.is_empty():return false
	var check=quote(proposed)
	if check!=signed or check.error!="" or not check.edits:return false
	var after=ledger._snapshot()
	after.ip-=check.cost
	after.stock=check.stock
	after.fleet[machine].slots=check.slots
	return ledger._commit(after)
