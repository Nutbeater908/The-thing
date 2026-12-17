extends Control
const Inspection = preload("res://scripts/ui/assembly_inspection.gd")
const AirSummary = preload("res://scripts/assembly/air_mobility_summary.gd")
const MovementTrialTuning = preload("res://resources/arena/slice_movement_tuning.tres")
const Store = preload("res://scripts/ui/workstation_store.gd")
const CardData = preload("res://scripts/ui/part_presentation.gd")
const ListCard = preload("res://scenes/ui/components/workstation_list_card.tscn")
const GridCard = preload("res://scenes/ui/components/workstation_grid_card.tscn")
@export var configuration_path := Store.PATH
@onready var view: AssemblyView = %AssemblyView
var mode_grid := false
var selected_category := 0
var library: Array[PartData] = []
var slots: Dictionary = {}
var dialog_mode := "save"
var active_slot := -1
var saved_signature := ""
var pending_action: Callable
var visible_ids: Array[StringName] = []
var _name_loaded := "未命名配置"
var _shown_paint := Vector2i(-1, -1)
var _details_part: PartData

func _ready() -> void:
	preload("res://scripts/foundry/mix.gd").ensure_buses()
	$StationAmbience.bus = "FoundryScore"
	$StationAmbience.stream.loop = true
	$StationAmbience.play()
	tree_exiting.connect($StationAmbience.stop)
	%ConfigName.text = _name_loaded
	library.assign(PartsLibrary.all())
	for preset: Array in AssemblyPalette.PRESETS:
		%PaintPresets.add_item(preset[AssemblyPalette.Preset.LABEL])
	%PaintMenu.pressed.connect(_open_paint_menu)
	%PaintPresets.item_selected.connect(_select_paint_preset)
	%PaintStrength.value_changed.connect(_adjust_paint_strength)
	# Four persistent category buttons cover all six data categories without new widgets.
	%TabA.text = "全部"; %TabB.text = "结构"; %TabC.text = "动力"; %TabD.text = "装备"
	for i in 4:
		var tab := get_node("%Tab" + ["A","B","C","D"][i]) as Button
		tab.pressed.connect(func(): selected_category = i; update_library())
	%ListMode.pressed.connect(func(): mode_grid = false; update_library())
	%GridMode.pressed.connect(func(): mode_grid = true; update_library())
	%Density.item_selected.connect(func(i: int): %Grids.columns = %Density.get_item_id(i); mode_grid = true; update_library())
	%Search.text_changed.connect(func(_text: String): update_library())
	%Order.item_selected.connect(func(_i: int): update_library())
	view.notice.connect(func(text: String): %Info.text = text; refresh_board.call_deferred())
	view.content_changed.connect(refresh_board)
	view.assembly_changed.connect(refresh_board)
	%ConfigName.text_changed.connect(func(_text: String): refresh_board())
	%Undo.pressed.connect(func(): view.cancel_pending(); view.undo(); refresh_board())
	%Redo.pressed.connect(func(): view.cancel_pending(); view.redo(); refresh_board())
	%Save.pressed.connect(func(): open_configuration("save"))
	%Load.pressed.connect(func(): open_configuration("load"))
	%QuickSave.pressed.connect(quick_save)
	%Clear.pressed.connect(func(): confirm_action("清空当前装配？未保存修改会丢失。", clear_configuration))
	%Deploy.pressed.connect(_open_foundry)
	%MovementTrial.pressed.connect(_open_movement_trial)
	%RifleFeedbackTrial.pressed.connect(_open_rifle_feedback_trial)
	%ZoomIn.pressed.connect(func(): change_zoom(1.1))
	%ZoomOut.pressed.connect(func(): change_zoom(1.0/1.1))
	%ConfigurationDialog.get_node("Body/Execute").pressed.connect(execute_configuration)
	%ConfigurationDialog.get_node("Body/Slots").item_selected.connect(func(_i: int): update_slot_summary())
	%ConfirmAction.confirmed.connect(func():
		var action := pending_action
		pending_action = Callable()
		if action.is_valid(): action.call()
	)
	await get_tree().process_frame
	view.pan = view.size * 0.5
	saved_signature = signature()
	update_library()
	refresh_board()
	%Info.text = "点击部件卡片选用 · 工作区点击安装 · R旋转 · 上滚放大/下滚缩小 · 中键平移 · 右键取消/拆除"

func current_assembly() -> Assembly:
	return view.assembly


