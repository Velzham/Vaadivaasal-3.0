extends Screen
# Tholuvam: the cattle shed. Feed, groom and rest the selected bull. Care raises Bond and keeps the bull fit.

func build():
	UI.header(self,"THOLUVAM",get_tree())
	var b=gs.bull()
	UI.bull_card(self,Vector2(40,120),b)
	UI.panel(self,Vector2(400,120),Vector2(840,400))
	UI.label(self,"Condition",Vector2(430,136),30,UI.GOLD)
	UI.label(self,"Health  %d" % b.health,Vector2(430,190),24)
	UI.bar(self,Vector2(430,226),360,b.health,UI.TEAL.lightened(.3))
	UI.label(self,"Fed  %d" % b.hunger,Vector2(430,260),24)
	UI.bar(self,Vector2(430,296),360,b.hunger,UI.GOLD)
	UI.label(self,"Mood  %d" % b.mood,Vector2(430,330),24)
	UI.bar(self,Vector2(430,366),360,b.mood,UI.RED.lightened(.2))
	UI.label(self,"Care points today: %d" % gs.care_points,Vector2(430,410),26)
	UI.button(self,"Feed  (30 coins)",Vector2(830,150),Vector2(380,96),func():
		if gs.coins<30:note="Not enough coins"
		else:
			gs.coins-=30
			b.hunger=mini(100,b.hunger+40);b.mood=mini(100,b.mood+5)
			if b.uravu<100 and randf()<.5:b.uravu+=1
			gs.save();note="The bull eats well"
		rebuild())
	UI.button(self,"Groom and bond",Vector2(830,262),Vector2(380,96),func():
		if gs.care_points<=0:note="No care points left. Start a new day"
		else:
			gs.care_points-=1
			b.uravu=mini(100,b.uravu+3);b.mood=mini(100,b.mood+10)
			gs.save();note="Bond grows"
		rebuild())
	UI.button(self,"Rest and treat",Vector2(830,374),Vector2(380,96),func():
		if gs.care_points<=0:note="No care points left. Start a new day"
		else:
			gs.care_points-=1
			b.health=mini(100,b.health+25)
			gs.save();note="The bull rests"
		rebuild())
