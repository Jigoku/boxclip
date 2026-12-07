world.gravity = 2000
world.mapmusic = "sounds/music/happy.ogg"
world.mapambient = 0
world.maptitle = "debug: goal entity"
world.mapdescription = "Debug: the goal entity."
world.nextmap = "title"
world.deadzone = 2000
world:settheme("sunny")
world:setbackground("mountains")
platforms:add({x=-800,y=-1490,w=460,h=130,clip=true})
checkpoints:add(-620,-1590)
portals:add(-710,-1570,"spawn")
portals:add(-410,-1550,"goal")
