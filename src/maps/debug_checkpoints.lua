world.gravity = 2000
world.mapmusic = "sounds/music/happy.ogg"
world.mapambient = 0
world.maptitle = "debug: checkpoints"
world.mapdescription = "Debug: each checkpoint style in a row, a spike after each to die on."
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
platforms:add({x=-200,y=0,w=1900,h=200,clip=true})
portals:add(0,-80,"spawn")
checkpoints:add(300,-60,1)
enemies:add(520,-50,0,0,0,"spike")
checkpoints:add(740,-124,2)
enemies:add(900,-50,0,0,0,"spike")
checkpoints:add(1110,-104,3)
enemies:add(1280,-50,0,0,0,"spike")
portals:add(1550,-60,"goal")
