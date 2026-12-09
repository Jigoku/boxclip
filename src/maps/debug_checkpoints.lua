world.gravity = 2000
world.mapmusic = "sounds/music/happy.ogg"
world.mapambient = 0
world.maptitle = "debug: checkpoints"
world.mapdescription = "Debug: each checkpoint style in a row, a spike after each to die on."
world.nextmap = "title"
world.deadzone = 2000
world:settheme("sunny")
world:setbackground("mountains")
platforms:add({x=-200,y=0,w=2700,h=200,clip=true})
portals:add(0,-80,"spawn")
checkpoints:add(300,-100)
enemies:add(480,-50,0,0,0,"spike")
checkpoints:add(720,-124,2)
enemies:add(880,-50,0,0,0,"spike")
checkpoints:add(1060,-60,3)
enemies:add(1280,-50,0,0,0,"spike")
checkpoints:add(1520,-116,4)
enemies:add(1680,-50,0,0,0,"spike")
checkpoints:add(1910,-104,5)
enemies:add(2080,-50,0,0,0,"spike")
portals:add(2350,-60,"goal")
