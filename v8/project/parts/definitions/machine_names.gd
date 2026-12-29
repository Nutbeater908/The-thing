class_name ThingMachineNames
extends Resource
const Model = preload("machine_definition.gd")

## V8 当前只有一套实装机体。阵营、挂载和装甲变化均沿用同一个机型。
const CURRENT := "generation-i"
## 资源按 chapter.gd 的 SIDES 排列。北方暂时只预留命名格式。
@export var series: PackedStringArray
@export var patterns: PackedStringArray
@export var trial_patterns: PackedStringArray
@export var models: Array[Model] = []

func designation(side: int, number: int, experimental := false) -> String:
    if side < 0 or side >= patterns.size(): return ""
    var pattern := patterns[side]
    if experimental and side < trial_patterns.size() and not trial_patterns[side].is_empty():
        pattern = trial_patterns[side]
    return pattern.replace("{number}", str(number))

func _code(model: Model) -> String:
    return designation(model.origin_side, model.number, model.experimental)

func _label(model: Model) -> String:
    return (_code(model) + " " + model.vehicle_class).strip_edges()

func find(id: String = CURRENT) -> Model:
    var key := id.strip_edges().to_lower()
    if key.is_empty(): return null
    for model in models:
        if not model: continue
        if key == model.model_id.to_lower() or key in model.aliases: return model
        if key == _code(model).to_lower() or key == _label(model).to_lower(): return model
    return null

func display_name(id: String = CURRENT) -> String:
    var model := find(id)
    return _label(model) if model else "未识别机型"

func origin_side(id: String = CURRENT) -> int:
    var model := find(id)
    return model.origin_side if model else -1

func nameplate(id: String = CURRENT) -> String:
    var side := origin_side(id)
    if side < 0 or side >= series.size(): return display_name(id)
    return display_name(id) + "   /   " + series[side]

func hangar_note() -> String:
    var lines := PackedStringArray([nameplate()])
    var side := origin_side()
    for model in models:
        if model and model.origin_side == side and not model.in_service:
            lines.append("同系研发中   " + _label(model) + "（暂不可驾驶）")
    return "\n".join(lines)
