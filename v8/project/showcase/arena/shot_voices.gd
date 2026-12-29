extends Node3D
## A single arena can include fourteen vehicles plus their wrecks. A stopped
## or disconnected audio device may never emit finished. Keep spatial reports
## and impacts in two bounded pools, independent of the player's direct voice.
const CAPS=[12,20]
var bank:=[[],[]]
var next:=[0,0]

# When WASAPI is suspended, stop() may only enqueue a request. Do not keep
# replacing streams before the mixer has consumed the previous ones. Once
# output resumes, free channels and normal voice-stealing work immediately.
func available(report:bool)->bool:
    var lane:=int(report)
    if bank[lane].size()<CAPS[lane] or AudioServer.get_time_since_last_mix()<.5:return true
    return bank[lane].any(func(v):return not v.playing)

func take(report:bool)->AudioStreamPlayer3D:
    var lane:=int(report)
    var players:Array=bank[lane]
    for voice in players:
        if not voice.playing:return voice
    if players.size()<CAPS[lane]:
        var voice:=AudioStreamPlayer3D.new()
        add_child(voice)
        players.append(voice)
        return voice
    var index:int=next[lane]
    next[lane]=(index+1)%CAPS[lane]
    var reused:AudioStreamPlayer3D=players[index]
    reused.stop()
    return reused
