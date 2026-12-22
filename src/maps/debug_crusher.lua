world.gravity = 2000
world.mapmusic = "sounds/music/galacticfunk.ogg"
world.mapambient = 0
world.maptitle = "unnamed map"
world.mapdescription = "Debug: crushers."
world.nextmap = "title"
world.deadzone = 2000
world:setbackground("mountains")
world:setcolour("sky", "#4db3ff")
world:setcolour("accent", "#6ea050")
world:setcolour("platform", "#a0aaaa")
world:setcolour("platform_top", "#6ea050")
world:setcolour("platform_behind", "#aa8caa")
world:setcolour("platform_move", "#aaaaaa")
world:setcolour("crate", "#c8aaaa")
platforms:add({x=-350,y=-560,w=1770,h=280,clip=true})
platforms:add({x=-670,y=-1310,w=350,h=1030,clip=true})
platforms:add({x=1390,y=-1310,w=350,h=1030,clip=true})
platforms:add({x=10,y=-690,w=120,h=30})
platforms:add({x=10,y=-810,w=120,h=30})
platforms:add({x=10,y=-920,w=120,h=30})
enemies:add(220,-980,-100,100,0,"crusher")
enemies:add(580,-910,-100,100,0,"crusher")
enemies:add(880,-910,-100,100,0,"crusher")
springs:add(1090,-590,0,"spring_s")
portals:add(-80,-640,"spawn")
