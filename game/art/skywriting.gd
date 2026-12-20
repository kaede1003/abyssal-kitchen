extends RefCounted
## A stroke atlas for the seven signatures. Positions are the centers of
## cloud billows, with the baseline at y=12 and descenders below it.
const FONT=preload("res://game/ui/ui.gd").FONT
const STROKES:={
	"k":[[0,0,0,12],[6.4,4,0,8.3,1.8,7.2,6.8,12]],
	"a":[[6.8,4.4,6.8,12],[6.8,6.3,5.1,4.4,3.5,4.1,1.6,4.6,.3,6.2,0,8.2,.4,10,1.7,11.7,3.6,12,5.4,11.3,6.8,9.6]],
	"e":[[.2,8,6.9,8,6.6,6.2,5.4,4.7,3.6,4.1,1.6,4.7,.4,6.2,0,8,.4,10,1.9,11.6,4.1,12,6.5,11.2]],
	"d":[[6.9,0,6.9,12],[6.9,6.6,5.8,5,3.8,4.1,1.9,4.5,.3,6.5,0,8.4,.6,10.4,2,11.7,4,12,5.9,11,6.9,9.3]],
	"y":[[0,4.1,3.8,11.6],[7.3,4.1,2.7,14.1,1.6,15.4,0,15.7]],
	"u":[[0,4,0,9,.5,10.8,1.7,11.7,3.2,12,5,11.4,6.6,9.8],[6.6,4,6.6,12]],
	"L":[[0,0,0,12,7.2,12]],
	"m":[[0,4.2,0,12],[0,6.5,1.6,4.6,3.1,4.1,4.6,4.5,5.9,6,5.9,12],[5.9,6.5,7.6,4.6,9.2,4.1,10.8,4.7,11.9,6.7,11.9,12]],
	"i":[[0,4.5,0,12],[0,.5]],
	"P":[[0,12,0,0,5,0,7,.7,8,2.5,8,4.3,7,6.1,5.2,6.8,0,6.8]],
	"c":[[6.1,5.1,4.2,4.1,2.1,4.4,.6,5.8,0,8,.5,10,2,11.6,4.3,12,6.3,11]],
	"o":[[3.6,4,1.4,4.7,.1,6.7,0,8.8,.8,10.9,2.7,12,4.7,11.9,6.5,10.6,7.1,8.4,6.8,6.3,5.4,4.6,3.6,4]],
	"N":[[0,12,0,0,8.4,12,8.4,0]],
	"r":[[0,4.2,0,12],[0,7.3,1.5,5.2,3.2,4.3,4.7,4.3]],
	"E":[[7.5,0,0,0,0,12,7.7,12],[0,5.8,6.3,5.8]],
	"h":[[0,0,0,12],[0,6.9,1.8,4.7,3.5,4.1,5.3,4.5,6.5,5.9,6.8,7.8,6.8,12]],
	"M":[[0,12,0,0,5.4,8.1,10.8,0,10.8,12]],
	"T":[[0,0,9.4,0],[4.7,0,4.7,12]]}
const CENTER:=Vector2(784,180)
const CREAM:=Color("fffce7")
var slides:Array=[]
var _signature:=""
var _points:=PackedVector2Array()
var _billows:=PackedVector3Array()


func _compose(word:String)->void:
	if _signature==word:return
	_signature=word
	_points.clear()
	var pen:=0.
	for ch in word:
		var width:=0.
		for line in STROKES[ch]:
			var last:=Vector2(line[0],line[1])
			_points.append(last+Vector2(pen,0))
			for j in range(2,line.size(),2):
				var p:=Vector2(line[j],line[j+1])
				width=maxf(width,p.x)
				var n:=ceili(p.distance_to(last)/.61)
				for k in n:_points.append(last.lerp(p,float(k+1)/n)+Vector2(pen,0))
				last=p
		pen+=width+4.1
	var span:=pen-4.1
	var unit:=minf(10.1,602./span)
	for i in _points.size():
		var q:=_points[i]-Vector2(span*.5,6.)
		_points[i]=Vector2(q.x-q.y*.067,q.y)*unit
	_billows.resize(_points.size())


