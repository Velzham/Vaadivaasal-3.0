extends Screen
# Home hub: selected bull, progress, and the four destinations.

func build():
	UI.header(self,"VAADI VAASAL",get_tree(),false)
	var b=gs.bull()
	UI.bull_card(self,Vector2(40,120),b,"Selected bull")
	UI.label(self,"Ring: %s" % gs.tier_name(),Vector2(420,120),32,UI.GOLD)
	UI.label(self,"Experience  %d / %d" % [gs.xp%100,100],Vector2(420,170),24)
	UI.bar(self,Vector2(420,208),330,gs.xp%100)
	UI.label(self,"Reputation  %d" % gs.reputation,Vector2(420,240),24)
	UI.label(self,"Rounds  %d     Wins  %d" % [gs.rounds,gs.wins],Vector2(420,280),24)
	UI.button(self,"ARENA",Vector2(820,130),Vector2(420,120),func():go("arena"),true)
	UI.button(self,"Tholuvam  (care)",Vector2(420,350),Vector2(400,100),func():go("tholuvam"))
	UI.button(self,"Training",Vector2(840,350),Vector2(400,100),func():go("training"))
	UI.button(self,"Sandhai  (market)",Vector2(420,470),Vector2(400,100),func():go("sandhai"))
	UI.button(self,"Next day",Vector2(840,470),Vector2(400,100),func():
		gs.next_day()
		note="A new day begins"
		rebuild())
	UI.button(self,"Switch bull",Vector2(40,540),Vector2(330,64),func():
		var i=0
		for k in gs.bulls.size():
			if gs.bulls[k].id==gs.selected:i=k
		gs.selected=gs.bulls[(i+1)%gs.bulls.size()].id
		gs.save()
		rebuild())
	UI.button(self,"New game",Vector2(40,616),Vector2(330,56),func():
		gs.new_game()
		rebuild())
