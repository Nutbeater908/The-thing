extends Node
## Keep the approved mix. One voice per take permits the mechanical tails to overlap.
signal triggered(group: String, sample_id: String)
const GROUPS=preload("takes.gd").GROUPS
var players:Dictionary={}
var _bags:Dictionary={}
var _last:Dictionary={}
var _muted:=false
var _rng:=RandomNumberGenerator.new()

func _ready()->void:
    _rng.randomize()
    var base:String=get_script().resource_path.get_base_dir()
    for group in GROUPS:
        _bags[group]=[]
        for id in GROUPS[group]:
            var voice:=AudioStreamPlayer.new()
            voice.stream=load(base.path_join(id+".wav"))
            voice.name=id
            add_child(voice)
            players[id]=voice

func cue(group:String)->String:
    if _muted:return ""
    if not GROUPS.has(group):
        push_error("Missing field-office group "+group)
        return ""
    var bag:Array=_bags[group]
    if bag.is_empty():
        bag.assign(GROUPS[group])
        for i in range(bag.size()-1,0,-1):
            var k:=_rng.randi_range(0,i)
            var tmp=bag[i]
            bag[i]=bag[k]
            bag[k]=tmp
        if bag.size()>1 and bag.back()==_last.get(group,""):
            var k:=_rng.randi_range(0,bag.size()-2)
            bag[bag.size()-1]=bag[k]
            bag[k]=_last[group]
    var id:String=bag.pop_back()
    _last[group]=id
    players[id].play()
    triggered.emit(group,id)
    return id

func stop_group(group:String)->void:
    for id in GROUPS.get(group,[]):players[id].stop()

func silence()->void:
    for player in players.values():player.stop()

func mute(value:bool)->void:
    _muted=value
    if value:silence()