func _open_foundry() -> void:
	if not view.moving.is_empty():
		%Info.text = "先完成或取消部件移动，再出击"
		return
	view.cancel_pending()
	var mission = load("res://scenes/foundry/foundry.tscn").instantiate()
	mission.enter_from(self)


func _open_movement_trial() -> void:
	if current_assembly().root_index() < 0:
		%Info.text = "先装上机身，再进入移动测试场"
		return
	var trial = load("res://scenes/prototypes/movement_range_2d.tscn").instantiate()
	trial.enter_from(self)


func _open_rifle_feedback_trial() -> void:
	if current_assembly().root_index() < 0:
		%Info.text = "先装上机身，再进入射击测试场"
		return
	var trial = load("res://scenes/prototypes/rifle_feedback_range.tscn").instantiate()
	trial.enter_from(self)


func on_run_finished(message: String) -> void:
	if not $StationAmbience.playing:
		$StationAmbience.play()
	view.queue_redraw()
	view.grab_focus()
	%Info.text = message


func signature() -> String:
	return JSON.stringify({"name":%ConfigName.text,"body":Blueprint.to_dict(view.assembly)})

func dirty() -> bool:
	return signature() != saved_signature

func update_library() -> void:
	for key in ["Lists","Grids"]:
		var container := get_node("%" + key)
		for child in container.get_children():
			container.remove_child(child)
			child.queue_free()
	%Lists.visible = not mode_grid
	%Grids.visible = mode_grid
	%Category.text = ["全部部件","结构部件","核心模块","作业与辅助"][selected_category]
	for i in 4: (get_node("%Tab" + ["A","B","C","D"][i]) as Button).button_pressed = i == selected_category
	var filtered: Array[PartData] = []
	for part in library:
		var match_category := selected_category == 0 or (selected_category == 1 and part.category in [0,2]) or (selected_category == 2 and part.category == 1) or (selected_category == 3 and part.category in [3,4,5])
		var search_text := "%s %s %s" % [part.display_name, CardData.subtype(part), part.description]
		if match_category and (%Search.text.is_empty() or search_text.to_lower().contains(%Search.text.to_lower())): filtered.append(part)
	filtered.sort_custom(func(a: PartData,b: PartData):
		if %Order.selected == 1: return a.mass < b.mass
		return a.display_name.naturalnocasecmp_to(b.display_name) < 0
	)
	visible_ids.clear()
	for part in filtered:
		visible_ids.append(part.id)
		var card = (GridCard if mode_grid else ListCard).instantiate()
		(%Grids if mode_grid else %Lists).add_child(card)
		card.setup(part, view.assembly.palette)
		card.chosen.connect(select_part)
		card.details_requested.connect(show_part)
	%Order.set_item_text(2,"费用占位（按名称）")

func select_part(part: PartData) -> void:
	view.cancel_pending()
	view.held_rotation = 0
	if part.is_tool_part(): view.held_tool = part
	else: view.held = part
	view.grab_focus()
	%Info.text = "选用：%s · 在工作区点击安装，右键取消" % part.display_name
	view.queue_redraw()
	refresh_board()

func show_part(part: PartData) -> void:
	_details_part = part
	%DetailsDialog.title = part.display_name
	%DetailsText.text = CardData.details(part)
	%DetailsPreview.visible = %DetailsPreview.set_part(part, view.assembly.palette)
	%DetailsDialog.popup_centered(Vector2i(480,540))


func _open_paint_menu() -> void:
	if not view.moving.is_empty():
		%Info.text = "先完成或取消部件移动，再调整涂装"
		return
	var button := Rect2i(%PaintMenu.get_global_rect())
	var popup_size := Vector2i(230, 194)
	var viewport_size := Vector2i(get_viewport_rect().size)
	var x := clampi(button.end.x - popup_size.x, 0, maxi(0, viewport_size.x - popup_size.x))
	%PaintPopup.popup(Rect2i(Vector2i(x, button.end.y + 4), popup_size))
	%PaintPresets.grab_focus()


func _select_paint_preset(index: int) -> void:
	var palette: AssemblyPalette = view.assembly.palette
	var strength := 0 if index == 0 else palette.strength
	if index != 0 and palette.preset_index == 0:
		strength = AssemblyPalette.STEP
	_set_paint(index, strength)


func _adjust_paint_strength(value: float) -> void:
	_set_paint(view.assembly.palette.preset_index, roundi(value))


