extends "library/controls/r1-0/module.gd"
## Small installation. Actual values are engraved on the neighbouring readout.
func gauge():
	var marks=20 if kind=="r1" else int(limit)
	var current=roundi(value*marks/limit)
	draw_arc(Vector2.ZERO,68.,deg_to_rad(-225),deg_to_rad(45),96,Color("161710"),3.,true)
	for i in marks+1:
		var d=Vector2.UP.rotated(deg_to_rad(-135.+270.*i/marks))
		var major=kind!="r1" or i%5==0
		var c=Color("f7bc59") if i==current else Color("e2ddba") if major else Color("b9b79e")
		draw_line(d*(59 if major else 66),d*(81 if major else 75),c,4.6 if major else 2.9,true)
		if i==current and kind!="r1":draw_circle(d*85.,3.8,c,true,-1,true)
