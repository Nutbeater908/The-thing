extends RefCounted
## Stencilled aisle numbers. One small, mipmapped mask for the whole yard.
## Cell 0 is unpainted steel, 1 is blank concrete, 39 is the objective.
const GLYPHS:=[
    [14,27,27,27,27,27,14], [4,12,28,12,12,12,30],
    [30,3,3,14,24,24,31], [30,3,3,14,3,3,30],
    [3,7,15,27,31,3,3], [31,24,24,30,3,3,30],
    [14,24,24,30,27,27,14],[31,3,6,6,12,12,12],
    [14,27,27,14,27,27,14],[14,27,27,15,3,3,14]
]
static func code(label:String,finish:String)->int:
    if finish=="metal":return 0
    return 39 if label=="A" else label.to_int()+1

static func atlas()->Image:
    var image:=Image.create(512,200,false,Image.FORMAT_R8)
    image.fill(Color.BLACK)
    for serial in range(2,40):
        var base:=Vector2i(serial%8*64,floori(serial/8.)*40+6)
        if serial==39:
            for y in 28:
                var w:=5+floori(y*.36)
                var row:=base+Vector2i(32-w,y)
                image.fill_rect(Rect2i(row,Vector2i(2*w,1)),Color.WHITE)
                if (y>5 and y<15) or y>20:
                    image.fill_rect(Rect2i(row+Vector2i(6,0),Vector2i(2*w-12,1)),Color.BLACK)
        else:
            _mark(image,base+Vector2i(9,0),floori((serial-1)/10.))
            _mark(image,base+Vector2i(35,0),(serial-1)%10)
    image.generate_mipmaps()
    return image

static func _mark(image:Image,origin:Vector2i,digit:int):
    for y in 7:
        for x in 5:
            if GLYPHS[digit][y]&(16>>x):
                image.fill_rect(Rect2i(origin+Vector2i(x,y)*4,Vector2i(4,4)),Color.WHITE)
    if digit in [0,4,6,8,9]:
        image.fill_rect(Rect2i(origin+Vector2i(9,0),Vector2i(2,24)),Color.BLACK)
