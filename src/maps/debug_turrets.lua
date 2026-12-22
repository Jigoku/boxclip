world.gravity = 2000
world.mapambient = 0
world.maptitle = "debug: turrets"
world.mapdescription = "Debug: run past turrets on floors, ledges, walls and ceilings."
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
-- the floor, and a wall at each end
platforms:add({x=-400,y=0,w=4600,h=120,clip=true})
platforms:add({x=-460,y=-700,w=60,h=820,clip=true})
platforms:add({x=4200,y=-700,w=60,h=820,clip=true})
-- 1: a turret on the floor, with a block and crates to hide behind
platforms:add({x=480,y=-90,w=40,h=90,clip=true})
crates:add(860,-50,"gem")
crates:add(860,-100,"gem")
enemies:add(1060,-32,0,0,0,"turret")
-- 2: a ledge to run under, with a turret under it facing down
platforms:add({x=1300,y=-60,w=120,h=60,clip=true})
platforms:add({x=1520,y=-200,w=480,h=20,clip=true})
enemies:add(1740,-180,0,0,2,"turret")
-- 3: a pillar to climb, with a turret on its far side, and steps on
-- past it
platforms:add({x=1960,y=-120,w=100,h=20,clip=true})
platforms:add({x=2100,y=-240,w=60,h=240,clip=true})
enemies:add(2160,-190,0,0,1,"turret")
platforms:add({x=2280,y=-150,w=140,h=20,clip=true})
platforms:add({x=2500,y=-270,w=160,h=20,clip=true})
platforms:add({x=2740,y=-150,w=140,h=20,clip=true})
-- and one on a ledge above the steps
enemies:add(2558,-302,0,0,0,"turret")
-- 4: a hanging wall to pass under, with a turret on its far side that
-- sees you once you're past, and two on the floor beyond
platforms:add({x=3200,y=-700,w=60,h=560,clip=true})
enemies:add(3260,-260,0,0,1,"turret")
enemies:add(3560,-32,0,0,0,"turret")
crates:add(3420,-50,"gem")
enemies:add(3800,-32,0,0,0,"turret")
portals:add(-300,-80,"spawn")
portals:add(4060,-60,"goal")
