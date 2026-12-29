extends Node
## One DY-47 pass. The host owns the page, balance, and shared audio bank.
signal travel(ratio:float)
signal stamped()
signal finished()

const PERIOD:=1./12.
const ROW:=7
const FLAP_GAP:=.072
enum Step { HIT, CARRIAGE, FEED, STOP, COUNT, DOWN, LIFT, DONE }

var running:bool=false
var _bank
var _counter
var _amount:=0
var _turn:=false
var _step:=Step.HIT
var _due:=0.
var _hits:=0
var _stroke:=0.
var _ratio:=0.
var _marked:=false
var _pass:=0
var _digits:=PackedInt32Array()
var _gap:=0.
var _flip_pending:=false

func configure(audio_bank,flap_counter)->void:
    if running:cancel()
    _bank=audio_bank
    _counter=flap_counter
    process_priority=1 # Sample the counter after its animation step.
    set_process(false)

func begin(amount:int,turn_counter:bool)->void:
    if running:cancel()
    _pass+=1
    _amount=amount
    _turn=turn_counter
    _step=Step.HIT
    _due=.235
    _hits=0
    _stroke=0.
    _ratio=0.
    _marked=false
    running=true
    set_process(true)
    _bank.cue("dy47_feed")
    travel.emit(0.)

func _process(dt:float)->void:
    if not running:return
    if _step==Step.COUNT:
        _count(dt)
        return
    _due-=dt
    _stroke+=dt
    if _due<=0.:
        # Keep the fractional frame, but never replay several strikes at once.
        _due=maxf(_due,-.025)
        match _step:
            Step.HIT:
                _bank.cue("dy47_hit")
                _hits+=1
                _stroke=-_due
                if _hits==2*ROW:
                    _step=Step.STOP
                    _due+=.13
                elif _hits==ROW:
                    _step=Step.CARRIAGE
                    _due+=.105
                else:_due+=PERIOD
            Step.CARRIAGE:
                _bank.cue("dy47_return")
                _step=Step.FEED
                _due+=.2
            Step.FEED:
                _bank.cue("dy47_feed")
                _step=Step.HIT
                _due+=.235
            Step.STOP:
                _bank.cue("dy47_stop")
                _step=Step.DOWN
                _due=.19
                if _turn:_start_counter()
                _advance(1.)
                return
            Step.DOWN:
                _step=Step.LIFT
                _due=.245
                _marked=true
                _bank.cue("stamp_down")
                stamped.emit()
                return
            Step.LIFT:
                _step=Step.DONE
                _due=.135
                _bank.cue("stamp_lift")
                return
            Step.DONE:
                _complete()
                return
    if _hits>0 and _ratio<1.:
        _advance((_hits-1+smoothstep(0.,PERIOD*.82,_stroke))/(2.*ROW))

func _advance(value:float)->void:
    if value>_ratio:
        _ratio=value
        travel.emit(value)

func _start_counter()->void:
    _counter.set_number(_amount,true)
    if not _counter.moving:return
    _step=Step.COUNT
    _digits.resize(_counter._phase.size())
    for i in _digits.size():_digits[i]=_digit(i)
    _flip_pending=false
    _gap=0.

func _digit(i:int)->int:
    # The spring releases just ahead of the displayed leaf seating.
    return posmod(floori(_counter._phase[i]+.30),10)

func _count(dt:float)->void:
    _gap-=dt
    for i in _digits.size():
        var value:=_digit(i)
        if value!=_digits[i]:
            _digits[i]=value
            _flip_pending=true
    if _gap>0.:return
    if _flip_pending:
        _flip_pending=false
        _gap=FLAP_GAP
        _bank.cue("flap_tick")
    elif not _counter.moving:
        _step=Step.DOWN
        _due=.15
        _bank.cue("flap_stop")

func finish_now()->void:
    if not running:return
    var current:=_pass
    set_process(false)
    _bank.silence()
    if _turn:_counter.set_number(_amount,false)
    _advance(1.)
    if not running or current!=_pass:return
    if not _marked:
        _marked=true
        stamped.emit()
    if running and current==_pass:_complete()

func _complete()->void:
    running=false
    set_process(false)
    finished.emit()

func cancel()->void:
    if not running:return
    running=false
    set_process(false)
    _bank.silence()
    if _step==Step.COUNT:_counter.set_number(_amount,false)
