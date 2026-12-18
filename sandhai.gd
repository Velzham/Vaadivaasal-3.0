extends Screen
# Sandhai: the cattle market. Buy new bulls and sell ones you no longer need. Up to five bulls.

func build():
	UI.header(self,"SANDHAI",get_tree())
	UI.label(self,"For sale",Vector2(40,100),28,UI.GOLD)
	for i in gs.market.size():
		var m=gs.market[i]
		var x=40+i*305
		var p=UI.panel(self,Vector2(x,140),Vector2(290,380))
		UI.label(p,m.name,Vector2(0,10),30,UI.GOLD,290,HORIZONTAL_ALIGNMENT_CENTER)
		UI.uyir_block(p,Vector2(18,56),m,254)
		var cost=gs.price(m)
		UI.button(p,"Buy  %d" % cost,Vector2(20,312),Vector2(250,58),func():buy(i),true).disabled=gs.coins<cost or gs.bulls.size()>=5
	UI.label(self,"Your bulls  (tap to sell)",Vector2(40,530),24,UI.GOLD)
	var x=40
	for b in gs.bulls:
		var worth=int(gs.price(b)*.6)
		UI.button(self,"%s   +%d" % [b.name,worth],Vector2(x,566),Vector2(230,58),func():sell(b)).disabled=gs.bulls.size()<=1
		x+=240

func buy(i:int):
	var m=gs.market[i]
	var cost=gs.price(m)
	if gs.coins>=cost and gs.bulls.size()<5:
		gs.coins-=cost
		var nb=gs.make_bull(m.name,{"udal":m.udal,"iyal":m.iyal,"arivu":m.arivu,"uravu":m.uravu})
		gs.bulls.append(nb)
		gs.market.remove_at(i)
		gs.save()
		note="%s joins your shed" % nb.name
	rebuild()

func sell(b:Dictionary):
	if gs.bulls.size()>1:
		gs.coins+=int(gs.price(b)*.6)
		gs.bulls.erase(b)
		if gs.selected==b.id:gs.selected=gs.bulls[0].id
		gs.save()
		note="Sold"
	rebuild()