func _word(c:CanvasItem,word:String,age:float,time:float,moving:bool)->void:
	_compose(word)
	var wind:=time if moving else 0.
	var contact:=fposmod(time,24.)-6.68
	var tap:=fposmod(time,24.)-16.12
	for i in _points.size():
		var q:=_points[i]
		var k:=i*4.794
		var j:=sin(k)
		var form:=smoothstep(.04,.76,age-q.x*.00062)
		var release:=smoothstep(3.13,3.95,age+q.x*.00068)
		var u:=(1.-form)+release if moving else 0.
		var p:=CENTER+q
		p.y+=3.3*sin(wind*2.1+q.x*.013)+1.3*j
		p.x+=1.35*cos(k*1.4+wind)
		# A butterfly catches the lower edge. The ripple travels across
		# the word, starting at the letter it actually approached.
		if moving:
			var first:=tap<0.
			var delay:float=(contact if first else tap)-absf(p.x-(950. if first else 898.))*.00116
			if delay>0. and delay<.83:
				p.y-=sin(delay*11.)*exp(-delay*4.3)*23.
		var bank:=Vector2(784.+q.x*.79+76.*j,183.+35.*sin(k*.07)+15.*cos(k*1.3))
		bank.x+=198. if release>0. else -180.
		p=p.lerp(bank,u)
		var r:=(9.5+1.65*sin(k*.63)+.85*cos(k*3.214+wind*2.))*(.98+u*.67)
		_billows[i]=Vector3(roundf(p.x),roundf(p.y),r)
	# Shared shaded underbelly, sunlit cap and high glints. Painting each
	# layer across all letters keeps intersecting strokes continuous.
	var alpha:=smoothstep(0.,.39,age)*(1.-smoothstep(3.49,4.,age))
	if alpha<=0.:return
	for layer in 4:
		var color:Color=[Color("347bc6"),Color("a4caef"),Color("f4f6fb"),CREAM][layer]
		var offset:Vector2=[Vector2(-1,6),Vector2(0,4),Vector2.ZERO,Vector2(1,-3)][layer]
		var scale:float=[1.13,1.1,1.,.77][layer]
		color.a=alpha*(.54 if layer==0 else 1.)
		for puff in _billows:
			c.draw_circle(Vector2(puff.x,puff.y)+offset,puff.z*scale,color)
	for i in range(1,_billows.size(),4):
		var b:=_billows[i]
		c.draw_circle(Vector2(b.x+2.,b.y-b.z*.62),b.z*.51,Color(1.,1.,1.,.83*alpha))


func _line(c:CanvasItem,words:String,y:float,px:int,fade:float,drift:float,tint:Color=CREAM)->void:
	if words=="" or fade<=0.:return
	var text:=L10n.t(words)
	var size:=L10n.fit(FONT,text,836.,px)
	var w:=FONT.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var p:=Vector2(roundf(CENTER.x-w*.5+drift),roundf(y))
	tint.a=fade
	c.draw_string_outline(FONT,p+Vector2(0,2),text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,5,Color(.1,.33,.61,.64*fade))
	c.draw_string(FONT,p,text,HORIZONTAL_ALIGNMENT_LEFT,-1,size,tint)


func paint(c:CanvasItem,elapsed:float,moving:bool)->void:
	# Start the fourth reveal on the upward flight, so the butterfly
	# reaches the formed signature just as the seated chef looks up.
	var phase:=fposmod(elapsed,24.)
	var lead:=.76*smoothstep(12.,15.25,phase)*(1.-smoothstep(16.3,20.,phase))
	var index:=floori((elapsed+lead)/4.)%slides.size()
	var age:=fposmod(elapsed+lead,4.)
	_cirrus(c,phase if moving else 0.)
	var slide:Array=slides[index]
	var fade:=smoothstep(.05,.6,age)*(1.-smoothstep(3.45,3.99,age))
	var drift:=(age-2.)*6. if moving else 0.
	if slide.size()==2:
		_word(c,slide[1],age,elapsed,moving)
		_line(c,slide[0],88,27,fade,drift)
	else:
		_line(c,slide[0],107,25,fade,drift)
		_line(c,slide[1],196,slide[2],fade,drift)
		if slide.size()>3:_line(c,slide[3],261,24,fade,drift)


func _cirrus(c:CanvasItem,phase:float)->void:
	# Little detached wisps at the edges of the clear sky pass behind
	# the writing. Each trail shares the wind, but has its own drift.
	var a:=phase*TAU/24.
	for i in 4:
		var p:Vector2=[Vector2(418,170),Vector2(323,225),Vector2(1206,143),Vector2(1125,253)][i]
		p+=Vector2(37.*sin(a+i),5.*cos(2.*a+i))
		for layer in 2:
			for j in 18:
				var at:=p+Vector2(j*5.-43.,sin(j*.64+a)*2.+2.*layer)
				var r:=(1.+sin(j*.65+i)*.32)*sin(PI*j/18.)*(6. if i%2 else 10.)
				var tint:=Color(.78,.9,1.,.58) if layer==1 else Color(1.,.98,.88,.87)
				c.draw_circle(at,r,tint)
		c.draw_line(p+Vector2(-64,6),p+Vector2(30,5),Color(1.,1.,1.,.69),1.8)
