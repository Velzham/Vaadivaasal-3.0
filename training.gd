extends Screen
# Training: each drill spends a training point and some coins. A tired or hungry bull gains less.

const DRILLS=[
	{"key":"udal","name":"Strength run","cost":40},
	{"key":"iyal","name":"Temper trial","cost":40},
	{"key":"arivu","name":"Lane tracking","cost":40},
	{"key":"uravu","name":"Handler bonding","cost":25}]

func build():
	UI.header(self,"TRAINING",get_tree())
	var b=gs.bull()
	UI.bull_card(self,Vector2(40,120),b)
	UI.panel(self,Vector2(400,120),Vector2(840,400))
	UI.label(self,"Training points today: %d" % gs.train_points,Vector2(430,134),28,UI.GOLD)
	var fit=(b.health+b.hunger)/200.0
	UI.label(self,"Condition effect on gains: %d%%" % int(fit*100),Vector2(430,176),22)
	var y=226
	for d in DRILLS:
		UI.button(self,"%s   (+%s, %d coins)" % [d.name,UI.UYIR_NAMES[d.key].split("  ")[1],d.cost],Vector2(430,y),Vector2(780,60),func():train(d))
		y+=72

func train(d:Dictionary):
	var b=gs.bull()
	if gs.train_points<=0:note="No training points left. Start a new day"
	elif gs.coins<d.cost:note="Not enough coins"
	elif b[d.key]>=100:note="Already at the limit"
	else:
		var fit=(b.health+b.hunger)/200.0
		var gain=maxi(1,int(round(4.0*fit)))
		gs.train_points-=1
		gs.coins-=d.cost
		b[d.key]=mini(100,b[d.key]+gain)
		b.hunger=maxi(0,b.hunger-10)
		gs.xp+=6
		gs.save()
		note="+%d %s" % [gain,UI.UYIR_NAMES[d.key].split("  ")[1]]
	rebuild()
