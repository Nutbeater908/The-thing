extends Control
## Common ink, printing heads and district seal for all three forms.
const INK=Color("152e3c")
const RED=Color("8d2c33")
var serif=SystemFont.new()
var bold=SystemFont.new()
var digits=SystemFont.new()

func _ready():
    mouse_filter=MOUSE_FILTER_IGNORE
    texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    serif.font_names=PackedStringArray(["FangSong","SimSun","Noto Serif CJK SC"])
    serif.font_weight=550
    bold.font_names=PackedStringArray(["SimSun","STSong","Noto Serif CJK SC"])
    bold.font_weight=780
    var body=FontVariation.new()
    body.base_font=serif
    body.variation_embolden=.61
    serif=body
    var title=FontVariation.new()
    title.base_font=bold
    title.variation_embolden=.9
    bold=title
    digits.font_names=PackedStringArray(["Courier New","Consolas"])
    digits.font_weight=700
    digits.fallbacks=[serif]
    material=ShaderMaterial.new()
    material.shader=preload("kit/ink.gdshader")

func line(x,y,w,c=INK,px:=1.):
    draw_line(Vector2(x,y),Vector2(x+w,y),c,px,true)

func stamp(x,y,t,px:=19,c=INK,f=null,align:=0):
    if not f:f=serif
    if align:x-=f.get_string_size(preload("res://content/words.gd").display(t),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*align*.5
    draw_string(f,Vector2(x,y).round(),preload("res://content/words.gd").display(t),HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func crest(p):
    draw_circle(p,21,RED,false,2.,true)
    for j in 16:
        var t=Vector2.RIGHT.rotated(j*PI/8.)
        draw_line(p+17*t,p+22*t,RED,3.7,true)
    var path=PackedVector2Array()
    for v in [[-10,-11],[10,-11],[10,-7],[3,-3],[3,5],[12,8],[12,11],[-12,11],[-12,8],[-3,5],[-3,-3],[-10,-7]]:
        path.append(p+Vector2(v[0],v[1]))
    draw_colored_polygon(path,RED)