func _set_paint(index: int, strength: int) -> void:
	if not view.moving.is_empty():
		return
	var palette: AssemblyPalette = view.assembly.palette
	if palette.preset_index == index and palette.strength == strength:
		return
	palette.select(index, strength)
	view._record("涂装 · %s · %d%%" % [AssemblyPalette.PRESETS[index][AssemblyPalette.Preset.LABEL], palette.strength])
	refresh_board()


func _sync_paint() -> void:
	var palette: AssemblyPalette = view.assembly.palette
	var key := Vector2i(palette.preset_index, palette.strength)
	if key == _shown_paint:
		return
	_shown_paint = key
	%PaintPresets.select(key.x)
	%PaintStrength.set_value_no_signal(key.y)
	%PaintStrength.editable = key.x != 0
	%PaintStrengthLabel.text = "强度  %d%%" % key.y
	for container: Control in [%Lists, %Grids]:
		for card in container.get_children():
			card.set_palette(palette)
	if _details_part != null and %DetailsDialog.visible:
		%DetailsPreview.visible = %DetailsPreview.set_part(_details_part, palette)
	view.queue_redraw()


func set_group(name: String, lines: PackedStringArray) -> void:
	get_node("Layout/Middle/Stats/Body/Scroll/Groups/" + name).lines = lines

func refresh_board() -> void:
	if not is_node_ready(): return
	_sync_paint()
	var a: Assembly = view.assembly
	var supply := 0.0
	var demand := 0.0
	var endurance := 0.0
	var tool_count := 0
	for i in a.parts.size():
		var p = a.parts[i]
		var data: Array[PartData] = [p.data]
		if p.tool != null: data.append(p.tool); tool_count += 1
		for d in data:
			endurance += d.max_hp
			if d.power > 0: supply += d.power
			else: demand -= d.power
	var structure: Dictionary = Inspection.structure(a)
	var air: Dictionary = AirSummary.evaluate(a)
	var mass: float = air.mass
	var warnings := PackedStringArray()
	for rule in AssemblyRules.check_all(a):
		if not rule.ok: warnings.append(str(rule.detail))
	if air.installed and not air.active: warnings.append(str(air.reason))
	set_group("Core",PackedStringArray(["部件 %d / 工具 %d" % [a.parts.size(),tool_count],"总质量 %.1f（数据单位）" % mass,"供能输出 %.1f" % supply,"供能需求 %.1f" % demand,"供能余量 %+.1f" % (supply-demand)]))
	var movement := PackedStringArray()
	var leg_index := AssemblyBridge.primary_leg_index(a.parts)
	if leg_index >= 0:
		var ground := AssemblyBridge.leg_mobility(a.parts[leg_index].data, MovementTrialTuning, mass)
		movement.append("地面最高速度 %.0f px/s" % ground.speed_limit)
		movement.append("地面加速度 %.0f px/s²" % ground.acceleration)
		movement.append("满速急停约 %.0f ms" % (ground.stop_time * 1000.0))
		movement.append("起跳速度 %.0f px/s" % ground.jump_speed)
	else:
		movement.append("地面性能：未装配有效腿部")
	movement.append_array(PackedStringArray([
		"空中机动：" + ("有效" if air.active else "未生效"),
		"空中加速度 %.0f" % air.acceleration, "空中速度上限 %.0f" % air.speed_limit
	]))
	set_group("Movement", movement)
	var dimensions: Vector2 = structure.bounds.size
	set_group("Structure",PackedStringArray(["接口占用 %d / %d（含工具口）" % [structure.used,structure.total],"逻辑外廓 %.0f × %.0f px（非碰撞）" % [dimensions.x,dimensions.y],"结构耐久合计 %.0f（非生命）" % endurance,"组成：" + str(structure.composition),"机体类型：占位"]))
	set_group("Warnings", warnings if not warnings.is_empty() else PackedStringArray(["当前基础校验通过"]))
	if not warnings.is_empty(): get_node("Layout/Middle/Stats/Body/Scroll/Groups/Warnings").opened = true
	get_node("Layout/TopBar/Margin/Row/Readout").text = "[类型占位]  部件 %d  |  质量 %.1f  |  供能 %+.1f  |  警告 %d%s" % [a.parts.size()+tool_count,mass,supply-demand,warnings.size(),"  *未保存" if dirty() else ""]
	%ZoomValue.text = "%d%%" % roundi(view.zoom*100)

