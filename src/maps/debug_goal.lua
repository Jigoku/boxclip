world.gravity = 2000
world.mapmusic = "sounds/music/happy.ogg"
world.mapambient = 0
world.maptitle = "debug: goal entity"
world.mapdescription = "Debug: the goal entity."
world.nextmap = "title"
world.deadzone = 2000
world:setbackground("mountains")
world:setcolour("sky", "#4db3ff")
world:setcolour("accent", "#5cab4f")
world:setcolour("platform", "#ffb366")
world:setcolour("platform_top", "#5cab4f")
world:setcolour("platform_behind", "#785c36")
world:setcolour("platform_move", "#edab63")
world:setcolour("crate", "#e6d6b8")
platforms:add({x=-800,y=-1490,w=460,h=130,clip=true})
checkpoints:add(-620,-1590)
portals:add(-710,-1570,"spawn")
portals:add(-410,-1550,"goal")
