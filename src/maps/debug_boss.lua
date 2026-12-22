world.gravity = 2000
world.mapmusic = "sounds/music/fight.ogg"
world.mapambient = 0
world.maptitle = "debug: boss"
world.mapdescription = "Debug: dodge the brute's boulders, jump on it while it's tired, and the gate past it opens."
world.nextmap = "title"
world.deadzone = 2000
world:setbackground("desert")
world:setcolour("sky", "#4db3ff")
world:setcolour("accent", "#5cab4f")
world:setcolour("platform", "#ffb366")
world:setcolour("platform_top", "#5cab4f")
world:setcolour("platform_behind", "#785c36")
world:setcolour("platform_move", "#edab63")
world:setcolour("crate", "#e6d6b8")
platforms:add({x=-500,y=0,w=2900,h=120,clip=true})
platforms:add({x=600,y=-620,w=2930,h=60,clip=true})
platforms:add({x=2480,y=0,w=1080,h=120,clip=true})
platforms:add({x=600,y=-580,w=60,h=380,clip=true,surface=0})
platforms:add({x=-560,y=-900,w=60,h=1020,clip=true})
platforms:add({x=3500,y=-900,w=60,h=1020,clip=true})
platforms:add({x=880,y=-130,w=160,h=20})
platforms:add({x=1200,y=-250,w=160,h=20})
platforms:add({x=1520,y=-130,w=160,h=20})
caskets:add(3040,-42)
caskets:add(2880,-42)
caskets:add(2720,-42)
checkpoints:add(300,-60,1)
enemies:add(1230,-190,0,3,0,"brute",0,1,1)
gates:add(2160,-560,560,1)
props:add(2270,-130,0,false,"wood1",0)
portals:add(-300,-80,"spawn")
portals:add(3290,-60,"goal")
decals:add(-1540,50,6070,700,100,1)
