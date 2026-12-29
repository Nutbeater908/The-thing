extends RefCounted
## Single metric plan. X is east, +Z is south. The pad, navigation and the
## deployment plan consume the same footprints. Doors and gaps are real voids.
const SIZE:=Vector2(560.,360.)
const OBJECTIVE:=Vector3(280.,0.,180.)
const TRACKS:=[38.,54.]
const COLORS:={
    "ground":"868d8b","road":"6e7778","track":"515e60",
    "store":"d7d9cf","pit":"a8b1b0","hall":"c2c9c3","cap":"d6c6a4",
    "press":"c5beb1","tower":"afb9b6","metal":"566368",
    "sill":"b8b5a7","wall":"8f9c99"
}

static func spawns(team:int)->Array[Vector3]:
    var x:=110. if team==0 else 450.
    return [Vector3(x,0.,165.),Vector3(x,0.,195.)]

# West footprints: NW corner, width, depth, height, finish, location ID.
# In the east, mirror X alone. Both teams can use both lateral approaches.
# Staggered blast walls at both apron exits force only a short dogleg.
const WEST:=[
    [15,116,62,25,11,"store","01"], [34,229,48,18,8,"hall","02"],
    [41,157,20,46,6,"pit","03"], [62,38,22,67,14,"hall","10"],
    [117,76,80,42,14,"hall","11"], [94,132,19,7,7.2,"pit","04"],
    [121,40,17,6,2.6,"sill",""], [164,63,23,5,2.55,"sill",""],
    [236,35,8,12,4.9,"pit","12"], [119,122,19,6,2.65,"sill",""],
    [177,126,12,5,3.0,"sill",""], [232,91,15,10,4.8,"pit","13"],
    [132,152,36,56,11,"store","21"], [94,221,19,7,7.2,"pit","05"],
    [218,130,24,16,7.5,"store","22"], [218,214,24,16,7.5,"store","23"],
    [202,149,21,10,3.05,"sill",""], [202,201,21,10,3.05,"sill",""],
    [257,151,7,9,2.55,"sill",""], [257,200,7,9,2.55,"sill",""],
    [137,224,28,6,2.65,"sill",""], [164,138,10,6,2.6,"sill",""],
    [142,251,53,51,12.5,"press","31"], [234,255,23,47,10,"press","32"],
    [201,226,12,10,6,"pit","33"], [212,269,9,14,3.05,"sill",""],
    [182,315,32,5,5.5,"pit","34"], [78,277,15,48,9,"press","30"],
    [66,14,52,10,5,"pit",""], [152,12,24,9,8,"pit",""],
    [14,288,26,23,9,"store",""], [110,311,20,17,6,"store",""]
]
const MIDDLE:=[
    [257,60,46,18,7.1,"store","14"],[256,9,48,15,11.8,"hall","15"],
    [271,121,18,28,9.4,"cap","A"], [271,211,18,28,9.4,"cap","A"],
    [265,282,30,19,9.2,"press","35"], [270,251,20,9,6.8,"press","36"],
    [263,327,34,14,6,"pit","37"]
]
const GANTRIES:=[98.,189.,371.,462.]

static func layout()->Dictionary:
    var rows:Array=[]
    # Centre X,Z, extent X,Z, floor level, height, palette key, usage, ID.
    rows.append([280.,180.,560.,360.,-4.,4.,"ground","floor",""])
    for road in [[280.,180.,364.,24.],[105.,180.,18.,305.],[455.,180.,18.,305.],
                 [280.,320.,112.,12.],[212.,181.,16.,99.],[348.,181.,16.,99.]]:
        rows.append(road+[0.,0.,"road","floor",""])
    for z in TRACKS:rows.append([280.,z,392.,4.7,0.,0.,"track","floor",""])
    for facing in 2:
        for item in WEST:_block(rows,item,facing==1)
        rows.append([134.5 if facing==0 else 425.5,94.5,13.,17.,14.,7.,"tower","over",""])
        rows.append([150. if facing==0 else 410.,180.,16.,24.,11.,3.3,"tower","over",""])
    for item in MIDDLE:_block(rows,item,false)
    for x in GANTRIES:
        for z in [28.,69.]:
            rows.append([x,z,2.6,3.,12.,3.,"metal","over",""])
            rows.append([x,z,2.,2.,0.,12.,"metal","solid",""])
        rows.append([x,48.5,2.1,38.,12.75,1.5,"metal","over",""])
    rows.append([280.,-.4,560.,.8,0.,2.8,"wall","edge",""])
    rows.append([280.,360.4,560.,.8,0.,2.8,"wall","edge",""])
    rows.append([-.4,180.,.8,360.,0.,2.8,"wall","edge",""])
    rows.append([560.4,180.,.8,360.,0.,2.8,"wall","edge",""])
    return {"key":"blockout","arena_extent":SIZE,"palette":COLORS,"objects":rows,
        "spots":[[110.,165.,0.,"西部署场"],[450.,195.,180.,"东部署场"],[280.,180.,0.,"调车场"],
                 [196.,54.,0.,"铁路侧线"],[265.,272.,0.,"短厂房"],[181.,191.,0.,"西通道"],[379.,169.,180.,"东通道"]],
        "routes":[{"key":"N","name":"铁路侧线","color":"83b8bb","p":[[105,54],[455,54]]},
                  {"key":"A","name":"调车场","color":"dab578","p":[[175,180],[385,180]]},
                  {"key":"S","name":"短厂房","color":"b5937c","p":[[261,272],[299,272]]}]}

static func _block(rows:Array,item:Array,mirror:bool):
    var cx:float=float(item[0])+.5*item[2]
    if mirror:cx=SIZE.x-cx
    rows.append([cx,float(item[1])+.5*item[3],float(item[2]),float(item[3]),0.,float(item[4]),item[5],"solid",item[6]])