func change_zoom(factor: float) -> void:
	var center := view.size*0.5
	var before := view.screen_to_world(center)
	view.zoom = clampf(view.zoom*factor,view.MIN_ZOOM,view.MAX_ZOOM)
	view.pan = center-before*view.zoom
	view.queue_redraw()
	refresh_board()

func confirm_action(text: String, action: Callable) -> void:
	pending_action = action
	%ConfirmAction.dialog_text = text
	%ConfirmAction.popup_centered(Vector2i(430,180))

func clear_configuration() -> void:
	view.cancel_pending()
	view.assembly = Assembly.new()
	view._record("清空配置")
	view.queue_redraw()
	refresh_board()

func open_configuration(mode: String) -> void:
	var result: Dictionary = Store.read_slots(configuration_path)
	if not result.ok: %Info.text = result.error; return
	slots = result.slots
	dialog_mode = mode
	var selector: OptionButton = %ConfigurationDialog.get_node("Body/Slots")
	selector.clear()
	for i in Store.COUNT:
		var config: Dictionary = slots.get(str(i),{})
		selector.add_item("槽位 %d · %s" % [i+1,str(config.get("name","空"))],i)
	selector.select(active_slot if active_slot >= 0 else 0)
	%ConfigurationDialog.title = "保存配置" if mode == "save" else "载入配置"
	%ConfigurationDialog.get_node("Body/Name").text = %ConfigName.text
	%ConfigurationDialog.get_node("Body/Name").editable = mode == "save"
	%ConfigurationDialog.get_node("Body/Execute").text = "保存到所选槽位" if mode == "save" else "载入所选配置"
	update_slot_summary()
	%ConfigurationDialog.popup_centered(Vector2i(540,350))

func update_slot_summary() -> void:
	var index: int = %ConfigurationDialog.get_node("Body/Slots").selected
	var config: Dictionary = slots.get(str(index),{})
	%ConfigurationDialog.get_node("Body/Summary").text = "空槽位" if config.is_empty() else "名称：%s\n部件数：%d" % [str(config.get("name","")),config.get("blueprint",{}).get("parts",[]).size()]

func execute_configuration() -> void:
	var index: int = %ConfigurationDialog.get_node("Body/Slots").selected
	if dialog_mode == "save":
		if not view.moving.is_empty(): %Info.text = "先完成或取消移动，再保存"; return
		var chosen_name: String = %ConfigurationDialog.get_node("Body/Name").text.strip_edges()
		if chosen_name.is_empty(): %Info.text = "请填写配置名称"; return
		var action := func(): save_slot(index,chosen_name)
		if slots.has(str(index)): confirm_action("覆盖槽位 %d 的配置？" % (index+1),action)
		else: action.call()
	else:
		if not slots.has(str(index)): %Info.text = "所选槽位为空"; return
		var action := func(): load_slot(index)
		if dirty(): confirm_action("载入将替换当前未保存装配，继续？",action)
		else: action.call()

func save_slot(index: int, config_name: String) -> bool:
	var result: Dictionary = Store.read_slots(configuration_path)
	if not result.ok: %Info.text = result.error; return false
	var updated: Dictionary = result.slots
	updated[str(index)] = {"name":config_name,"blueprint":Blueprint.to_dict(view.assembly)}
	var error: Error = Store.save_slots(updated,configuration_path)
	if error != OK: %Info.text = "保存失败：" + error_string(error); return false
	slots = updated
	active_slot = index
	%ConfigName.text = config_name
	saved_signature = signature()
	%ConfigurationDialog.hide()
	%Info.text = "已保存到独立配置槽位 %d" % (index+1)
	refresh_board()
	return true

func quick_save() -> void:
	if active_slot < 0: open_configuration("save"); return
	if not view.moving.is_empty(): %Info.text = "先完成或取消部件移动"; return
	confirm_action("快速保存将覆盖当前槽位 %d，继续？" % (active_slot+1),func(): save_slot(active_slot,%ConfigName.text))

func load_slot(index: int) -> bool:
	var decoded: Dictionary = Store.decode(slots.get(str(index),{}),PartsLibrary.catalog())
	if not decoded.ok: %Info.text = decoded.error; return false
	view.cancel_pending()
	view.assembly = decoded.assembly
	%ConfigName.text = str(slots[str(index)].get("name","未命名配置"))
	active_slot = index
	view.journal.reset(Blueprint.to_dict(view.assembly))
	saved_signature = signature()
	view.queue_redraw()
	%ConfigurationDialog.hide()
	%Info.text = "已载入槽位 %d" % (index+1)
	refresh_board()
	return true
