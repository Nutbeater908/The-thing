extends RefCounted
# Reference gaits A and B retain V2. Gait C uses a fixed minimum footfall period.
const NAMES := ["A   原始步态","B   重型跨步","C   大步奔跑"]
# Only B uses this adjustable cadence. A and C are evaluated by the driver.
static func duration(cfg, speed:float, sideways:float, turn:float, transfer:float)->float:
    var pace:=lerpf(cfg.b_slow_seconds,1./cfg.b_rate-transfer,smoothstep(.08,1.,speed))
    pace=minf(pace,lerpf(cfg.b_slow_seconds,cfg.b_side_seconds,smoothstep(.10,1.,sideways)))
    pace=minf(pace,lerpf(cfg.b_slow_seconds,cfg.b_turn_seconds,turn))
    var outer_speed:float=cfg.forward*speed+1.9*turn
    if outer_speed>4.:
        pace=minf(pace,2.25/outer_speed-transfer)
    return maxf(.166,pace-.023*speed*turn)
