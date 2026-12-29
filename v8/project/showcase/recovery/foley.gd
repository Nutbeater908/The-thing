extends Node
## WH-08 / BJ-62. A two-character entry is punched as the row changes.
## Registration and ledger writes belong to the station, never to this clock.
const HIT_INTERVAL:=1./16.
const DRUM_STEP:=.074
var bank=preload("kit/audio/v2/bank.gd").new()
var _muted:=false
var _active:=true
var _queue:Array=[]
var _batch:=false
var _drum
var _previous:=0
var _next_click:=0.
var _waiting:=""
var _release:=-1.

func _ready():
    # Advance older events before the station creates this frame's new events.
    process_priority=-1
    add_child(bank)

func _schedule(delay:float,group:String):
    _queue.append([delay,group])

func _process(dt:float):
    if not _active or _muted:return
    if not _queue.is_empty():
        var event:Array=_queue[0]
        event[0]-=dt
        if event[0]<=0.:
            bank.cue(event[1])
            _queue.pop_front()
            # Do not collapse multiple mechanical actions onto a single slow frame.
            if not _queue.is_empty():_queue[0][0]+=maxf(event[0],-.015)
    _track_counter(dt)

func selected():
    if _active:bank.cue("marker_set")

func field_mark():
    bank.cue("marker_set")

func load_sheet():
    if _active:bank.cue("bj62_feed")

func line(more:bool):
    if not _active or _muted:return
    _queue.clear()
    bank.cue("bj62_hit")
    _schedule(HIT_INTERVAL,"bj62_hit")
    # The preprinted fields form a single run. Return the carriage once after
    # a batch, instead of replaying full line feeds on each 160 ms step.
    if more:
        _batch=true
        return
    if _batch:
        _schedule(.06,"bj62_return")
        _schedule(.15,"bj62_feed")
        _schedule(.17,"bj62_stop")
    else:
        _schedule(.13,"bj62_stop")
    _batch=false

func total(counter):
    # Follow the visible ones drum, including when a second order interrupts its roll.
    if not _active or _muted:return
    _drum=counter
    _previous=posmod(floori(counter._phase[-1]),10)
    _release=-1.

func _track_counter(dt:float):
    if _drum==null:return
    _next_click=maxf(0.,_next_click-dt)
    var now:=posmod(floori(_drum._phase[-1]),10)
    if now!=_previous:
        if now<_previous:_waiting="drum_carry"
        elif _waiting.is_empty():_waiting="drum_tick"
        _previous=now
    if _next_click<=0. and not _waiting.is_empty():
        bank.cue(_waiting)
        _waiting=""
        _next_click=DRUM_STEP
        _release=.116
    elif not _drum.moving and _waiting.is_empty():
        _release-=dt
        if _release<=0.:
            bank.cue("drum_stop")
            _drum=null

func stop_feed():
    _queue.clear()
    _batch=false
    _drum=null
    _next_click=0.
    _waiting=""
    _release=-1.
    bank.silence()

func accept():
    if _active:bank.cue("relay_ack")

func seal():
    if not _active or _muted:return
    bank.cue("stamp_down")
    _schedule(.265,"stamp_lift")

func tear():
    if not _active or _muted:return
    stop_feed()
    bank.cue("paper_tear")

func mute(value:bool):
    _muted=value
    if value:stop_feed()
    bank.mute(value)

func set_active(value:bool):
    _active=value
    if not value:stop_feed()
