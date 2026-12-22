class_name BullAIDebug
extends CanvasLayer
# F3 overlay for the bull AI: the player's action as the bull reads it, the prediction, the score of each
# option and the move it chose. Development aid only.

var panel:=PanelContainer.new()
var text:=Label.new()
var observed:="idle"
var history:Array[String]=[]

func _ready():
	layer=60
	var box=StyleBoxFlat.new()
	box.bg_color=Color(0,0,0,.72)
	box.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel",box)
	panel.position=Vector2(12,58)
	add_child(panel)
	text.add_theme_font_size_override("font_size",14)
	text.add_theme_color_override("font_color",Color("f4e9cf"))
	panel.add_child(text)
	visible=OS.get_environment("VV_AI_DEBUG")=="1"

func _unhandled_key_input(e):
	if e.pressed and not e.echo and e.keycode==KEY_F3 and OS.is_debug_build():
		visible=not visible
		get_viewport().set_input_as_handled()

func note_action(a:String):
	if a!=observed:
		history.push_front(a)
		if history.size()>4:history.pop_back()
	observed=a

func refresh(brain,on_hump:bool):
	if not visible or brain==null:return
	var cur=BullMoveset.current(brain)
	var phase="hump" if on_hump else "foot"
	var L:PackedStringArray=[]
	L.append("BULL AI  [F3]   state %s   phase %s"%[brain.st,phase])
	if not BullMoveset.errors.is_empty():L.append("DATA ERRORS: "+"; ".join(BullMoveset.errors))
	var tac=brain.tactics
	L.append("traits  bold %.2f  cunning %.2f  intelligent %.2f   rage %.2f  tired %.2f   reaction %.2f s   difficulty %s"%[
		tac.traits.bold,tac.traits.cunning,tac.traits.intelligent,tac.rage,tac.tired,tac.delay,str(tac.T.get("difficulty",""))])
	L.append("player now: %s   bull sees: %s     last: %s"%[observed,tac.perceived," > ".join(history)])
	var pr:Dictionary=brain.predicted()
	var keys=pr.keys()
	keys.sort_custom(func(x,y):return pr[x]>pr[y])
	var parts:PackedStringArray=[]
	for a in keys:parts.append("%s %.0f%%"%[a,100.0*float(pr[a])])
	L.append("predicted: "+"  ".join(parts))
	if cur.id!="":
		var tm=BullMoveset.timing(cur.id,phase)
		var aim=("  aimed "+("right" if cur.side>0 else "left")) if bool(BullMoveset.move(cur.id).get("sided",false)) else ""
		L.append("MOVE  %s  %s%s   windup %.2f  active %.2f  recovery %.2f"%[cur.id.to_upper(),cur.part,aim,tm.windup,tm.active,tm.recovery])
	else:
		L.append("MOVE  (none: %s)"%brain.act)
	# Payoff of every move usable in this phase against what the player is doing now.
	L.append("payoff vs '%s':"%observed)
	var rows=[]
	for id in BullMoveset.moves():
		if not phase in BullMoveset.move(id).get("phase",[]):continue
		var v=BullMoveset.payoff(id,observed,cur.side if id==cur.id else 1.0)
		rows.append([id,v])
	rows.sort_custom(func(x,y):return (x[1] if not is_nan(x[1]) else -9.0)>(y[1] if not is_nan(y[1]) else -9.0))
	var line:PackedStringArray=[]
	for r in rows:line.append("%s %s"%[r[0],"--" if is_nan(r[1]) else "%+.1f"%r[1]])
	L.append("  "+"   ".join(line))
	# Last tactical pick: expected payoff vs prediction, trait fit, mood, recent use, cost, noise.
	if not tac.last.is_empty():
		L.append("tactics (%s):   move   ev  persona  mood  repeat  cost  noise  = total"%tac.last.phase)
		var tr:Array=tac.last.rows.duplicate()
		tr.sort_custom(func(x,y):return x.total>y.total)
		for r in tr:
			L.append("  %-7s %s %+.2f  %+.2f  %+.2f  %.2f  %.2f  %+.2f  = %+.2f"%[r.id,("R" if r.side>0 else "L"),r.ev,r.persona,r.mood,r.repeat,r.cost,r.noise,r.total])
		L.append("tactical choice: %s %s"%[tac.last.chosen,("right" if tac.last.side>0 else "left")])
	# Decision model scores (movement and attacks, attacks include the tactical score), best first.
	var sc=[]
	for k in brain.scores:sc.append([k,float(brain.scores[k])])
	sc.sort_custom(func(x,y):return x[1]>y[1])
	var s2:PackedStringArray=[]
	for r in sc:s2.append("%s %.2f"%[r[0],r[1]])
	L.append("decision: "+("   ".join(s2) if s2.size()>0 else "(none this tick)"))
	L.append("chosen: %s"%brain.last_pick)
	text.text="\n".join(L)
